# Manuscript skeleton

> **How to use this file.** Each heading carries a **target word count** and a
> one-line statement of **the job that section does**. Under each heading the
> specific argument is written out with the real numbers and citations from the
> scoping work, as placeholders to be confirmed. Every number that was not read
> from a source we actually retrieved is flagged `[UNVERIFIED: ...]`. Do not
> delete a flag — replace it with the verified value, or with the number plus
> its source.
>
> **Target length:** 7,000–8,500 words of main text for *Plant Disease* or
> *Phytopathology*; cut Arm B to a 600-word "planned validation" paragraph for a
> 5,000-word *EPPO Bulletin* or *Seed Science Research* version.

---

## Title

**Longevity of seed-borne phytopathogenic bacteria: seed moisture, storage
environment, tissue localisation and implications for seed health testing**

Alternative, lead-with-the-decision framings (the framing most likely to clear a
Q1 bar is the one that yields a *revised sampling recommendation*, because that
is a change to practice rather than an addition to knowledge):

- *How long does a seed lot stay dangerous? Coupling bacterial decay during
  storage to seed health test design*
- *Lot age as a missing variable in seed health testing: a decay-coupled
  sampling model for seed-borne bacteria*

**Running head:** Decay-coupled seed health testing

---

## Abstract — structured, 250 words

*Job: state the gap, the method, the headline quantity and the practice change
in four moves, and spell out the key claim explicitly.*

**Background.** Seed-borne phytopathogenic bacteria survive for decades on dried
seed — *Acidovorax citrulli* has been recovered from cucurbit germplasm held at
≤5 °C for more than 35 years — yet no study reports a fitted decay parameter for
any phytopathogenic bacterium on or in seed, and none couples that decay to the
design of a seed health test. ISTA's validated methods state that the final
sample size depends on the tolerance standard and the detection limit, and
supply neither the tolerance nor the coupling function.

**Methods.** We fitted the predictive-microbiology primary-model family
(log-linear, log-linear with tail, Weibull–Mafart, Weibull–Peleg, biphasic,
Geeraerd) to seed-storage survival data with explicit left-, right- and
interval-censoring at the detection limit, and a Bigelow-type secondary model in
storage temperature and seed moisture content. We then coupled the fitted
decline to a beta-binomial lot-prevalence model with within-lot clustering, a
group-testing detection layer parameterised from published ISHI-Veg
ring-test performance, and an expected-value-of-information analysis on sample
size.

**Results.** [KEY CLAIM — spell it out:] **the sample size required to hold
consumer's risk at 5% is a function of lot age, storage temperature and seed
moisture, and under cool dry storage it does not fall with age** —
[UNVERIFIED: insert the fitted value; from simulated-parameter runs the required
sample exceeds the de facto 30,000-seed test across most of the storage space].
Tissue localisation enters twice, raising survival and lowering detectability,
so embryo-borne populations are simultaneously more persistent and harder to
find.

**Conclusions.** Lot age is a missing variable in seed health test design. We
give a revised sample-size nomogram, and we identify the assay — not the sample
size — as the binding constraint in the oldest lots.

*(Word count check: trim to 250. The current draft runs long; cut the Methods
move first.)*

---

## 1. Introduction — 4 paragraphs, ~900 words

### Paragraph 1 — the durations exist and they are extraordinary (~220 words)

*Job: establish that off-host survival on seed is long, real and important, with
the field's two citable numbers.*

Open with Block & Shepherd's genebank grow-out: **500 melon lots tested, 10
positive (2%); 125 watermelon lots, 10 positive (8%); seven of the ten melon
positives aged 35–40 years; the oldest watermelon positive 34 years**, all held
at **≤5 °C**, beating the previous watermelon record of **19 years**, with
typically **1–2 infected seedlings per positive lot from 50–70 seeds planted**
(Block & Shepherd 2008). Pair it with the one hard epidemiological threshold the
field has: **10⁴–10⁵ CFU per gram of carrot seed** for *Xanthomonas hortorum* pv.
*carotae* to establish populations and cause bacterial blight (Umesh et al.
1998) [UNVERIFIED: quoted *as cited in* the ISHI-Veg 2019 validation report; the
primary paper must be obtained before submission]. State the consequence
immediately: a threshold plus a decay curve yields a *time to risk*, which is a
decision variable; a duration alone is a description.

