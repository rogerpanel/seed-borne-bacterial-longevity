#!/usr/bin/env Rscript
# =============================================================================
# 03_risk_coupling_model.R   --   ARM A, THE FLAGSHIP DELIVERABLE
#
# Couples pathogen decline during seed storage to detection probability, sample
# size and seed-lot tolerance. Runs END TO END on public and assumed parameters,
# with NO laboratory input required.
#
# WHY THIS IS THE PAPER
#   ISTA's own validated seed health method text states that the final sample
#   size depends on "the tolerance standard and the detection limit" -- and then
#   supplies neither a numeric tolerance nor the coupling function (verified by
#   reading ISTA Rules 2026 method 7-034). No publication located in the scoping
#   pass supplies that coupling either, let alone with a time-since-harvest
#   decay term. A standards body has written an open invitation to a modelling
#   paper. This script accepts it.
#
# WHAT IT IMPLEMENTS, IN ORDER
#   (1) Pathogen decline N(t | T, m, compartment) from the primary model fitted
#       in script 02, with a Bigelow-type secondary model in storage temperature
#       and seed moisture content.
#   (2) Per-seed infection probability as a dose-response map from per-seed load
#       to "infected seed".
#   (3) A beta-binomial lot-prevalence model with an explicit clustering
#       parameter, because infected seeds are aggregated by umbel / pod / field
#       block and the hypergeometric assumption understates required sample size.
#   (4) Group testing: pooled-sample detection probability given pool size,
#       number of pools, and per-test sensitivity and specificity taken from the
#       ISHI-Veg ring-test data.
#   (5) CONSUMER'S RISK: the probability that a lot exceeding the infection
#       threshold PASSES the test, as a function of sample size, pool size, lot
#       age, storage temperature and seed moisture.
#   (6) The inverse: the sample size required to hold consumer's risk at a target
#       given lot age -- i.e. n(age), the revised sampling recommendation.
#   (7) EVPI on sample size: what information about the lot is worth paying for.
#
# EVERY EQUATION IS DOCUMENTED IN THE COMMENT ABOVE ITS IMPLEMENTATION.
#
# PARAMETER PROVENANCE IS PRINTED AT RUN TIME. Parameters are tagged
#   [PUBLIC]   read from a fetched public source
#   [PRIOR]    assumed, with the reasoning given
#   [UNVERIFIED] quoted from a secondary citation or not confirmed at all
# and the run-time banner counts them, so no reader can mistake an assumed
# number for a measured one.
#
# USAGE
#   Rscript scripts/03_risk_coupling_model.R
#   Rscript scripts/03_risk_coupling_model.R --nsim 20000 --threshold 1e5
#
# OUTPUTS
#   results/tables/03_parameters.csv            every parameter + provenance tag
#   results/tables/03_consumer_risk_surface.csv
#   results/tables/03_required_sample_size.csv  the n(age) nomogram data
#   results/tables/03_evpi.csv
#   results/figures/03_decline_and_threshold.png
#   results/figures/03_risk_surface.png         (Fig 3 of the manuscript)
#   results/figures/03_sample_size_nomogram.png (Fig 4 of the manuscript)
#   results/figures/03_evpi.png
# Base R only: no package is required to run this script. That is deliberate --
# the flagship analysis must reproduce on a bare runtime.
# =============================================================================

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default) {
  i <- match(flag, args); if (is.na(i) || i == length(args)) default else args[i + 1L]
}
NSIM      <- as.integer(get_arg("--nsim", "10000"))
THRESHOLD <- as.numeric(get_arg("--threshold", "1e4"))   # CFU per gram of seed
SEED      <- as.integer(get_arg("--seed", "20261221"))
set.seed(SEED)

this_file <- local({
  ca <- commandArgs(trailingOnly = FALSE)
  m <- grep("^--file=", ca, value = TRUE)
  if (length(m)) normalizePath(sub("^--file=", "", m[1])) else NA_character_
})
PROJ <- if (!is.na(this_file)) dirname(dirname(this_file)) else normalizePath(".")
DIR_TAB <- file.path(PROJ, "results", "tables")
DIR_FIG <- file.path(PROJ, "results", "figures")
DIR_DER <- file.path(PROJ, "results", "derived")
for (d in c(DIR_TAB, DIR_FIG, DIR_DER)) dir.create(d, showWarnings = FALSE, recursive = TRUE)
msg <- function(...) cat(sprintf("[03] %s\n", paste0(...)))

# =============================================================================
# SECTION 1 -- PARAMETERS, EACH WITH ITS PROVENANCE
# =============================================================================
P <- list()
add_par <- function(name, value, units, provenance, source, note) {
  P[[name]] <<- value
  invisible(data.frame(parameter = name, value = as.character(value), units = units,
                       provenance = provenance, source = source, note = note,
                       stringsAsFactors = FALSE))
}
prov <- list()
pa <- function(...) prov[[length(prov) + 1L]] <<- add_par(...)

# ---- the decision threshold the whole model is anchored to -------------------
pa("threshold_cfu_per_g", THRESHOLD, "CFU per g seed", "[UNVERIFIED]",
   "Umesh et al. 1998, AS CITED IN ISHI-Veg 2019 Xhc TaqMan validation report",
   "Infection threshold for establishing X. hortorum pv. carotae populations and bacterial blight is 1e4-1e5 CFU/g carrot seed. The PRIMARY paper was not obtained. Run with --threshold 1e5 for the upper bound; the paper must report both.")

