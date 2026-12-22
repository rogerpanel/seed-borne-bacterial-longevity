#!/usr/bin/env python3
"""
Arm A, stage 1: the systematic candidate search.

This script does ONE job and does not pretend to do more: it asks public
bibliographic APIs for candidate records, unions and de-duplicates them, and
applies a title-level screen whose rules are written out below. It extracts no
numbers from any paper. Numeric extraction is a human reading step, and the
template it writes (armA_extraction.csv) is where that goes.

Why this exists: the manuscript carries claims of the form "no study reports a
fitted decay parameter for a phytopathogenic bacterium on seed". A claim of
absence is only as good as the search behind it, so the search has to be
recorded, dated, re-runnable and reported with its yield -- which is what
PRISMA asks for and what an [UNVERIFIED] tag in this project means is missing.

Sources: Crossref REST and NCBI E-utilities (PubMed). Both are public and need
no key; E-utilities is rate-limited to 3 requests/second without one, which is
why the delays below are not negotiable.

Usage:
    python3 scripts/01c_armA_literature_search.py                 # full run
    python3 scripts/01c_armA_literature_search.py --rows 40       # quicker
    python3 scripts/01c_armA_literature_search.py --out data/extraction

Outputs, all under --out:
    armA_search_log.json     every query, verbatim, with its yield and the UTC
                             timestamp of the run. This is the PRISMA record.
    armA_candidates.csv      de-duplicated union, one row per record, with the
                             screen decision and the rule that decided it.
    armA_extraction.csv      the subset that passed screening, as an empty
                             extraction template for the reading step.
"""
import argparse, csv, json, os, re, sys, time, urllib.parse, urllib.request
from datetime import datetime, timezone

UA = "arm-a-literature-search/1.0 (academic systematic search)"
CROSSREF = "https://api.crossref.org/works"
EUTILS = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"

# -- the controlled vocabulary -------------------------------------------------
# Seed-transmitted bacterial plant pathogens. Genus-level terms are included
# deliberately: pathovar naming has churned (Xanthomonas campestris pv. carotae
# is now X. hortorum pv. carotae), so a pathovar-only search silently loses the
# older literature, which is exactly the literature that holds long storage
# series.
PATHOGENS = [
    "Xanthomonas campestris", "Xanthomonas hortorum", "Xanthomonas translucens",
    "Xanthomonas cucurbitae", "Xanthomonas vasicola", "Xanthomonas citri",
    "Xanthomonas axonopodis", "Xanthomonas phaseoli",
    "Clavibacter michiganensis", "Curtobacterium flaccumfaciens",
    "Acidovorax citrulli", "Acidovorax avenae",
    "Pseudomonas syringae", "Pantoea stewartii", "Pantoea agglomerans",
    "Ralstonia solanacearum", "Erwinia amylovora",
    "Pectobacterium", "Dickeya", "Burkholderia glumae",
]
SURVIVAL = ["seed survival", "seed longevity", "seed storage survival",
            "survival on seed", "persistence on seed", "seedborne survival",
            "seed-borne survival", "storage seed health", "seed transmission"]

# Thematic strings. These are phrased as natural-language queries because that
# is what Crossref's bibliographic endpoint scores well; PubMed gets the same
# string, where it behaves as an OR of the terms.
THEMATIC = [
    "survival of seed-borne bacterial plant pathogen on stored seed",
    "longevity seed-borne phytopathogenic bacteria stored seed viability",
    "seed health test detection declining pathogen population lot age",
    "genebank accession old seed lot bacterial pathogen recovery grow-out",
    "D-value decimal reduction time bacteria dried seed inactivation",
    "viable but nonculturable seed-borne bacteria propidium monoazide seed",
]

# -- screening rules -----------------------------------------------------------
# Applied to title (and abstract where an API returns one). Each rule is named
# so that a row's exclusion can be traced to a rule rather than to a judgement.
RX_SEED = re.compile(r"\bseed|\bseeds\b|seedborne|seed-borne|germplasm|grain\b", re.I)
RX_TIME = re.compile(r"surviv|longevit|persist|storage|stored|viabilit|"
                     r"inactivat|declin|decay|die-?off|shelf", re.I)
RX_BACT = re.compile("|".join(re.escape(p.split()[0]) for p in PATHOGENS)
                     + r"|bacteri|pathovar|\bpv\.", re.I)
