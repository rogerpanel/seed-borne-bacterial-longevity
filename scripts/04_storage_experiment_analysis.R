#!/usr/bin/env Rscript
# =============================================================================
# 04_storage_experiment_analysis.R   --   ARM B
#
# Analysis code for the storage factorial:
#   seed moisture content (5, 8, 11, 14 % fresh weight, equilibrated over
#     saturated salt solutions giving known equilibrium RH)
#   x storage temperature (-20, 5, 15, 25, 35 C)
#   x tissue compartment (seed coat/testa, perisperm-endosperm, embryo)
#   x >= 9 log-spaced destructive samplings to 24-36 months
# with PAIRED culture / viability-PCR / grow-out measurements ON THE SAME
# SUBSAMPLES, and germination measured in parallel.
#
# WHY THE PAIRED-ASSAY DESIGN IS THE POINT
#   Each of the three assays is established separately (PMA-qPCR for Pseudomonas
#   syringae pv. tomato in tomato seed; long-amplicon viability-qPCR for
#   bacterial spot pathogens in tomato seed; improved qPCR recovering VBNC
#   Clavibacter michiganensis from tomato seed), but the scoping pass found NO
#   study measuring culture, viability-PCR and grow-out on the same seed
#   subsamples across a storage time series. That is the specific untested
#   combination. It tests the hypothesis that STORAGE AGE IS AN EFFECT MODIFIER
#   ON TEST AGREEMENT: if culturability is lost faster than viability, then
#   culture-based ISTA methods become progressively biased towards false
#   negatives as lots age, while DNA-based methods on very old lots risk false
#   positives from relic seed-coat DNA. The direction of bias depends on BOTH
#   storage time and tissue compartment, which is why the design must be
#   compartment x time factorial.
#
# WHAT THIS SCRIPT DOES
#   1. Reads and validates data/raw/experiment_datasheet_template.csv.
#   2. Co-parameterises the Ellis-Roberts seed viability equation on germination
#      and the inactivation models on pathogen load over the SAME storage matrix.
#   3. Secondary modelling of the decay rate against temperature and water
#      activity: Bigelow, Arrhenius, Ratkowsky square-root and Belehradek.
#   4. Assay-agreement analysis (the storage-age effect modification above).
#   5. Simulation-based power analysis with simr.
#
# This script CONSUMES data that does not exist yet. With no data file it
# generates a design-faithful synthetic dataset so that every model below is
# exercised and the power analysis is runnable TODAY -- which is what the power
# analysis is for.
#
# USAGE
#   Rscript scripts/04_storage_experiment_analysis.R
#   Rscript scripts/04_storage_experiment_analysis.R --data data/raw/storage_trial_2027.csv
#   Rscript scripts/04_storage_experiment_analysis.R --power   # run simr (slow)
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default = NULL) {
  i <- match(flag, args); if (is.na(i) || i == length(args)) default else args[i + 1L]
}
RUN_POWER <- "--power" %in% args
SEED <- as.integer(get_arg("--seed", "20261221"))
set.seed(SEED)

this_file <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  m <- grep("^--file=", ca, value = TRUE)
  if (length(m)) normalizePath(sub("^--file=", "", m[1])) else NA_character_
})
PROJ <- if (!is.na(this_file)) dirname(dirname(this_file)) else normalizePath(".")
DIR_TAB <- file.path(PROJ, "results", "tables")
DIR_FIG <- file.path(PROJ, "results", "figures")
for (d in c(DIR_TAB, DIR_FIG)) dir.create(d, showWarnings = FALSE, recursive = TRUE)
has_pkg <- function(p) requireNamespace(p, quietly = TRUE)
msg <- function(...) cat(sprintf("[04] %s\n", paste0(...)))

DATA <- get_arg("--data", file.path(PROJ, "data", "raw", "storage_trial_data.csv"))
TEMPLATE <- file.path(PROJ, "data", "raw", "experiment_datasheet_template.csv")

# =============================================================================
# SECTION 1 -- Read and validate, or synthesise
# =============================================================================
REQUIRED_COLS <- c(
  "record_id", "pathosystem", "pathogen", "host", "seed_lot_id", "packet_id",
  "target_moisture_pct", "measured_moisture_pct", "equilibration_salt",
  "equilibrium_RH_pct", "storage_temp_C", "sampling_day", "rep",
  "tissue_compartment", "subsample_mass_g",
  "culture_cfu_per_g", "culture_below_LOD", "culture_LOD_cfu_per_g",
  "vpcr_copies_per_g", "vpcr_below_LOD", "vpcr_LOD_copies_per_g",
  "total_pcr_copies_per_g",
  "growout_n_seeds_sown", "growout_n_infected_seedlings",
  "germination_n_sown", "germination_n_normal",
  "operator", "assay_date", "notes")