# ---- diagnostic performance, from the ISHI-Veg ring test ---------------------
# The 2019 report used 11 laboratories in 5 countries and 50 coded DNA samples
# (23 Xhc, 6 other Xanthomonas, 21 look-alikes), with the positive call at
# Cq <= 32 and 2 of 650 samples (0.3%) invalid for want of an internal
# amplification control. Those design facts are VERIFIED from the open PDF.
# The per-sample Se/Sp BELOW are our reading of what such a panel implies and
# must be recomputed from the per-laboratory tables once they are tabulated by
# scripts/01; until then they are priors.
pa("test_sensitivity", 0.95, "probability", "[PRIOR]",
   "ISHI-Veg 2019 Xhc TaqMan validation report (per-lab tables not yet tabulated)",
   "Diagnostic sensitivity of the TaqMan assay on a positive pooled sample at or above the assay LOD. Replace with the tabulated per-laboratory value; the between-laboratory SPREAD is itself an input (see test_se_between_lab_sd).")
pa("test_specificity", 0.99, "probability", "[PRIOR]",
   "ISHI-Veg 2019 Xhc TaqMan validation report",
   "Diagnostic specificity against the 21 look-alike and 6 non-target Xanthomonas samples in the coded panel. A false-positive rate of 1% is the cost side of the sample-size trade-off and is why producer's risk must be reported alongside consumer's risk.")
pa("test_se_between_lab_sd", 0.04, "probability SD", "[PRIOR]",
   "ISHI-Veg 2019 ring test, 11 laboratories",
   "Between-laboratory SD in sensitivity. Propagated in the Monte Carlo layer: a sampling plan validated at the mean laboratory is not safe at the worst laboratory, which is the practical point regulators care about.")
pa("assay_LOD_cfu_per_g", 1e2, "CFU per g seed", "[UNVERIFIED]",
   "no source located",
   "No publication located gives a per-matrix LOD95 for a seed macerate. EPPO PM 7/98 expects LOD95 by probit or logistic regression on a spiking dilution series; this project must generate it. 1e2 CFU/g is an order-of-magnitude placeholder.")

# ---- seed and lot structure --------------------------------------------------
pa("seed_mass_g", 1.1e-3, "g per seed", "[PRIOR]",
   "carrot seed thousand-seed weight, order of magnitude",
   "Converts CFU/g (the threshold's units) to CFU per seed (the infection unit). ~1.1 mg per carrot seed. Crop-specific; change it for watermelon or bean.")
pa("lot_size_seeds", 5e6, "seeds", "[PUBLIC]",
   "ISTA Rules 2025 Chapter 2, Sampling (lot-size limits)",
   "Representative commercial vegetable seed lot. The exact maximum lot size by species is in Chapter 2 and must be read off it before the manuscript quotes a figure.")
pa("clustering_rho", 0.15, "intraclass correlation", "[PRIOR]",
   "Temple & du Toit, Plant Disease 10.1094/PDIS-12-19-2674-RE (NOT READ)",
   "Within-lot aggregation of infected seeds, by umbel / pod / field block. rho=0 reduces the beta-binomial to the binomial. THE single most load-bearing assumed parameter in this script: it inflates required sample size and the Xhc within-lot distribution paper that would pin it down was not retrievable. Sensitivity-analysed over 0 to 0.4.")

# ---- decline, handed over from script 02 ------------------------------------
HANDOVER <- file.path(DIR_DER, "02_fitted_parameters.rds")
if (file.exists(HANDOVER)) {
  ho <- readRDS(HANDOVER)
  msg("loaded decline parameters from script 02 (data_status = ", ho$data_status, ").")
  if (identical(ho$data_status, "SIMULATED"))
    msg("  WARNING: those came from SIMULATED data. Every risk number below inherits that status.")
  sec <- ho$secondary
  DECLINE_STATUS <- ho$data_status
} else {
  msg("no handover from script 02 found -> using the built-in literature priors.")
  msg("  run `Rscript scripts/02_fit_survival_models.R` first for a coupled run.")
  sec <- list(delta_ref_d = 180, temp_ref_C = 25, moisture_ref_pct = 8,
              z_temp_C = 18, z_moisture_pct = 4.5, weibull_p = 0.45)
  DECLINE_STATUS <- "PRIORS_ONLY"
}
pa("delta_ref_d", sec$delta_ref_d, "days", if (DECLINE_STATUS == "REAL") "[PUBLIC]" else "[PRIOR]",
   "script 02 handover", "Weibull-Mafart delta: days to the first log10 reduction at the reference condition.")
pa("weibull_p", sec$weibull_p, "shape", if (DECLINE_STATUS == "REAL") "[PUBLIC]" else "[PRIOR]",
   "script 02 handover", "p<1 gives a concave curve: fast initial loss then a long tail, mechanistically expected from a culturable/VBNC two-compartment structure.")
pa("z_temp_C", sec$z_temp_C, "degC", "[UNVERIFIED]",
   "borrowed order of magnitude from desiccation-survival work",
   "Bigelow z-value: degrees C for a tenfold change in delta. No phytobacterial seed-storage value exists to cite.")
pa("z_moisture_pct", sec$z_moisture_pct, "% moisture", "[UNVERIFIED]",
   "structural analogy to the Ellis-Roberts seed viability equation",
   "Percentage points of seed moisture content for a tenfold change in delta. The Ellis-Roberts family is log-linear in moisture content and temperature, which is structurally a Bigelow-type secondary model -- THIS PROJECT'S OWN ARGUMENT, not a cited published result.")
pa("log10_N0_cfu_per_g", 5.0, "log10 CFU per g", "[PRIOR]",
   "set one log above the lower threshold bound",
   "Initial load of a naturally infested lot at the start of storage. The whole consumer's-risk surface scales with this, so it is varied in the sensitivity analysis.")
pa("resistant_fraction", 1e-3, "fraction", "[PRIOR]",
   "VBNC evidence: Clavibacter michiganensis recoverable in VBNC form from tomato seed; dilution plating failed on 37- and 38-year-old melon lots while immunostrips and grow-out confirmed live cells",
   "Fraction of the population in the protected / non-culturable pool that forms the tail. Sets the floor the decline curve cannot cross, and therefore whether a lot EVER falls below the threshold.")

