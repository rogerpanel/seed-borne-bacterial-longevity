# Cover letter — *Food Security*

Obed Kohol Niambe
Institute of Environmental Engineering
Peoples' Friendship University of Russia (RUDN University)
Moscow 117198, Russian Federation
obedkohol@gmail.com

29 December 2026

To the Editor-in-Chief, *Food Security*

## Submission

I submit **"[TITLE AS ON THE TITLE PAGE]"** for consideration as a research
article.

## The problem

Seed lots are certified against a sampling plan that treats a lot as a fixed
object. It is not one. The pathogen population on stored seed declines, the
rate of decline depends on storage temperature and seed moisture, and the
sample size needed to hold a buyer's risk at a stated level therefore depends
on how old the lot is. Validated International Seed Testing Association methods
make the final sample size depend on a tolerance standard and a detection
limit, and supply neither the tolerance nor the function that couples them to
lot age.

A registry search of 1,202 records found **no fitted decay parameter — no
decimal reduction time, half-life, Weibull parameter or time to extinction —
for any phytopathogenic bacterium ageing on seed in storage**, and none
coupling such decay to the seed health test meant to detect it. The nearest
published kinetics come from thermal disinfection, at temperatures a stored lot
never sees. Meanwhile *Acidovorax citrulli* has been recovered from cucurbit
germplasm held below 5 °C for more than 35 years.

This is a food-security problem rather than a plant-pathology problem alone. A
mis-specified seed-health test moves pathogens between countries inside
certified lots, and the certificate is the instrument on which cross-border
trade in planting material rests.

## What the paper contributes

This is a **methods paper**, and I state that plainly here because an editor
who learns it from the manuscript rather than the letter would be right to
reject it for the concealment rather than for the gap.

It supplies the coupling function that a lot-age-aware sampling plan requires:
six predictive-microbiology primary models fitted to seed-storage survival
under censoring at the detection limit, with a secondary model in storage
temperature and seed moisture; the fitted decline chained to a single-hit
dose–response, a beta-binomial lot-prevalence model with within-lot clustering,
and a group-testing detection layer parameterised from published ring-test
performance. The chain yields consumer's risk and, by inversion, the sample
size required at a given lot age.

**Exercising the chain shows the required sample size rising with lot age under
cool dry storage rather than falling**, and tissue localisation raising survival
while lowering detectability. A sampling plan that ignores lot age is therefore
mis-specified, and the error has a direction the formula in current use cannot
represent — it under-samples exactly the old, well-stored lots that are most
likely to move in trade.

The reported quantities are **generated from tabulated parameters rather than
measured**, and the manuscript says so in the abstract, in every figure note
and in the provenance table, where each parameter carries its source. What is
offered is the structure, its estimators, the limits of what they identify, and
a value-of-information analysis showing which single parameter is worth
measuring first. The censoring discipline is part of the contribution: a
non-detect at the detection limit is data, not a zero and not a missing value,
and the two common mishandlings bias the fitted rate in opposite directions.

Arm A, the literature extraction, reproduces end to end from public sources in
a self-contained notebook.

## Compliance

- Research article; abstract 243 words; approximately 7,760 words of body text
  excluding abstract, keywords, references, figures and tables.
- Continuous line numbering throughout.
- Declarations section before the references, with every required item
  addressed and "Not applicable" where an item does not apply.
- All analysis code, the parameter-provenance table and the manuscript source
  are in a public repository, to be archived at Zenodo on acceptance.

## Declarations

The work is original, is not under consideration elsewhere, and has not been
published in whole or in part. I am the sole author. [CONFIRM: funding — state
explicitly, since this paper recommends a change to testing practice that
alters testing costs.] [CONFIRM: competing interests.] No human or animal
subjects were involved. No new sequence data and no measured seed-storage
survival data are reported. Generative artificial intelligence was used as
disclosed in the Declarations section.

## Suggested reviewers

Suggested on the basis of published work bearing directly on the claims; I have
no association with any of them.

1. **Ron Walcott** — *Acidovorax citrulli* seed transmission and seed-health
   testing, University of Georgia.
2. **Valérie Grimault** — seed health test method validation, GEVES /
   International Seed Testing Association.
3. **Matthieu Barret** — seed microbiota and seed-borne transmission, INRAE.
4. **Marcel Zwietering** — quantitative microbiological risk assessment and
   predictive-microbiology model selection, Wageningen University; suited to the
   inactivation-modelling and censoring aspects rather than the seed pathology.

A reviewer from quantitative risk assessment and one from seed-health testing
would between them cover the paper better than either field alone, since the
contribution is the junction between them.

Yours sincerely,

Obed Kohol Niambe
