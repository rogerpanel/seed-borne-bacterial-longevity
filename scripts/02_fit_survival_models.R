#!/usr/bin/env Rscript
# =============================================================================
# 02_fit_survival_models.R
#
# Fits the full predictive-microbiology primary-model family to the decline of
# a seed-borne phytopathogenic bacterium during storage.
#
# WHY THIS SCRIPT EXISTS
#   Across the primary literature retrieved in the scoping pass, no study
#   reports a fitted decay parameter -- no D-value, half-life, Weibull delta/p
#   or time-to-extinction -- for ANY phytopathogenic bacterium on or in seed.
#   The machinery to fit them is free and mature in food microbiology (GInaFiT;
#   the R package `bioinactivation`) and has, as far as the scoping pass could
#   establish, never been applied to a phytobacterium.
#   [UNVERIFIED: that absence rests on ~19 web operations, not a systematic
#   Scopus/WoS query. Run the query in README section "Confirming the gap"
#   before the manuscript asserts it.]
#
# MODEL FAMILY FITTED
#   1. log-linear (Bigelow)                  N(t) = N0 * 10^(-t/D)
#   2. log-linear with tail                  approaches a resistant plateau Nres
#   3. Weibull-Mafart                        log10(N/N0) = -(t/delta)^p
#   4. Weibull-Peleg                         log10(N/N0) = -b * t^n
#   5. biphasic (two-population)             sensitive + resistant fractions
#   6. Geeraerd (shoulder + tail)            shoulder Sl, rate kmax, tail Nres
#   Selection by AICc and BIC. A biphasic or log-linear-with-tail shape is
#   expected on MECHANISTIC grounds, not merely as an empirical fit: a
#   culturable <-> viable-but-nonculturable two-compartment structure is what
#   the VBNC evidence implies (documented VBNC Clavibacter michiganensis in
#   tomato seed; dilution plating failing on 37- and 38-year-old melon lots
#   while immunostrips and grow-out confirmed live cells).
#
# CENSORING
#   Non-detections are LEFT-CENSORED at the assay detection limit, not zeros,
#   and "still positive when observation stopped" is RIGHT-censored. Destructive
#   sampling between occasions gives INTERVAL censoring (last positive / first
#   negative). Discarding non-detections biases every fitted rate towards slow
#   decay, so censoring is handled explicitly via survival::Surv(type =
#   "interval2") and flexsurv parametric AFT fits.
#
# MIXED EFFECTS
#   Random effects for study and for seed lot, so between-study variance in the
#   decay rate becomes an estimand rather than noise. This is the main novelty
#   lever over a per-curve fit. nlme::nlme is the default; brms is used if
#   available (it also handles censoring natively via cens()).
#
# RUNS WITH NO DATA
#   If data/extraction/extraction_template.csv holds no fittable time series
#   (which it will not until extraction is done), the script SIMULATES a
#   defensible dataset from literature-anchored priors, fits everything to it,
#   and labels every output file and figure `SIMULATED`. You therefore see the
#   whole pipeline's output on first run.
#
# USAGE
#   Rscript scripts/02_fit_survival_models.R
#   Rscript scripts/02_fit_survival_models.R --data data/derived/survival_long.csv
#   Rscript scripts/02_fit_survival_models.R --seed 42 --simulate
#
# OUTPUTS
#   results/tables/02_primary_model_fits.csv       parameters + AICc/BIC per fit
#   results/tables/02_model_selection.csv          per-series winning model
#   results/tables/02_derived_metrics.csv          D, t4log, t_to_threshold
#   results/tables/02_mixed_effects_summary.csv    random-effect SDs
#   results/derived/02_fitted_parameters.rds       consumed by script 03
#   results/figures/02_survival_curves.png
#   results/tables/02_session_info.txt
# =============================================================================

suppressWarnings(suppressMessages({
  ok_stats <- requireNamespace("stats", quietly = TRUE)
}))

# ------------------------------------------------------------------ setup --
args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i) || i == length(args)) return(default)
  args[i + 1L]
}
FORCE_SIM <- "--simulate" %in% args
SEED      <- as.integer(get_arg("--seed", "20261221"))
DATA_IN   <- get_arg("--data", NULL)

# Resolve project root from this script's location so the script runs from
# anywhere (targets, Colab, RStudio, bare Rscript).
this_file <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  m <- grep("^--file=", ca, value = TRUE)
  if (length(m)) normalizePath(sub("^--file=", "", m[1])) else NA_character_
})
PROJ <- if (!is.na(this_file)) dirname(dirname(this_file)) else normalizePath(".")
DIR_RES <- file.path(PROJ, "results")
DIR_TAB <- file.path(DIR_RES, "tables")
DIR_FIG <- file.path(DIR_RES, "figures")
DIR_DER <- file.path(DIR_RES, "derived")
for (d in c(DIR_RES, DIR_TAB, DIR_FIG, DIR_DER)) dir.create(d, showWarnings = FALSE, recursive = TRUE)

has_pkg <- function(p) requireNamespace(p, quietly = TRUE)
msg <- function(...) cat(sprintf("[02] %s\n", paste0(...)))

msg("project root: ", PROJ)
for (p in c("bioinactivation", "nlme", "survival", "flexsurv", "brms", "minpack.lm")) {
  msg(sprintf("package %-16s %s", p, if (has_pkg(p)) "available" else "MISSING (fallback in use)"))
}

# =============================================================================
# SECTION 1 -- Literature-anchored priors used for simulation and for starts
# =============================================================================
# Every number here is a PRIOR, not a measurement, because no fitted decay
# parameter for a seed-borne phytobacterium exists to copy. Each is justified:
PRIORS <- list(
  # Initial load. The epidemiological threshold for Xanthomonas hortorum pv.
  # carotae establishing blight is 1e4-1e5 CFU per gram of carrot seed (Umesh
  # et al. 1998, AS CITED IN the ISHI-Veg 2019 validation report -- primary not
  # read). A naturally infested lot is taken to start about one log above the
  # lower bound.
  log10_N0 = 5.0,                       # log10 CFU / g seed
  threshold_log10 = 4.0,                # the 1e4 CFU/g lower bound
  threshold_log10_upper = 5.0,          # the 1e5 CFU/g upper bound, sensitivity

  # Decay. Anchored to the ONLY long-duration observation available:
  # A. citrulli detectable on dried cucurbit seed at <=5 C after >35 years,
  # i.e. the population had not crossed the grow-out detection floor in
  # ~12775 d. That constrains the slow phase to be very slow indeed at 5 C.
  # delta (time for the first log reduction) and p (shape) below are chosen so
  # that a resistant subpopulation persists for decades at 5 C and declines in
  # months at 35 C.
  weibull_delta_d_at_25C = 180,
  weibull_p = 0.45,                     # p < 1 = concave: fast initial drop,
                                        # long tail. Mechanistically expected
                                        # from the culturable/VBNC structure.
  z_temp_C = 18,                        # Bigelow z-value: degC for a 10-fold
                                        # change in delta. Order-of-magnitude
                                        # borrowed from desiccation-survival
                                        # work; [UNVERIFIED for phytobacteria].
  z_moisture_pct = 4.5,                 # analogous z for seed moisture content;
                                        # structurally an Ellis-Roberts style
                                        # log-linear moisture term.
  resistant_fraction = 1e-3,            # fraction entering the tail / VBNC pool
  detection_limit_log10 = 2.0           # log10 CFU/g LOD for dilution plating
                                        # of a seed macerate. [UNVERIFIED: no
                                        # source located giving a per-matrix
                                        # LOD95 for seed macerate.]
)

