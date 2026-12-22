# CODEBOOK — literature extraction schema for seed-borne phytobacterial survival data

Companion to `extraction_template.csv`. One row = **one observation**: one
pathogen × one seed lot × one storage condition × one tissue compartment ×
one assay × one time point. A study contributing a six-point survival curve
measured by two assays contributes twelve rows.

This schema is the operational form of the "minimum-information reporting
checklist for phytobacterial survival experiments" that the scoping report
identified as missing from the field. Extract to it even when the source study
is poorer than the schema — the empty cells are themselves the finding.

## Why extraction is needed at all

The field has fifty years of durations and zero kinetics. No published study
reports a fitted decay parameter (D-value, half-life, Weibull δ/p,
time-to-extinction) for any phytopathogenic bacterium on or in seed. The
flagship longevity result — *Acidovorax citrulli* surviving >35 years on dried
cucurbit seed — reports presence/absence only. This file turns scattered
durations into a common currency so that script `02_fit_survival_models.R` can
fit a curve to them.

**Carry the absence forward honestly.** If an extraction run yields fewer than
~8 time-resolved series, say so in the manuscript and present the fits as
illustrative priors for Arm A rather than as a meta-analysis.

## Double extraction and reconciliation

Every study is extracted independently by two people. Disagreements are
reconciled against the source, and the reconciliation is logged in `notes`.
Figure-digitised values are extracted twice with the axis calibration redone
from scratch each time; if the two readings differ by more than 0.15 log10
units, re-digitise.

## Field definitions

| Field | Type | Allowed values / format | Notes |
|---|---|---|---|
| `study_id` | string | `AUTHORYEAR_TAG`, uppercase, no spaces | Unique per row-group. Append a tag when one study contributes several arms (e.g. `BLOCK2008_MELON`, `BLOCK2008_WMELON`). This is the random-effect grouping variable in the mixed model. |
| `doi` | string | bare DOI, no `https://doi.org/` prefix; `NA` if none issued | Items without a DOI (e.g. the Plant Health Progress brief, ISHI-Veg reports, theses) take `NA` and are identified by URL in `notes`. |
| `pathogen` | string | Binomial + pathovar, current nomenclature | e.g. `Xanthomonas hortorum pv. carotae`. Record the name **as published** in `notes` when it differs (`X. campestris pv. carotae`, `X. axonopodis pv. phaseoli`). Nomenclature drift is the single commonest de-duplication failure in this literature. |
| `host` | string | Binomial | `Daucus carota`, `Citrullus lanatus`, `Phaseolus vulgaris`. |
| `seed_lot_id` | string | free text, unique within study | Lots are the clustering unit below study. Use `*_pooled` when the source reports only a pooled result, and never treat a pooled row as if it were a lot. |
| `storage_temp_C` | numeric | °C | Record the nominal set point. Put measured mean ± SD in `notes` if given. `NA` for ambient/unreported — do **not** guess 20 °C. |
| `seed_moisture_pct` | numeric | % fresh weight basis | If the source reports dry-weight basis, convert and flag the conversion in `notes`. If only "dried" is stated, use `NA`; the model treats this as missing, not as a value. |
| `RH_pct` | numeric | % equilibrium relative humidity | Where the source used saturated salt solutions, record the nominal eRH of the salt at the stated temperature and name the salt in `notes`. `RH_pct` and `seed_moisture_pct` are **not** interchangeable: both are recorded because the sorption isotherm is species-specific. |
| `tissue_compartment` | factor | `whole_seed`, `seed_coat_testa`, `perisperm_endosperm`, `embryo`, `funiculus`, `micropyle`, `seed_surface_wash`, `NA` | Localisation independently alters both survival and detectability, so it must never be collapsed. `seed_surface_wash` ≠ `seed_coat_testa`: a wash recovers only externally accessible cells. |
| `assay` | factor | `culture`, `BIO-PCR`, `qPCR`, `viability-PCR`, `ddPCR`, `viability-ddPCR`, `immunostrip`, `grow-out` | The endpoints are **not** interchangeable. `assay` enters the model as a fixed effect, never as a nuisance to be averaged over. `viability-PCR` covers PMA/PMAxx-qPCR and long-amplicon v-qPCR; state which in `notes`. |
| `time_days` | numeric | days since the stated t₀ | Define t₀ in `notes` (harvest, start of storage, date of accession). Convert months×30.44 and years×365.25 and say so. For genebank retrospectives this is lot age, which is *not* the same as controlled storage duration — flag it. |
| `response_type` | factor | `log10_cfu_per_g`, `log10_cfu_per_seed`, `cfu_per_g`, `log10_copies_per_g`, `prop_seeds_positive`, `prop_lots_positive`, `prop_seedlings_infected`, `binary_detected`, `threshold_cfu_per_g`, `invalid_rate` | Mixing these is the field's core incommensurability problem. Keep the native scale; script 02 harmonises. |
| `response_value` | numeric | on the scale named by `response_type` | Leave blank when the source gives only a qualitative statement; the row still carries information through `censoring`. |
| `detection_limit` | numeric | same units as `response_value`, except for qPCR rows where it may be a Cq cut-off (state which in `notes`) | Required whenever `censoring` is not `none`. If the source does not state an LOD, record `NA` and set `censoring` to `none` — do **not** invent a limit. |
| `censoring` | factor | `none`, `left`, `right`, `interval` | `left` = below the detection limit at this time ("not detected"). `right` = still above the limit when observation stopped. `interval` = known to lie between the last positive and the first negative sampling occasion; put the bracketing times in `notes`. Discarding non-detections instead of censoring them is the single most damaging analytic error available here and biases every fitted rate towards slow decay. |
| `n_replicates` | integer | biological replicates behind this value | Independent seed subsamples, not technical PCR duplicates. Technical replication goes in `notes`. |
| `n_seeds_tested` | integer | seeds in the subsample | Drives the binomial variance on proportion responses and is required for the group-testing layer in script 03. |
| `extraction_method` | factor | `text`, `table`, `figure-digitised` | `figure-digitised` rows carry an extra uncertainty component and are down-weighted in a sensitivity analysis. Name the tool and the figure number in `notes`. |
| `verification_status` | factor | `VERIFIED_FROM_OPEN_SOURCE`, `VERIFIED_FROM_PAYWALLED_PDF`, `SECONDARY_CITATION_UNVERIFIED`, `UNVERIFIED_PAYWALLED`, `PREPRINT_NOT_PEER_REVIEWED`, `INCONSISTENT_IN_SOURCE` | Mandatory. Any row not `VERIFIED_*` must appear in the manuscript flagged `[UNVERIFIED: ...]` and must be excluded in a sensitivity analysis. |
| `notes` | string | free text, quoted | Everything that does not fit above: nomenclature as published, inoculation method (natural infestation vs artificial — artificial inoculum doses are usually unrealistically high and bias persistence estimates optimistic), packaging, seed treatment history, and every judgement call made during extraction. |

