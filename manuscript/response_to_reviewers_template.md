# Response to reviewers — template

> **Conventions used in this document.** Reviewer text is quoted verbatim in
> blockquote. Our response follows in plain text. Changes to the manuscript are
> quoted with their new location, and **the new or changed text is shown in
> bold** so the editor can find it without a diff. Line and page numbers refer
> to the revised manuscript with tracked changes accepted.
>
> **Rules we hold ourselves to.** Answer every point, including the ones we
> disagree with. Where we disagree, say so plainly and give the reason, rather
> than making a cosmetic change and hoping. Where a reviewer is right and the
> fix is expensive, say what we did instead and what remains undone. Never
> claim to have added an analysis we did not add.

---

## Summary of changes

[Three to six sentences. What the main revision is, where the new analyses sit,
what was cut, and the net change in length. Editors read this and the point-by-
point, in that order.]

New in this revision:

1. [e.g. Sensitivity analysis over the clustering parameter ρ, now Figure 4
   inset and Supplementary Figure S5.]
2. [e.g. The systematic Scopus and Web of Science query confirming the kinetics
   gap, now Supplementary Methods S1 with the full search string and date.]
3. [...]

Removed or shortened: [...]

---

## Reviewer 1

> **R1.1** [Paste the comment verbatim.]

**Response.** [...]

**Change.** Section [2.3], p. [7], ll. [210–218]: "**[new text]**"

---

> **R1.2** [...]

**Response.** [...]

**Change.** [Or: "No change, for the reason given above." — and then make sure
the reason is actually given above.]

---

## Reviewer 2

> **R2.1** [...]

**Response.** [...]

---

# Prepared responses to the objections this paper will actually receive

> These are drafted in advance because they are predictable from the manuscript's
> own weak points. Edit to match the reviewer's wording; do not paste as-is.

### A. "You claim no kinetic model exists. How do you know?"

**Response.** This is the right question and we have strengthened the basis for
the claim. The original statement rested on a structured but non-systematic
search. We have now run a systematic query in [Scopus and Web of Science] on
[date] — full strings in Supplementary Methods S1 — covering ("seed" AND
(survival OR persistence OR longevity) AND ("Weibull" OR "inactivation kinetics"
OR "decimal reduction" OR "D-value" OR "water activity")) restricted to plant
pathogens, together with ("GInaFiT" OR "bioinactivation") AND (*Xanthomonas* OR
*Clavibacter* OR *Ralstonia* OR *Pseudomonas syringae* OR *Acidovorax*). We
retrieved [n] records, screened [n], and report the outcome in the revised
Introduction. We have also softened the claim from an absolute to a bounded one:
we now state that no such model was identified by a systematic search with the
strings and dates given, which is what we can defend.

### B. "The 10⁴–10⁵ CFU/g threshold is a secondary citation."

**Response.** Correct, and it was flagged as such in the submitted version. We
have now [obtained the primary reference, Umesh et al. 1998, and cite it
directly / been unable to obtain it despite requests to (library / the authors /
the ISHI-Veg secretariat), and have therefore retained the secondary attribution
explicitly in the text and in Table 1]. Because the whole risk surface is
anchored to this value, we have added a sensitivity analysis across the full
10⁴–10⁵ decade (Supplementary Figure S[n]), which shows [the required sample size
changes by a factor of ...]. The qualitative conclusion — that required sample
size does not fall with lot age under cool dry storage — holds across the decade.

### C. "The clustering parameter ρ is assumed, and everything depends on it."

**Response.** Agreed that it is assumed; we dispute that everything depends on
it. ρ = 0.15 was taken as a plausible value because the study that would pin it
down (Temple & du Toit, *Plant Disease*, on the distribution of *X. hortorum* pv.
*carotae* populations in naturally infested carrot seed lots) could not be
obtained at submission. We now [report the value extracted from that paper /
retain the assumption] and present required sample size across ρ ∈ [0, 0.4] in
the Figure 4 inset. The direction of the effect is not in doubt — clustering can
only inflate required sample size relative to the binomial assumption, because it
raises the variance at fixed mean prevalence — so ρ affects the magnitude of our
recommendation, not its sign.

### D. "You fit to simulated data."

**Response.** We should distinguish two things. The *pipeline* was demonstrated
on simulated data so that the code is runnable and auditable before the
extraction was complete; that is a reproducibility measure, not a result, and
every simulated output is labelled as such in the repository. The *results* in
this manuscript are fitted to the extracted literature series listed in Table 1.
We have [removed the simulated figures from the manuscript / retained one
simulated panel, clearly labelled, to show the pipeline's behaviour under a known
truth]. Where the extracted corpus is too thin to support a fit, we say so and
present the fit as an illustrative prior rather than an estimate.

### E. "Shouldn't this be a meta-analysis?"

**Response.** We considered it and deliberately did not frame it as one. The
extractable corpus is small, the endpoints are incommensurable (presence/absence
grow-out, CFU counts and qPCR copies with and without viability gating), and
heterogeneity would be very high. The honest framing is an evidence map with
exploratory fitting, declared at the outset. We have made that declaration more
prominent in the Methods and in the Limitations.

### F. "The paper does not validate the recommendation experimentally."

**Response.** Correct, and this is the intended boundary of the contribution.
Arm A is a model parameterised from public sources; the storage factorial that
would validate it (seed moisture × temperature × tissue compartment, with paired
culture, viability-PCR and grow-out on the same subsamples) is described in
Methods §2.6 and is in progress, with analysis code deposited alongside this
submission. We have [added a paragraph stating explicitly which conclusions are
model-derived and which would require that validation / reframed the abstract to
say "we predict" rather than "we show" where appropriate].

### G. "Why not just use the existing 30,000-seed test?"

**Response.** The paper's point is that the 30,000-seed figure is derived from
*n* = ln(1−C)/ln(1−p) at p = 0.0001 and C = 0.95 — that is, from a fixed assumed
prevalence with no clustering, no imperfect test and no lot age. We show that
under within-lot clustering and realistic pooled-test sensitivity, the sample
needed to hold consumer's risk at 5% [exceeds 30,000 over much of the storage
space]. The existing test is not wrong; it is uncalibrated to the variables that
determine the risk it is managing.

### H. "Reviewer requests an additional pathosystem."

**Response.** [If feasible: added, see §... If not:] We agree this would
strengthen generality and we cannot do it within this manuscript, because the
extractable survival data for [pathogen] do not exist — this is itself reported
in Table 1, where [n] of the regulated seed-borne bacteria we searched returned
no quantitative longevity record of any kind. We have added that absence to the
Discussion as a specific research priority rather than leaving it implicit.

### I. "The English/structure needs work" or a request to shorten.

**Response.** [State the new word count and what was cut. Do not cut the
limitations.]