# Bigelow secondary model: delta scales log-linearly with temperature and with
# seed moisture content. This is the structural parallel that makes bacterial
# longevity and SEED longevity comparable on one axis, because the Ellis-Roberts
# seed viability equation is itself log-linear in moisture and temperature.
# [This structural parallel is this project's own argument, not a cited result.]
delta_at <- function(temp_C, moisture_pct,
                     delta_ref = PRIORS$weibull_delta_d_at_25C,
                     temp_ref = 25, moist_ref = 8,
                     z_T = PRIORS$z_temp_C, z_m = PRIORS$z_moisture_pct) {
  delta_ref * 10^(-(temp_C - temp_ref) / z_T) * 10^(-(moisture_pct - moist_ref) / z_m)
}

# =============================================================================
# SECTION 2 -- Primary models (hand-coded; used directly and as nls fallbacks)
# =============================================================================
# All return log10(N) given t and parameters. Working on the log10 scale is
# standard in inactivation modelling and makes the residual variance roughly
# homoscedastic, which is what the nls/nlme machinery assumes.

m_loglinear <- function(t, logN0, D) logN0 - t / D

m_loglinear_tail <- function(t, logN0, D, logNres) {
  # Mazzotta/Geeraerd-style tail: the population cannot fall below a resistant
  # residual Nres. Implemented in the numerically stable log-sum-exp form.
  a <- logN0 - t / D
  pmax(logNres, log10(10^a + 10^logNres))
}

m_weibull_mafart <- function(t, logN0, delta, p) logN0 - (t / delta)^p

m_weibull_peleg <- function(t, logN0, b, n) logN0 - b * t^n

m_biphasic <- function(t, logN0, f, D1, D2) {
  # Two subpopulations: a fraction (1-f) sensitive with decimal reduction time
  # D1 and a fraction f resistant with D2 >> D1. f is the operational stand-in
  # for the VBNC / protected-compartment pool.
  f <- min(max(f, 1e-12), 1 - 1e-12)
  logN0 + log10((1 - f) * 10^(-t / D1) + f * 10^(-t / D2))
}

m_geeraerd <- function(t, logN0, kmax, Sl, logNres) {
  # Shoulder (Sl) then first-order decline to a residual Nres. kmax is on the
  # natural-log scale, as in Geeraerd's formulation; converted to log10 here.
  N0 <- 10^logN0; Nres <- 10^logNres
  Cc0 <- exp(kmax * Sl) - 1
  num <- exp(-kmax * t) * (1 + Cc0)
  den <- 1 + Cc0 * exp(-kmax * t)
  log10(pmax((N0 - Nres) * num / den + Nres, .Machine$double.xmin))
}

MODELS <- list(
  loglinear = list(
    fn = m_loglinear,
    formula = logN ~ logN0 - time_days / D,
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), D = 200),
    lower = c(logN0 = 0, D = 1e-3), upper = c(logN0 = 12, D = 1e6)),
  loglinear_tail = list(
    fn = m_loglinear_tail,
    formula = logN ~ pmax(logNres, log10(10^(logN0 - time_days / D) + 10^logNres)),
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), D = 150, logNres = 2),
    lower = c(logN0 = 0, D = 1e-3, logNres = -2), upper = c(logN0 = 12, D = 1e6, logNres = 8)),
  weibull_mafart = list(
    fn = m_weibull_mafart,
    formula = logN ~ logN0 - (time_days / delta)^p,
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), delta = 150, p = 0.6),
    lower = c(logN0 = 0, delta = 1e-3, p = 0.05), upper = c(logN0 = 12, delta = 1e6, p = 5)),
  weibull_peleg = list(
    fn = m_weibull_peleg,
    formula = logN ~ logN0 - b * time_days^n,
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), b = 0.05, n = 0.6),
    lower = c(logN0 = 0, b = 1e-8, n = 0.05), upper = c(logN0 = 12, b = 50, n = 5)),
  biphasic = list(
    fn = m_biphasic,
    formula = logN ~ logN0 + log10((1 - f) * 10^(-time_days / D1) + f * 10^(-time_days / D2)),
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), f = 1e-3, D1 = 60, D2 = 3000),
    lower = c(logN0 = 0, f = 1e-9, D1 = 1e-3, D2 = 1),
    upper = c(logN0 = 12, f = 0.5, D1 = 1e5, D2 = 1e7)),
  geeraerd = list(
    fn = m_geeraerd,
    formula = NULL,   # fitted through the generic optimiser only
    start = function(d) list(logN0 = max(d$logN, na.rm = TRUE), kmax = 0.02, Sl = 5, logNres = 2),
    lower = c(logN0 = 0, kmax = 1e-6, Sl = 0, logNres = -2),
    upper = c(logN0 = 12, kmax = 5, Sl = 1e4, logNres = 8))
)