### Paragraph 2 — the kinetics are missing, and so is the reason (~250 words)

*Job: convert "nobody has done this" into a diagnosis of why, so the gap reads
as structural rather than as an oversight.*

Three forces keep the kinetics missing. **First, the endpoints are
incommensurable**: presence/absence grow-out, log CFU per gram, and qPCR copies
with or without viability gating are used interchangeably. **Second, the
viable-but-nonculturable state makes culture-based death dates upper bounds on
culturability rather than estimates of inoculum extinction** — VBNC
*Clavibacter michiganensis* subsp. *michiganensis* is recoverable from tomato
seed (Tancos et al. 2018 [UNVERIFIED: author attribution for *PLoS ONE*
13:e0196525 not confirmed]), and Block & Shepherd saw the phenomenon directly
when **dilution plating failed on 37- and 38-year-old melon lots while
immunostrips and grow-out both confirmed live bacteria**. **Third, nobody has
imported the predictive-microbiology toolkit that solved exactly this problem in
food science**: GInaFiT fits ten survival-curve shapes (Geeraerd et al. 2005)
and the R package `bioinactivation` implements Bigelow, Arrhenius, Geeraerd,
Metselaar, Weibull–Mafart and Weibull–Peleg primaries with isothermal, dynamic
and MCMC interfaces (Garre et al.) — and no plant-pathology application could be
located [UNVERIFIED: based on ~19 web operations, not a systematic Scopus/WoS
query; run the query in the README before this sentence goes to a referee].

The sharpest available framing: **human-pathogen survival in soil has been
meta-analysed repeatedly and parameterised for quantitative microbial risk
assessment, while the plant-pathogen equivalent has never been attempted.**

### Paragraph 3 — localisation is the variable that controls everything (~200 words)

*Job: justify the compartment × time factorial, and set up why detection and
survival cannot be modelled separately.*

Localisation simultaneously controls survival, disinfection efficacy and test
sensitivity. **Embryo localisation enhances *A. citrulli* survival in watermelon
seed** (Dutta et al. 2016, `10.1094/PHYTO-09-15-0232-R`) and **separately reduces
detection efficiency in seed health testing** (Dutta et al.) [UNVERIFIED: both
title claims are verifiable from indexing; the internal numbers were not
retrievable]. In bean, *Xanthomonas citri* pv. *fuscans* enters through the
**funiculus vasculature, the micropyle and the testa**, sitting in the
**micropyle cavity and the tracheid bar below the hilum at 17 days
post-anthesis**, in **testa parenchyma and cotyledons at 40 days** in
symptomatic seed, and on **radicle surfaces at 3 days** and **trichome bases of
plumules at 6 days** in seedlings (Darrasse et al. 2018). Because Xcf reaches
the embryo through vasculature and the micropyle, **surface disinfection cannot
clear it** — which mechanistically explains the persistent failure of seed
treatments and is the argument for compartment-explicit modelling.

### Paragraph 4 — what this paper does (~230 words)

*Job: state the contribution, the two arms and the deliverable, in that order.*

ISTA method 7-034 states that the final sample size depends on "the tolerance
standard and the detection limit", specifies a **minimum of 400 seeds**, a
maximum of **20 seeds per 90 mm plate**, incubation for **5 days at 25 ± 2 °C**
in darkness, subculture of **at least six suspect colonies per subsample** and
confirmation by TaqMan qPCR with an internal control — and **gives no numeric
tolerance value and makes no zero-tolerance statement** (ISTA Rules 2026, method
7-034; verified by reading the PDF). That is a standards body writing an open
invitation. Current practice relies on the binomial arithmetic
*n* = ln(1−C)/ln(1−p), which at p = 0.001 and C = 0.95 returns **n ≈ 2,995** (the
"3,000 seeds for ~95% detection at 0.1% prevalence" figure) and at p = 0.0001
returns **n ≈ 29,956**, which is why 30,000-seed tests are the de facto standard
for *Clavibacter* and *Xanthomonas* in vegetable seed.

