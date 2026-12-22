# seed-borne-bacterial-longevity

*Lot age is a missing variable in seed health testing: a decay-coupled sampling
model for seed-borne phytopathogenic bacteria.*

Analysis code, manuscript source and submission packages for a paper on the
longevity of seed-borne phytopathogenic bacteria and what it implies for the
design of seed health tests.

## The claim

Across everything a structured search could retrieve, **no study reports a
fitted decay parameter — no D-value, half-life, Weibull δ/p or
time-to-extinction — for any phytopathogenic bacterium on or in seed.** Fifty
years of the literature reports durations, not kinetics. The flagship result
documents *Acidovorax citrulli* alive after more than 35 years on dried
cucurbit seed and reports no CFU count.

Meanwhile food-safety research has meta-analysed pathogen persistence, fitted
it with environmental covariates and wired the parameters into quantitative
risk assessment. The tooling is free and mature. **This paper imports that
toolkit into plant pathology and couples it to seed health test design. That is
the contribution.**

ISTA method 7-034 states that the final sample size depends on "the tolerance
standard and the detection limit", and supplies neither the tolerance nor the
coupling function. This paper supplies the coupling function.

> Before submission, run the database searches in Supplementary Methods S1 and
> confirm the absence. The claim is load-bearing and rests on a search pass
> that publishers' paywalls blocked repeatedly.

## What you get

```
scripts/        the analysis pipeline, numbered in run order
manuscript/     LaTeX source (Overleaf-ready) and the editorial material
data/           extraction schema, codebook, bench datasheet template
notebooks/      Arm A end to end in Python, on a free cloud runtime
dist/           built submission packages (below)
```

### Submission packages

Built by `bash scripts/06_build_packages.sh`:

| File | What it is |
|---|---|
| `dist/overleaf-seed-borne-bacterial-longevity.zip` | Full manuscript source. Upload to Overleaf as-is; set the compiler to pdfLaTeX. Includes the compiled PDF. |
| `dist/anonymous-review-seed-borne-bacterial-longevity.zip` | Double-anonymous version for peer review. |
| `dist/*-full.pdf`, `dist/*-anonymous.pdf` | The two compiled documents. |

There is **one source tree and one switch** (`\anonfalse` / `\anontrue` in
`main.tex`), so the two packages cannot drift apart in content. The build
script verifies the anonymisation instead of trusting it: it searches the
anonymous PDF for the author block, the repository URL and a non-empty PDF
metadata author field, and refuses to write the packages if any is present.

## Two severable arms

**Arm A needs no laboratory.** `scripts/03_risk_coupling_model.R` couples
pathogen decay to detection probability, pool size, seed-lot tolerance and
sample size, and returns the thing nobody has published: the probability that a
seed lot over the infection threshold passes its health test, as a function of
lot age, storage temperature and seed moisture — plus the sample size that
would fix it. Base R only, so it reproduces on a bare runtime. Every parameter
is reachable from ISTA methods, ISHI-Veg ring-test data and genebank grow-out
records.

**Arm B is the storage factorial** — moisture × temperature × tissue
compartment, with culture, viability-PCR and grow-out measured on the *same*
subsamples. No published study has done all three across a storage time series.
`scripts/04_storage_experiment_analysis.R` consumes it and runs today on a
design-faithful synthetic dataset, which is how the power analysis is computed.

## Running it

```bash
Rscript scripts/_session_info.R --install      # declared dependencies
bash    scripts/01_fetch_public_data.sh        # per-source failure isolation
Rscript scripts/02_fit_survival_models.R       # six primaries, censored
Rscript scripts/03_risk_coupling_model.R       # Arm A flagship
Rscript scripts/04_storage_experiment_analysis.R
Rscript scripts/05_export_latex_figure_data.R  # stage figure data into LaTeX
bash    scripts/06_build_packages.sh           # build both packages
```

Scripts 02–04 generate their own data from literature-anchored priors when real
data are absent, and stamp every output `SIMULATED`. You see the whole
pipeline's output immediately, and you cannot mistake it for a result.

Or open `notebooks/colab_seed_risk_model.ipynb` and Run All — it reproduces Arm
A end to end with nothing installed locally.