# =============================================================================
# SECTION 3 -- Data input, or simulation when no real data exist
# =============================================================================
simulate_storage_series <- function(seed = SEED) {
  set.seed(seed)
  # Design mirrors Arm B so that the analysis code is exercised exactly as it
  # will be on real data: 4 moisture x 5 temperature x 3 compartments x 9
  # log-spaced times, 3 biological replicates.
  design <- expand.grid(
    moisture_pct = c(5, 8, 11, 14),
    temp_C = c(-20, 5, 15, 25, 35),
    tissue_compartment = c("seed_coat_testa", "perisperm_endosperm", "embryo"),
    time_days = c(0, 7, 21, 56, 112, 224, 365, 548, 730),
    rep = 1:3,
    KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE
  )
  # Compartment effect: embryo localisation ENHANCES survival (documented for
  # A. citrulli in watermelon). Encoded as a multiplier on delta.
  comp_mult <- c(seed_coat_testa = 0.55, perisperm_endosperm = 1.0, embryo = 2.2)
  # Compartment effect on starting load: most cells sit in the coat.
  comp_N0 <- c(seed_coat_testa = 0.4, perisperm_endosperm = -0.2, embryo = -0.8)

  design$study_id <- "SIMULATED_STORAGE_TRIAL"
  design$seed_lot_id <- sprintf("LOT_%s_%s", design$moisture_pct, design$temp_C)
  design$pathogen <- "Xanthomonas hortorum pv. carotae"
  design$host <- "Daucus carota"
  design$assay <- "culture"
  design$detection_limit <- PRIORS$detection_limit_log10

  delta_i <- delta_at(design$temp_C, design$moisture_pct) *
    comp_mult[design$tissue_compartment]
  logN0_i <- PRIORS$log10_N0 + comp_N0[design$tissue_compartment]

  # Lot-level random intercept on log10(delta): between-lot variance in decay
  # rate is exactly the quantity the mixed model is meant to estimate, so it
  # must be present in the simulation.
  lot_re <- stats::setNames(
    stats::rnorm(length(unique(design$seed_lot_id)), 0, 0.18),
    unique(design$seed_lot_id))
  delta_i <- delta_i * 10^lot_re[design$seed_lot_id]

  mu <- m_weibull_mafart(design$time_days, logN0_i, delta_i, PRIORS$weibull_p)
  # A resistant tail, so the simulated truth is NOT the model that generated mu
  # alone. Fitting must therefore do real model selection, not recover a planted
  # answer.
  mu <- log10(10^mu + 10^(logN0_i + log10(PRIORS$resistant_fraction)))

  design$logN_true <- mu
  # Measurement error: 0.25 log10 is a realistic plate-count SD.
  design$logN <- mu + stats::rnorm(nrow(design), 0, 0.25)

  # Apply the detection limit: anything below becomes a LEFT-CENSORED record.
  design$censoring <- ifelse(design$logN < design$detection_limit, "left", "none")
  # Subset on BOTH sides. Assigning the whole detection_limit column into the
  # censored subset makes R recycle it, so a censored row is handed the limit
  # belonging to some earlier row. That is invisible while the limit is a single
  # constant, as it is here, and silently wrong the moment it varies by assay or
  # by compartment -- which the code downstream already allows for, taking a
  # per-series median of this column. It also threw a recycling warning on every
  # run. Censoring is the discipline this paper argues for; it cannot be applied
  # by accident.
  cens <- design$censoring == "left"
  design$logN[cens] <- design$detection_limit[cens]
  design$response_type <- "log10_cfu_per_g"
  design$verification_status <- "SIMULATED"
  design$is_simulated <- TRUE
  design
}

load_real_series <- function(path) {
  if (is.null(path) || !file.exists(path)) return(NULL)
  d <- utils::read.csv(path, stringsAsFactors = FALSE)
  needed <- c("study_id", "time_days", "response_type", "response_value", "censoring")
  if (!all(needed %in% names(d))) {
    warning("input lacks required columns: ",
            paste(setdiff(needed, names(d)), collapse = ", "))
    return(NULL)
  }
  # Harmonise to a common log10 currency. Rows on an incommensurable scale
  # (prop_lots_positive, threshold_cfu_per_g, invalid_rate) are NOT coerced --
  # they are routed to the descriptive table. That refusal to coerce is
  # deliberate: incommensurable endpoints are the field's core problem.
  d$logN <- NA_real_
  i <- d$response_type %in% c("log10_cfu_per_g", "log10_cfu_per_seed", "log10_copies_per_g")
  d$logN[i] <- suppressWarnings(as.numeric(d$response_value[i]))
  j <- d$response_type %in% "cfu_per_g"
  d$logN[j] <- log10(pmax(suppressWarnings(as.numeric(d$response_value[j])), 1))
  for (cc in c("seed_lot_id", "tissue_compartment", "assay"))
    if (!cc %in% names(d)) d[[cc]] <- NA_character_
  if (!"detection_limit" %in% names(d)) d$detection_limit <- NA_real_
  d$is_simulated <- FALSE
  d[!is.na(d$logN), , drop = FALSE]
}

# Default input is the harmonised long file written by the extraction workflow.
# It does not exist until extraction has been done, which is the expected state
# on a first run -- the simulation branch below then takes over.
DATA_PATH <- if (!is.null(DATA_IN)) DATA_IN else
  file.path(PROJ, "data", "derived", "survival_long.csv")
dat <- load_real_series(DATA_PATH)

MIN_SERIES_POINTS <- 4L
usable <- function(d) {
  if (is.null(d) || !nrow(d)) return(FALSE)
  tab <- table(d$study_id)
  any(tab >= MIN_SERIES_POINTS)
}

SIMULATED <- FALSE
if (FORCE_SIM || !usable(dat)) {
  msg("no fittable real series found -> SIMULATING from literature-anchored priors.")
  msg("  every output below is labelled SIMULATED. Do not quote these numbers.")
  dat <- simulate_storage_series(SEED)
  SIMULATED <- TRUE
} else {
  msg(sprintf("using real data: %d rows, %d study_id groups.",
              nrow(dat), length(unique(dat$study_id))))
}
TAG <- if (SIMULATED) "SIMULATED" else "REAL"

# =============================================================================
# SECTION 4 -- Fit one primary model to one series
# =============================================================================
aicc <- function(aic_val, k, n) {
  if (n - k - 1 <= 0) return(Inf)
  aic_val + (2 * k * (k + 1)) / (n - k - 1)
}

# Generic optimiser fallback: minimise the residual sum of squares on log10(N)
# with box constraints. Used when nls/nlsLM fail to converge, which they
# routinely do on tailed and biphasic shapes from poor starts. L-BFGS-B is
# chosen because all parameters have natural bounds.
# The objective every model is finally scored on. Isolating it matters: AICc is
# only a comparison between MODELS if every model was scored on the same
# objective. See `fit_one` for why that was not previously true here.
censored_rss <- function(d, spec, nmz) {
  function(par) {
    names(par) <- nmz
    pred <- try(do.call(spec$fn, c(list(t = d$time_days), as.list(par))), silent = TRUE)
    if (inherits(pred, "try-error") || any(!is.finite(pred))) return(1e12)
    # Left-censored points contribute only when the prediction is ABOVE the
    # limit: a prediction below the limit is consistent with the observation and
    # must not be penalised. This is the cheap deterministic analogue of a
    # Tobit likelihood and keeps the optimiser from chasing censored zeros.
    r <- pred - d$logN
    cens_left <- !is.na(d$censoring) & d$censoring == "left"
    r[cens_left & pred <= d$logN] <- 0
    sum(r^2)
  }
}