pa("compartment_delta_multiplier_embryo", 2.2, "multiplier", "[PRIOR]",
   "Dutta, Avci, Hahn & Walcott, Phytopathology 10.1094/PHYTO-09-15-0232-R (title claim only)",
   "Embryo localisation ENHANCES survival. The title claim is verifiable from indexing; the internal numbers were not retrievable (APS client error), so the magnitude 2.2x is assumed. Embryo localisation ALSO reduces detection efficiency (companion paper), which is why the model needs both a survival multiplier and a detectability multiplier.")
pa("compartment_detectability_embryo", 0.6, "multiplier on sensitivity", "[PRIOR]",
   "Dutta et al., location of A. citrulli in watermelon seeds affects detection efficiency",
   "Cells in the embryo are less accessible to a seed-wash or macerate extraction. This term is what makes tissue localisation a CONFOUNDER in seed health testing rather than a curiosity.")
pa("target_consumer_risk", 0.05, "probability", "[PRIOR]",
   "convention",
   "Maximum acceptable probability that a lot above the infection threshold passes the test. ISTA states no numeric tolerance, so this is the modeller's choice and must be presented as such.")

PAR_TABLE <- do.call(rbind, prov)
utils::write.csv(PAR_TABLE, file.path(DIR_TAB, "03_parameters.csv"), row.names = FALSE)
cat("\n================ PARAMETER PROVENANCE =================\n")
print(table(PAR_TABLE$provenance))
cat(sprintf("decline parameters status: %s\n", DECLINE_STATUS))
cat("=======================================================\n\n")

# =============================================================================
# SECTION 2 -- (1) PATHOGEN DECLINE  N(t | T, m, compartment)
# =============================================================================
# Secondary model (Bigelow form), log-linear in storage temperature and in seed
# moisture content:
#
#     delta(T, m) = delta_ref * 10^(-(T - T_ref)/z_T) * 10^(-(m - m_ref)/z_m) * c_comp
#
# where delta is the time for the first log10 reduction, z_T and z_m are the
# temperature and moisture z-values, and c_comp is the tissue-compartment
# multiplier (embryo localisation enhances survival).
delta_at <- function(temp_C, moisture_pct, comp_mult = 1) {
  P$delta_ref_d *
    10^(-(temp_C - sec$temp_ref_C) / P$z_temp_C) *
    10^(-(moisture_pct - sec$moisture_ref_pct) / P$z_moisture_pct) *
    comp_mult
}

# Primary model (Weibull-Mafart with an additive resistant tail):
#
#     log10 N(t) = log10[ N0 * 10^(-(t/delta)^p)  +  f_res * N0 ]
#
# The additive floor f_res*N0 is the operational representation of the
# culturable <-> VBNC two-compartment structure: the population cannot decline
# past the protected pool. Without it, the model predicts eventual sterility,
# which is flatly contradicted by >35-year A. citrulli survival on dried seed.
logN_t <- function(t_days, temp_C, moisture_pct, comp_mult = 1,
                   log10_N0 = P$log10_N0_cfu_per_g, f_res = P$resistant_fraction) {
  d <- delta_at(temp_C, moisture_pct, comp_mult)
  main <- 10^(log10_N0 - (pmax(t_days, 0) / d)^P$weibull_p)
  log10(main + 10^log10_N0 * f_res)
}

# =============================================================================
# SECTION 3 -- (2) PER-SEED INFECTION PROBABILITY
# =============================================================================
# Convert the population-level load (CFU per gram) to a per-seed expected dose:
#
#     lambda(t) = N(t) * seed_mass_g                  [CFU per seed]
#
# then map dose to the probability that a seed is "infected", i.e. carries at
# least one cell capable of initiating transmission. The single-hit exponential
# dose-response model is used:
#
#     p_infect(t) = 1 - exp(-r * lambda(t))
#
# r is the probability that one cell establishes. The single-hit form is chosen
# over a beta-Poisson because there is no seed-borne phytobacterial dose-response
# dataset from which to estimate the extra beta-Poisson parameter; with r
# calibrated at the threshold the two forms are indistinguishable over the dose
# range that matters. r is calibrated so that a lot sitting exactly at the
# epidemiological threshold has the "threshold prevalence" below -- that
# calibration is what ties the dose-response to the one hard number the field
# has.
THRESHOLD_PREVALENCE <- 0.005   # [PRIOR] per-seed infection prevalence deemed
# to correspond to a lot at the 1e4 CFU/g threshold. Chosen so that the implied
# per-seed dose-response is monotone and plausible; sensitivity-analysed.
lambda_threshold <- P$threshold_cfu_per_g * P$seed_mass_g
R_SINGLE_HIT <- -log(1 - THRESHOLD_PREVALENCE) / lambda_threshold
msg(sprintf("single-hit r calibrated to %.4g per CFU (threshold dose %.3g CFU/seed).",
            R_SINGLE_HIT, lambda_threshold))

p_infect_seed <- function(t_days, temp_C, moisture_pct, comp_mult = 1, ...) {
  lambda <- 10^logN_t(t_days, temp_C, moisture_pct, comp_mult, ...) * P$seed_mass_g
  1 - exp(-R_SINGLE_HIT * lambda)
}

# =============================================================================
# SECTION 4 -- (3) BETA-BINOMIAL LOT PREVALENCE WITH CLUSTERING
# =============================================================================
# Infected seeds are aggregated (by umbel, pod or field block), so the number of
# infected seeds in a sample of n is beta-binomial rather than binomial:
#
#     X ~ BetaBinomial(n, alpha, beta),   mean prevalence pi = alpha/(alpha+beta)
#     intraclass correlation rho = 1/(alpha + beta + 1)
#  => alpha = pi  * (1 - rho)/rho
#     beta  = (1-pi) * (1 - rho)/rho
#
# Clustering leaves the MEAN prevalence unchanged but inflates the variance, so
# the probability of a sample containing ZERO infected seeds rises -- which is
# precisely why the hypergeometric/binomial arithmetic in current practice
# understates the sample size needed. rho = 0 recovers the binomial.
bb_shape <- function(pi, rho) {
  rho <- min(max(rho, 1e-9), 0.999)
  s <- (1 - rho) / rho
  c(alpha = pi * s, beta = (1 - pi) * s)
}

