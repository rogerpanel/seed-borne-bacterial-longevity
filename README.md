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

## Citations and the literature search

Every DOI-bearing entry in `manuscript/latex/refs.bib` was resolved against the
Crossref registry. All the works are real, but verification contradicted four
entries, and those errors were the kind that survive casual review:

| Entry | What was wrong | Now |
|---|---|---|
| `Tancos2018` | Authors were not the authors of that DOI | `Han2018` — Han, Jiang, Lv, Kan, Hao, Li & Luo (2018) |
| `TempleDuToit2020` | Authors were not the authors of that DOI | `Scott2020` — Scott & Dung (2020) |
| `Dutta2016` | Title and two authors belonged to a different paper | Corrected to the registered record |
| `Darrasse2018` | Year was the issue date, not the article | `Darrasse2017` |
| `Kuan1999` | Year wrong by fourteen years | `Kuan1985` |

Three entries that were cited nowhere have been given a role or removed, and
`Umesh1998` — which anchors the infection threshold and therefore every
sample-size number in the paper — is now a complete record rather than a
secondary mention.

Each entry declares how far verification went: `OPEN` (text or abstract read),
`REGISTERED` (record verified, contents not read), `SECONDARY` (known only
through a citation in another work). A claim resting on a `REGISTERED` entry is
a claim about a title, and the notes say so.

### The search behind the absence claims

The novelty claims used to rest on a search nobody had run. They now rest on
one that has: `scripts/01c_armA_literature_search.py`, executed 22 December
2026 — 44 queries against Crossref and PubMed, 1810 records, 1202 unique, 24
through the title screen. The queries, per-query yields, run date and screen
rules are written to `data/extraction/armA_search_log.json`, and every
exclusion carries the rule that caused it. Supplementary S1 reports the counts
and, more importantly, what the search does *not* cover: Scopus, Web of
Science, CABI, theses, extension bulletins, and the non-English and pre-1970
literature where long storage series are most likely to be hiding.

**The search found a near-miss, and it was chased as far as it goes.** Guan et
al. (2021, *Biosystems Engineering*) report fitted inactivation kinetics for
*Acidovorax citrulli* on watermelon seed, resolved by seed component and water
activity — very close to the quantity this framework says nobody has measured.

It could not be read. No abstract is deposited with Crossref, OpenAlex or
Semantic Scholar; no open copy exists; ScienceDirect returns HTTP 403 to
automated clients. So the distinction rests on three converging lines of
circumstantial evidence rather than on the text:

1. The title names *thermal* inactivation.
2. The same authors' follow-up develops a **radio-frequency pasteurisation
   process** for the same organism on the same crop (Guan et al. 2024,
   *Biosystems Engineering* 243:119–129) — which is what such kinetics get
   measured for.
3. All eight works citing it are radio-frequency or thermal process
   engineering. One, from the same group, states the sequence outright:
   thermal inactivation kinetics as a function of temperature and water
   activity, then RF heating validated against those kinetics.

That is strong, and the manuscript now argues it explicitly in the
Introduction and Supplementary S1 instead of resting on the title. **It is
still an inference, and the text says so.** Getting the full text through
institutional access remains the first task of Arm A — it is one library
request, and it would convert the paper's central novelty claim from
well-argued to settled.

## What this paper claims to be

It is a methodological contribution, and the front matter now says so instead
of apologising for missing data. What is offered for assessment is the coupling
structure, its estimators, its identifiability properties and its software.
Section 5 — *Model behaviour and implementation* — exercises that chain on
input generated from the parameters in Table 1, each tagged with its
provenance. Those numbers show how the model behaves. They are not measurements
of any seed lot and no empirical claim is made from them.

The provisional banner is driven by the `SIMULATED` stamp the analysis scripts
emit, not set by hand. It turns itself off when every staged input is stamped
`REAL`. Do not set the stamp to silence the banner.

## Arm A: how to run it

`notebooks/ArmA_literature_extraction.ipynb` runs on a free Colab CPU runtime.
It does not need a GPU — the work is HTTP requests and fitting four-parameter
curves to a few dozen points, and selecting a GPU runtime will not make it
faster.

Four stages, deliberately separate:

1. The notebook runs the registry search and writes the candidate list.
2. **You** read the papers and fill `data/extraction/armA_extraction.csv`.
   `data/extraction/ARM_A_RETRIEVAL.md` lists all 24 records with DOI links,
   open-access flags and the three to read first.
3. The notebook fits six inactivation models per series, on a single objective
   so that model comparison compares models and not optimisers, and reports
   ΔAICc confidence sets rather than a single winner.
4. The notebook writes the parameter table the LaTeX build reads.

Stage 2 is not automatable and should not be automated. A model asked to
extract a D-value from a paper it cannot see will produce a plausible number,
and a plausible number is the one failure this project cannot absorb.

Record non-detections as `<2.0`, never as `0` and never as blank. A non-detect
is a left-censored observation and the fitting step uses it as one; zero
asserts an extinction no plating assay can establish, and blank discards real
information. Each biases the fitted rate, in opposite directions.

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