RX_NOTBACT = re.compile(r"fungal|fungus|fungi|mycotox|Fusarium|Alternaria|"
                        r"Aspergillus|virus|viroid|nematode|insect|weed seed", re.I)


def fetch(url, tries=5):
    for a in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            return json.load(urllib.request.urlopen(req, timeout=60))
        except Exception as exc:                       # noqa: BLE001
            if a == tries - 1:
                print(f"    ! giving up on {url[:90]}: {exc}", file=sys.stderr)
                return None
            time.sleep(4 * (a + 1))
    return None


def norm_title(t):
    return re.sub(r"[^a-z0-9]+", " ", (t or "").lower()).strip()


def crossref(query, rows):
    url = f"{CROSSREF}?rows={rows}&select=DOI,title,author,issued,container-title,abstract&query.bibliographic=" \
          + urllib.parse.quote(query)
    d = fetch(url)
    out = []
    for it in (d or {}).get("message", {}).get("items", []):
        title = (it.get("title") or [""])[0]
        out.append({
            "source": "crossref",
            "doi": (it.get("DOI") or "").lower(),
            "title": re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", title)).strip(),
            "year": (it.get("issued", {}).get("date-parts", [[None]])[0] or [None])[0],
            "journal": (it.get("container-title") or [""])[0],
            "authors": "; ".join(a.get("family", "") for a in it.get("author", [])[:8]),
            "abstract": re.sub(r"<[^>]+>", " ", it.get("abstract", "") or "")[:1200],
        })
    return out


def pubmed(query, rows):
    s = fetch(f"{EUTILS}/esearch.fcgi?db=pubmed&retmode=json&retmax={rows}&term="
              + urllib.parse.quote(query))
    ids = (s or {}).get("esearchresult", {}).get("idlist", [])
    if not ids:
        return []
    time.sleep(0.4)
    d = fetch(f"{EUTILS}/esummary.fcgi?db=pubmed&retmode=json&id=" + ",".join(ids))
    out = []
    for pid in ids:
        r = (d or {}).get("result", {}).get(pid)
        if not r:
            continue
        doi = ""
        for aid in r.get("articleids", []):
            if aid.get("idtype") == "doi":
                doi = (aid.get("value") or "").lower()
        out.append({
            "source": "pubmed",
            "doi": doi,
            "pmid": pid,
            "title": re.sub(r"\s+", " ", r.get("title", "")).strip().rstrip("."),
            "year": (r.get("pubdate", "") or "")[:4],
            "journal": r.get("fulljournalname", ""),
            "authors": "; ".join(a.get("name", "") for a in r.get("authors", [])[:8]),
            "abstract": "",
        })
    return out