# P(no infected seed among n) under the beta-binomial. Computed in closed form
# from the Beta function ratio, which is exact and avoids simulation noise:
#
#     P(X = 0) = B(alpha, beta + n) / B(alpha, beta)
# evaluated with lbeta() for numerical stability at the small alpha that low
# prevalence implies.
p_zero_infected <- function(n, pi, rho) {
  if (pi <= 0) return(rep(1, length(n)))
  if (rho <= 1e-9) return((1 - pi)^n)           # binomial limit
  ab <- bb_shape(pi, rho)
  unname(exp(lbeta(ab[["alpha"]], ab[["beta"]] + n) - lbeta(ab[["alpha"]], ab[["beta"]])))
}

# Expected number of infected seeds in a sample of n: n*pi regardless of rho.
# Used by the group-testing layer below.

# =============================================================================
# SECTION 5 -- (4) GROUP TESTING / POOLED-SAMPLE DETECTION
# =============================================================================
# Practice does not test seeds individually: a sample of n seeds is divided into
# m pools of k seeds (n = m*k) and each pool is assayed once.
#
# Probability a given pool contains at least one infected seed, under
# beta-binomial clustering within the pool:
#
#     q_k = 1 - P(X = 0 | n = k, pi, rho)
#
# Probability the pool TESTS positive, given diagnostic sensitivity Se and
# specificity Sp:
#
#     P(pool +) = q_k * Se_eff  +  (1 - q_k) * (1 - Sp)
#
# Se_eff carries two corrections that are usually ignored:
#   * dilution: one infected seed among k reduces the target concentration in
#     the macerate. Modelled as Se_eff = Se * min(1, (k_ref/k)^d) with d a
#     dilution exponent; at k below k_ref there is no penalty.
#   * tissue localisation: cells in the embryo are less accessible to
#     extraction, so Se is multiplied by the compartment detectability factor.
# This is where localisation stops being a curiosity and becomes a measurable
# bias in the sampling plan.
K_REF <- 250      # [PRIOR] pool size at which the validated assay sensitivity
                  # was established. ISTA methods plate at most 20 seeds per
                  # 90 mm plate, but the extraction pool for a bacterial soak is
                  # larger; read the exact figure off method 7-020.
DILUTION_EXP <- 0.35   # [PRIOR] sub-linear: macerate volume is scaled with pool
                  # size in practice, so sensitivity falls more slowly than 1/k.

se_effective <- function(k, se = P$test_sensitivity, detect_mult = 1) {
  se * detect_mult * pmin(1, (K_REF / pmax(k, 1))^DILUTION_EXP)
}

p_pool_positive <- function(k, pi, rho, se = P$test_sensitivity,
                            sp = P$test_specificity, detect_mult = 1) {
  q <- 1 - p_zero_infected(k, pi, rho)
  se_k <- se_effective(k, se, detect_mult)
  q * se_k + (1 - q) * (1 - sp)
}

# A lot FAILS the test if at least one of the m pools tests positive:
#
#     P(detect) = 1 - (1 - P(pool +))^m
#
# Pools are treated as independent, which is exact once pi and rho describe the
# whole lot, because the pools are drawn from the same lot-level Beta.
p_detect_lot <- function(n, k, pi, rho, se = P$test_sensitivity,
                         sp = P$test_specificity, detect_mult = 1) {
  m <- pmax(floor(n / k), 1)
  pp <- p_pool_positive(k, pi, rho, se, sp, detect_mult)
  1 - (1 - pp)^m
}

# Sanity check against the arithmetic currently in circulation. With rho = 0,
# k = 1, Se = 1, Sp = 1 the model must reduce to n = ln(1-C)/ln(1-p), which at
# p = 0.001 and C = 0.95 gives n ~ 2995 (the "3,000 seeds for ~95% detection at
# 0.1% prevalence" figure) and at p = 0.0001 gives n ~ 29,956 (which is why
# 30,000-seed tests are the de facto standard for Clavibacter and Xanthomonas in
# vegetable seed).
check_classical <- function() {
  for (p in c(1e-3, 1e-4)) {
    n_classical <- log(1 - 0.95) / log(1 - p)
    got <- p_detect_lot(n = ceiling(n_classical), k = 1, pi = p, rho = 0,
                        se = 1, sp = 1)
    msg(sprintf("  reduction check: p=%g -> classical n=%.0f, model P(detect)=%.4f (expect ~0.95)",
                p, n_classical, got))
    stopifnot(abs(got - 0.95) < 0.01)
  }
  invisible(TRUE)
}
msg("checking the model reduces to the classical binomial formula ...")
check_classical()

# =============================================================================
# SECTION 6 -- (5) CONSUMER'S RISK SURFACE
# =============================================================================
# Consumer's risk is the probability that a lot which EXCEEDS the infection
# threshold nonetheless PASSES the test:
#
#     CR(n, k, age, T, m) = 1 - P(detect | pi(age, T, m))   for lots above threshold
#
# A lot "exceeds the threshold" when its load N(t) >= threshold. Note the
# non-obvious consequence of coupling: as a lot AGES its load falls, so it may
# cease to exceed the threshold at all -- at which point consumer's risk becomes
# undefined rather than high, and the quantity of interest switches to
# "probability the lot is still above threshold". Both are reported.
lot_prevalence <- function(age_days, temp_C, moisture_pct, comp_mult = 1) {
  p_infect_seed(age_days, temp_C, moisture_pct, comp_mult)
}
above_threshold <- function(age_days, temp_C, moisture_pct, comp_mult = 1) {
  10^logN_t(age_days, temp_C, moisture_pct, comp_mult) >= P$threshold_cfu_per_g
}

