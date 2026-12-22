# Arm A — retrieval list

The 24 records that passed the title and abstract screen of the search run on
22 December 2026 (`scripts/01c_armA_literature_search.py`, 44 queries, 1202 unique
records). Every DOI below came back from Crossref or PubMed; none was typed from
memory.

**The screen is a title screen, so it over-includes on purpose.** A few records
here are about fungi, plasma disinfection or general seed pathology and will not
survive reading. Rejecting them is Stage 2's job; a screen tight enough to
exclude them would also drop real studies with uninformative titles.

**What to do with this list.** Read each paper and fill one row of
`data/extraction/armA_extraction.csv` *per storage condition*. The columns that
carry the analysis are `time_points_days` and
`population_values_log10_cfu_per_g` — a series, not a single endpoint. A paper
reporting only "still detectable at 24 months" gives a bound; record it with
`n_time_points = 1` so the fitting step skips it.

Prefix a non-detection with `<`. Do not write zero and do not leave it blank:
a non-detect is a left-censored observation and the fitting step uses it as one.
Zero asserts extinction, which no plating assay establishes; blank throws the
observation away. Both bias the fitted rate, in opposite directions.

Set `verification_status` to `READ_FULL`, `READ_ABSTRACT` or `NOT_RETRIEVED`.
Leave a cell empty rather than guessing.

## Read these three first

1. **Guan et al. 2021** — the only record reporting fitted inactivation kinetics
   on seed. The Introduction's novelty claim is explicitly provisional on it.
   If their kinetics describe storage rather than thermal disinfection, the
   claim comes out and they become the precedent. Paywalled (Elsevier).
2. **Scott & Dung 2020** — the within-lot distribution study that would pin the
   clustering parameter, which moves required sample size about five-fold.
3. **Umesh, Davis & Gilbertson 1998** — the infection threshold. Secondary
   sources quote both 1e4 and 1e5 CFU/g; the model uses 1e4, and the whole
   sample-size output shifts by an order of magnitude if it is 1e5.

## All 24 records