validate_sheet <- function(d) {
  problems <- character(0)
  miss <- setdiff(REQUIRED_COLS, names(d))
  if (length(miss)) problems <- c(problems, paste("missing columns:", paste(miss, collapse = ", ")))
  if ("sampling_day" %in% names(d) && any(d$sampling_day < 0, na.rm = TRUE))
    problems <- c(problems, "negative sampling_day")
  if ("measured_moisture_pct" %in% names(d) &&
      any(d$measured_moisture_pct <= 0 | d$measured_moisture_pct > 60, na.rm = TRUE))
    problems <- c(problems, "measured_moisture_pct outside (0, 60]")
  # A below-LOD flag with no LOD value is unanalysable: the censoring point is
  # unknown, so the row cannot enter a censored model.
  if (all(c("culture_below_LOD", "culture_LOD_cfu_per_g") %in% names(d))) {
    bad <- which(d$culture_below_LOD %in% c(TRUE, "TRUE", 1) & is.na(d$culture_LOD_cfu_per_g))
    if (length(bad)) problems <- c(problems,
      sprintf("%d rows flagged below culture LOD with no LOD recorded", length(bad)))
  }
  if (all(c("growout_n_infected_seedlings", "growout_n_seeds_sown") %in% names(d))) {
    bad <- which(d$growout_n_infected_seedlings > d$growout_n_seeds_sown)
    if (length(bad)) problems <- c(problems, "infected seedlings exceed seeds sown")
  }
  problems
}

simulate_arm_b <- function() {
  msg("no Arm B data found -> synthesising a design-faithful dataset.")
  msg("  outputs are labelled SIMULATED and exist to exercise the models and the power analysis.")
  d <- expand.grid(
    target_moisture_pct = c(5, 8, 11, 14),
    storage_temp_C = c(-20, 5, 15, 25, 35),
    tissue_compartment = c("seed_coat_testa", "perisperm_endosperm", "embryo"),
    sampling_day = c(0, 14, 42, 91, 182, 365, 548, 730, 1095),
    rep = 1:3, KEEP.OUT.ATTRS = FALSE, stringsAsFactors = FALSE)
  n <- nrow(d)
  d$record_id <- sprintf("SIM%05d", seq_len(n))
  d$pathosystem <- "Xhc_carrot"
  d$pathogen <- "Xanthomonas hortorum pv. carotae"
  d$host <- "Daucus carota"
  d$seed_lot_id <- sprintf("LOT_%02d", as.integer(factor(paste(d$target_moisture_pct,
                                                              d$storage_temp_C))))
  d$packet_id <- sprintf("PKT_%05d", seq_len(n))
  d$measured_moisture_pct <- d$target_moisture_pct + stats::rnorm(n, 0, 0.25)
  d$equilibration_salt <- c("5" = "LiCl", "8" = "MgCl2", "11" = "Mg(NO3)2",
                            "14" = "NaCl")[as.character(d$target_moisture_pct)]
  # Equilibrium RH of those salts at 25 C, approximately. The moisture content a
  # seed reaches at a given eRH is species-specific (its sorption isotherm), so
  # the pairing below is indicative only.
  d$equilibrium_RH_pct <- c("5" = 11, "8" = 33, "11" = 53, "14" = 75)[as.character(d$target_moisture_pct)]
  d$subsample_mass_g <- 1.0

  # Water activity = eRH/100, the quantity the Ratkowsky and Belehradek secondary
  # models are written in.
  aw <- d$equilibrium_RH_pct / 100

  comp_mult <- c(seed_coat_testa = 0.55, perisperm_endosperm = 1.0, embryo = 2.2)
  delta <- 180 * 10^(-(d$storage_temp_C - 25) / 18) *
    10^(-(d$measured_moisture_pct - 8) / 4.5) * comp_mult[d$tissue_compartment]
  logN0 <- 5 + c(seed_coat_testa = 0.4, perisperm_endosperm = -0.2,
                 embryo = -0.8)[d$tissue_compartment]
  # True VIABLE population (what viability-PCR sees).
  logN_viable <- log10(10^(logN0 - (d$sampling_day / delta)^0.45) + 10^(logN0 - 3))
  # CULTURABLE population declines FASTER than viable, by a gap that WIDENS with
  # storage time -- the hypothesis under test, planted here so the analysis can
  # be seen to detect it.
  vbnc_gap <- 0.0018 * d$sampling_day
  logN_culturable <- logN_viable - vbnc_gap
  # Total DNA (no viability gating) declines slowest: relic DNA persists,
  # especially in the seed coat.
  relic <- ifelse(d$tissue_compartment == "seed_coat_testa", 0.8, 0.3)
  logN_total <- logN_viable + relic

  LOD_c <- 2; LOD_v <- 2.3
  obs_c <- logN_culturable + stats::rnorm(n, 0, 0.25)
  obs_v <- logN_viable + stats::rnorm(n, 0, 0.20)
  d$culture_below_LOD <- obs_c < LOD_c
  d$vpcr_below_LOD <- obs_v < LOD_v
  d$culture_cfu_per_g <- ifelse(d$culture_below_LOD, NA, 10^obs_c)
  d$vpcr_copies_per_g <- ifelse(d$vpcr_below_LOD, NA, 10^obs_v)
  d$culture_LOD_cfu_per_g <- 10^LOD_c
  d$vpcr_LOD_copies_per_g <- 10^LOD_v
  d$total_pcr_copies_per_g <- 10^(logN_total + stats::rnorm(n, 0, 0.20))

  # Grow-out transmission: a saturating function of the viable load.
  p_tr <- 1 - exp(-0.0004 * 10^logN_viable * 1.1e-3 * 1000)
  d$growout_n_seeds_sown <- 100
  d$growout_n_infected_seedlings <- stats::rbinom(n, 100, pmin(p_tr, 0.95))

  # Germination from the Ellis-Roberts viability equation (SECTION 2).
  # Calls the SECTION 2 function rather than restating the equation, so the
  # simulator and the estimator cannot diverge. (They had: this block carried an
  # inline copy of the superseded linear-moisture form.)
  Ki <- ER_PRIORS$Ki
  sigma <- ellis_roberts_sigma(d$measured_moisture_pct, d$storage_temp_C,
                               ER_PRIORS$KE, ER_PRIORS$CW,
                               ER_PRIORS$CH, ER_PRIORS$CQ)
  v <- Ki - d$sampling_day / sigma
  d$germination_n_sown <- 100
  d$germination_n_normal <- stats::rbinom(n, 100, stats::pnorm(v))

  d$operator <- "SIM"
  d$assay_date <- NA_character_
  d$notes <- "SIMULATED"
  d$is_simulated <- TRUE
  d[, c(REQUIRED_COLS, "is_simulated")]
}