consumer_risk <- function(n, k, age_days, temp_C, moisture_pct,
                          rho = P$clustering_rho, comp_mult = 1, detect_mult = 1) {
  pi <- lot_prevalence(age_days, temp_C, moisture_pct, comp_mult)
  1 - p_detect_lot(n, k, pi, rho, detect_mult = detect_mult)
}

# Producer's risk: probability that a CLEAN lot fails, driven entirely by the
# false-positive rate (1 - Sp) across m pools. Reported because any
# recommendation to raise n has a cost that regulators will be asked to pay.
producer_risk <- function(n, k, sp = P$test_specificity) {
  m <- pmax(floor(n / k), 1)
  1 - (sp)^m
}

msg("building the consumer's-risk surface ...")
grid <- expand.grid(
  n = c(400, 1000, 3000, 10000, 30000, 60000),   # 400 = the ISTA 7-034 minimum
  k = c(1, 50, 250, 1000),
  age_years = c(0, 0.5, 1, 2, 5, 10, 20, 35),
  temp_C = c(5, 15, 25),
  moisture_pct = c(5, 8, 11),
  KEEP.OUT.ATTRS = FALSE
)
grid$age_days <- grid$age_years * 365.25
grid$load_log10 <- logN_t(grid$age_days, grid$temp_C, grid$moisture_pct)
grid$above_threshold <- grid$load_log10 >= log10(P$threshold_cfu_per_g)
grid$prevalence <- lot_prevalence(grid$age_days, grid$temp_C, grid$moisture_pct)
grid$p_detect <- mapply(function(n, k, pi) p_detect_lot(n, k, pi, P$clustering_rho),
                        grid$n, grid$k, grid$prevalence)
grid$consumer_risk <- 1 - grid$p_detect
grid$producer_risk <- producer_risk(grid$n, grid$k)
grid$consumer_risk_reported <- ifelse(grid$above_threshold, grid$consumer_risk, NA)
grid$decline_status <- DECLINE_STATUS
utils::write.csv(grid, file.path(DIR_TAB, "03_consumer_risk_surface.csv"), row.names = FALSE)
msg(sprintf("  surface: %d rows written.", nrow(grid)))

# =============================================================================
# SECTION 7 -- (6) THE INVERSE: REQUIRED SAMPLE SIZE n(age)
# =============================================================================
# Smallest n such that consumer's risk <= target, at a given lot age, storage
# temperature, seed moisture and pool size. Solved by bisection on n over the
# integers, because P(detect) is monotone increasing in n (adding pools can only
# add chances to detect) which guarantees a unique crossing.
#
# Returns Inf when the target cannot be met at ANY n up to the cap: that happens
# when the per-test sensitivity, diluted by pool size and localisation, puts a
# ceiling on detection no sample size can overcome. Reporting Inf honestly,
# instead of a large finite number, is the point -- it says the ASSAY, not the
# sample size, is the binding constraint.
required_n <- function(age_days, temp_C, moisture_pct, k = 250,
                       target = P$target_consumer_risk, rho = P$clustering_rho,
                       comp_mult = 1, detect_mult = 1, n_cap = 2e6) {
  if (!above_threshold(age_days, temp_C, moisture_pct, comp_mult)) return(NA_real_)
  f <- function(n) consumer_risk(n, k, age_days, temp_C, moisture_pct, rho,
                                 comp_mult, detect_mult) - target
  if (f(n_cap) > 0) return(Inf)
  lo <- k; hi <- n_cap
  if (f(lo) <= 0) return(lo)
  while (hi - lo > k) {
    mid <- floor((lo + hi) / 2)
    if (f(mid) > 0) lo <- mid else hi <- mid
  }
  hi
}

msg("solving for required sample size n(age) ...")
nomo <- expand.grid(
  age_years = c(0, 0.25, 0.5, 1, 2, 3, 5, 8, 12, 20, 30),
  temp_C = c(5, 15, 25),
  moisture_pct = c(5, 8, 11),
  k = c(50, 250, 1000),
  KEEP.OUT.ATTRS = FALSE
)
nomo$required_n <- mapply(required_n, nomo$age_years * 365.25, nomo$temp_C,
                          nomo$moisture_pct, nomo$k)
# ISTA Chapter 2 bounds the working sample, so a recommendation above the
# permitted submitted-sample size is not implementable and must be flagged
# rather than printed as advice.
ISTA_WORKING_SAMPLE_CAP <- 30000   # [PUBLIC-ish] the de facto 30,000-seed test.
# [UNVERIFIED: the species-specific maximum in ISTA Rules Chapter 2 was not read
# in this pass. Read it off the fetched PDF and replace this constant.]
nomo$exceeds_ista_practice <- nomo$required_n > ISTA_WORKING_SAMPLE_CAP
nomo$decline_status <- DECLINE_STATUS
utils::write.csv(nomo, file.path(DIR_TAB, "03_required_sample_size.csv"), row.names = FALSE)
msg(sprintf("  %d of %d conditions require more than the de facto 30,000-seed test.",
            sum(nomo$exceeds_ista_practice, na.rm = TRUE), sum(!is.na(nomo$required_n))))