# `start` lets a caller seed this from a fit obtained by another engine, so the
# robust engines are used for what they are good at -- finding the basin -- while
# the score that enters model selection always comes from this one objective.
#
# The optimiser is restarted from its own solution until it stops improving.
# A single L-BFGS-B run stops at its own convergence tolerance, and that
# stopping point depends on the starting point, so comparing two models each
# run once from its own start confounds how well a model fits with how lucky
# its start was. Restarting removes the start from the comparison.
fit_by_optim <- function(d, spec, start = NULL, max_restarts = 8L, tol = 1e-10) {
  par0 <- unlist(spec$start(d))
  nmz <- names(par0)
  if (!is.null(start) && length(start) == length(nmz) &&
      all(nmz %in% names(start)) && all(is.finite(start[nmz]))) {
    par0 <- start[nmz]
  }
  lo <- spec$lower[nmz]; hi <- spec$upper[nmz]
  par0 <- pmin(pmax(par0, lo), hi)   # a seed from another engine can sit outside
  names(par0) <- nmz
  obj <- censored_rss(d, spec, nmz)
  res <- try(stats::optim(par0, obj, method = "L-BFGS-B", lower = lo, upper = hi,
                          control = list(maxit = 2000)), silent = TRUE)
  if (inherits(res, "try-error") || !is.finite(res$value)) return(NULL)
  for (i in seq_len(max_restarts)) {
    again <- try(stats::optim(res$par, obj, method = "L-BFGS-B", lower = lo,
                              upper = hi, control = list(maxit = 2000)),
                 silent = TRUE)
    if (inherits(again, "try-error") || !is.finite(again$value)) break
    if (res$value - again$value <= tol) { res <- again; break }
    res <- again
  }
  if (res$value >= 1e11) return(NULL)
  n <- nrow(d); k <- length(par0) + 1L   # +1 for sigma
  rss <- res$value
  ll <- -0.5 * n * (log(2 * pi) + log(rss / n) + 1)
  list(par = res$par, rss = rss, n = n, k = k,
       aic = -2 * ll + 2 * k, bic = -2 * ll + log(n) * k,
       aicc = aicc(-2 * ll + 2 * k, k, n), engine = "optim_LBFGSB")
}

fit_one_cascade <- function(d, model_name) {
  spec <- MODELS[[model_name]]
  d <- d[is.finite(d$time_days) & is.finite(d$logN), , drop = FALSE]
  if (nrow(d) < length(spec$start(d)) + 1L) return(NULL)

  # Preferred engine: bioinactivation, which implements exactly this model
  # family (Bigelow, Geeraerd, Weibull-Mafart, Weibull-Peleg, Metselaar,
  # Arrhenius) with isothermal, dynamic and MCMC interfaces. We use it where
  # installed so the fits are traceable to a published, maintained
  # implementation rather than to our own algebra.
  if (has_pkg("bioinactivation") && model_name %in%
      c("loglinear", "weibull_mafart", "weibull_peleg", "geeraerd")) {
    bi_name <- switch(model_name,
                      loglinear = "Bigelow", weibull_mafart = "Mafart",
                      weibull_peleg = "Peleg", geeraerd = "Geeraerd")
    fit_bi <- try({
      dd <- data.frame(time = d$time_days, logN = d$logN)
      bioinactivation::fit_isothermal_inactivation(
        model_name = bi_name, death_data = dd,
        starting_points = spec$start(d), known_params = list())
    }, silent = TRUE)
    if (!inherits(fit_bi, "try-error") && !is.null(fit_bi$nls)) {
      nl <- fit_bi$nls
      n <- nrow(d); k <- length(stats::coef(nl)) + 1L
      a <- stats::AIC(nl)
      return(list(par = stats::coef(nl), rss = sum(stats::residuals(nl)^2),
                  n = n, k = k, aic = a, bic = stats::BIC(nl),
                  aicc = aicc(a, k, n), engine = "bioinactivation"))
    }
  }

  # Second choice: nlsLM (Levenberg-Marquardt), far more robust than Gauss-Newton
  # on the tailed and biphasic shapes.
  if (!is.null(spec$formula) && has_pkg("minpack.lm")) {
    f <- try(minpack.lm::nlsLM(spec$formula, data = d, start = spec$start(d),
                               lower = spec$lower[names(unlist(spec$start(d)))],
                               upper = spec$upper[names(unlist(spec$start(d)))],
                               control = minpack.lm::nls.lm.control(maxiter = 500)),
             silent = TRUE)
    if (!inherits(f, "try-error")) {
      n <- nrow(d); k <- length(stats::coef(f)) + 1L; a <- stats::AIC(f)
      return(list(par = stats::coef(f), rss = sum(stats::residuals(f)^2),
                  n = n, k = k, aic = a, bic = stats::BIC(f),
                  aicc = aicc(a, k, n), engine = "nlsLM"))
    }
  }

  # Third choice: plain nls with a port algorithm and bounds.
  if (!is.null(spec$formula)) {
    f <- try(stats::nls(spec$formula, data = d, start = spec$start(d),
                        algorithm = "port",
                        lower = spec$lower[names(unlist(spec$start(d)))],
                        upper = spec$upper[names(unlist(spec$start(d)))],
                        control = stats::nls.control(maxiter = 500, warnOnly = FALSE)),
             silent = TRUE)
    if (!inherits(f, "try-error")) {
      n <- nrow(d); k <- length(stats::coef(f)) + 1L; a <- stats::AIC(f)
      return(list(par = stats::coef(f), rss = sum(stats::residuals(f)^2),
                  n = n, k = k, aic = a, bic = stats::BIC(f),
                  aicc = aicc(a, k, n), engine = "nls_port"))
    }
  }

  # Last resort, and the only engine for Geeraerd without bioinactivation.
  fit_by_optim(d, spec)
}

# Scoring. The cascade above is a basin finder, not a scorer.
#
# It used to be both, and that was wrong in a way the output could not show.
# Which engine a model reached depended on whether it had a closed-form
# `formula` and on which packages were installed, so Geeraerd was scored by
# L-BFGS-B in every series while the other five were scored by nlsLM. Worse,
# the engines were not minimising the same thing: the nls engines treat a
# left-censored observation as an exact value at the detection limit, which is
# precisely the practice this paper argues against, while the optim branch
# applies the censored objective. AICc computed across that mixture compares
# engines and objectives as much as it compares models.
#
# Every model is therefore scored here on one objective, seeded from the
# cascade's solution so the robust engines still do the work of locating the
# basin. A model that the cascade placed well keeps its advantage; a model that
# merely got a better optimiser does not.
fit_one <- function(d, model_name) {
  spec <- MODELS[[model_name]]
  d2 <- d[is.finite(d$time_days) & is.finite(d$logN), , drop = FALSE]
  if (nrow(d2) < length(spec$start(d2)) + 1L) return(NULL)

  seed <- try(fit_one_cascade(d, model_name), silent = TRUE)
  seed_ok <- !inherits(seed, "try-error") && !is.null(seed)
  seed_engine <- if (seed_ok) seed$engine else "none"

  cand <- list(try(fit_by_optim(d2, spec), silent = TRUE))
  if (seed_ok)
    cand[[2]] <- try(fit_by_optim(d2, spec, start = unlist(seed$par)), silent = TRUE)
  cand <- Filter(function(z) !inherits(z, "try-error") && !is.null(z) &&
                   is.finite(z$rss), cand)
  if (!length(cand)) return(NULL)

  best <- cand[[which.min(vapply(cand, function(z) z$rss, numeric(1)))]]
  best$engine <- paste0("common_censored<-", seed_engine)
  best$seed_engine <- seed_engine
  best
}

# =============================================================================
# SECTION 5 -- Fit every model to every series
# =============================================================================
# A "series" is one storage condition x compartment: the unit over which a
# single decay curve is meaningful.
dat$series_id <- with(dat, paste(
  study_id,
  ifelse(is.na(seed_lot_id), "NAlot", seed_lot_id),
  ifelse(is.na(tissue_compartment), "NAcomp", tissue_compartment),
  sep = "|"))

