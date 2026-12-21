# Journal targeting, checked against the RUDN / RCSI White List

Every number in this file comes from the workbook you supplied —
`SCOPUS_WOS_RSCI_2024-2025_IF_SNIP 2023_ver_3 2 Publication Journals list.xlsx`,
sheet `Список` (29,731 rows) — not from the open web. The earlier research pass
could not verify a single quartile or impact factor because Scimago blocks
automated fetching and the publisher sites returned errors. Your workbook settles it.

Reproduce any row below with:

```bash
python3 -I scripts/journal_lookup.py "PLANT DISEASE"
```

## How RUDN scores a venue

| Category | Meaning | Points to the author team |
|---|---|---|
| A | White List level 1 + **top 1%** SNIP/JIF | 100 |
| B | White List level 1 + **top 5%** | 80 |
| C | White List level 1 + **top 10%** | 60 |
| D | top 10%, not in A–C | 50 |
| E | White List level 1 + **Q1** SNIP/JIF | 40 |
| F | **Q1**, not in E | 30 |
| G | White List level 1 + Q2 | 20 |
| H | Q2, not in G | 10 |
| I | White List level 1 + RSCI only, not in Scopus/WoS | 5 |

So "a Q1 venue" in RUDN's own accounting means **category F or better**. Categories
G and H are Q2 and are worth a quarter or less of a category B placement.

Two flags in column E of the workbook matter before you submit anything:

- **`Внимание (только в части Open Access)`** — 1,850 titles, all Elsevier. The stated
  reason is that Elsevier applies OA article-processing charges toward funding
  Ukraine, and Russian authors are strongly advised not to pay OA charges in Elsevier
  journals. The journal still counts; **publish via the subscription route, do not pay the APC.**
- **`Исключен`** — 480 titles removed from the White List by the Interdepartmental
  Working Group on 11.07.2024, protocol ДС/25-пр. These score nothing.
  **In our field this caught *Geoderma*, *Biological Control*, *Agricultural Water
  Management* and *Epidemics*** — all four look like natural homes for this work and all
  four are now worth zero points. Check before you invest in a submission.

The workbook's own methodology sheet adds a warning worth repeating: the list is
informational, and before submitting you must confirm yourself that the journal is still
indexed in Scopus/WoS at that moment. RUDN's Research Reputation Management Centre
answers questions at `scientometrics@rudn.ru`.

## The correction that changes the plan

The research report leaned on APS venues. The White List does not reward them the way
the field's reputation would suggest:

| Journal | RUDN category | Points | JIF 2023 | JIF percentile |
|---|---|---|---|---|
| **Phytopathology** | **G** | **20** | 2.6 | 67.4 |
| Plant Disease | E | 40 | 4.4 | 85.8 |
| Plant Pathology | E | 40 | 2.3 | 75.6 |
| Molecular Plant Pathology | E | 40 | 4.8 | 88.5 |
| Phytobiomes Journal | E | 40 | 3.3 | 76.0 |
| Applied and Environmental Microbiology | **G** | **20** | 3.9 | 71.6 |
| FEMS Microbiology Ecology | **H** | **10** | 3.5 | 58.7 |
| European Journal of Plant Pathology | G | 20 | 1.7 | 61.8 |
| Annual Review of Phytopathology | B | 80 | 9.1 | 96.4 |

*Phytopathology*, the discipline's flagship, is a Q2 venue in this scheme. If points
matter to you, it is not the target — and neither is AEM, which several of the
methodological exemplars were published in.

## Paper 1 — crop residues as transient reservoirs

**Primary target: *Agronomy for Sustainable Development*** — category B, 80 points,
JIF 6.4, JIF percentile 98.8, Springer, **no Elsevier OA flag**, published in France and the USA.

Three reasons beyond the score. It published the 2026 review "Breaking the brown bridge
for residue-borne **fungal** disease control in broadacre agricultural systems"
(DOI 10.1007/s13593-026-01146-2), which restricts itself to fungi *in its own title* —
so the bacterial counterpart is a gap this journal has itself opened and is on record as
caring about. Its scope rewards the tillage and conservation-agriculture framing, which is
where the agronomic consequence of the work lies. And it carries no OA caution, so the
subscription/OA decision is yours rather than forced.