# =============================================================================
# SECTION 2 -- Ellis-Roberts seed viability equation
# =============================================================================
# The improved Ellis-Roberts (1980) viability equation:
#
#     v = Ki - p / sigma
#     log10(sigma) = KE - CW*log10(m) - CH*t - CQ*t^2
#
# NOTE ON THE MOISTURE TERM. The improved equation is log-linear in the
# LOGARITHM of moisture content, not in moisture content itself. An earlier
# version of this script wrote the term as CW*m, which is the 1980 paper's
# superseded linear form, and with species constants of the published order it
# drives sigma to ~1e-38 days at 11% moisture -- i.e. it reports that the seed
# is dead on arrival, and every t_seed comparison downstream becomes
# meaningless. The symptom on the synthetic data was
# "pathogen outlasts germination in 60 of 60 conditions", which looked like a
# finding and was an arithmetic error. Keep the log10.
#
# where v is the probit of the surviving fraction after p days, Ki is the
# initial seed-lot viability in probits, sigma is the standard deviation of the
# normal distribution of seed deaths in time, m is the seed moisture content
# (% fresh weight) and t the temperature (C). KE, CW, CH and CQ are
# species constants.
#
# WHY IT BELONGS IN A BACTERIAL PAPER: the equation is log-linear in moisture
# content and temperature, which makes it STRUCTURALLY a Bigelow-type secondary
# model. Co-parameterising seed viability and pathogen viability on one axis is
# this paper's contribution: it lets the result be expressed as "years until the
# lot falls below the 1e4 CFU/g epidemiological threshold" versus "years until
# the lot falls below commercial germination".
# [This structural parallel is this project's own argument, not a cited result.]
#
# [UNVERIFIED: the KE/CW/CH/CQ constants below are placeholder values of the
# right order for a small-seeded vegetable. Species constants must be taken from
# the seed-physiology literature (or fitted here) before any number is quoted.]
ER_PRIORS <- list(KE = 8.0, CW = 4.2, CH = 0.033, CQ = 0.000478, Ki = 1.9)

ellis_roberts_sigma <- function(moisture_pct, temp_C, KE, CW, CH, CQ) {
  # log10(m): the improved form. Guarded at a small positive moisture because
  # log10(0) is undefined and ultra-dry genebank storage approaches it.
  10^(KE - CW * log10(pmax(moisture_pct, 0.1)) - CH * temp_C - CQ * temp_C^2)
}

