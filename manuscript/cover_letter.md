# Cover letter

> **Note, 29 December 2026.** The submission-ready letter for the chosen
> venue is `cover_letter_food_security.md`. This file is kept as the
> working record of the venue comparison and its variants; the Phytopathology
> variant in particular must not be used, for the reason stated under it.


> **Before sending:** fill every `[...]`. Confirm the journal's preferred
> salutation and whether a cover letter is uploaded as a file or pasted into a
> submission field. Keep the letter to one page — editors skim.
>
> **Journal-specific variants are at the bottom of this file.** Use the one that
> matches the venue; they differ in which of the two contributions leads.

---

[Date]

[Editor-in-Chief name]
*[Journal name]*

Dear [Editor],

I submit for consideration as a [Research article / Research
paper / Standards and diagnostics article] the manuscript **"Longevity of
seed-borne phytopathogenic bacteria: seed moisture, storage environment, tissue
localisation and implications for seed health testing."**

Seed-borne phytopathogenic bacteria survive for decades on dried seed —
*Acidovorax citrulli* has been recovered from cucurbit germplasm held at ≤5 °C
for more than 35 years — yet, to the best of our knowledge, **no published study
reports a fitted decay parameter for any phytopathogenic bacterium on or in
seed**, and none couples that decay to the design of the seed health test that
is supposed to catch it. The field has fifty years of durations and no kinetics.
ISTA's own validated method text states that the final sample size depends on
"the tolerance standard and the detection limit", and then supplies neither the
tolerance nor the coupling function.

This manuscript supplies the coupling function. I fit the predictive-
microbiology primary-model family to seed-storage survival with explicit
censoring at the detection limit, add a Bigelow-type secondary model in storage
temperature and seed moisture content, and chain the fitted decline to a
beta-binomial lot-prevalence model with within-lot clustering and a group-testing
detection layer parameterised from published ISHI-Veg inter-laboratory ring-test
performance. The output is a **revised seed-health sample-size nomogram as a
function of lot age, storage temperature and seed moisture**, together with an
expected-value-of-information analysis on sample size — a decision-analytic tool
we believe to be unused in plant pathology to date.

Three features may interest your reviewers in particular. First, the model
reproduces the classical binomial arithmetic currently in use as a limiting
case, so the departure from current practice is attributable rather than
assumed. Second, tissue localisation enters the model twice — raising survival
and lowering detectability — which quantifies, for the first time as far as we
can establish, why embryo-borne populations are simultaneously more persistent
and harder to find. Third, where the target risk cannot be met at **any** sample
size we report that honestly rather than printing a large number: in the oldest
lots the binding constraint is the assay, not the sample.

We have been explicit about what rests on measurement and what rests on
assumption. Parameters are tagged by provenance in the code and in the
manuscript, the clustering parameter and the epidemiological threshold are
flagged as unverified secondary citations with sensitivity analyses reported,
and the claim that no kinetic model exists is stated with the search on which it
rests. We would rather a referee audit those flags than find them.

All analysis code and the curated extraction dataset are openly available at
[repository URL], and the public-data arm reproduces end to end on a free Google
Colab runtime from a single notebook, with no laboratory data and no restricted
files.

The manuscript is original, is not under consideration elsewhere, and all
authors have approved the submission. We declare [no competing interests /
the following: ...]. We suggest as potential reviewers [name, affiliation,
expertise] and [name, affiliation, expertise], and request that [name] be
excluded for [reason], if your policy permits.

Thank you for considering this work.

Yours sincerely,

[Corresponding author name]
[Affiliation]
[Email] · ORCID [....]
on behalf of all authors

---

## Variant A — *Plant Disease* (the strongest realistic target)

Lead with the practice change and the regulator audience. Replace paragraph 3's
opening with:

> This manuscript is written for the readership that has to act on it. The
> deliverable is a sample-size recommendation that can be read off a nomogram by
> a seed-testing laboratory, benchmarked against ISTA validated-method structure
> and EPPO PM 7/98 performance characteristics. *Plant Disease* has published
> both the PMA-qPCR and long-amplicon viability-qPCR seed papers this work
> builds on, and the *Xanthomonas hortorum* pv. *carotae* seed-lot population
> distribution study on which the clustering parameter depends, so the
> methodological lineage of the paper sits in your pages.

## Variant A2 — *Food Security* (Springer) — **primary route**

This is the variant to use. *Food Security* takes the seed-health-testing
argument without requiring a laboratory arm, which is the arm this manuscript
does not have. Lead with the policy consequence and keep the kinetics as
machinery:

> Seed lots are tested to a sampling plan that treats a lot as a fixed object.
> It is not one: the pathogen population on stored seed declines, the decline
> depends on storage temperature and seed moisture, and the sample size needed
> to hold a buyer's risk at a stated level therefore depends on how old the lot
> is. No published study reports a decay parameter for any phytopathogenic
> bacterium ageing on seed, so no sampling plan in use can account for this. I
> supply the coupling function that would, derive the estimator and its
> identifiability limits, and show with a value-of-information analysis which
> single parameter is worth measuring first. The consequence is a food-security
> consequence: a mis-specified seed-health test moves pathogens between
> countries in certified lots.

State plainly, in the letter as in the paper, that the reported quantities are
generated from tabulated parameters rather than measured, and that the
contribution offered is the structure and its estimators. An editor who learns
that from the manuscript rather than the letter will reject it for the
concealment and not for the gap.

## Variant B — *Phytopathology*

> **Do not use this variant as written.** It claims the first inactivation-kinetic
> parameters reported for a seed-borne phytopathogenic bacterium. No such
> parameters have been measured: Arm A located none in the literature and the
> quantities in the manuscript are generated from tabulated priors. The claim
> only becomes true once the storage experiment has run. Until then this
> variant would misrepresent the work to an editor.

Lead with the kinetics and the localisation mechanism rather than the sampling
recommendation:

> The primary contribution is quantitative: the first inactivation-kinetic
> parameters reported for a seed-borne phytopathogenic bacterium, with a
> two-compartment culturable/viable-non-culturable structure fitted explicitly
> rather than inferred, and a secondary model that returns the water activity
> below which inactivation effectively ceases.

## Variant C — *EPPO Bulletin* (standards route; not a consolation prize)

Lead with the standards gap:

> EPPO PM 7/98 specifies the performance characteristics a diagnostic test must
> report, and ISTA's validated methods specify sampling, but neither supplies the
> function that connects a test's performance to the sample size a given lot
> requires. I supply it, express every parameter in PM 7/98 terms, and propose a
> lot-age-dependent sampling recommendation for consideration by the Panel on
> Diagnostics and Quality Assurance.

## Variant D — *Seed Science Research*

Lead with the co-parameterisation:

> The Ellis–Roberts seed viability equation is log-linear in seed moisture
> content and temperature and is therefore structurally a Bigelow-type secondary
> inactivation model. I exploit that parallel to put seed longevity and pathogen
> longevity on a single axis, and express the result as years until a lot falls
> below the epidemiological infection threshold versus years until it falls below
> commercial germination.
