# Manuscript source — Overleaf package

*Lot age is a missing variable in seed health testing: a decay-coupled sampling
model for seed-borne phytopathogenic bacteria.*

This directory is self-contained. Upload it to Overleaf as-is, or build it
locally; it needs no analysis stack, because every number it plots or quotes
has been staged into `data/` by the pipeline.

## Build

```bash
latexmk -pdf main.tex
```

On Overleaf: set the compiler to **pdfLaTeX** and the main document to
`main.tex`. Three passes run automatically (`latexmkrc` is included).

## Full version and anonymous version

There is **one source tree and one switch**. Line 25 of `main.tex`:

```latex
\anonfalse          % <-- \anontrue for the anonymous review version
```

- `\anonfalse` — full manuscript: authors, affiliations, funding,
  acknowledgements, repository URL.
- `\anontrue` — double-anonymous version: the author block, affiliations,
  funding, competing interests, acknowledgements and every identifying URL are
  suppressed, **and the PDF metadata author field is emptied**. That last point
  is the one most often missed: hyperref writes the document author into the
  PDF properties, where a reviewer's viewer shows it even when the title page
  is blank.

The two distributed packages differ in that one line and nothing else, so they
cannot drift apart in content.

## Layout

```
main.tex              document, build switches, section order
preamble.tex          packages, colour palette, pgfplots house style, row filters
frontmatter.tex       title block (everything identifying is inside \ifanon)
sections/             00 abstract … 09 supplementary
figures/              Figure 1 (TikZ) and Figures 2–4 (pgfplots)
data/                 staged figure data + generated macros and tables
refs.bib              bibliography, with a verification level on every entry
latexmkrc             build configuration
```

## Figures

**Figure 1** is a TikZ diagram of the whole research architecture: four layers
(evidence → estimation → coupling → decision), the tissue-compartment node
wired into the chain twice, the governance band, and the EVPI feedback path.
It is drawn as code rather than exported from the analysis because nothing in
it is data — every box is a named stage and every arrow is a claim about how
two stages relate, so it is edited together with the argument.

Read the layout notes at the top of `figures/fig1_framework.tex` before moving
anything. In particular, the arrow labels sit in gaps sized by `\CHAINGAP`;
narrowing those gaps makes the labels overfull and TeX then draws a black rule
where the label should be.

**Figures 2–4** are pgfplots drawn directly from the staged CSVs. No value is
retyped from a result.

## Regenerating the data

The staged files in `data/` are written by the analysis pipeline:

```bash
Rscript scripts/02_fit_survival_models.R
Rscript scripts/03_risk_coupling_model.R
Rscript scripts/04_storage_experiment_analysis.R
Rscript scripts/05_export_latex_figure_data.R
```

Script 05 also writes:

- `data/_values.tex` — every number quoted in the running text, as a macro, so
  the prose cannot drift from the analysis. A value that is unavailable is
  emitted as a visible `[not available]` placeholder, never as a plausible
  digit.
- `data/_status.tex` — the data-status stamp. **The provisional-results banner
  on the title page and on each figure is controlled from here and cannot be
  switched off by hand.** It goes off only when every staged input is stamped
  `REAL`.
- `data/_table_parameters*.tex` — the parameter-provenance tables, generated
  from the model's own parameter table.

Note that the generated table files deliberately omit the final row separator,
and the parent `tabular` supplies it. A file that *ends* in `\\` breaks the
`\input` that pulls it in: TeX scans past the end of the file looking for the
optional argument of `\\`, meets `\bottomrule`, and reports a misplaced
`\noalign` several lines later.

## Target journals

Per the RUDN/RCSI White List scoring in `JOURNAL_TARGETING.md`, this paper
leads with the seed-health-testing consequence rather than the storage
kinetics, which points at:

| Venue | Category | Points | Note |
|---|---|---|---|
| **Food Security** | B | 80 | Primary target. Springer, no Elsevier OA caution. The argument that seed-lot test thresholds are mis-specified because nobody models pathogen decay is a food-security argument, and the journal takes it without requiring Arm B. |
| Postharvest Biology and Technology | B | 80 | If the storage-kinetics arm leads instead. ⚠ Elsevier OA caution — submit by the subscription route. |
| Plant Methods | C | 60 | For the detection/sampling-methods framing. |
| Risk Analysis | E | 40 | The natural venue for the coupling model *as a model*. |
| Plant Disease | E | 40 | Applied-pathology fallback; publishes seed-health work and is read by regulators. |

Note the trap documented in `JOURNAL_TARGETING.md`: *Phytopathology* is a
category G (20-point) venue in this scheme despite its standing in the field.

The manuscript is formatted as a generic double-spaced, line-numbered
submission, which both Springer and Elsevier accept at initial submission. For
a production version, drop `\onehalfspacing` and `\linenumbers` from
`main.tex`, or substitute the journal class.

## Before submission

Items that must be closed out, all flagged in the text:

1. Run the database searches in Supplementary Methods S1 and record the
   strings, databases, dates and hit counts. The novelty claim is load-bearing
   and must then be stated as bounded, not absolute.
2. Obtain the primary source for the infection threshold. The whole risk model
   is anchored to it and it is currently a secondary citation.
3. Obtain the within-lot population-distribution study that would pin down the
   clustering parameter ρ. The sensitivity analysis shows it moves the required
   sample size by a factor of five.
4. Confirm the current revision of EPPO PM 7/98, the CRAN status of
   `bioinactivation`, and the species-specific working-sample cap in ISTA Rules
   Chapter 2.
5. Complete the author block, funding, competing interests and CRediT
   contributions. Seed-industry funding must be declared explicitly: this paper
   recommends a change that alters testing costs.
6. Every `[U]` superscript in the text marks an unverified value. Replace the
   flag with a sourced value — never delete it.