fit_ellis_roberts <- function(d) {
  # Fitted as a probit GLM-like non-linear model on the germination counts.
  # Binomial counts, so the response is modelled through the probit link with
  # the Ellis-Roberts linear predictor substituted directly:
  #     probit(germination) = Ki - p / sigma(m, t)
  dd <- d[!is.na(d$germination_n_normal) & d$germination_n_sown > 0, ]
  if (!nrow(dd)) return(NULL)
  obj <- function(par) {
    KE <- par[1]; CW <- par[2]; CH <- par[3]; CQ <- par[4]; Ki <- par[5]
    sg <- ellis_roberts_sigma(dd$measured_moisture_pct, dd$storage_temp_C, KE, CW, CH, CQ)
    v <- Ki - dd$sampling_day / sg
    p <- stats::pnorm(v)
    p <- pmin(pmax(p, 1e-9), 1 - 1e-9)
    # Negative binomial log-likelihood on the germination counts.
    -sum(stats::dbinom(dd$germination_n_normal, dd$germination_n_sown, p, log = TRUE))
  }
  st <- c(ER_PRIORS$KE, ER_PRIORS$CW, ER_PRIORS$CH, ER_PRIORS$CQ, ER_PRIORS$Ki)
  fit <- try(stats::optim(st, obj, method = "L-BFGS-B",
                          lower = c(1, 0.5, 0, 0, 0.1), upper = c(20, 15, 1, 0.01, 4),
                          control = list(maxit = 3000)), silent = TRUE)
  if (inherits(fit, "try-error")) return(NULL)
  stats::setNames(as.list(fit$par), c("KE", "CW", "CH", "CQ", "Ki"))
}

# =============================================================================
# SECTION 3 -- Load data
# =============================================================================
dat <- NULL
if (file.exists(DATA)) {
  dat <- try(utils::read.csv(DATA, stringsAsFactors = FALSE), silent = TRUE)
  if (inherits(dat, "try-error")) {
    msg("could not read ", DATA, " -- falling back to simulation."); dat <- NULL
  } else {
    pr <- validate_sheet(dat)
    if (length(pr)) {
      msg("VALIDATION PROBLEMS in ", DATA, ":")
      for (p in pr) msg("  - ", p)
      msg("fix the datasheet and rerun; see data/raw/experiment_datasheet_template.csv.")
      quit(status = 1)
    }
    dat$is_simulated <- FALSE
    msg(sprintf("validated Arm B data: %d rows.", nrow(dat)))
  }
}
if (is.null(dat)) dat <- simulate_arm_b()
TAG <- if (all(dat$is_simulated)) "SIMULATED" else "REAL"

# Long form with the three assays stacked, which is what the agreement analysis
# and the mixed models need.
to_log <- function(x, below, lod) {
  out <- log10(x)
  out[below %in% c(TRUE, "TRUE", 1)] <- log10(lod[below %in% c(TRUE, "TRUE", 1)])
  out
}
long <- rbind(
  data.frame(dat[, c("record_id", "seed_lot_id", "target_moisture_pct",
                     "measured_moisture_pct",
                     "equilibrium_RH_pct", "storage_temp_C", "sampling_day",
                     "rep", "tissue_compartment")],
             assay = "culture",
             logval = to_log(dat$culture_cfu_per_g, dat$culture_below_LOD,
                             dat$culture_LOD_cfu_per_g),
             censored = dat$culture_below_LOD %in% c(TRUE, "TRUE", 1)),
  data.frame(dat[, c("record_id", "seed_lot_id", "target_moisture_pct",
                     "measured_moisture_pct",
                     "equilibrium_RH_pct", "storage_temp_C", "sampling_day",
                     "rep", "tissue_compartment")],
             assay = "viability_pcr",
             logval = to_log(dat$vpcr_copies_per_g, dat$vpcr_below_LOD,
                             dat$vpcr_LOD_copies_per_g),
             censored = dat$vpcr_below_LOD %in% c(TRUE, "TRUE", 1)),
  data.frame(dat[, c("record_id", "seed_lot_id", "target_moisture_pct",
                     "measured_moisture_pct",
                     "equilibrium_RH_pct", "storage_temp_C", "sampling_day",
                     "rep", "tissue_compartment")],
             assay = "total_pcr",
             logval = log10(dat$total_pcr_copies_per_g),
             censored = FALSE)
)
long$water_activity <- long$equilibrium_RH_pct / 100
utils::write.csv(long, file.path(DIR_TAB, "04_long_form.csv"), row.names = FALSE)

# =============================================================================
# SECTION 4 -- Primary fits per condition, reusing script 02's machinery
# =============================================================================
# Script 02 holds the primary-model family and the selection logic. Rather than
# duplicating it, we hand Arm B data to it in its expected long format; here we
# fit only the Weibull-Mafart delta per condition, because delta is the response
# variable of the secondary models in SECTION 5.
fit_delta <- function(s) {
  s <- s[is.finite(s$logval) & is.finite(s$sampling_day), ]
  if (nrow(s) < 4) return(NA_real_)
  obj <- function(par) {
    logN0 <- par[1]; ld <- par[2]; p <- par[3]
    pred <- logN0 - (s$sampling_day / 10^ld)^p
    r <- pred - s$logval
    # Left-censored points: a prediction below the censoring value is consistent
    # with the observation, so it contributes no residual.
    r[s$censored & pred <= s$logval] <- 0
    sum(r^2)
  }
  f <- try(stats::optim(c(max(s$logval, na.rm = TRUE), log10(180), 0.5), obj,
                        method = "L-BFGS-B", lower = c(0, -1, 0.05),
                        upper = c(12, 6, 5)), silent = TRUE)
  if (inherits(f, "try-error")) NA_real_ else 10^f$par[2]
}