series <- split(dat, dat$series_id)
series <- series[vapply(series, function(s) nrow(s) >= MIN_SERIES_POINTS, logical(1))]
if (!length(series)) {
  # No series has enough time points for a decay fit. This is a RESULT about the
  # literature, not a crash: report it, write the descriptive table, and stop.
  msg("no series has >= ", MIN_SERIES_POINTS, " time points: nothing is fittable.")
  msg("  That is itself the finding. Route these rows to the descriptive table")
  msg("  and report in the manuscript that the corpus cannot support a fit.")
  utils::write.csv(dat, file.path(DIR_TAB, "02_unfittable_rows.csv"), row.names = FALSE)
  utils::capture.output(utils::sessionInfo(),
                        file = file.path(DIR_TAB, "02_session_info.txt"))
  quit(status = 0)
}
msg(sprintf("fitting %d models x %d series = %d fits ...",
            length(MODELS), length(series), length(MODELS) * length(series)))

fit_rows <- list(); fit_store <- list()
for (sid in names(series)) {
  s <- series[[sid]]
  for (mn in names(MODELS)) {
    fr <- try(fit_one(s, mn), silent = TRUE)
    if (inherits(fr, "try-error") || is.null(fr)) {
      fit_rows[[length(fit_rows) + 1L]] <- data.frame(
        series_id = sid, model = mn, engine = "FAILED", converged = FALSE,
        n_obs = nrow(s), aic = NA, aicc = NA, bic = NA, rss = NA,
        params = NA_character_, stringsAsFactors = FALSE)
      next
    }
    fit_store[[paste(sid, mn, sep = "@@")]] <- fr
    fit_rows[[length(fit_rows) + 1L]] <- data.frame(
      series_id = sid, model = mn, engine = fr$engine, converged = TRUE,
      n_obs = fr$n, aic = fr$aic, aicc = fr$aicc, bic = fr$bic, rss = fr$rss,
      params = paste(sprintf("%s=%.6g", names(fr$par), as.numeric(fr$par)),
                     collapse = "; "),
      stringsAsFactors = FALSE)
  }
}
fits <- do.call(rbind, fit_rows)
fits$data_status <- TAG
utils::write.csv(fits, file.path(DIR_TAB, "02_primary_model_fits.csv"), row.names = FALSE)
msg(sprintf("converged fits: %d / %d", sum(fits$converged), nrow(fits)))

# Model selection by AICc (primary; corrects for the small n typical of
# destructive-sampling designs) with BIC reported alongside because it is more
# conservative about the extra parameters in biphasic/Geeraerd.
# Naming the lowest-AICc model "the selected model" is only meaningful when it
# is separated from the rest. Two of these six forms are reparameterisations of
# the same Weibull shape, so when both converge to the same curve their AICc
# differ by floating-point noise and the winner is decided by rounding. Each
# series therefore carries its confidence set (Delta AICc <= 2, the
# conventional threshold for substantial support), the count of models tied
# with the leader to numerical precision, and the leader's Akaike weight. A
# series whose set holds more than one model has not selected a model, and the
# tally downstream must not pretend otherwise.
DELTA_SUBSTANTIAL <- 2      # Burnham & Anderson's substantial-support cutoff
DELTA_NUMERICAL   <- 1e-6   # below this, two fits are the same fit

sel <- do.call(rbind, lapply(split(fits[fits$converged, ], fits$series_id[fits$converged]), function(g) {
  if (!nrow(g)) return(NULL)
  g <- g[order(g$aicc), ]
  d_aicc <- g$aicc - g$aicc[1]
  w <- exp(-d_aicc / 2); w <- w / sum(w)
  in_set <- d_aicc <= DELTA_SUBSTANTIAL
  tied <- d_aicc <= DELTA_NUMERICAL
  data.frame(series_id = g$series_id[1], best_aicc = g$model[1],
             best_bic = g$model[order(g$bic)][1],
             delta_aicc_2nd = if (nrow(g) > 1) d_aicc[2] else NA_real_,
             best_weight = w[1],
             n_tied_numerically = sum(tied),
             n_in_confidence_set = sum(in_set),
             confidence_set = paste(g$model[in_set], collapse = "; "),
             decisive = sum(in_set) == 1L,
             n_models_converged = nrow(g), stringsAsFactors = FALSE)
}))
if (!is.null(sel)) {
  sel$data_status <- TAG
  utils::write.csv(sel, file.path(DIR_TAB, "02_model_selection.csv"), row.names = FALSE)
  msg("model selected most often by AICc: ",
      paste(names(sort(table(sel$best_aicc), decreasing = TRUE))[1]))
  msg(sprintf("  decisive selections (confidence set of one): %d / %d series",
              sum(sel$decisive), nrow(sel)))
  msg(sprintf("  series with >= 2 models tied to %g AICc: %d",
              DELTA_NUMERICAL, sum(sel$n_tied_numerically > 1)))
  msg(sprintf("  median confidence-set size: %g; median leader weight: %.3f",
              stats::median(sel$n_in_confidence_set),
              stats::median(sel$best_weight)))
  if (mean(sel$decisive) < 0.5)
    msg("  NOTE: most series do not select a model. Report the tally as ",
        "Akaike weights, not as counts of wins.")

  # Does the confidence set settle the question the paper is actually asking?
  # The biological claim is that the decline flattens onto a floor above
  # sterility. Three of the six forms assert such a floor (an additive residual
  # or a second slow compartment); the other three decay without limit. A
  # series whose confidence set mixes the two has not resolved the floor,
  # however decisively it appears to pick a "best" model -- and because the
  # floor lies at or below the detection limit, the forms are hardest to
  # separate exactly where the claim is made.
  FLOOR_MODELS <- c("loglinear_tail", "biphasic", "geeraerd")
  set_class <- vapply(strsplit(sel$confidence_set, ";\\s*"), function(ms) {
    ms <- trimws(ms)
    hasf <- any(ms %in% FLOOR_MODELS); hasn <- any(!(ms %in% FLOOR_MODELS))
    if (hasf && hasn) "mixed" else if (hasf) "floor_only" else "floorless_only"
  }, character(1))
  sel$floor_resolution <- set_class
  utils::write.csv(sel, file.path(DIR_TAB, "02_model_selection.csv"), row.names = FALSE)
  msg(sprintf("floor resolved by the confidence set: %d floor-only, %d floorless-only, %d mixed",
              sum(set_class == "floor_only"), sum(set_class == "floorless_only"),
              sum(set_class == "mixed")))

  # Evidence-weighted tally. Winner-take-all counting awards a whole series to
  # a model that led by 1e-10; summing Akaike weights instead gives each model
  # the share of the evidence it actually holds. Both are written, because the
  # difference between them is the size of the artefact.
  wt <- do.call(rbind, lapply(split(fits[fits$converged, ], fits$series_id[fits$converged]),
                              function(g) {
    d_aicc <- g$aicc - min(g$aicc)
    w <- exp(-d_aicc / 2); w <- w / sum(w)
    data.frame(model = g$model, weight = w, stringsAsFactors = FALSE)
  }))
  wsum <- stats::aggregate(weight ~ model, data = wt, FUN = sum)
  wsum$weight <- round(wsum$weight, 4)
  naive <- as.data.frame(table(sel$best_aicc), stringsAsFactors = FALSE)
  names(naive) <- c("model", "n_series_won")
  cmp <- merge(naive, wsum, by = "model", all = TRUE)
  cmp$n_series_won[is.na(cmp$n_series_won)] <- 0L
  names(cmp)[names(cmp) == "weight"] <- "evidence_weight_sum"
  cmp$data_status <- TAG
  cmp <- cmp[order(-cmp$evidence_weight_sum), ]
  utils::write.csv(cmp, file.path(DIR_TAB, "02_model_evidence_weights.csv"),
                   row.names = FALSE)
  msg("evidence-weighted tally written to 02_model_evidence_weights.csv")
}