# Sensitivity to the clustering parameter, which is the most load-bearing
# assumption in the script. Evaluated at a COOL, DRY condition (5 C, 5% seed
# moisture) because that is where lots remain above the threshold for years --
# at warm or moist conditions the lot drops below the threshold within months
# and required_n is undefined rather than large, which would make the
# sensitivity table uninformative.
RHO_SENS_CONDITION <- list(age_days = 2 * 365.25, temp_C = 5, moisture_pct = 5)
rho_sens <- do.call(rbind, lapply(c(0, 0.05, 0.15, 0.25, 0.40), function(r) {
  data.frame(rho = r,
             age_years = RHO_SENS_CONDITION$age_days / 365.25,
             temp_C = RHO_SENS_CONDITION$temp_C,
             moisture_pct = RHO_SENS_CONDITION$moisture_pct,
             required_n = required_n(RHO_SENS_CONDITION$age_days,
                                     RHO_SENS_CONDITION$temp_C,
                                     RHO_SENS_CONDITION$moisture_pct,
                                     k = 250, rho = r),
             stringsAsFactors = FALSE)
}))
utils::write.csv(rho_sens, file.path(DIR_TAB, "03_rho_sensitivity.csv"), row.names = FALSE)
msg("  clustering sensitivity (2-year lot, 5 C, 5% moisture, k=250):")
print(rho_sens)

# =============================================================================
# SECTION 8 -- (7) EXPECTED VALUE OF PERFECT INFORMATION ON SAMPLE SIZE
# =============================================================================
# EVPI asks what it would be worth to KNOW the lot's true infection status
# before choosing a sample size, rather than deciding under uncertainty. It is
# the standard health-economics quantity and is, as far as the scoping pass
# could establish, unused in plant pathology -- which is part of the novelty.
#
#   Decision: choose n from a menu.
#   Uncertain state: theta = the lot's true prevalence (and the laboratory's
#   true sensitivity, drawn from the between-laboratory SD).
#   Net loss L(n, theta) = testing cost + consumer loss + producer loss
#        testing cost   = cost_per_pool * floor(n/k)
#        consumer loss  = C_consumer * P(lot above threshold AND passes)
#        producer loss  = C_producer * P(lot clean AND fails)
#
#   EVPI = E_theta[ min_n L(n, theta) ]  -  min_n E_theta[ L(n, theta) ]
#
# i.e. the expected loss avoided by always picking the best n for the true
# state, minus the loss from the single best n chosen under uncertainty. EVPI is
# non-negative by construction (Jensen), which the code asserts.
COST_PER_POOL  <- 12      # [PRIOR] currency units per assayed pool.
COST_CONSUMER  <- 250000  # [PRIOR] loss from releasing an above-threshold lot:
# a seed-borne bacterial blight outbreak in a production field.
COST_PRODUCER  <- 20000   # [PRIOR] loss from rejecting a clean lot.
# All three are placeholders. EVPI is scale-dependent, so the paper must report
# EVPI as a FUNCTION of the cost ratio, not as a single currency figure.
PROB_LOT_CONTAMINATED <- 0.10   # [PRIOR] prior probability a submitted lot is
# above threshold. No public figure located; sensitivity-analysed.

evpi_at <- function(age_days, temp_C, moisture_pct, k = 250, nsim = NSIM,
                    n_menu = c(400, 1000, 3000, 10000, 30000, 100000)) {
  # Draw the uncertain state: is this lot contaminated, at what prevalence, and
  # how sensitive is the laboratory that will test it?
  contaminated <- stats::rbinom(nsim, 1, PROB_LOT_CONTAMINATED)
  pi_true <- ifelse(contaminated == 1,
                    lot_prevalence(age_days, temp_C, moisture_pct), 0)
  # Between-laboratory sensitivity, truncated to (0,1).
  se_draw <- pmin(0.999, pmax(0.5, stats::rnorm(nsim, P$test_sensitivity,
                                                P$test_se_between_lab_sd)))

  # Loss matrix: rows = simulations, columns = candidate sample sizes.
  L <- matrix(NA_real_, nrow = nsim, ncol = length(n_menu))
  for (j in seq_along(n_menu)) {
    n <- n_menu[j]
    m <- max(floor(n / k), 1)
    pdet <- vapply(seq_len(nsim), function(i) {
      if (pi_true[i] <= 0) return(0)
      p_detect_lot(n, k, pi_true[i], P$clustering_rho, se = se_draw[i])
    }, numeric(1))
    p_false_fail <- 1 - P$test_specificity^m
    L[, j] <- COST_PER_POOL * m +
      COST_CONSUMER * contaminated * (1 - pdet) +
      COST_PRODUCER * (1 - contaminated) * p_false_fail
  }
  # Decision under uncertainty: one n, minimising the EXPECTED loss.
  exp_loss <- colMeans(L)
  best_fixed <- min(exp_loss)
  # Decision with perfect information: the best n for each realised state.
  best_informed <- mean(apply(L, 1, min))
  evpi <- best_fixed - best_informed
  stopifnot(evpi >= -1e-8)   # EVPI cannot be negative
  list(evpi = max(evpi, 0), best_n = n_menu[which.min(exp_loss)],
       exp_loss = exp_loss, n_menu = n_menu)
}

msg(sprintf("computing EVPI by Monte Carlo (%d draws per condition) ...", NSIM))
evpi_grid <- do.call(rbind, lapply(c(0, 1, 2, 5, 10, 20), function(ay) {
  r <- evpi_at(ay * 365.25, 15, 8)
  data.frame(age_years = ay, temp_C = 15, moisture_pct = 8,
             evpi = r$evpi, best_n_under_uncertainty = r$best_n,
             expected_loss_at_best_n = min(r$exp_loss),
             decline_status = DECLINE_STATUS, stringsAsFactors = FALSE)
}))
utils::write.csv(evpi_grid, file.path(DIR_TAB, "03_evpi.csv"), row.names = FALSE)
print(evpi_grid)

# =============================================================================
# SECTION 9 -- FIGURES
# =============================================================================
pal <- grDevices::hcl.colors(6, "Dark 3")
sim_tag <- function() if (DECLINE_STATUS != "REAL")
  sprintf("[%s parameters -- illustrative, not results]", DECLINE_STATUS) else ""