# Grouping is by DESIGN CELL (target moisture x temperature x compartment), not
# by measured moisture: measured_moisture_pct is a continuous per-packet
# measurement, so splitting on it puts one record in every group and no series
# reaches the four points a decay fit needs. The measured value is retained as
# the condition-mean covariate, which is what the secondary models should
# regress on.
vp <- long[long$assay == "viability_pcr", ]
cond <- split(vp, with(vp, paste(target_moisture_pct, storage_temp_C,
                                 tissue_compartment, sep = "|")))
delta_tab <- do.call(rbind, lapply(names(cond), function(key) {
  s <- cond[[key]]
  data.frame(condition = key,
             moisture_pct = s$target_moisture_pct[1],
             measured_moisture_mean_pct = mean(s$measured_moisture_pct, na.rm = TRUE),
             temp_C = s$storage_temp_C[1],
             water_activity = s$water_activity[1],
             tissue_compartment = s$tissue_compartment[1],
             n_obs = nrow(s),
             delta_days = fit_delta(s), stringsAsFactors = FALSE)
}))
n_cond_total <- nrow(delta_tab)
delta_tab <- delta_tab[is.finite(delta_tab$delta_days), ]
if (!nrow(delta_tab)) {
  # Not a crash: a diagnosable state. Either every design cell holds fewer than
  # the four time points a decay fit needs, or the optimiser failed in all of
  # them. Report which, and stop before the secondary models inherit an empty
  # table.
  msg("no condition yielded a finite delta, out of ", n_cond_total, " design cells.")
  msg("  check that each cell has >= 4 sampling days and a non-degenerate series;")
  msg("  the per-cell record counts are in 04_delta_by_condition_EMPTY.csv.")
  utils::write.csv(delta_tab, file.path(DIR_TAB, "04_delta_by_condition_EMPTY.csv"),
                   row.names = FALSE)
  quit(status = 1)
}
delta_tab$log10_delta <- log10(delta_tab$delta_days)
delta_tab$data_status <- TAG
utils::write.csv(delta_tab, file.path(DIR_TAB, "04_delta_by_condition.csv"), row.names = FALSE)
msg(sprintf("fitted delta for %d conditions.", nrow(delta_tab)))

# =============================================================================
# SECTION 5 -- Secondary models: decay rate vs temperature and water activity
# =============================================================================
# Four competing secondary forms, fitted to the per-condition delta (or its
# reciprocal rate). They differ in what they assume about behaviour near the
# lower temperature bound, which is exactly where seed storage operates, so the
# comparison is substantive and not decorative.
#
#  Bigelow     : log10(delta) = log10(delta_ref) - (T - T_ref)/z_T
#                  (+ a parallel moisture term; already in bioinactivation)
#  Arrhenius   : ln(k) = ln(A) - Ea/(R * T_K)
#                  (k = 1/delta; curvature on a 1/T axis)
#  Ratkowsky   : sqrt(k) = b * (T - T_min)
#                  (a biologically interpretable minimum temperature T_min
#                   below which the process stops -- the form that matters for
#                   freezer storage at -20 C)
#  Belehradek  : k = a * (T - T_min)^d
#                  (the power-law generalisation of Ratkowsky; d = 2 recovers it)
#
# Water activity enters Bigelow and Ratkowsky multiplicatively through the
# gamma-concept form sqrt(k) = b*(T - T_min)*sqrt(aw - aw_min), which is standard
# in predictive microbiology and gives aw_min, the water activity below which
# inactivation effectively ceases. That parameter is the headline number for
# ultra-dry genebank storage and NO published value exists for any
# phytobacterium on seed.
R_GAS <- 8.314462618   # J / (mol K)