# =============================================================================
# SECTION 6 -- Agronomically interpretable transforms
# =============================================================================
# Fitted parameters are not the deliverable. These are: time to a 4-log
# reduction, time to the detection limit, and -- the quantity this paper is
# actually about -- time until the lot falls below the 1e4 CFU/g infection
# threshold. A threshold plus a decay curve yields a time-to-risk, which is a
# decision variable rather than a description.
time_to_log10 <- function(fr, model, target_log10, tmax = 40 * 365) {
  f <- function(t) do.call(MODELS[[model]]$fn, c(list(t = t), as.list(fr$par))) - target_log10
  lo <- 0; hi <- tmax
  if (!is.finite(f(lo)) || !is.finite(f(hi))) return(NA_real_)
  if (f(lo) < 0) return(0)
  if (f(hi) > 0) return(NA_real_)      # never crosses within tmax: right-censored
  tryCatch(stats::uniroot(f, c(lo, hi))$root, error = function(e) NA_real_)
}

derived <- do.call(rbind, lapply(names(fit_store), function(key) {
  parts <- strsplit(key, "@@", fixed = TRUE)[[1]]
  sid <- parts[1]; mn <- parts[2]
  fr <- fit_store[[key]]
  logN0 <- if ("logN0" %in% names(fr$par)) unname(fr$par["logN0"]) else NA_real_
  data.frame(
    series_id = sid, model = mn,
    logN0 = logN0,
    t_4log_d = if (is.na(logN0)) NA_real_ else time_to_log10(fr, mn, logN0 - 4),
    t_to_LOD_d = time_to_log10(fr, mn, PRIORS$detection_limit_log10),
    t_to_threshold_1e4_d = time_to_log10(fr, mn, PRIORS$threshold_log10),
    t_to_threshold_1e5_d = time_to_log10(fr, mn, PRIORS$threshold_log10_upper),
    stringsAsFactors = FALSE)
}))
if (!is.null(derived)) {
  derived$t_to_threshold_1e4_y <- derived$t_to_threshold_1e4_d / 365.25
  derived$data_status <- TAG
  utils::write.csv(derived, file.path(DIR_TAB, "02_derived_metrics.csv"), row.names = FALSE)
}

# =============================================================================
# SECTION 7 -- Censoring-aware fits (interval2 / flexsurv)
# =============================================================================
# The destructive-sampling design produces, per series, a last-positive and a
# first-negative occasion: the true time at which the population crossed the
# detection limit is INTERVAL-censored between them. Fitting that directly gives
# a time-to-crossing distribution that does not depend on which primary model
# won, which is a useful robustness check on the whole exercise.
cens_summary <- NULL
if (has_pkg("survival")) {
  cross <- do.call(rbind, lapply(series, function(s) {
    s <- s[order(s$time_days), ]
    lod <- if (all(is.na(s$detection_limit))) PRIORS$detection_limit_log10 else
      stats::median(s$detection_limit, na.rm = TRUE)
    neg <- !is.na(s$censoring) & s$censoring == "left"
    if (!any(neg)) {
      # Never crossed: RIGHT-censored at the last observation time.
      data.frame(series_id = s$series_id[1], tl = max(s$time_days), tr = NA_real_,
                 type = "right", lod = lod, stringsAsFactors = FALSE)
    } else {
      first_neg <- min(s$time_days[neg])
      pos_before <- s$time_days[!neg & s$time_days < first_neg]
      last_pos <- if (length(pos_before)) max(pos_before) else 0
      data.frame(series_id = s$series_id[1], tl = last_pos, tr = first_neg,
                 type = "interval", lod = lod, stringsAsFactors = FALSE)
    }
  }))
  cross$tl <- pmax(cross$tl, 1e-6)   # Surv dislikes an exact zero left bound
  surv_obj <- survival::Surv(time = cross$tl, time2 = cross$tr, type = "interval2")

  if (has_pkg("flexsurv")) {
    # Parametric AFT fits. Weibull is the natural companion to Weibull-Mafart;
    # Gompertz and generalised gamma are fitted because neither is nested in the
    # other and the tail behaviour is exactly what differs between them.
    cens_summary <- do.call(rbind, lapply(c("weibull", "gompertz", "gengamma"), function(dist) {
      f <- try(flexsurv::flexsurvreg(surv_obj ~ 1, dist = dist), silent = TRUE)
      if (inherits(f, "try-error")) {
        return(data.frame(dist = dist, converged = FALSE, loglik = NA, aic = NA,
                          median_days = NA, stringsAsFactors = FALSE))
      }
      med <- try(summary(f, type = "quantile", quantiles = 0.5, tidy = TRUE)$est,
                 silent = TRUE)
      data.frame(dist = dist, converged = TRUE, loglik = f$loglik, aic = f$AIC,
                 median_days = if (inherits(med, "try-error")) NA_real_ else med[1],
                 stringsAsFactors = FALSE)
    }))
  } else {
    fsr <- try(survival::survreg(surv_obj ~ 1, dist = "weibull"), silent = TRUE)
    cens_summary <- if (inherits(fsr, "try-error")) NULL else
      data.frame(dist = "weibull_survreg", converged = TRUE,
                 loglik = as.numeric(stats::logLik(fsr)), aic = stats::AIC(fsr),
                 median_days = NA_real_, stringsAsFactors = FALSE)
  }
  if (!is.null(cens_summary)) {
    cens_summary$data_status <- TAG
    utils::write.csv(cens_summary, file.path(DIR_TAB, "02_censored_time_to_LOD.csv"),
                     row.names = FALSE)
    utils::write.csv(cross, file.path(DIR_TAB, "02_interval_censored_input.csv"),
                     row.names = FALSE)
  }
} else {
  msg("package 'survival' missing: skipping the interval-censored arm.")
}

# =============================================================================
# SECTION 8 -- Mixed-effects primary model
# =============================================================================
# The novelty lever: random effects for study and lot on log10(delta), so that
# between-study variance in decay rate is an estimand rather than noise. Fitted
# on the Weibull-Mafart parameterisation because it is the most commonly
# selected shape and its delta is directly interpretable as a first-log time.
mixed_rows <- NULL
mix_dat <- dat[is.finite(dat$logN) & is.finite(dat$time_days) &
                 (is.na(dat$censoring) | dat$censoring != "left"), , drop = FALSE]