We (i) fit the primary-model family to seed survival data with censoring handled
explicitly, (ii) couple the fitted decline to detection probability, sample size
and lot tolerance through a beta-binomial and group-testing layer parameterised
from published ring-test data, (iii) report an expected-value-of-information
analysis on sample size — unusual in plant pathology — and (iv) deliver a
revised sample-size nomogram as a function of lot age.

---

## 2. Materials and Methods — ~2,200 words

### 2.1 Literature extraction and the harmonised survival dataset (~350 words)

Search, screening and PRISMA 2020 flow. Extraction to the schema in
`data/extraction/CODEBOOK.md`: study, DOI, pathogen, host, lot, storage
temperature, seed moisture, RH, tissue compartment, assay, time, response type
and value, detection limit, censoring, replication, seeds tested, extraction
method and verification status. **Double extraction with reconciliation**;
figure values digitised twice with independent axis calibration and re-digitised
if the readings differ by more than 0.15 log₁₀.

State plainly: [UNVERIFIED: the number of extractable time-resolved series. If
fewer than ~8, the fits are presented as illustrative priors for the risk model,
not as a meta-analysis — declare this at the outset rather than discovering it
in review.] Deposit the curated dataset on Zenodo: **no open repository of
phytobacterial survival time-series exists**, so the dataset is itself a
citable output and may outlast the paper.

### 2.2 Primary inactivation models and censoring (~400 words)

Six primaries fitted per series: log-linear, log-linear with tail,
Weibull–Mafart, Weibull–Peleg, biphasic and Geeraerd, using `bioinactivation`
where available with Levenberg–Marquardt (`minpack.lm::nlsLM`) and bounded
`optim` fallbacks. Selection by **AICc** (primary; corrects for the small *n* of
destructive-sampling designs) with **BIC** reported alongside because it is more
conservative about the extra parameters in the biphasic and Geeraerd forms.

**Expect log-linear-with-tail or biphasic to win on mechanistic grounds, not
merely as empirical fits**, because a two-compartment culturable ↔ VBNC
structure is what the VBNC evidence implies. Fit an explicit two-compartment ODE
alongside the empirical primaries; that is the more defensible route and is what
distinguishes this from a curve-fitting exercise.

Censoring: non-detections are left-censored at the detection limit, not zeros;
"still positive when observation stopped" is right-censored; destructive
sampling gives interval censoring between the last positive and first negative
occasion, handled with `survival::Surv(type = "interval2")` and parametric AFT
fits (Weibull, Gompertz, generalised gamma) in `flexsurv`. **Discarding
non-detections biases every fitted rate towards slow decay.** The interval-
censored time-to-crossing fit is reported as a model-free robustness check.

Mixed-effects extension with random effects for study and lot on log₁₀(δ) via
`nlme::nlme`, and the censoring-aware version via `brms` with `cens()`, so
**between-study variance in decay rate becomes an estimand rather than noise**.

### 2.3 Secondary models in temperature and water activity (~300 words)

Bigelow (log-linear z-value in temperature and, in parallel, in seed moisture
content), Arrhenius, Ratkowsky square-root with a gamma-concept water-activity
term, and Bělehrádek. The four differ in their behaviour near the lower
temperature bound, which is where seed storage actually operates, so the
comparison is substantive. The Ratkowsky fit returns **a_w,min**, the water
activity below which inactivation effectively ceases — the headline number for
ultra-dry genebank storage, for which **no published value exists for any
phytobacterium on seed**.

### 2.4 Co-parameterisation with the Ellis–Roberts seed viability equation (~250 words)