fit_secondary <- function(tab) {
  tab$rate <- 1 / tab$delta_days
  tab$TK <- tab$temp_C + 273.15
  out <- list()

  # Bigelow, including the parallel moisture term. Linear in both, so lm.
  m_big <- try(stats::lm(log10_delta ~ temp_C + moisture_pct + tissue_compartment,
                         data = tab), silent = TRUE)
  if (!inherits(m_big, "try-error")) {
    cf <- stats::coef(m_big)
    out$bigelow <- list(
      aic = stats::AIC(m_big), r2 = summary(m_big)$adj.r.squared,
      # z = -1/slope, because log10(delta) falls by 1 per z degrees.
      z_temp_C = if (!is.na(cf[["temp_C"]])) -1 / cf[["temp_C"]] else NA_real_,
      z_moisture_pct = if (!is.na(cf[["moisture_pct"]])) -1 / cf[["moisture_pct"]] else NA_real_,
      coefs = cf)
  }

  # Arrhenius.
  m_arr <- try(stats::lm(log(rate) ~ I(1 / TK) + moisture_pct, data = tab), silent = TRUE)
  if (!inherits(m_arr, "try-error")) {
    cf <- stats::coef(m_arr)
    out$arrhenius <- list(aic = stats::AIC(m_arr), r2 = summary(m_arr)$adj.r.squared,
                          Ea_J_per_mol = -cf[["I(1/TK)"]] * R_GAS, coefs = cf)
  }

  # Ratkowsky square-root, with the gamma-concept water-activity term.
  # Non-linear in T_min and aw_min, so fitted by bounded optimisation.
  obj_rat <- function(par) {
    b <- par[1]; Tmin <- par[2]; aw_min <- par[3]
    pred <- b * (tab$temp_C - Tmin) * sqrt(pmax(tab$water_activity - aw_min, 0))
    pred[tab$temp_C <= Tmin] <- 0
    sum((sqrt(tab$rate) - pred)^2)
  }
  f_rat <- try(stats::optim(c(0.002, -30, 0.02), obj_rat, method = "L-BFGS-B",
                            lower = c(1e-6, -60, 0), upper = c(1, 20, 0.5)),
               silent = TRUE)
  if (!inherits(f_rat, "try-error")) {
    n <- nrow(tab); k <- 4
    out$ratkowsky <- list(
      rss = f_rat$value,
      aic = n * log(f_rat$value / n) + 2 * k,
      b = f_rat$par[1], T_min_C = f_rat$par[2], aw_min = f_rat$par[3])
  }

  # Belehradek power law: k = a * (T - Tmin)^d.
  obj_bel <- function(par) {
    a <- par[1]; Tmin <- par[2]; dd <- par[3]
    pred <- a * pmax(tab$temp_C - Tmin, 0)^dd
    sum((tab$rate - pred)^2)
  }
  f_bel <- try(stats::optim(c(1e-6, -30, 2), obj_bel, method = "L-BFGS-B",
                            lower = c(1e-12, -60, 0.5), upper = c(1, 20, 6)),
               silent = TRUE)
  if (!inherits(f_bel, "try-error")) {
    n <- nrow(tab); k <- 4
    out$belehradek <- list(rss = f_bel$value,
                           aic = n * log(f_bel$value / n) + 2 * k,
                           a = f_bel$par[1], T_min_C = f_bel$par[2], d = f_bel$par[3])
  }
  out
}

sec_fits <- fit_secondary(delta_tab)
sec_tab <- do.call(rbind, lapply(names(sec_fits), function(nm) {
  f <- sec_fits[[nm]]
  data.frame(model = nm, aic = if (is.null(f$aic)) NA_real_ else f$aic,
             key_parameters = paste(
               sprintf("%s=%.5g", setdiff(names(f), c("aic", "coefs", "rss", "r2")),
                       unlist(f[setdiff(names(f), c("aic", "coefs", "rss", "r2"))])),
               collapse = "; "),
             data_status = TAG, stringsAsFactors = FALSE)
}))
utils::write.csv(sec_tab, file.path(DIR_TAB, "04_secondary_models.csv"), row.names = FALSE)
print(sec_tab)
msg("secondary model with lowest AIC: ",
    sec_tab$model[which.min(sec_tab$aic)])