# NOTE: dropping left-censored rows here is a KNOWN compromise. nlme has no
# censoring support. Where brms is installed we refit with cens() below, which
# is the defensible version; the nlme fit is reported as a sensitivity analysis.
if (has_pkg("nlme") && length(unique(mix_dat$seed_lot_id)) >= 3 && nrow(mix_dat) >= 30) {
  mix_dat$lot <- factor(mix_dat$seed_lot_id)
  fm <- try({
    nlme::nlme(
      logN ~ logN0 - (time_days / (10^log10delta))^p,
      data = mix_dat,
      fixed = logN0 + log10delta + p ~ 1,
      random = log10delta ~ 1 | lot,
      start = c(logN0 = max(mix_dat$logN, na.rm = TRUE),
                log10delta = log10(PRIORS$weibull_delta_d_at_25C),
                p = PRIORS$weibull_p),
      control = nlme::nlmeControl(maxIter = 200, pnlsMaxIter = 20, msMaxIter = 200,
                                  returnObject = TRUE))
  }, silent = TRUE)
  if (!inherits(fm, "try-error")) {
    fx <- nlme::fixed.effects(fm)
    sd_lot <- tryCatch(as.numeric(nlme::VarCorr(fm)[1, "StdDev"]), error = function(e) NA_real_)
    mixed_rows <- data.frame(
      term = c(names(fx), "sd_log10delta_lot"),
      estimate = c(as.numeric(fx), sd_lot),
      engine = "nlme::nlme", data_status = TAG, stringsAsFactors = FALSE)
    msg(sprintf("nlme converged: log10(delta) = %.3f, p = %.3f, SD_lot(log10 delta) = %.3f",
                fx[["log10delta"]], fx[["p"]], sd_lot))
  } else {
    msg("nlme did not converge; this is common with few lots. Reported as NA.")
    mixed_rows <- data.frame(term = "nlme", estimate = NA_real_,
                             engine = "nlme::nlme_FAILED", data_status = TAG,
                             stringsAsFactors = FALSE)
  }
} else {
  msg("skipping nlme (package missing or too few lots).")
}

# brms version: the same model with censoring handled natively. Off by default
# because compiling a Stan model takes minutes; set PHYTO_RUN_BRMS=1 to enable.
if (identical(Sys.getenv("PHYTO_RUN_BRMS"), "1") && has_pkg("brms")) {
  msg("fitting the brms censored mixed model (this takes several minutes) ...")
  bd <- dat
  bd$cens <- ifelse(!is.na(bd$censoring) & bd$censoring == "left", "left", "none")
  bf <- brms::bf(logN | cens(cens) ~ logN0 - (time_days / (10^log10delta))^p,
                 logN0 ~ 1, log10delta ~ 1 + (1 | seed_lot_id), p ~ 1, nl = TRUE)
  pri <- c(brms::prior(normal(5, 1), nlpar = "logN0"),
           brms::prior(normal(2.2, 0.5), nlpar = "log10delta"),
           brms::prior(normal(0.5, 0.25), nlpar = "p", lb = 0.05))
  bfit <- try(brms::brm(bf, data = bd, prior = pri, chains = 4, iter = 2000,
                        cores = min(4, parallel::detectCores()), refresh = 0),
              silent = TRUE)
  if (!inherits(bfit, "try-error")) {
    saveRDS(bfit, file.path(DIR_DER, "02_brms_censored_fit.rds"))
    utils::capture.output(summary(bfit),
                          file = file.path(DIR_TAB, "02_brms_summary.txt"))
    msg("brms fit saved.")
  } else {
    msg("brms fit failed; continuing.")
  }
}
if (!is.null(mixed_rows))
  utils::write.csv(mixed_rows, file.path(DIR_TAB, "02_mixed_effects_summary.csv"),
                   row.names = FALSE)

# =============================================================================
# SECTION 9 -- Hand over to script 03
# =============================================================================
# Script 03 (the risk-coupling model, the flagship deliverable) needs: the
# winning primary model, its parameters, and the secondary-model coefficients
# that let delta be predicted at an arbitrary temperature and seed moisture.
best_overall <- if (!is.null(sel) && nrow(sel)) {
  names(sort(table(sel$best_aicc), decreasing = TRUE))[1]
} else "weibull_mafart"

handover <- list(
  generated_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
  data_status = TAG,
  best_model = best_overall,
  priors = PRIORS,
  secondary = list(
    form = "Bigelow: log10(delta) linear in temperature and in seed moisture content",
    delta_ref_d = PRIORS$weibull_delta_d_at_25C,
    temp_ref_C = 25, moisture_ref_pct = 8,
    z_temp_C = PRIORS$z_temp_C, z_moisture_pct = PRIORS$z_moisture_pct,
    weibull_p = PRIORS$weibull_p,
    note = "z-values are PRIORS, not fits. Replace from script 04 output once Arm B data exist."),
  n_series_fitted = length(series),
  model_selection = sel,
  derived_metrics = derived
)
saveRDS(handover, file.path(DIR_DER, "02_fitted_parameters.rds"))
msg("handover written: results/derived/02_fitted_parameters.rds (best model: ",
    best_overall, ")")

# =============================================================================
# SECTION 10 -- Figure: observed points and fitted curves
# =============================================================================
fig <- file.path(DIR_FIG, "02_survival_curves.png")
try({
  grDevices::png(fig, width = 2000, height = 1400, res = 180)
  on.exit(grDevices::dev.off(), add = TRUE)
  show_ids <- utils::head(names(series), 6)
  graphics::par(mfrow = c(2, 3), mar = c(4.2, 4.4, 3.2, 1.0))
  for (sid in show_ids) {
    s <- series[[sid]]
    graphics::plot(s$time_days, s$logN, pch = 19, col = "grey25",
                   xlab = "Storage time (days)",
                   ylab = expression(log[10]~"CFU g"^-1~"seed"),
                   main = paste0(substr(sid, 1, 44), "\n[", TAG, "]"),
                   cex.main = 0.85, ylim = c(0, max(6, max(s$logN, na.rm = TRUE) + 0.5)))
    # Mark the left-censored points: they are NOT measurements at the limit.
    lc <- !is.na(s$censoring) & s$censoring == "left"
    if (any(lc)) graphics::points(s$time_days[lc], s$logN[lc], pch = 6, col = "red")
    graphics::abline(h = PRIORS$detection_limit_log10, lty = 3, col = "red")
    graphics::abline(h = PRIORS$threshold_log10, lty = 2, col = "blue")
    tt <- seq(0, max(s$time_days), length.out = 400)
    cols <- grDevices::hcl.colors(length(MODELS), "Dark 3")
    k <- 0
    for (mn in names(MODELS)) {
      k <- k + 1
      fr <- fit_store[[paste(sid, mn, sep = "@@")]]
      if (is.null(fr)) next
      yy <- try(do.call(MODELS[[mn]]$fn, c(list(t = tt), as.list(fr$par))), silent = TRUE)
      if (!inherits(yy, "try-error")) graphics::lines(tt, yy, col = cols[k], lwd = 2)
    }
    graphics::legend("topright", legend = names(MODELS), col = cols, lwd = 2,
                     bty = "n", cex = 0.6)
    graphics::legend("bottomleft",
                     legend = c("detection limit", "1e4 CFU/g threshold", "left-censored"),
                     lty = c(3, 2, NA), pch = c(NA, NA, 6),
                     col = c("red", "blue", "red"), bty = "n", cex = 0.6)
  }
  msg("figure written: ", fig)
}, silent = FALSE)