## Verification-status conventions, with worked examples

- `VERIFIED_FROM_OPEN_SOURCE` — the number was read directly from a freely
  retrievable source. The Block & Shepherd rows and the ISHI-Veg ring-test row
  qualify.
- `SECONDARY_CITATION_UNVERIFIED` — the number is quoted by a source we read,
  from a primary source we did not. The 10⁴–10⁵ CFU/g carrot threshold is
  Umesh et al. 1998 **as cited in** the ISHI-Veg report; the primary paper was
  not obtained. It is load-bearing for the whole risk model, so it must be
  obtained before submission.
- `UNVERIFIED_PAYWALLED` — the study exists and its title claim is verifiable
  from indexing, but the numbers were not retrievable. `DUTTA2016_EMBRYO` is
  the example: the embryo-localisation-enhances-survival claim is sound, the
  per-compartment CFU values are not in hand. Rows like this are placeholders
  with a blank `response_value` and must not be fitted.
- `INCONSISTENT_IN_SOURCE` — the source contradicts itself (text vs table).
  Record both values in `notes` and do not average them.

## Known high-priority targets not yet extracted

Carried from the research notes as the extraction work queue:

- Schuster & Coyne (1974) *Annual Review of Phytopathology* — almost certainly
  carries the per-species "years in seed" table; host was network-blocked.
- Dutta (2011) PhD thesis, University of Georgia — expected to hold the
  per-tissue CFU values for *A. citrulli* in watermelon seed.
- Temple & du Toit, *Plant Disease* `10.1094/PDIS-12-19-2674-RE` — within-lot
  Xhc population distribution; the heterogeneity numbers parameterise the
  beta-binomial clustering term in script 03 and are currently assumed.
- Thri Murty & Devadath (1984), *J. Phytopathology* — *X. oryzae* in rice seed.
- "Survival and viability of *Xanthomonas axonopodis* pv. *phaseoli* associated
  with bean seeds stored under controlled conditions" — durations unverified.
- Darrasse et al. (2018) *Plant and Soil* `10.1007/s11104-017-3329-3` —
  localisation; compartments confirmed, counts not.

No numbers at all were located in the scoping pass for *Pantoea stewartii*,
*Burkholderia glumae*, *Curtobacterium flaccumfaciens* pv. *flaccumfaciens*,
*X. oryzae* pv. *oryzicola*, *Clavibacter nebraskensis* or *P. syringae* pv.
*tomato*. Absence of rows for these is a result, not an oversight.

## Validation rules enforced by `scripts/02_fit_survival_models.R`

1. `censoring != "none"` requires a non-missing `detection_limit`.
2. `response_type` beginning `prop_` requires `n_seeds_tested`.
3. `time_days >= 0`; `seed_moisture_pct` in (0, 60]; `RH_pct` in (0, 100].
4. `verification_status` must be one of the allowed levels.
5. A `study_id` contributing a single time point cannot support a decay fit and
   is routed to the descriptive table instead, with a warning.