# =============================================================================
# SECTION 6 -- Ellis-Roberts co-parameterisation and time-to-threshold
# =============================================================================
er <- fit_ellis_roberts(dat)
if (!is.null(er)) {
  er_tab <- data.frame(parameter = names(er), estimate = unlist(er),
                       data_status = TAG, stringsAsFactors = FALSE)
  utils::write.csv(er_tab, file.path(DIR_TAB, "04_ellis_roberts_fit.csv"), row.names = FALSE)
  msg(sprintf("Ellis-Roberts fitted: KE=%.3f CW=%.3f CH=%.4f CQ=%.6f Ki=%.3f",
              er$KE, er$CW, er$CH, er$CQ, er$Ki))

  # THE JOINED MODEL. For each storage condition compute:
  #   t_seed  = days until germination falls below the commercial standard
  #   t_patho = days until pathogen load falls below the 1e4 CFU/g threshold
  # The sign of (t_patho - t_seed) is the paper's punchline: where it is
  # positive, a lot remains epidemiologically dangerous for longer than it
  # remains commercially sowable, and seed-health testing cannot be relaxed with
  # age. Where it is negative, age itself is a control measure.
  COMMERCIAL_GERM <- 0.80   # [UNVERIFIED: the statutory minimum germination for
  # the species must be read off the national seed marketing rules.]
  THRESHOLD_LOG10 <- 4
  joined <- do.call(rbind, lapply(seq_len(nrow(delta_tab)), function(i) {
    r <- delta_tab[i, ]
    sg <- ellis_roberts_sigma(r$moisture_pct, r$temp_C, er$KE, er$CW, er$CH, er$CQ)
    # Invert v = Ki - p/sigma at the commercial germination standard.
    t_seed <- (er$Ki - stats::qnorm(COMMERCIAL_GERM)) * sg
    # Invert the Weibull-Mafart at the threshold, given the fitted delta.
    logN0 <- 5
    t_patho <- if (logN0 <= THRESHOLD_LOG10) 0 else
      r$delta_days * (logN0 - THRESHOLD_LOG10)^(1 / 0.45)
    data.frame(r[, c("moisture_pct", "temp_C", "tissue_compartment", "delta_days")],
               t_seed_days = t_seed, t_pathogen_days = t_patho,
               pathogen_outlasts_seed = t_patho > t_seed,
               stringsAsFactors = FALSE)
  }))
  joined$data_status <- TAG
  utils::write.csv(joined, file.path(DIR_TAB, "04_joined_time_to_threshold.csv"),
                   row.names = FALSE)
  msg(sprintf("pathogen outlasts commercial germination in %d of %d conditions.",
              sum(joined$pathogen_outlasts_seed, na.rm = TRUE), nrow(joined)))
} else {
  msg("Ellis-Roberts fit failed or no germination data; skipping the joined model.")
}

# =============================================================================
# SECTION 7 -- Assay agreement as a function of storage age
# =============================================================================
# The hypothesis: the gap between viability-PCR and culture WIDENS with storage
# time (culturability lost faster than viability), and the gap between total PCR
# and viability-PCR widens too, faster in the seed coat (relic DNA).
# Tested as a mixed model on the paired differences, with a random intercept for
# seed lot. Paired differences are used rather than a three-level assay factor
# because the three measurements come from the SAME subsample, so the pairing
# removes subsample-level variation.
wide <- stats::reshape(long[, c("record_id", "assay", "logval")],
                       idvar = "record_id", timevar = "assay", direction = "wide")
names(wide) <- sub("^logval\\.", "", names(wide))
meta_cols <- c("record_id", "seed_lot_id", "sampling_day", "storage_temp_C",
               "measured_moisture_pct", "tissue_compartment")
agree <- merge(wide, unique(long[, meta_cols]), by = "record_id")
agree$gap_vbnc <- agree$viability_pcr - agree$culture      # VBNC / non-culturable pool
agree$gap_relic <- agree$total_pcr - agree$viability_pcr   # relic DNA pool
utils::write.csv(agree, file.path(DIR_TAB, "04_assay_agreement.csv"), row.names = FALSE)

agreement_models <- list()
if (has_pkg("lme4")) {
  m1 <- try(lme4::lmer(gap_vbnc ~ sampling_day * tissue_compartment +
                         storage_temp_C + measured_moisture_pct + (1 | seed_lot_id),
                       data = agree), silent = TRUE)
  m2 <- try(lme4::lmer(gap_relic ~ sampling_day * tissue_compartment +
                         storage_temp_C + (1 | seed_lot_id), data = agree), silent = TRUE)
  for (nm in c("gap_vbnc", "gap_relic")) {
    m <- if (nm == "gap_vbnc") m1 else m2
    if (!inherits(m, "try-error")) {
      agreement_models[[nm]] <- m
      utils::capture.output(summary(m),
        file = file.path(DIR_TAB, sprintf("04_agreement_%s_summary.txt", nm)))
      cf <- lme4::fixef(m)
      if ("sampling_day" %in% names(cf))
        msg(sprintf("  %s: slope on storage day = %+.5f log10 per day (%s)",
                    nm, cf[["sampling_day"]], TAG))
    }
  }
} else {
  msg("package 'lme4' missing: fitting the agreement models with lm (no lot random effect).")
  m1 <- stats::lm(gap_vbnc ~ sampling_day * tissue_compartment + storage_temp_C +
                    measured_moisture_pct, data = agree)
  utils::capture.output(summary(m1),
                        file = file.path(DIR_TAB, "04_agreement_gap_vbnc_summary.txt"))
}