# =============================================================================
# SECTION 11 -- Tidy export for the manuscript figures
# =============================================================================
# The LaTeX figures are drawn by pgfplots directly from these files, so the
# published figure and the fitted object are the same artefact: no number is
# retyped between the analysis and the manuscript. Two files per figure -- the
# observed points (with the censoring flag preserved as its own column, because
# censored points must be drawn with a different mark) and the fitted curves on
# a dense grid.
# Panel selection. Taking the first six series alphabetically would show one
# moisture level at two temperatures, which hides the factor the figure exists
# to display. Where the design columns are present, pick a representative
# CROSSING of storage temperature and seed moisture at a single compartment, so
# that the six panels differ in the variables the secondary model is about.
pick_fig_series <- function() {
  want_cols <- c("temp_C", "moisture_pct", "tissue_compartment")
  if (!all(want_cols %in% names(dat))) return(utils::head(names(series), 6))
  key <- do.call(rbind, lapply(names(series), function(sid) {
    s <- series[[sid]]
    data.frame(series_id = sid, temp_C = s$temp_C[1],
               moisture_pct = s$moisture_pct[1],
               comp = s$tissue_compartment[1], stringsAsFactors = FALSE)
  }))
  # Prefer the middle compartment so the panel grid is not also a compartment
  # contrast; the compartment effect has its own figure.
  comp_pref <- c("perisperm_endosperm", "embryo", "seed_coat_testa")
  comp <- comp_pref[comp_pref %in% key$comp][1]
  if (is.na(comp)) comp <- key$comp[1]
  k <- key[key$comp == comp, ]
  temps <- sort(unique(k$temp_C)); moists <- sort(unique(k$moisture_pct))
  # Three temperatures spanning the range x two moisture levels = six panels.
  t_sel <- unique(temps[round(seq(1, length(temps), length.out = min(3, length(temps))))])
  m_sel <- unique(moists[round(seq(1, length(moists), length.out = min(2, length(moists))))])
  out <- unlist(lapply(m_sel, function(mm) lapply(t_sel, function(tt) {
    hit <- k$series_id[k$temp_C == tt & k$moisture_pct == mm]
    if (length(hit)) hit[1] else NULL
  })))
  out <- as.character(stats::na.omit(out))
  if (length(out) < 2) utils::head(names(series), 6) else utils::head(out, 6)
}
FIG_SERIES <- pick_fig_series()
pts <- do.call(rbind, lapply(seq_along(FIG_SERIES), function(i) {
  s <- series[[FIG_SERIES[i]]]
  data.frame(panel = i, series_id = s$series_id[1],
             time_days = s$time_days, logN = s$logN,
             censored = as.integer(!is.na(s$censoring) & s$censoring == "left"),
             stringsAsFactors = FALSE)
}))
# pgfplots cannot filter rows, so censored and uncensored points are written to
# separate columns; the unused one is left blank and skipped by the reader.
pts$logN_obs <- ifelse(pts$censored == 0, pts$logN, NA_real_)
pts$logN_cens <- ifelse(pts$censored == 1, pts$logN, NA_real_)
utils::write.csv(pts, file.path(DIR_TAB, "02_figure_points.csv"), row.names = FALSE)

curves <- do.call(rbind, lapply(seq_along(FIG_SERIES), function(i) {
  sid <- FIG_SERIES[i]
  s <- series[[sid]]
  tt <- seq(0, max(s$time_days), length.out = 120)
  best <- if (!is.null(sel)) sel$best_aicc[match(sid, sel$series_id)] else NA_character_
  do.call(rbind, lapply(names(MODELS), function(mn) {
    fr <- fit_store[[paste(sid, mn, sep = "@@")]]
    if (is.null(fr)) return(NULL)
    yy <- try(do.call(MODELS[[mn]]$fn, c(list(t = tt), as.list(fr$par))), silent = TRUE)
    if (inherits(yy, "try-error")) return(NULL)
    # model_id: a stable numeric key for the model name. pgfplots filters rows
    # by comparing token strings, which is fragile for names containing
    # underscores, so the LaTeX figures filter on this integer instead.
    data.frame(panel = i, series_id = sid, model = mn,
               model_id = match(mn, names(MODELS)),
               is_best = as.integer(identical(mn, best)),
               time_days = tt, logN = as.numeric(yy), stringsAsFactors = FALSE)
  }))
}))
utils::write.csv(curves, file.path(DIR_TAB, "02_figure_curves.csv"), row.names = FALSE)

# Panel labels: the storage condition each panel shows, parsed back out of the
# series_id so the figure caption and the axis titles cannot drift apart.
panel_key <- do.call(rbind, lapply(seq_along(FIG_SERIES), function(i) {
  s <- series[[FIG_SERIES[i]]]
  data.frame(panel = i, series_id = FIG_SERIES[i],
             moisture_pct = if ("moisture_pct" %in% names(s)) s$moisture_pct[1] else NA,
             temp_C = if ("temp_C" %in% names(s)) s$temp_C[1] else NA,
             tissue_compartment = s$tissue_compartment[1],
             best_aicc = if (!is.null(sel)) sel$best_aicc[match(FIG_SERIES[i], sel$series_id)] else NA,
             delta_aicc_2nd = if (!is.null(sel)) sel$delta_aicc_2nd[match(FIG_SERIES[i], sel$series_id)] else NA,
             n_obs = nrow(s), data_status = TAG, stringsAsFactors = FALSE)
}))
utils::write.csv(panel_key, file.path(DIR_TAB, "02_figure_panels.csv"), row.names = FALSE)

# Winning-model tally, for the inset bar panel of Figure 2.
if (!is.null(sel)) {
  tally <- as.data.frame(table(sel$best_aicc), stringsAsFactors = FALSE)
  names(tally) <- c("model", "n_series")
  tally$data_status <- TAG
  utils::write.csv(tally, file.path(DIR_TAB, "02_figure_model_tally.csv"), row.names = FALSE)
}
msg("figure data exported: 02_figure_{points,curves,panels,model_tally}.csv")

utils::capture.output(utils::sessionInfo(),
                      file = file.path(DIR_TAB, "02_session_info.txt"))
msg("done. data_status = ", TAG)
if (SIMULATED) {
  msg("REMINDER: all numbers above come from SIMULATED data generated from the")
  msg("priors in SECTION 1. They demonstrate that the pipeline runs; they are")
  msg("not results and must not be quoted.")
}