| # | Year | First author | Title | DOI | Access |
|---|---|---|---|---|---|
| 1 | 1972 | Goto | Survival of Xanthomonas citri in the bark tissues of citrus trees | [link](https://doi.org/10.1139/b72-336) | check |
| 2 | 1981 | Leben | Survival ofPseudomonas syringaepv.lachrymanswith cucumber seed | [link](https://doi.org/10.1080/07060668109501359) | check |
| 3 | 1981 | Leben | Bacterial Pathogens: Reducing Seed and In Vitro Survival by Physical Tre | [link](https://doi.org/10.1094/pd-65-876) | check |
| 4 | 1983 | McCarter | Survival ofPseudomonas syringaepv.tomatoin Association with Tomato Seed, | [link](https://doi.org/10.1094/phyto-73-1393) | check |
| 5 | 1984 | Thri Murty | Role of Seed in Survival and Transmission of Xanthomonas campestris pv.  | [link](https://doi.org/10.1111/j.1439-0434.1984.tb00735.x) | check |
| 6 | 1986 | Schultz | Xanthomonas campestrispv.campestrisin Western Washington Crucifer Seed F | [link](https://doi.org/10.1094/phyto-76-1306) | check |
| 7 | 1987 | Poswal | Survival of Xanthomonas Campestris Pv. Malvacearum and Performance of Se | [link](https://doi.org/10.1007/978-94-009-3555-6_155) | check |
| 8 | 1989 | Groth | Survival, Seed Transmission, and Epiphytic Development of Xanthomonas ca | [link](https://doi.org/10.1094/pd-73-0326) | check |
| 9 | 1997 | Toben | Control of Umbel Blight and Seed Decay of Coriander (Pseudomonas syringa | [link](https://doi.org/10.1007/978-94-011-5472-7_111) | check |
| 10 | 1998 | van Dijk | Inactivation of seed exudate stimulants of Pythium ultimum sporangium ge | [link](https://doi.org/10.1016/s0038-0717(97)00106-5) | check |
| 11 | 1999 | Franc GD | Persistence and Latency of Clavibacter michiganensis subsp. sepedonicus  | [link](https://doi.org/10.1094/pdis.1999.83.3.247) | PMC? |
| 12 | 2005 | Gent | Effect of Nitrogen Fertilization and Seed Contamination on Epiphytic Pop | [link](https://doi.org/10.1094/php-2005-0331-01-rs) | **open** |
| 13 | 2008 | Block | Long-term Survival and Seed Transmission of Acidovorax avenae subsp. cit | [link](https://doi.org/10.1094/php-2008-1219-01-br) | **open** |
| 14 | 2013 | He | Comparison of Seed Transmission and Survival of Xanthomonas axonopodis p | [link](https://doi.org/10.1094/php-2013-0923-01-br) | **open** |
| 15 | 2015 | Vega | Survival of Clavibacter michiganensis subsp. michiganensis in tomato deb | [link](https://doi.org/10.1111/ppa.12444) | check |
| 16 | 2016 | Dutta | Embryo Localization Enhances the Survival of Acidovorax citrulli in Wate | [link](https://doi.org/10.1094/phyto-09-15-0232-r) | check |
| 17 | 2017 | Ono | Inactivation of bacteria on plant seed surface by low-pressure RF plasma | [link](https://doi.org/10.1016/j.vacuum.2016.07.017) | check |
| 18 | 2018 | Zhang | Characteristics of Xanthomonas cucurbitae Isolates from Pumpkins and Sur | [link](https://doi.org/10.1094/pdis-08-17-1216-re) | check |
| 19 | 2018 | Duong | Discovery of Pantoea stewartii ssp. stewartii genes important for surviv | [link](https://doi.org/10.1111/mpp.12669) | check |
| 20 | 2020 | — | Seed Borne Fungal and Bacteria Pathogens Associated with Farmer-Stored S | [link](https://doi.org/10.7176/jbah/10-18-06) | check |
| 21 | 2021 | Guan | Thermal inactivation kinetics for Acidovorax citrulli on watermelon seed | [link](https://doi.org/10.1016/j.biosystemseng.2021.08.029) | check |
| 22 | 2023 | Ogonkov | Not All Acidovorax Are Created Equal: Gibberellin Biosynthesis in the Tu | [link](https://doi.org/10.1094/mpmi-02-23-0017-r) | check |
| 23 | 2026 | Ledman | Transmission of Xanthomonas translucens Associated with Wheat and Barley | [link](https://doi.org/10.1094/phyto-01-26-0022-r) | check |
| 24 | 2026 | Bhardwaj | Pathogen survival and epidemiology of bacterial spot of cucurbits caused | [link](https://doi.org/10.1038/s41598-026-69721-x) | **open** |

## Three parameters that are not in this list

| Parameter | Where to look |
|---|---|
| Infection threshold | Umesh et al. 1998, *Plant Disease* 82:1271–1275 — [10.1094/PDIS.1998.82.11.1271](https://doi.org/10.1094/PDIS.1998.82.11.1271) |
| Assay detection limit | ISTA method 7-034 and the ISHI-Veg validation report. The search located no primary source; it may not exist in the open literature. |
| Bigelow z-values | No seed-specific source exists. These are an *output* of Arm A's fitting step, not a lookup. |

## Getting full text

- Plant Health Progress (APS) is open access.
- PubMed Central: <https://www.ncbi.nlm.nih.gov/pmc/>
- Crossref metadata for any DOI: `https://api.crossref.org/works/<doi>`
- Unpaywall finds legal open copies: `https://api.unpaywall.org/v2/<doi>?email=YOUR_EMAIL`

Unpaywall requires an e-mail in the query string, which goes to a third party.
Use an address you are content to have in their logs.
