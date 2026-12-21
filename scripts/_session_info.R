#!/usr/bin/env Rscript
# =============================================================================
# _session_info.R -- reproducibility snapshot and dependency check.
#
# Run this FIRST, and again before submission. It writes a machine-readable and
# a human-readable record of the exact environment the results came from, and it
# tells you which packages are missing before a long pipeline discovers it.
#
#   Rscript scripts/_session_info.R           # report only
#   Rscript scripts/_session_info.R --install # install what is missing (CRAN)
#
# Outputs:
#   results/tables/_session_info.txt   sessionInfo() as text
#   results/tables/_package_versions.csv  one row per dependency
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
DO_INSTALL <- "--install" %in% args

this_file <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  m <- grep("^--file=", ca, value = TRUE)
  if (length(m)) normalizePath(sub("^--file=", "", m[1])) else NA_character_
})
PROJ <- if (!is.na(this_file)) dirname(dirname(this_file)) else normalizePath(".")
DIR_TAB <- file.path(PROJ, "results", "tables")
dir.create(DIR_TAB, showWarnings = FALSE, recursive = TRUE)

# Dependencies, grouped by what they are for. "required" means a script fails
# without it; "optional" means a script degrades to a documented fallback.
DEPS <- rbind(
  # --- inactivation kinetics -------------------------------------------------
  data.frame(pkg = "bioinactivation", need = "optional", used_by = "02",
             why = "Bigelow/Arrhenius/Geeraerd/Metselaar/Weibull-Mafart/Weibull-Peleg primaries with isothermal, dynamic and MCMC fitting. NOTE: this package has been archived and reinstated on CRAN in the past -- check cran.r-project.org/package=bioinactivation. Scripts fall back to hand-coded nls/optim."),
  data.frame(pkg = "minpack.lm", need = "optional", used_by = "02, 04",
             why = "Levenberg-Marquardt nlsLM: far more robust than Gauss-Newton on tailed and biphasic shapes."),
  # --- censoring and survival ------------------------------------------------
  data.frame(pkg = "survival", need = "required", used_by = "02",
             why = "Surv(type='interval2') for the last-positive / first-negative structure of destructive sampling."),
  data.frame(pkg = "flexsurv", need = "optional", used_by = "02",
             why = "Parametric AFT fits (Weibull, Gompertz, generalised gamma) on interval-censored time-to-crossing."),
  data.frame(pkg = "icenReg", need = "optional", used_by = "02",
             why = "Alternative interval-censored regression; sensitivity analysis only."),
  # --- mixed effects ---------------------------------------------------------
  data.frame(pkg = "nlme", need = "required", used_by = "02",
             why = "Non-linear mixed model: random effects for study and lot on log10(delta), so between-study variance in decay rate is an estimand."),
  data.frame(pkg = "lme4", need = "optional", used_by = "04",
             why = "Linear mixed models for the assay-agreement analysis (gap ~ storage day x compartment + (1|lot))."),
  data.frame(pkg = "brms", need = "optional", used_by = "02",
             why = "Bayesian non-linear mixed model with native cens() censoring -- the defensible version of the mixed fit. Requires a working Stan toolchain; off unless PHYTO_RUN_BRMS=1."),
  data.frame(pkg = "simr", need = "optional", used_by = "04",
             why = "Simulation-based power for the mixed model. A bespoke censored simulation runs without it."),
  # --- synthesis and sensitivity --------------------------------------------
  data.frame(pkg = "metafor", need = "optional", used_by = "02",
             why = "Multilevel meta-regression (rma.mv) if the extracted corpus turns out large enough to pool."),
  data.frame(pkg = "sensitivity", need = "optional", used_by = "03",
             why = "Morris screening then Sobol variance decomposition on the risk model."),
  data.frame(pkg = "binGroup2", need = "optional", used_by = "03",
             why = "Group-testing MLE of prevalence from pool results; cross-check on the closed-form group-testing layer."),
  # --- infrastructure --------------------------------------------------------
  data.frame(pkg = "targets", need = "optional", used_by = "_targets.R",
             why = "Pipeline wiring for scripts 01-04."),
  data.frame(pkg = "renv", need = "optional", used_by = "all",
             why = "Dependency pinning; see the renv guidance in README.md.")
)

DEPS$installed <- vapply(DEPS$pkg, function(p) requireNamespace(p, quietly = TRUE), logical(1))
DEPS$version <- vapply(seq_len(nrow(DEPS)), function(i) {
  if (!DEPS$installed[i]) return(NA_character_)
  as.character(utils::packageVersion(DEPS$pkg[i]))
}, character(1))

cat("\n=============== DEPENDENCY REPORT ===============\n")
for (i in seq_len(nrow(DEPS))) {
  cat(sprintf("%-16s %-9s %-10s %s\n", DEPS$pkg[i], DEPS$need[i],
              if (DEPS$installed[i]) DEPS$version[i] else "MISSING",
              DEPS$used_by[i]))
}
missing_required <- DEPS$pkg[!DEPS$installed & DEPS$need == "required"]
missing_optional <- DEPS$pkg[!DEPS$installed & DEPS$need == "optional"]
cat("------------------------------------------------\n")
if (length(missing_required))
  cat("MISSING REQUIRED:", paste(missing_required, collapse = ", "), "\n")
if (length(missing_optional))
  cat("missing optional:", paste(missing_optional, collapse = ", "),
      "\n  (scripts fall back; see the 'why' column above)\n")
if (!length(missing_required) && !length(missing_optional))
  cat("all dependencies present.\n")
cat("================================================\n\n")

if (DO_INSTALL && length(c(missing_required, missing_optional))) {
  to_get <- c(missing_required, missing_optional)
  cat("installing from CRAN:", paste(to_get, collapse = ", "), "\n")
  utils::install.packages(to_get, repos = "https://cloud.r-project.org")
}

utils::write.csv(DEPS, file.path(DIR_TAB, "_package_versions.csv"), row.names = FALSE)
utils::capture.output({
  cat("generated:", format(Sys.time(), tz = "UTC", usetz = TRUE), "\n\n")
  print(utils::sessionInfo())
  cat("\n--- declared dependencies ---\n")
  print(DEPS[, c("pkg", "need", "installed", "version", "used_by")])
}, file = file.path(DIR_TAB, "_session_info.txt"))
cat("written: results/tables/_session_info.txt and _package_versions.csv\n")