The improved Ellis–Roberts viability equation, *v* = K_i − p/σ with
log₁₀σ = K_E − C_W·m − C_H·t − C_Q·t², is **log-linear in seed moisture content
and temperature and is therefore structurally a Bigelow-type secondary model**.
[This structural parallel is this paper's own argument, not a cited published
result — present it as such.] Fitting Ellis–Roberts to germination and the
inactivation family to pathogen load over the same storage matrix puts seed
longevity and pathogen longevity on one axis, and the result is expressed as
**years until the lot falls below 10⁴ CFU/g** versus **years until the lot falls
below commercial germination**. [UNVERIFIED: the K_E/C_W/C_H/C_Q species
constants, and the statutory minimum germination for the species.]

### 2.5 The risk-coupling model (~550 words)

Document the chain, with every equation (the implementation in
`scripts/03_risk_coupling_model.R` carries the same equations in comments):

1. **Decline** N(t | T, m, compartment) from §2.2–2.3.
2. **Per-seed infection probability** by single-hit exponential dose–response,
   r calibrated so that a lot at the epidemiological threshold carries the
   assumed threshold prevalence. The single-hit form is used over beta-Poisson
   because there is no seed-borne phytobacterial dose–response dataset from
   which to estimate the extra parameter.
3. **Beta-binomial lot prevalence with clustering**, ρ the intraclass
   correlation, P(X=0) = B(α, β+n)/B(α, β). Infection is aggregated by umbel,
   pod or field block, so a beta-binomial lot model is the minimum realistic
   representation and **inflates required sample size relative to the
   hypergeometric assumption**. [UNVERIFIED: ρ = 0.15 is assumed; Temple & du
   Toit `10.1094/PDIS-12-19-2674-RE` characterised within-lot Xhc population
   distribution and would pin it down, but was not retrievable. Sensitivity-
   analysed over 0–0.4.]
4. **Group testing**: m pools of k seeds, P(pool+) = q_k·Se_eff + (1−q_k)(1−Sp),
   P(detect) = 1 − [1 − P(pool+)]^m. Se_eff carries a sub-linear dilution
   correction in pool size and a tissue-localisation detectability multiplier.
   Se, Sp and the **between-laboratory SD** come from the ISHI-Veg 2019 ring
   test: **11 laboratories across 5 countries, 50 coded DNA samples (23 Xhc,
   6 other *Xanthomonas*, 21 look-alikes), positive call at Cq ≤ 32, internal
   control ≥ 3.3 Cq below NTC, repeatability duplicate ΔCq < 3 with most under
   1, and 2 of 650 samples (0.3%) invalid for lack of an internal amplification
   control** (verified from the open report). [UNVERIFIED: the per-sample Se and
   Sp values themselves — tabulate the per-laboratory results.]
5. **Consumer's risk**: P(a lot above threshold passes). **Producer's risk**
   reported alongside, because any recommendation to raise n has a cost.
6. **The inverse**, n(age), by bisection, with `Inf` reported honestly when the
   target is unachievable at any n — which says the **assay**, not the sample
   size, is binding.
7. **EVPI on sample size**, reported as a function of the cost ratio rather than
   as a currency figure.

Global sensitivity analysis: Morris screening first, then Sobol variance
decomposition (`sensitivity`, `multisensi`, `SALib`).

Benchmark all performance characteristics against **EPPO PM 7/98** so the model
speaks the regulators' language. [UNVERIFIED: the current revision of PM 7/98 —
the retrievable Accredia copy is the 2014-era second edition.]

### 2.6 Storage factorial (Arm B) (~350 words)

Seed moisture content (5, 8, 11, 14% fresh weight, equilibrated over saturated
salt solutions giving known equilibrium RH) × storage temperature (−20, 5, 15,
25, 35 °C) × tissue compartment (seed coat/testa, perisperm-endosperm, embryo) ×
≥9 log-spaced destructive samplings to 24–36 months, in sealed laminated-foil
packets. Log spacing because **the practical power lever in inactivation
experiments is the number and spacing of sampling times, not replicates per
time**. Pathosystems: *A. citrulli* in watermelon and *X. citri* pv. *fuscans*
in bean, both with established GFP tooling and localisation baselines.

