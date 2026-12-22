#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
01_fetch_public_data.py -- Python twin of 01_fetch_public_data.sh.

Same sources, same per-source subdirectories, same manifest and log. Use this
version on Google Colab (where bash+curl is available but Python is more
convenient) and when you want structured parsing of the NCBI E-utilities XML.

The two scripts are interchangeable: they write the same files to the same
paths, so `targets`/Colab can call either.

Standard library only (urllib) -- no requests, no pandas -- so it runs on a
bare Colab runtime before any pip install.

Usage
-----
    python3 01_fetch_public_data.py                  # all groups
    python3 01_fetch_public_data.py ista ishi        # selected groups
    FORCE=1 python3 01_fetch_public_data.py          # ignore existing files

Honesty note on URLs (same as the shell version):
    ISTA serves Rules PDFs from an opaque /api/rm/<HASH>/ route whose hashes
    rotate between editions; worldseed.org serves from volatile
    /wp-content/uploads/<YYYY>/<MM>/ paths. A 404 here almost always means a
    rotated path, not a dead document. Scimago is deliberately NOT fetched: it
    returns robots_disallowed to automated clients, so journal quartiles must be
    checked in a browser.
"""

from __future__ import annotations

import hashlib
import os
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = SCRIPT_DIR.parent
RAW = PROJECT_ROOT / "data" / "raw"
LOG = RAW / "_fetch_log.txt"
MANIFEST = RAW / "_manifest.tsv"

# Deliberately generic. Never put the user's name or email in the User-Agent.
UA = "phytopersist-research-bot/1.0 (academic use; contact via repository)"
FORCE = os.environ.get("FORCE", "0") == "1"
TIMEOUT = 180
NCBI_API_KEY = os.environ.get("NCBI_API_KEY", "")
EUTILS = "https://eutils.ncbi.nlm.nih.gov/entrez/eutils"


# --------------------------------------------------------------- plumbing ---
def _now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def log(msg: str) -> None:
    line = f"[{_now()}] {msg}"
    print(line, flush=True)
    RAW.mkdir(parents=True, exist_ok=True)
    with LOG.open("a", encoding="utf-8") as fh:
        fh.write(line + "\n")


def _manifest_init() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    if not MANIFEST.exists() or MANIFEST.stat().st_size == 0:
        MANIFEST.write_text(
            "source_group\tfilename\tbytes\tsha256\thttp_status\tfetched_utc\turl\n",
            encoding="utf-8",
        )


def _manifest_append(group, fname, nbytes, sha, status, url) -> None:
    with MANIFEST.open("a", encoding="utf-8") as fh:
        fh.write(f"{group}\t{fname}\t{nbytes}\t{sha}\t{status}\t{_now()}\t{url}\n")


def fetch_one(group: str, subdir: str, fname: str, url: str) -> bool:
    """Download one file. Logs and returns False on failure; never raises."""
    dest_dir = RAW / subdir
    dest_dir.mkdir(parents=True, exist_ok=True)
    dest = dest_dir / fname

    if dest.exists() and dest.stat().st_size > 0 and not FORCE:
        log(f"SKIP  [{group}] {fname} already present ({dest.stat().st_size} bytes).")
        return True

    log(f"GET   [{group}] {url}")
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            status = resp.status
            payload = resp.read()
    except urllib.error.HTTPError as exc:                      # 4xx / 5xx
        log(f"FAIL  [{group}] HTTP {exc.code} for {url} -- continuing.")
        log("      hint: a 404 here is usually a rotated file path; see module docstring.")
        _manifest_append(group, fname, 0, "FETCH_FAILED", exc.code, url)
        return False
    except Exception as exc:                                   # DNS, TLS, timeout
        log(f"FAIL  [{group}] {type(exc).__name__}: {exc} for {url} -- continuing.")
        _manifest_append(group, fname, 0, "FETCH_FAILED", "000", url)
        return False

    if not payload:
        log(f"FAIL  [{group}] empty body (HTTP {status}) for {url}.")
        _manifest_append(group, fname, 0, "EMPTY_BODY", status, url)
        return False

    dest.write_bytes(payload)
    sha = hashlib.sha256(payload).hexdigest()

    # Commonest silent failure on publisher sites: HTTP 200 serving an HTML
    # paywall/consent page where a PDF was expected.
    if fname.endswith(".pdf") and not payload[:5].startswith(b"%PDF"):
        log(f"WARN  [{group}] {fname} is HTTP 200 but NOT a PDF (paywall/consent page?). Kept for inspection.")

    _manifest_append(group, fname, len(payload), sha, status, url)
    log(f"OK    [{group}] {fname} ({len(payload)} bytes, sha256 {sha[:12]}...)")
    return True


# ------------------------------------------------------------ source table --
# See the shell script for the full rationale per group; comments here are the
# short form so the two files do not drift apart.

ISTA = [
    # 7-034: structural template. States that final sample size depends on the
    # tolerance standard and the detection limit, then supplies NO numeric
    # tolerance. That missing coupling function is this paper's target.
    ("ista-rules-2026-shmethods-7-034-final.pdf",
     "https://www.seedtest.org/api/rm/Z4NVC3U53F7657F/ista-rules-2026-shmethods-7-034-final.pdf"),
    ("ista-rules-2026-shmethods-7-034-en.pdf",
     "https://www.seedtest.org/api/rm/88P426DS7C3B8AV/ista-rules-2026-shmethods-7-034-en.pdf"),
    ("ista-rules-2027-shmethods-7-026-en-1.pdf",
     "https://www.seedtest.org/api/rm/J982Y8269Y7FJGK/ista-rules-2027-shmethods-7-026-en-1.pdf"),
    # 7-020: Xanthomonas hortorum pv. carotae in carrot seed, four editions.
    ("ista-rules-2025-shmethods-7-020-final.pdf",
     "https://www.seedtest.org/api/rm/52NU5G8Q82K98WX/ista-rules-2025-shmethods-7-020-final.pdf"),
    ("7-020-detection-of-xanthomonas-hortorum-pv-carotae-6.pdf",
     "https://www.seedtest.org/api/rm/3W32M463AT56UY4/7-020-detection-of-xanthomonas-hortorum-pv-carotae-6.pdf"),
    ("7-020-detection-of-xanthomonas-hortorum-pv-carotae-5.pdf",
     "https://www.seedtest.org/api/rm/U4BD5C44683M52U/7-020-detection-of-xanthomonas-hortorum-pv-carotae-5.pdf"),
    ("ISTA_SHMethods_2021_7-020_ver-1.4.pdf",
     "https://seedhealth.org/files/2021/01/ISTA_SHMethods_2021_7-020_ver-1.4.pdf"),
    ("ISTA_SHMethods_2021_7-024_ver-1.4.pdf",
     "https://seedhealth.org/files/2021/01/ISTA_SHMethods_2021_7-024_ver-1.4.pdf"),
    ("ISTARules2019SHmethods7-019a-opt.pdf",
     "https://seedhealth.org/files/inline-files/ISTARules2019SHmethods7-019a-opt.pdf"),
    ("ISTA-SH-methods-2020-7-032-opt.pdf",
     "https://seedhealth.org/files/inline-files/ISTA-SH-methods-2020-7-032-opt.pdf"),
    ("ISTA_Rules_2022_SHMethods_7-032.pdf",
     "https://seedhealth.org/files/2022/03/ISTA_Rules_2022_SHMethods_7-032.pdf"),
    # Chapter 2 Sampling: hard constraints the nomogram in script 03 is clipped to.
    ("ista-rules-2025-02-sampling-web.pdf",
     "https://seedtest.org/api/rm/97C62HX4T55R346/ista-rules-2025-02-sampling-web.pdf"),
    ("validation-of-seed-health-methods-and-organisation.pdf",
     "https://www.seedtest.org/api/rm/XS74H86BYJ87N33/validation-of-seed-health-methods-and-organisation.pdf"),
    ("pt-p-03-organizingandanalysingshptsv3-0.pdf",
     "https://www.seedtest.org/api/rm/647V48YB6FBPKVV/pt-p-03-organizingandanalysingshptsv3-0.pdf"),
    ("ista-method-validation-reports-2024.pdf",
     "https://www.seedtest.org/api/rm/834572W9CF5N752/ista-method-validation-reports-2024.pdf"),
]

ISHI = [
    # The only public per-laboratory diagnostic performance data for a
    # seed-borne phytobacterium; also carries the 10^4-10^5 CFU/g carrot-seed
    # threshold (Umesh et al. 1998, as cited therein).
    ("2019_Validation_Report_Carrot_Xhc_TaqMan_W.pdf",
     "https://worldseed.org/wp-content/uploads/2022/06/2019_Validation_Report_Carrot_Xhc_TaqMan_W.pdf"),
    ("Comparative-Test-Report_Carrot_Xhc_Dilution-plating_qPCR_August_2021.pdf",
     "https://worldseed.org/wp-content/uploads/2021/12/Comparative-Test-Report_Carrot_Xhc_Dilution-plating_qPCR_August_2021.pdf"),
]

EPPO = [
    # PM 7/98(2) via Accredia. CAVEAT: this is the 2014-era second edition; the
    # CURRENT revision number is UNVERIFIED -- check gd.eppo.int before citing.
    ("pm7-098-2-en.pdf",
     "https://www.accredia.it/wp-content/uploads/2018/10/pm7-098-2-en.pdf"),
    ("EPPO_Diagnostic_Database_Summary_sheet_of_validation_data.pdf",
     "https://dc.eppo.int/media/files/EPPO_Diagnostic_Database_Summary_sheet_of_validation_data.pdf"),
    ("eppo_validationlist.html",
     "https://dc.eppo.int/validation_data/validationlist"),
    ("gd_eppo_CORBMI_datasheet.html", "https://gd.eppo.int/taxon/CORBMI/datasheet"),
    ("gd_eppo_XANTTO_datasheet.html", "https://gd.eppo.int/taxon/XANTTO/datasheet"),
    ("gd_eppo_XANTOR_hosts.html", "https://gd.eppo.int/taxon/XANTOR/hosts"),
]

GRIN = [
    # GRIN-Global public REST route. UNVERIFIED: exact parameter names and
    # whether a key is now required. On 403/404 export CSV by hand from
    # https://npgsweb.ars-grin.gov/gringlobal/search to the same path.
    ("grin_search_cucumis_melo.json",
     "https://npgsweb.ars-grin.gov/gringlobal/api/search?q=Cucumis%20melo&limit=500"),
    ("grin_search_citrullus_lanatus.json",
     "https://npgsweb.ars-grin.gov/gringlobal/api/search?q=Citrullus%20lanatus&limit=500"),
    ("ars_pub_226853.html",
     "https://www.ars.usda.gov/research/publications/publication/?seqNo115=226853"),
    ("ars_pub_238198.html",
     "https://www.ars.usda.gov/research/publications/publication/?seqNo115=238198"),
    # The only openly readable source of the 10/500 melon and 10/125 watermelon
    # grow-out counts and the >35 year A. citrulli record.
    ("block_shepherd_2008_php_brief.html",
     "https://www.plantmanagementnetwork.org/pub/php/brief/2008/melon/"),
]


def fetch_group(name: str, subdir: str, items) -> tuple[int, int]:
    ok = fail = 0
    for fname, url in items:
        if fetch_one(name, subdir, fname, url):
            ok += 1
        else:
            fail += 1
    return ok, fail


def fetch_sra() -> tuple[int, int]:
    """NCBI E-utilities esearch -> esummary, plus the ENA portal mirror.

    Seed-microbiome sequence data is CONTEXT ONLY. The notes are explicit that
    the corpus is not pathogen-focused and not longitudinal over storage, so the
    primary contribution must not rest on it. We fetch it to describe the
    background community and to test whether any deposited project carries
    storage-time metadata (recorded as unverified in the notes).

    Rate limit: 3 req/s without a key, 10 req/s with NCBI_API_KEY set.
    """
    subdir = "sra_seed_microbiome"
    key = f"&api_key={NCBI_API_KEY}" if NCBI_API_KEY else ""
    ok = fail = 0

    queries = [
        ("esearch_bioproject_seed_microbiome.xml",
         f"{EUTILS}/esearch.fcgi?db=bioproject"
         "&term=seed+microbiome%5BTitle%5D+OR+seed+microbiota%5BTitle%5D"
         f"&retmax=200{key}"),
        ("esearch_sra_seed_microbiome.xml",
         f"{EUTILS}/esearch.fcgi?db=sra"
         "&term=(seed%5BAll+Fields%5D+AND+microbiome%5BAll+Fields%5D)+AND+%22amplicon%22%5BStrategy%5D"
         f"&retmax=500{key}"),
    ]
    for fname, url in queries:
        if fetch_one("sra", subdir, fname, url):
            ok += 1
        else:
            fail += 1
        time.sleep(0.4)   # respect the 3 req/s unauthenticated limit

    # esummary for the BioProject IDs esearch returned.
    esearch_path = RAW / subdir / "esearch_bioproject_seed_microbiome.xml"
    if esearch_path.exists():
        xml = esearch_path.read_text(encoding="utf-8", errors="replace")
        ids = re.findall(r"<Id>(\d+)</Id>", xml)[:200]
        if ids:
            time.sleep(0.4)
            url = f"{EUTILS}/esummary.fcgi?db=bioproject&id={','.join(ids)}{key}"
            if fetch_one("sra", subdir, "esummary_bioproject.xml", url):
                ok += 1
            else:
                fail += 1
            log(f"INFO  [sra] esearch returned {len(ids)} BioProject IDs.")
        else:
            log("WARN  [sra] esearch returned no BioProject IDs to summarise.")

    # ENA portal API returns TSV directly, no ID round trip needed.
    if fetch_one("sra", subdir, "ena_seed_microbiome_studies.tsv",
                 "https://www.ebi.ac.uk/ena/portal/api/search?result=study"
                 "&query=study_title%3D%22*seed%20microbiome*%22"
                 "&fields=study_accession,study_title,first_public&format=tsv&limit=500"):
        ok += 1
    else:
        fail += 1
    return ok, fail


def main(argv) -> int:
    _manifest_init()
    groups = argv[1:] or ["all"]
    log(f"=== fetch run start (groups: {' '.join(groups)}; FORCE={FORCE}) ===")

    total_ok = total_fail = 0
    runners = {
        "ista": lambda: fetch_group("ista", "ista_rules", ISTA),
        "ishi": lambda: fetch_group("ishi", "ishi_veg", ISHI),
        "eppo": lambda: fetch_group("eppo", "eppo", EPPO),
        "grin": lambda: fetch_group("grin", "grin_global", GRIN),
        "sra": fetch_sra,
    }
    wanted = list(runners) if "all" in groups else groups
    for g in wanted:
        fn = runners.get(g)
        if fn is None:
            log(f"WARN  unknown group '{g}' (valid: {' '.join(runners)} all)")
            continue
        o, f = fn()
        total_ok += o
        total_fail += f

    log(f"=== fetch run end: {total_ok} succeeded, {total_fail} failed ===")
    log(f"manifest: {MANIFEST}")
    if total_fail:
        log("NOTE: failures are expected for rotated ISTA/worldseed paths and for")
        log("      publisher pages that refuse automated clients. Arm A still runs:")
        log("      script 03 falls back to documented literature priors and warns")
        log("      for every parameter that came from a prior rather than data.")
    return 0   # partial fetch must not break a `targets` run


if __name__ == "__main__":
    sys.exit(main(sys.argv))