def screen(rec):
    """Return (include: bool, rule: str). Rules are ordered; first hit wins."""
    text = f"{rec.get('title','')} {rec.get('abstract','')}"
    if not RX_SEED.search(text):
        return False, "no seed/grain/germplasm term"
    if not RX_TIME.search(text):
        return False, "no survival/storage/persistence term"
    if not RX_BACT.search(text):
        return False, "no bacterial term"
    if RX_NOTBACT.search(text) and not re.search(
            r"bacteri|Xanthomonas|Clavibacter|Acidovorax|Pseudomonas|Pantoea|"
            r"Ralstonia|Erwinia|Pectobacterium|Dickeya|Curtobacterium|Burkholderia",
            rec.get("title", ""), re.I):
        return False, "non-bacterial subject in title"
    return True, "passed: seed + survival + bacterial"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--rows", type=int, default=60, help="records per query")
    ap.add_argument("--out", default="data/extraction")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    queries = []
    for p in PATHOGENS:
        queries.append(("crossref", f"{p} seed survival storage longevity"))
    for s in SURVIVAL:
        queries.append(("crossref", f"{s} bacterial plant pathogen"))
    # Thematic queries, which reach literature the taxon crosses miss: genebank
    # grow-out records, food-microbiology D-value work on dried matrices, and
    # the viability-PCR literature. Folded in from a parallel search so that the
    # repository holds ONE search of record rather than two that disagree.
    for q in THEMATIC:
        queries.append(("crossref", q))
        queries.append(("pubmed", q))
    queries += [
        ("pubmed", '(seed[Title/Abstract]) AND (survival[Title/Abstract] OR '
                   'longevity[Title/Abstract] OR persistence[Title/Abstract]) AND '
                   '(Xanthomonas[Title/Abstract] OR Clavibacter[Title/Abstract] OR '
                   'Acidovorax[Title/Abstract] OR Pantoea[Title/Abstract] OR '
                   'Curtobacterium[Title/Abstract])'),
        ("pubmed", '(seed-borne[Title/Abstract] OR seedborne[Title/Abstract]) AND '
                   'bacteri*[Title/Abstract] AND (storage[Title/Abstract] OR '
                   'stored[Title/Abstract] OR viability[Title/Abstract])'),
        ("pubmed", '("seed health"[Title/Abstract]) AND (detection[Title/Abstract] '
                   'OR threshold[Title/Abstract]) AND bacteri*[Title/Abstract]'),
    ]

    log, records = [], []
    for i, (src, q) in enumerate(queries, 1):
        got = crossref(q, a.rows) if src == "crossref" else pubmed(q, a.rows)
        log.append({"n": i, "source": src, "query": q, "returned": len(got)})
        records.extend(got)
        print(f"[{i:2d}/{len(queries)}] {src:8s} {len(got):3d}  {q[:72]}")
        time.sleep(1.1 if src == "crossref" else 0.5)

    # de-duplicate: DOI first, then normalised title for records lacking one
    seen, uniq = {}, []
    for r in records:
        key = r["doi"] or ("T:" + norm_title(r["title"]))
        if not key or key == "T:":
            continue
        if key in seen:
            seen[key]["source"] = "+".join(sorted(set(
                seen[key]["source"].split("+") + [r["source"]])))
            if not seen[key].get("abstract") and r.get("abstract"):
                seen[key]["abstract"] = r["abstract"]
            continue
        seen[key] = r
        uniq.append(r)

    for r in uniq:
        inc, rule = screen(r)
        r["included"] = inc
        r["screen_rule"] = rule

    included = [r for r in uniq if r["included"]]
    stamp = datetime.now(timezone.utc).isoformat(timespec="seconds")

    cols = ["source", "doi", "pmid", "year", "journal", "authors", "title",
            "included", "screen_rule"]
    with open(os.path.join(a.out, "armA_candidates.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols, extrasaction="ignore")
        w.writeheader()
        w.writerows(sorted(uniq, key=lambda r: (not r["included"],
                                                str(r.get("year") or ""))))

    # The extraction template. Every column a human fills by reading the paper;
    # none is pre-populated, because a pre-populated template is where invented
    # numbers come from.
    ex_cols = ["doi", "year", "journal", "authors", "title",
               "pathogen_species", "host_crop", "seed_tissue_compartment",
               "storage_temp_C", "seed_moisture_pct", "relative_humidity_pct",
               "assay_method", "assay_LOD_cfu_per_g", "n_time_points",
               "time_points_days", "population_values_log10_cfu_per_g",
               "censored_flags", "fitted_model_reported", "D_value_or_delta",
               "half_life_days", "time_to_LOD_days",
               "infection_threshold_cfu_per_g", "threshold_source_page",
               "full_text_retrieved", "verification_status", "extractor_notes"]
    with open(os.path.join(a.out, "armA_extraction.csv"), "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=ex_cols)
        w.writeheader()
        for r in included:
            w.writerow({"doi": r.get("doi", ""), "year": r.get("year", ""),
                        "journal": r.get("journal", ""),
                        "authors": r.get("authors", ""), "title": r.get("title", ""),
                        "verification_status": "NOT_YET_READ"})

    with open(os.path.join(a.out, "armA_search_log.json"), "w") as f:
        json.dump({"run_utc": stamp,
                   "crossref_endpoint": CROSSREF, "eutils_endpoint": EUTILS,
                   "rows_per_query": a.rows,
                   "n_queries": len(queries),
                   "records_returned_total": len(records),
                   "records_after_dedup": len(uniq),
                   "records_included_after_title_screen": len(included),
                   "queries": log}, f, indent=1)

    print(f"\nPRISMA counts for this run ({stamp})")
    print(f"  queries issued                      {len(queries)}")
    print(f"  records returned (with duplicates)  {len(records)}")
    print(f"  unique records after de-duplication {len(uniq)}")
    print(f"  passed title/abstract screen        {len(included)}")
    print(f"  -> {a.out}/armA_candidates.csv, armA_extraction.csv, armA_search_log.json")
    print("\nNo numbers were extracted. armA_extraction.csv is empty by design:")
    print("every row is a paper to read, and verification_status starts NOT_YET_READ.")


if __name__ == "__main__":
    main()