**Culture, viability-PCR (two-round PMAxx, because single-round treatment is
documented as incompletely suppressing dead-cell signal) and grow-out
transmission measured on the same seed subsamples**, with germination in
parallel. The scoping pass found no study doing all three on the same
subsamples across a storage time series; that is the specific untested
combination, and it tests whether **storage age is an effect modifier on test
agreement**.

Power by simulation from the fitted model (`simr` for the mixed-model case, plus
a bespoke censored simulation), not from closed-form formulae, because the
response is censored and non-linear.

---

## 3. Results — ~2,200 words

### 3.1 The extracted evidence base (~300 words)

Report the PRISMA counts, the distribution of extractable series by pathogen and
assay, and — honestly — the sparsity. Table 1: extracted series with
verification status. State how many rows are `UNVERIFIED_PAYWALLED` and exclude
them in a sensitivity analysis.

### 3.2 First fitted decay parameters for a seed-borne phytobacterium (~500 words)

Winning model by AICc per series; δ and p (or D and N_res); between-study and
between-lot SD on log₁₀(δ). The agronomic transforms are the deliverable, not the
parameters: time to 4-log reduction, time to the detection limit, and **time to
the 10⁴ CFU/g threshold in years**. Report the interval-censored time-to-crossing
fit as the model-free check.

[UNVERIFIED: every value in this section until extraction is complete. The
pipeline currently runs on simulated data and labels its output `SIMULATED`.]

### 3.3 Temperature and water-activity dependence (~300 words)

Secondary model comparison, z_T, z_m, E_a, T_min and **a_w,min**. Emphasise
a_w,min: it is the parameter that says whether ultra-dry storage is a control
measure or merely a preservation measure for the pathogen as well as the seed.

### 3.4 The risk surface (~500 words)

Consumer's risk against lot age by sample size and pool size; the ρ sensitivity;
the fraction of the storage space in which the de facto 30,000-seed test is
inadequate. Report producer's risk in the same breath.

The non-obvious result to foreground: **coupling makes age ambiguous**. A lot
ages into lower load, so it may cease to exceed the threshold — but under cool
dry storage it does not, and the resistant tail puts a floor under the decline
that no amount of ageing crosses.

### 3.5 Required sample size as a function of lot age (~400 words)

The nomogram. Where required n exceeds the ISTA-permitted working sample, say so
and say what it means: the recommendation is not implementable and the assay
must improve. Where required n is `Inf`, name the binding constraint.

### 3.6 Expected value of information (~200 words)

EVPI by lot age and by cost ratio. The practical reading: at which lot ages is
it worth paying for a larger sample, and at which is the money better spent on a
more sensitive assay.

---

## 4. Discussion — ~1,600 words

1. **What changes in practice.** A sampling plan that ignores lot age is
   mis-specified. Offer the nomogram, and offer the honest caveat that it rests
   on assumed parameters until Arm B reports.
2. **Why the field had durations and no kinetics**, and why the fix is cheap:
   the toolkit is free and mature, and the adjacent food-safety field has
   already proved the whole workflow from decay rate to risk assessment.
3. **The three-way inoculum partition is no longer optional at this level** —
   culturable, viable-non-culturable, relic DNA. A persistence study reporting
   qPCR copies alone will not clear review, and the partition is itself a
   publishable framing.
4. **Localisation as a confounder in seed health testing** has been shown for
   one pathogen only. Generalising "detectable fraction by tissue compartment"
   across pathosystems is the next well-defined gap.
5. **Standards translation.** Frame against ISTA validated-method structure and
   EPPO PM 7/98 performance characteristics; a regulator-facing output (a
   revised sample-size recommendation as a function of lot age) converts a
   modelling paper into one with phytosanitary-policy relevance.