# ---- decline against the threshold ------------------------------------------
try({
  grDevices::png(file.path(DIR_FIG, "03_decline_and_threshold.png"),
                 width = 1800, height = 1100, res = 170)
  on.exit(grDevices::dev.off(), add = TRUE)
  tt <- seq(0, 40 * 365.25, length.out = 600)
  graphics::par(mar = c(4.5, 4.8, 3.5, 1.2))
  graphics::plot(tt / 365.25, logN_t(tt, 5, 5), type = "n", ylim = c(0, 6),
                 xlab = "Lot age (years)",
                 ylab = expression(log[10]~"CFU g"^-1~"seed"),
                 main = paste("Pathogen decline against the infection threshold",
                              sim_tag()), cex.main = 0.95)
  conds <- list(c(5, 5), c(5, 11), c(15, 8), c(25, 5), c(25, 11), c(35, 11))
  for (i in seq_along(conds)) {
    cd <- conds[[i]]
    graphics::lines(tt / 365.25, logN_t(tt, cd[1], cd[2]), col = pal[i], lwd = 2.2)
  }
  graphics::abline(h = log10(P$threshold_cfu_per_g), lty = 2, lwd = 2, col = "blue")
  graphics::abline(h = log10(P$assay_LOD_cfu_per_g), lty = 3, col = "red")
  graphics::legend("topright",
                   legend = c(vapply(conds, function(cd)
                     sprintf("%g C, %g%% moisture", cd[1], cd[2]), character(1)),
                     sprintf("threshold %g CFU/g", P$threshold_cfu_per_g),
                     "assay LOD"),
                   col = c(pal[seq_along(conds)], "blue", "red"),
                   lty = c(rep(1, length(conds)), 2, 3), lwd = 2, bty = "n", cex = 0.72)
}, silent = FALSE)

# ---- Fig 3: the risk surface ------------------------------------------------
try({
  grDevices::png(file.path(DIR_FIG, "03_risk_surface.png"),
                 width = 2000, height = 1500, res = 175)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mfrow = c(2, 2), mar = c(4.3, 4.6, 3.0, 1.0))
  ages <- seq(0, 20, length.out = 60)
  for (k in c(50, 250, 1000, 5000)) {
    graphics::plot(NA, xlim = c(0, 20), ylim = c(0, 1), xlab = "Lot age (years)",
                   ylab = "Consumer's risk  P(above threshold lot passes)",
                   main = sprintf("pool size k = %d  %s", k, sim_tag()),
                   cex.main = 0.85)
    ns <- c(400, 3000, 10000, 30000, 100000)
    for (i in seq_along(ns)) {
      cr <- vapply(ages, function(a)
        consumer_risk(ns[i], k, a * 365.25, 15, 8), numeric(1))
      graphics::lines(ages, cr, col = pal[i], lwd = 2.2)
    }
    graphics::abline(h = P$target_consumer_risk, lty = 2, col = "grey30")
    graphics::legend("bottomright", legend = sprintf("n = %d", ns),
                     col = pal[seq_along(ns)], lwd = 2, bty = "n", cex = 0.7)
  }
}, silent = FALSE)

# ---- Fig 4: the revised sample-size nomogram --------------------------------
try({
  grDevices::png(file.path(DIR_FIG, "03_sample_size_nomogram.png"),
                 width = 1900, height = 1200, res = 170)
  on.exit(grDevices::dev.off(), add = TRUE)
  # Drawn at 5% seed moisture (the dry end): warmer or moister lots fall below
  # the threshold within months, so required_n is NA there and the curve would
  # simply stop. The dry case is also the one that matters -- it is where lots
  # stay dangerous for years.
  sub <- nomo[nomo$k == 250 & nomo$moisture_pct == 5, ]
  sub <- sub[is.finite(sub$required_n), ]
  graphics::par(mar = c(4.6, 5.0, 3.4, 1.2))
  if (nrow(sub)) {
    graphics::plot(NA, xlim = range(nomo$age_years),
                   ylim = range(c(400, sub$required_n, ISTA_WORKING_SAMPLE_CAP)),
                   log = "y", xlab = "Lot age (years)",
                   ylab = "Seeds required to hold consumer's risk at 5%",
                   main = paste("Revised sample-size nomogram, pool size 250",
                                sim_tag()), cex.main = 0.9)
    tcols <- stats::setNames(pal[1:3], c("5", "15", "25"))
    for (tc in names(tcols)) {
      s2 <- sub[sub$temp_C == as.numeric(tc), ]
      s2 <- s2[order(s2$age_years), ]
      if (nrow(s2)) graphics::lines(s2$age_years, s2$required_n,
                                    col = tcols[tc], lwd = 2.4, type = "b", pch = 19)
    }
    graphics::abline(h = ISTA_WORKING_SAMPLE_CAP, lty = 2, col = "red")
    graphics::abline(h = 400, lty = 3, col = "grey40")
    graphics::legend("topright",
                     legend = c(sprintf("%s C storage", names(tcols)),
                                "de facto 30,000-seed test",
                                "ISTA 7-034 minimum 400 seeds"),
                     col = c(tcols, "red", "grey40"),
                     lty = c(1, 1, 1, 2, 3), lwd = 2, bty = "n", cex = 0.72)
  } else {
    graphics::plot.new()
    graphics::title("No finite required_n: the assay, not the sample size, binds.")
  }
}, silent = FALSE)

# ---- EVPI ---------------------------------------------------------------
try({
  grDevices::png(file.path(DIR_FIG, "03_evpi.png"), width = 1600, height = 1000, res = 165)
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(mar = c(4.5, 5.2, 3.2, 1.2))
  graphics::barplot(evpi_grid$evpi, names.arg = evpi_grid$age_years,
                    col = pal[2], border = NA,
                    xlab = "Lot age (years)",
                    ylab = "EVPI on sample size (cost units per lot)",
                    main = paste("Expected value of perfect information", sim_tag()),
                    cex.main = 0.95)
  graphics::box()
}, silent = FALSE)