| Alternative | Cat | Pts | JIF | JIF% | Note |
|---|---|---|---|---|---|
| Microbiome | B | 80 | 13.8 | 95.3 | If the antagonism arm carries the paper. Demands SynCom-level causal closure, not co-occurrence. |
| ISME Journal | B | 80 | 10.8 | 98.2 | Same bar. The GCEF litterbag study published here. |
| Soil Biology and Biochemistry | B | 80 | 9.8 | 96.9 | ⚠ Elsevier OA caution. Best fit if decomposition is foregrounded. |
| npj Biofilms and Microbiomes | C | 60 | 7.8 | 91.7 | No flag. Good for the VBNC/persistence mechanism framing. |
| Agriculture, Ecosystems and Environment | C | 60 | 6.0 | 93.8 | ⚠ Elsevier OA caution. |
| Soil and Tillage Research | C | 60 | 6.1 | 92.9 | ⚠ Elsevier OA caution. The most literal scope match for the tillage arm. |
| Plant and Soil | E | 40 | 3.9 | 88.4 | Reliable fallback, no flag. |
| mSystems | E | 40 | 5.0 | 82.3 | For the microbiome arm at lower risk than Microbiome/ISME J. |
| Environmental Microbiomes | E | 40 | 6.2 | 89.1 | BMC, no flag. |
| Plant Disease | E | 40 | 4.4 | 85.8 | The applied-pathology fallback. |

## Paper 2 — longevity of seed-borne phytopathogenic bacteria

**Do not send this to a seed journal.** *Seed Science Research* is category H (10 points,
JIF 2.1, percentile 59.1) and *Seed Science and Technology* is also H (10 points,
JIF 1.7, percentile 61.8). The obvious home is the worst-scoring option available.

**Primary target depends on which arm you lead with.**

If you lead with the **storage kinetics** (the Weibull/Bigelow fit, the moisture ×
temperature surface): ***Postharvest Biology and Technology*** — category B, 80 points,
JIF 6.4, JIF percentile 98.8. ⚠ Elsevier OA caution, so submit on the subscription route.
It routinely publishes inactivation kinetics on stored plant material, which is exactly
the methodological transfer this paper makes.

If you lead with the **seed-health-testing consequence** (the sampling model, the revised
nomogram, the policy ask of ISTA): ***Food Security*** — category B, 80 points, JIF 5.6,
percentile 86.4, Springer, **no flag**. The argument that seed-lot test thresholds are
mis-specified because nobody models pathogen decay is a food-security argument, and this
journal takes it without requiring the lab arm.

| Alternative | Cat | Pts | JIF | JIF% | Note |
|---|---|---|---|---|---|
| Nature Food | A | 100 | 23.6 | 99.7 | Aspirational. Only if the policy claim is sharp and global. No flag. |
| Plant Methods | C | 60 | 4.7 | 90.0 | Strong fit for the detection/sampling methods arm. No flag. |
| Risk Analysis | E | 40 | 3.0 | 87.3 | The natural venue for the risk-coupling model *as a model*. No flag. |
| Journal of Stored Products Research | E | 40 | 2.7 | 85.8 | ⚠ Elsevier OA caution. Literal scope match for storage survival. |
| International Journal of Food Microbiology | E | 40 | 5.0 | 82.3 | ⚠ Elsevier. Where the predictive-microbiology referees are. |
| Molecular Plant Pathology | E | 40 | 4.8 | 88.5 | If the VBNC/localisation mechanism leads. |
| Plant Disease | E | 40 | 4.4 | 85.8 | The applied-pathology fallback; publishes seed-health work. |
| Food Control | E | 40 | 5.6 | 86.4 | ⚠ Elsevier. Alternative predictive-microbiology route. |

## Repositioned companions, for completeness

The two rejected candidates from the research report, if you pursue them:

- **Off-host survival methods/standards piece** (evidence tiers + minimum-information
  checklist): *Plant Methods* (C, 60), *Phytobiomes Journal* (E, 40), or
  *Methods in Ecology and Evolution* (B, 80, JIF 6.3) if framed as a general
  survival-synthesis standard rather than a phytopathology one.
- **West Africa residue burning × bacterial inoculum**: *Food Security* (B, 80),
  *Agriculture, Ecosystems and Environment* (C, 60, ⚠ Elsevier),
  *Global Food Security* (B, 80, ⚠ Elsevier), or *Agriculture and Food Security*
  (C, 60, no JIF recorded in the workbook).

## What is still unverified

- Whether *Annual Review of Phytopathology* (B, 80) accepts unsolicited proposals. It is
  invited-only in practice; the workbook says nothing about article types.
- Current APCs for any of the above. The workbook records no fee data.
- Whether each journal is indexed in Scopus/WoS *today*. Column L (`Исключен из Scopus`)
  was empty for every journal in both shortlists at the time this workbook was issued,
  but the workbook is a 2024–2025 snapshot built on SNIP/JIF 2023.
- Acceptance of a registered report or pre-registration at any of these venues.