6. **Limitations, stated at the outset rather than conceded in review.** The
   threshold is a secondary citation. ρ is assumed. The z-values are borrowed by
   analogy. The gap claim rests on a non-systematic search. Heterogeneity across
   any extracted corpus will be large, so this is an evidence map with
   exploratory fitting, not a precision meta-analysis.
7. **Next steps**: Arm B; replicating the genebank retrospective across
   pathogens and genebanks (Block & Shepherd used 625 lots for one pathogen; the
   design is replicable); a bacterial seed-health survey of farmer-saved lots,
   where the regional literature is almost entirely fungal.

---

## 5. Data availability

All code at [repository URL]; archived at Zenodo [DOI on acceptance]. The
curated extraction dataset is deposited as a versioned Zenodo record. Arm A
reproduces end to end from public sources with `notebooks/colab_seed_risk_model.ipynb`.
Public sources and their checksums are listed in `data/raw/_manifest.tsv`.
No new sequence data. [If Arm B sequence data are generated: ENA/SRA accessions
here.]

## 6. Author contributions, funding, conflicts

[To complete. Declare any seed-industry funding explicitly — this paper makes a
recommendation that changes testing costs.]

---

## References — starter list, author–date, to be converted to the target
## journal's style

> Entries marked **[VERIFY]** have their title, venue and identifier confirmed
> from indexing, but their numeric content was not read in the scoping pass.

- Block, C. C. & Shepherd, L. M. (2008). *Long-term survival and seed
  transmission of* Acidovorax avenae *subsp.* citrulli *in melon and watermelon
  seed.* Plant Health Progress.
  https://www.plantmanagementnetwork.org/pub/php/brief/2008/melon/
  (open; the source of the 10/500, 10/125 and >35-year figures)
- Chen, N. W. G., Jacques, M.-A. et al. (2021). *Common bacterial blight of
  bean: a model of seed transmission and pathological convergence.* Molecular
  Plant Pathology. doi:10.1111/mpp.13067 **[VERIFY]**
- Darrasse, A. et al. (2018). *Niches and routes of transmission of* Xanthomonas
  citri *pv.* fuscans *to bean seeds.* Plant and Soil.
  doi:10.1007/s11104-017-3329-3
- Darrasse, A. et al. *A stage-dependent seed defense response to explain
  efficient seed transmission of* Xanthomonas citri *pv.* fuscans *to common
  bean.* Plant, Cell & Environment. doi:10.1111/pce.15037
  **[VERIFY — the publication year listed in the source index (2026) could not
  be confirmed against the journal record]**
- Dutta, B. (2011). *Localization of* Acidovorax citrulli *in watermelon seed.*
  PhD dissertation, University of Georgia. **[VERIFY — expected to hold the
  per-tissue CFU values; fetch failed]**
- Dutta, B., Avci, U., Hahn, M. G. & Walcott, R. R. (2016). *Embryo localization
  enhances the survival of* Acidovorax citrulli *in watermelon seeds.*
  Phytopathology. doi:10.1094/PHYTO-09-15-0232-R **[VERIFY]**
- Dutta, B. et al. *Location of* Acidovorax citrulli *in watermelon seeds affects
  efficiency of pathogen detection by seed health testing.* **[VERIFY]**
- Ellis, R. H. & Roberts, E. H. (1980). *Improved equations for the prediction of
  seed longevity.* Annals of Botany. **[VERIFY — cited from general knowledge;
  confirm volume and pages]**
- EPPO (2014). *PM 7/98 (2) Specific requirements for laboratories preparing
  accreditation for a plant pest diagnostic activity.* EPPO Bulletin.
  **[VERIFY the current revision — the retrievable copy is the second edition]**
- EPPO. *Diagnostic Database, inventory of validation data.*
  https://dc.eppo.int/validation_data/validationlist
- EPPO. *Global Database datasheet,* Clavibacter michiganensis.
  https://gd.eppo.int/taxon/CORBMI/datasheet
- Garre, A., Fernandez, P. S. & Egea, J. A. *bioinactivation: Simulation of
  Dynamic Microbial Inactivation.* R package.
  https://cran.r-project.org/package=bioinactivation **[VERIFY the current CRAN
  status and version — the package has been archived and reinstated in the past]**