## Provenance discipline

Every parameter carries one of three tags, and the counts are printed at run
time and typeset in the manuscript:

- `[PUBLIC]` — read from a source we retrieved.
- `[PRIOR]` — assumed, with the reasoning stated, and sensitivity-analysed.
- `[UNVERIFIED]` — quoted from a secondary citation, or not confirmed at all.

Of the 17 parameters in the risk model, **1 is `[PUBLIC]`**. That ratio is
stated in the manuscript's main text rather than buried, because the structure
of the model is the contribution and is independent of it.

Outputs are additionally stamped `SIMULATED`, `PRIORS_ONLY` or `REAL`. The
manuscript's provisional-results banner is driven from that stamp by
`scripts/05_export_latex_figure_data.R` and **cannot be switched off by hand** —
it goes off only when every staged input is stamped `REAL`.

**Never delete an `[UNVERIFIED]` flag without reading the cited source.**
Replace it with the verified value and note where you read it. The flags mark
numbers a paywall blocked; deleting one silently converts a guess into a claim
in a document going to referees.

## Known open issues

- **`required_n` is NA at 15 °C / 8 % seed moisture**, because the lot drops
  below the infection threshold within ~2 years, so no sample size is required.
  The ρ-sensitivity analysis and Figure 4 therefore use 5 °C / 5 % moisture.
  This is not a bug; do not "fix" it.
- **No `renv.lock` is committed.** A lockfile generated without the packages
  installed pins nothing. Generate a real one on the machine that produces the
  submitted results.
- **`flexsurv`, `brms`, `lme4` and `bioinactivation` are optional.** Each has a
  documented fallback, and the scripts report which engine they used. The
  interval-censored arm and the Bayesian censored mixed model are skipped when
  their packages are absent.
- **The primary-model comparison does not select a model, and says so.** Only
  18 of 60 series have a confidence set of one at ΔAICc ≤ 2; 16 have two models
  tied to within 1e-6 because Weibull–Mafart and Weibull–Peleg are
  reparameterisations of one shape. The tally is reported as summed Akaike
  weights alongside counts of wins, and the two disagree sharply — log-linear
  wins the most series (20) and holds the fourth-largest share of the evidence
  (10.6 of 60). Do not reinstate a single-winner tally.
- **The resistant floor is not identified by these fits.** The confidence set
  is unanimous for a floor in 12 of 60 series, unanimous against one in 30, and
  mixed in 18. A floor and a heavy Weibull tail are indistinguishable above the
  detection limit, which is the only region with data. `resistant_fraction`
  stays tagged `[PRIOR]`; the viability-PCR arm, not more curve fitting, is
  what would resolve it.

### Fixed in the current revision

- **Model scoring was comparing engines, not models.** Which engine a model
  reached depended on whether it had a closed-form `formula` and which packages
  were installed, so Geeraerd was scored by L-BFGS-B in all 60 series while the
  rest went to `nlsLM` — and the `nls` engines treat a left-censored point as an
  exact value at the detection limit, which is the practice this paper argues
  against. Every model is now re-optimised and scored on one censored
  objective, seeded from whatever engine found the basin, with restarts until
  the optimiser stops improving. Geeraerd's weak showing is now a statement
  about the model rather than about its optimiser.
- **Censored values were assigned by recycling.**
  `design$logN[cens] <- design$detection_limit` assigned the whole column into
  the censored subset, so R recycled it and a censored row received an earlier
  row's limit. Harmless while the limit is one constant, silently wrong the
  moment it varies by assay or compartment — which the code downstream already
  allows for. Both sides are now subset.

## Target venue

Primary target is *Food Security* (RUDN White List category B, 80 points,
Springer, no Elsevier OA caution). See `JOURNAL_TARGETING.md` for the scored
alternatives and two traps — notably that *Phytopathology* is a 20-point
category G venue in this scheme despite its standing in the field.

## Licence

See `LICENSE`. The RUDN White List workbook is an internal institutional
document and is **not** redistributed here — only the extracted shortlist in
`data/rudn_journal_shortlist.csv`.
