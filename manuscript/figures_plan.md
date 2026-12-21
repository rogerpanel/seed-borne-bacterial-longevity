# Figure plan

Four main-text figures. One paragraph each: panel layout, axes, and what the
reader should conclude. Supplementary figures listed at the end.

House rules for all figures: single-column 85 mm or double-column 170 mm;
sans-serif 7–9 pt; colour-blind-safe sequential or qualitative palettes only
(no red–green contrasts carrying information); every panel that shows fitted
values from assumed parameters carries a visible `[PRIOR parameters —
illustrative]` tag in the caption until Arm B reports; detection limits drawn as
dotted lines and the epidemiological threshold as a dashed line, consistently,
in every panel where either appears.

---

## Figure 1 — Conceptual: where the pathogen sits, what kills it, and what the
## test can see

Three-panel conceptual figure, double column, no data.

**Panel A** is a cutaway seed schematic with the four compartments labelled —
seed coat/testa, perisperm-endosperm, embryo, and the entry structures
(funiculus vasculature, micropyle, hilum/tracheid bar) — annotated with the
documented *Xanthomonas citri* pv. *fuscans* route and timings (micropyle cavity
and tracheid bar below the hilum at 17 days post-anthesis; testa parenchyma and
cotyledons at 40 days in symptomatic seed). **Panel B** is a schematic decay
curve on a log₁₀ axis showing the three inoculum pools stacked — culturable,
viable-but-nonculturable, relic DNA — with each assay's window of
sensitivity bracketed alongside (culture sees only the first; viability-PCR the
first two; total PCR all three), and the detection limit and the 10⁴ CFU/g
threshold marked. **Panel C** is the coupling diagram: decline → per-seed
infection probability → beta-binomial lot prevalence → pooled test → consumer's
risk → required sample size, drawn as a left-to-right chain with the data source
for each arrow labelled (fitted / ISHI-Veg / ISTA / assumed).

**The reader should conclude** that survival, detectability and sampling are not
three separate problems but one chain, and that tissue compartment enters the
chain twice — raising survival in Panel A and lowering detectability in Panel B —
which is why it cannot be averaged over.

---

## Figure 2 — Fitted survival curves and model selection

Double column, 2 × 3 panel grid of storage conditions (a representative crossing
of temperature × seed moisture), produced by `scripts/02_fit_survival_models.R`
(`results/figures/02_survival_curves.png`).

Each panel: x-axis storage time in days (linear; a log-time inset for the
long-tail conditions), y-axis log₁₀ CFU per gram of seed. Observed means as
filled circles with error bars; **left-censored observations as open downward
triangles sitting on the detection limit, never as points at zero** — the
distinct symbol is load-bearing, because it is the visual statement that
non-detections were modelled rather than discarded. All six fitted primaries
overlaid as thin lines, with the AICc-selected model drawn heavy and named in
the panel corner, plus its ΔAICc to the runner-up. Dotted horizontal line at the
detection limit, dashed at 10⁴ CFU/g. A small inset bar panel per figure (not
per panel) gives the count of series by winning model.

**The reader should conclude** that the decline is not log-linear: a tail or a
biphasic shape wins, which is the quantitative signature of the resistant /
non-culturable subpopulation, and which is why extrapolating a straight line from
early sampling times would badly under-predict how long a lot stays above
threshold.

---

## Figure 3 — The consumer's-risk surface

Double column, 2 × 2 grid by pool size (k = 50, 250, 1000, 5000), produced by
`scripts/03_risk_coupling_model.R` (`results/figures/03_risk_surface.png`) and
reproduced in the Colab notebook.

Each panel: x-axis lot age in years (0–20), y-axis consumer's risk — the
probability that a lot exceeding the infection threshold passes the test — on a
0–1 scale. One line per sample size (n = 400, 3,000, 10,000, 30,000, 100,000),
with n = 400 labelled as the ISTA 7-034 minimum and n = 30,000 as the de facto
vegetable-seed standard. A horizontal dashed line at the 5% target. Shade the
age range over which the lot has fallen *below* the threshold, where consumer's
risk is undefined rather than low, and label that shading explicitly — the
ambiguity is a finding, not a plotting artefact. A marginal strip above each
panel shows producer's risk at the same n, so the cost of raising n is visible
in the same glance.

**The reader should conclude** that consumer's risk does not fall reassuringly
with lot age under cool dry storage, and that increasing pool size buys
throughput at a measurable cost in risk — so the current practice of fixing n and
k without reference to lot age leaves risk uncontrolled in exactly the lots
(old, cold, dry) where the pathogen persists best.

---

## Figure 4 — Revised sample-size nomogram

Single or double column, produced by `scripts/03_risk_coupling_model.R`
(`results/figures/03_sample_size_nomogram.png`).

Main panel: x-axis lot age in years (0–30), y-axis seeds required to hold
consumer's risk at 5%, on a log₁₀ scale. Three curves for storage temperature
(5, 15, 25 °C) **at 5% seed moisture**, with a second small panel repeating the
5 °C curve across seed moisture (5, 8, 11%) so that the moisture effect is
separable. The dry end is drawn in the main panel deliberately: at higher
moisture the lot falls below the infection threshold within months, so required
sample size is undefined rather than large and the curve simply stops — and the
dry end is the case that matters, because it is where lots stay dangerous for
years. Horizontal reference lines at the ISTA 7-034 minimum of 400 seeds and
at the de facto 30,000-seed test. **Conditions where the required sample exceeds
the ISTA-permitted working sample are hatched, and conditions where the target
is unachievable at any sample size are marked with an open arrow at the top of
the panel rather than being clipped off the axis** — the unachievable region is
the most consequential part of the figure and must not be hidden by the y-limit.
Inset: required n against the clustering parameter ρ (0–0.4) at a fixed
condition, so the reader can see how much of the recommendation rests on that one
assumed number.

**The reader should conclude** that the nomogram is directly usable — read off
lot age and storage condition, read up to the required sample — and
simultaneously that in the hatched and arrowed regions the honest answer is that
the assay, not the sample size, is the binding constraint, so a larger sample is
not the remedy.

---

## Supplementary figures

- **S1** — PRISMA 2020 flow diagram for the extraction.
- **S2** — Interval-censored time-to-crossing fits (Weibull, Gompertz,
  generalised gamma) as the model-free check on Figure 2.
- **S3** — Secondary model comparison: log₁₀(δ) against temperature with Bigelow,
  Arrhenius, Ratkowsky and Bělehrádek overlaid, plus the fitted a_w,min.
- **S4** — Ellis–Roberts germination surface and pathogen time-to-threshold on
  one axis, with the sign of (t_pathogen − t_seed) shaded. This is the
  co-parameterisation figure; promote it to the main text if the
  seed-physiology framing leads.
- **S5** — Morris screening and Sobol indices for the risk model.
- **S6** — EVPI against lot age and against the consumer/producer cost ratio.
- **S7** — Arm B assay divergence: culture vs viability-PCR vs total PCR gaps
  against storage day, by tissue compartment
  (`results/figures/04_assay_divergence.png`). Promote to the main text if the
  diagnostics framing leads, since it carries the storage-age effect
  modification directly.
- **S8** — Simulation-based power curves against the number and spacing of
  sampling times.