- Geeraerd, A. H., Valdramidis, V. P. & Van Impe, J. F. (2005). *GInaFiT, a
  freeware tool to assess non-log-linear microbial survivor curves.*
  International Journal of Food Microbiology 102, 95–105.
- ISHI-Veg / International Seed Federation (2019). *Validation report: detection
  of* Xanthomonas hortorum *pv.* carotae *on carrot seed by TaqMan PCR.*
  https://worldseed.org/wp-content/uploads/2022/06/2019_Validation_Report_Carrot_Xhc_TaqMan_W.pdf
- ISHI-Veg / International Seed Federation (2021). *Comparative test report:
  carrot* Xhc *dilution plating vs qPCR.*
  https://worldseed.org/wp-content/uploads/2021/12/Comparative-Test-Report_Carrot_Xhc_Dilution-plating_qPCR_August_2021.pdf
- ISTA (2026). *International Rules for Seed Testing, Chapter 7, method 7-034.*
  https://www.seedtest.org/api/rm/Z4NVC3U53F7657F/ista-rules-2026-shmethods-7-034-final.pdf
- ISTA (2025). *International Rules for Seed Testing, method 7-020: detection of*
  Xanthomonas hortorum *pv.* carotae *in carrot seed.*
  https://www.seedtest.org/api/rm/52NU5G8Q82K98WX/ista-rules-2025-shmethods-7-020-final.pdf
- ISTA (2025). *International Rules for Seed Testing, Chapter 2: Sampling.*
  https://seedtest.org/api/rm/97C62HX4T55R346/ista-rules-2025-02-sampling-web.pdf
- Kuan, T.-L. (1999). *Sampling in seed health testing.* Phytopathology 89(11),
  1084. **[VERIFY — the canonical statistical treatment; PDF not read]**
- Schuster, M. L. & Coyne, D. P. (1974). *Survival mechanisms of phytopathogenic
  bacteria.* Annual Review of Phytopathology 12, 199–221.
  doi:10.1146/annurev.py.12.090174.001215 **[VERIFY — almost certainly carries
  the per-species "years in seed" table; host was network-blocked]**
- Temple, T. N. & du Toit, L. J. (2020). *Distribution of* Xanthomonas hortorum
  *pv.* carotae *populations in naturally infested carrot seed lots.* Plant
  Disease. doi:10.1094/PDIS-12-19-2674-RE **[VERIFY — the within-lot
  heterogeneity numbers are the clustering parameter ρ; not retrievable]**
- Umesh, K. C. et al. (1998). [Carrot seed infestation threshold study.]
  **[UNVERIFIED: cited only as secondary in the ISHI-Veg report. Obtain the
  primary reference, which is load-bearing for the entire risk model.]**
- *Advances in seed health testing.* Seeds 5(1):15. https://www.mdpi.com/2674-1024/5/1/15
  (source of the "3,000 seeds / ~95% at 0.1% prevalence" figure and the stated
  gaps on non-culturable pathogens and skipped confirmatory validation)
- *Detection of* Clavibacter michiganensis *subsp.* michiganensis *in viable but
  nonculturable state from tomato seed using improved qPCR.* PLoS ONE 13(5),
  e0196525. doi:10.1371/journal.pone.0196525 **[VERIFY author list]**
- *Quantification of viable cells of* Pseudomonas syringae *pv.* tomato *in
  tomato seed using propidium monoazide and a real-time PCR assay.* Plant
  Disease. doi:10.1094/PDIS-11-19-2397-RE **[VERIFY]**
- *A long-amplicon viability-qPCR test for quantifying living pathogens that
  cause bacterial spot in tomato seed.* Plant Disease.
  doi:10.1094/PDIS-11-21-2509-RE **[VERIFY]**
- *Two-round treatment with propidium monoazide...* PMC9082804. (the basis for
  specifying two PMAxx rounds) **[VERIFY full citation]**