# =============================================================================
# SECTION 8 -- Simulation-based power analysis
# =============================================================================
# Power is computed by SIMULATION from the fitted model, not from closed-form
# formulae, because the response is censored and the model non-linear. The
# practical levers in an inactivation experiment are the NUMBER and LOG-SPACING
# of sampling times, not the number of replicates per time -- a point worth
# making explicitly in the methods.
if (RUN_POWER) {
  if (has_pkg("simr") && has_pkg("lme4") && length(agreement_models)) {
    msg("running simr power curves (slow) ...")
    m <- agreement_models[["gap_vbnc"]]
    # The effect of interest: the storage-day slope on the culture/viability gap,
    # i.e. "does test agreement degrade measurably with lot age?"
    pc <- try({
      simr::fixef(m)["sampling_day"] <- 0.0015   # the smallest slope worth detecting:
      # 0.0015 log10/day is ~0.55 log10 of divergence per year of storage, which
      # is large enough to flip a seed-health call.
      simr::powerSim(m, simr::fixed("sampling_day", "t"), nsim = 200)
    }, silent = TRUE)
    if (!inherits(pc, "try-error")) {
      utils::capture.output(print(pc), file = file.path(DIR_TAB, "04_power_simr.txt"))
      msg("simr power written to results/tables/04_power_simr.txt")
    } else {
      msg("simr run failed; see the bespoke simulation below.")
    }
    # Power along the number of seed lots, which is the budget lever.
    pcurve <- try({
      ext <- simr::extend(m, along = "seed_lot_id", n = 40)
      simr::powerCurve(ext, simr::fixed("sampling_day", "t"),
                       along = "seed_lot_id", nsim = 100)
    }, silent = TRUE)
    if (!inherits(pcurve, "try-error"))
      utils::capture.output(print(pcurve),
                            file = file.path(DIR_TAB, "04_power_curve_simr.txt"))
  } else {
    msg("simr/lme4 unavailable -- running the bespoke censored power simulation instead.")
  }

  # Bespoke simulation: works with no extra packages and respects censoring,
  # which simr does not. Varies the number of sampling times at fixed total
  # assay count, to demonstrate the spacing point above.
  power_sim <- function(n_times, n_reps, true_slope = 0.0015, nsim = 300,
                        lod = 2, alpha = 0.05) {
    rej <- replicate(nsim, {
      tmax <- 1095
      times <- if (n_times == 2) c(0, tmax) else
        round(exp(seq(log(14), log(tmax), length.out = n_times)))
      d <- expand.grid(t = times, rep = seq_len(n_reps))
      mu <- 5 - (d$t / 180)^0.45 - true_slope * d$t
      y <- mu + stats::rnorm(nrow(d), 0, 0.25)
      cens <- y < lod
      y[cens] <- lod
      f <- try(stats::lm(y ~ t, data = d, subset = !cens), silent = TRUE)
      if (inherits(f, "try-error") || nrow(summary(f)$coefficients) < 2) return(NA)
      summary(f)$coefficients["t", "Pr(>|t|)"] < alpha
    })
    mean(rej, na.rm = TRUE)
  }
  pw <- do.call(rbind, lapply(c(3, 5, 7, 9, 12), function(nt) {
    data.frame(n_sampling_times = nt, n_reps = max(1, round(36 / nt)),
               total_assays = nt * max(1, round(36 / nt)),
               power = power_sim(nt, max(1, round(36 / nt))))
  }))
  utils::write.csv(pw, file.path(DIR_TAB, "04_power_sampling_times.csv"), row.names = FALSE)
  print(pw)
} else {
  msg("power analysis skipped (pass --power to run it; simr runs take minutes).")
}

# =============================================================================
# SECTION 9 -- Figures
# =============================================================================
try({
  grDevices::png(file.path(DIR_FIG, "04_assay_divergence.png"),
                 width = 1800, height = 1100, res = 170)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(1, 2), mar = c(4.5, 4.8, 3.2, 1.0))
  cols <- stats::setNames(grDevices::hcl.colors(3, "Dark 3"),
                          unique(agree$tissue_compartment))
  graphics::plot(agree$sampling_day, agree$gap_vbnc,
                 col = cols[agree$tissue_compartment], pch = 19, cex = 0.6,
                 xlab = "Storage time (days)",
                 ylab = expression(log[10]~"viability-PCR"-log[10]~"culture"),
                 main = sprintf("Non-culturable pool widens with age [%s]", TAG),
                 cex.main = 0.85)
  graphics::abline(h = 0, lty = 2)
  graphics::legend("topleft", legend = names(cols), col = cols, pch = 19,
                   bty = "n", cex = 0.72)
  graphics::plot(agree$sampling_day, agree$gap_relic,
                 col = cols[agree$tissue_compartment], pch = 19, cex = 0.6,
                 xlab = "Storage time (days)",
                 ylab = expression(log[10]~"total PCR"-log[10]~"viability-PCR"),
                 main = sprintf("Relic DNA pool, by compartment [%s]", TAG),
                 cex.main = 0.85)
  graphics::abline(h = 0, lty = 2)
}, silent = FALSE)

utils::capture.output(utils::sessionInfo(),
                      file = file.path(DIR_TAB, "04_session_info.txt"))
msg("done. data_status = ", TAG)
if (TAG == "SIMULATED")
  msg("REMINDER: Arm B has no data yet. Everything above is synthetic and exists to prove the analysis runs.")
