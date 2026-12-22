# =============================================================================
# _targets.R -- pipeline wiring for scripts 01-04.
#
#   Rscript -e 'targets::tar_make()'        # run what is out of date
#   Rscript -e 'targets::tar_visnetwork()'  # see the dependency graph
#   Rscript -e 'targets::tar_outdated()'    # what would run
#
# Design notes:
#   * The fetch target is deliberately CUED TO ALWAYS RUN but allowed to FAIL
#     SOFTLY, because remote sources rotate their paths and a failed download
#     must not invalidate downstream fits that already ran on priors.
#   * Scripts 02-04 are run as subprocesses rather than sourced, so that each
#     gets a clean R session and its own sessionInfo() snapshot. The targets are
#     the FILES they write, which is what `format = "file"` tracks.
#   * Arm A (01 -> 02 -> 03) and Arm B (04) are severable: `tar_make(names = ...)`
#     can run either alone. That severability is the project's main risk control
#     -- if laboratory access falls through, Arm A is still a complete paper.
# =============================================================================

library(targets)

tar_option_set(
  packages = character(0),   # each script declares and checks its own
  format = "rds",
  error = "continue"         # a failing target must not abort the whole run
)

PROJ <- normalizePath(".", mustWork = FALSE)

# Helper: run a script in a fresh R session and return the paths it should have
# written. Fails loudly only if the expected outputs are absent.
run_script <- function(script, expect, extra_args = character(0)) {
  rscript <- file.path(R.home("bin"), "Rscript")
  res <- system2(rscript, c(shQuote(script), extra_args),
                 stdout = TRUE, stderr = TRUE)
  cat(paste(res, collapse = "\n"), "\n")
  missing <- expect[!file.exists(expect)]
  if (length(missing))
    stop(sprintf("%s did not write: %s", script, paste(missing, collapse = ", ")))
  expect
}

list(

  # ---- 01: fetch the public sources ---------------------------------------
  # cue = tar_cue(mode = "always") because remote content changes and the
  # manifest is the record of what was actually retrieved when.
  tar_target(
    name = fetch_public_data,
    command = {
      sh <- file.path("scripts", "01_fetch_public_data.sh")
      py <- file.path("scripts", "01_fetch_public_data.py")
      if (file.exists(sh) && nzchar(Sys.which("bash"))) {
        system2("bash", shQuote(sh), stdout = TRUE, stderr = TRUE)
      } else if (file.exists(py)) {
        system2("python3", shQuote(py), stdout = TRUE, stderr = TRUE)
      }
      # Return the manifest path if it exists. A fetch that downloaded nothing
      # still produces a log, and downstream targets do not depend on any
      # particular file having arrived -- script 03 falls back to priors.
      mf <- file.path("data", "raw", "_manifest.tsv")
      if (file.exists(mf)) mf else file.path("data", "raw", "_fetch_log.txt")
    },
    format = "file",
    cue = tar_cue(mode = "always")
  ),

  # ---- extraction template is an INPUT, tracked so edits trigger refits ----
  tar_target(
    name = extraction_template,
    command = file.path("data", "extraction", "extraction_template.csv"),
    format = "file"
  ),

  # ---- 02: fit the primary-model family -----------------------------------
  # Depends on the extraction template so that adding extracted rows re-fits.
  # Runs on simulated data when no fittable series exist, and labels its output
  # SIMULATED -- so this target always produces something inspectable.
  tar_target(
    name = survival_fits,
    command = {
      extraction_template                       # dependency edge
      run_script(file.path("scripts", "02_fit_survival_models.R"),
                 expect = c(file.path("results", "derived", "02_fitted_parameters.rds"),
                            file.path("results", "tables", "02_primary_model_fits.csv")))
    },
    format = "file"
  ),

  # ---- 03: the risk-coupling model (ARM A, the flagship) -------------------
  tar_target(
    name = risk_model,
    command = {
      survival_fits                             # consumes the handover RDS
      fetch_public_data                         # Se/Sp provenance
      run_script(file.path("scripts", "03_risk_coupling_model.R"),
                 expect = c(file.path("results", "tables", "03_parameters.csv"),
                            file.path("results", "tables", "03_required_sample_size.csv"),
                            file.path("results", "tables", "03_evpi.csv")))
    },
    format = "file"
  ),

  # ---- bench datasheet is an INPUT for Arm B ------------------------------
  tar_target(
    name = experiment_datasheet,
    command = file.path("data", "raw", "experiment_datasheet_template.csv"),
    format = "file"
  ),

  # ---- 04: Arm B analysis (severable from Arm A) --------------------------
  # Power analysis is NOT run here (--power omitted): simr runs take minutes and
  # belong in a deliberate invocation, not in every tar_make().
  tar_target(
    name = storage_experiment,
    command = {
      experiment_datasheet
      run_script(file.path("scripts", "04_storage_experiment_analysis.R"),
                 expect = c(file.path("results", "tables", "04_secondary_models.csv"),
                            file.path("results", "tables", "04_delta_by_condition.csv")))
    },
    format = "file"
  ),

  # ---- reproducibility snapshot, last so it records the final state -------
  tar_target(
    name = session_snapshot,
    command = {
      risk_model; storage_experiment
      run_script(file.path("scripts", "_session_info.R"),
                 expect = file.path("results", "tables", "_session_info.txt"))
    },
    format = "file",
    cue = tar_cue(mode = "always")
  )
)