# =============================================================================
# SECTION 9b -- Tidy export for the manuscript figures
# =============================================================================
# Written on the SAME dense grids the R figures use, so the LaTeX/pgfplots
# figures and the R figures are two renderings of one computation rather than
# two independent plots that can silently disagree.

# ---- Figure 3 input: consumer's risk against lot age, by pool size and n -----
ages_fine <- seq(0, 20, length.out = 60)
f3 <- do.call(rbind, lapply(c(50, 250, 1000, 5000), function(k) {
  do.call(rbind, lapply(c(400, 3000, 10000, 30000, 100000), function(n) {
    data.frame(pool_k = k, n = n, age_years = ages_fine,
               consumer_risk = vapply(ages_fine, function(a)
                 consumer_risk(n, k, a * 365.25, 15, 8), numeric(1)),
               producer_risk = producer_risk(n, k),
               above_threshold = as.integer(vapply(ages_fine, function(a)
                 above_threshold(a * 365.25, 15, 8), logical(1))),
               stringsAsFactors = FALSE)
  }))
}))
f3$decline_status <- DECLINE_STATUS
utils::write.csv(f3, file.path(DIR_TAB, "03_figure_risk_curves.csv"), row.names = FALSE)

# The age at which the lot stops exceeding the threshold: the boundary of the
# shaded "consumer's risk undefined" region in Figure 3. Reported rather than
# read off the plot, because the shading is a finding and not an ornament.
at_grid <- vapply(ages_fine, function(a) above_threshold(a * 365.25, 15, 8), logical(1))
cross_age <- if (all(at_grid)) Inf else if (!any(at_grid)) 0 else
  ages_fine[which(!at_grid)[1]]
utils::write.csv(
  data.frame(temp_C = 15, moisture_pct = 8, threshold_cfu_per_g = P$threshold_cfu_per_g,
             age_years_falls_below_threshold = cross_age,
             decline_status = DECLINE_STATUS),
  file.path(DIR_TAB, "03_figure_threshold_crossing.csv"), row.names = FALSE)

# ---- Figure 4 input: the nomogram, wide form, one column per temperature ----
# Finite, infinite and NA required_n mean three different things and must stay
# distinguishable in the figure: a finite curve, an "unachievable at any n"
# arrow, and "the lot is below threshold so no sample is required".
f4 <- nomo[nomo$k == 250 & nomo$moisture_pct == 5,
           c("age_years", "temp_C", "required_n", "exceeds_ista_practice")]
f4$status <- ifelse(is.na(f4$required_n), "below_threshold",
                    ifelse(is.infinite(f4$required_n), "unachievable", "finite"))
f4$required_n_finite <- ifelse(f4$status == "finite", f4$required_n, NA_real_)
f4w <- stats::reshape(f4[, c("age_years", "temp_C", "required_n_finite")],
                      idvar = "age_years", timevar = "temp_C", direction = "wide")
names(f4w) <- sub("^required_n_finite\\.", "n_T", names(f4w))
f4w <- f4w[order(f4w$age_years), ]
utils::write.csv(f4w, file.path(DIR_TAB, "03_figure_nomogram.csv"), row.names = FALSE)
utils::write.csv(f4, file.path(DIR_TAB, "03_figure_nomogram_long.csv"), row.names = FALSE)

# The moisture panel of Figure 4: the 5 C curve across seed moisture.
f4m <- nomo[nomo$k == 250 & nomo$temp_C == 5,
            c("age_years", "moisture_pct", "required_n")]
f4m$required_n_finite <- ifelse(is.finite(f4m$required_n), f4m$required_n, NA_real_)
f4mw <- stats::reshape(f4m[, c("age_years", "moisture_pct", "required_n_finite")],
                       idvar = "age_years", timevar = "moisture_pct", direction = "wide")
names(f4mw) <- sub("^required_n_finite\\.", "n_m", names(f4mw))
f4mw <- f4mw[order(f4mw$age_years), ]
utils::write.csv(f4mw, file.path(DIR_TAB, "03_figure_nomogram_moisture.csv"), row.names = FALSE)

# ---- decline curves, for the Figure 2 companion panel and Figure 1 inset ----
tt_e <- seq(0, 40 * 365.25, length.out = 240)
decl <- do.call(rbind, lapply(list(c(5, 5), c(5, 11), c(15, 8), c(25, 5), c(25, 11), c(35, 11)),
                              function(cd) data.frame(
                                temp_C = cd[1], moisture_pct = cd[2],
                                age_years = tt_e / 365.25,
                                log10_cfu_per_g = logN_t(tt_e, cd[1], cd[2]),
                                stringsAsFactors = FALSE)))
decl$decline_status <- DECLINE_STATUS
utils::write.csv(decl, file.path(DIR_TAB, "03_figure_decline.csv"), row.names = FALSE)
msg("figure data exported: 03_figure_{risk_curves,nomogram,nomogram_moisture,decline}.csv")

# =============================================================================
# SECTION 10 -- Run summary
# =============================================================================
cat("\n================= ARM A RUN SUMMARY ===================\n")
cat(sprintf("decline parameter status : %s\n", DECLINE_STATUS))
cat(sprintf("threshold                : %g CFU/g\n", P$threshold_cfu_per_g))
cat(sprintf("clustering rho           : %.2f\n", P$clustering_rho))
cat(sprintf("target consumer's risk   : %.2f\n", P$target_consumer_risk))
cat(sprintf("parameters by provenance : %s\n",
            paste(sprintf("%s=%d", names(table(PAR_TABLE$provenance)),
                          as.integer(table(PAR_TABLE$provenance))), collapse = ", ")))
cat("tables  -> results/tables/03_*.csv\n")
cat("figures -> results/figures/03_*.png\n")
cat("NOTE: any figure or table whose decline status is not REAL is illustrative.\n")
cat("=======================================================\n")
utils::capture.output(utils::sessionInfo(),
                      file = file.path(DIR_TAB, "03_session_info.txt"))
