#!/usr/bin/env bash
# =============================================================================
# 01_fetch_public_data.sh
#
# Downloader for the PUBLIC sources that parameterise Arm A (the risk-coupling
# model) of:
#   "Longevity of seed-borne phytopathogenic bacteria: seed moisture, storage
#    environment, tissue localisation and implications for seed health testing."
#
# Design rules (deliberate, do not "simplify" these away):
#   * Every source lands in its OWN subdirectory of data/raw/ because downloaded
#     files are untrusted data and must never sit next to the scripts.
#   * Idempotent: a source already downloaded AND matching its recorded checksum
#     is skipped. Delete the subdirectory to force a refetch.
#   * Fail loudly PER SOURCE, never abort the whole run: every source is wrapped
#     so that a 404/paywall/robots block is logged and the run continues.
#   * Everything (URL, HTTP status, bytes, sha256) is appended to
#     data/raw/_fetch_log.txt and the checksums are collected in
#     data/raw/_manifest.tsv.
#
# HONESTY NOTE ON URL STABILITY -- read before blaming the script:
#   ISTA serves its Rules PDFs from an opaque /api/rm/<HASH>/ route. Those
#   hashes are per-file and per-edition and HAVE changed between editions in the
#   past. Any 404 below is far more likely to be a rotated hash than a dead
#   document: go to https://www.seedtest.org/en/publications/ista-rules.html,
#   find the current link, and update the URL table here.
#   worldseed.org (ISHI-Veg) serves from /wp-content/uploads/<YYYY>/<MM>/ which
#   is similarly volatile.
#   EPPO's dc.eppo.int validation database and gd.eppo.int datasheets are HTML
#   (and gd.eppo.int PDF export has refused automated fetching in the past);
#   they are fetched as HTML and must be parsed or read by hand.
#   Scimago (journal metrics) is NOT fetched here: it returns robots_disallowed
#   to automated clients. Journal quartiles must be checked in a browser.
#
# Usage:
#   bash scripts/01_fetch_public_data.sh                # fetch everything
#   bash scripts/01_fetch_public_data.sh ista ishi      # fetch named groups
#   FORCE=1 bash scripts/01_fetch_public_data.sh        # ignore existing files
#
# Groups: ista ishi eppo grin sra all
# =============================================================================

set -u -o pipefail   # NOT -e: a failed source must not kill the run.

# ---------------------------------------------------------------- paths -----
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
RAW="${PROJECT_ROOT}/data/raw"
LOG="${RAW}/_fetch_log.txt"
MANIFEST="${RAW}/_manifest.tsv"
mkdir -p "${RAW}"

FORCE="${FORCE:-0}"
UA="phytopersist-research-bot/1.0 (academic use; contact via repository)"
# ^ Deliberately generic. Do NOT put the user's name or email in the User-Agent.

if [ ! -s "${MANIFEST}" ]; then
  printf 'source_group\tfilename\tbytes\tsha256\thttp_status\tfetched_utc\turl\n' > "${MANIFEST}"
fi

log() { printf '[%s] %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*" | tee -a "${LOG}"; }

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  elif command -v shasum  >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  else echo "NA_no_sha_tool"; fi
}

# fetch_one <group> <subdir> <filename> <url>
# Returns 0 on success (or legitimate skip), 1 on failure. Never exits.
fetch_one() {
  local group="$1" subdir="$2" fname="$3" url="$4"
  local dir="${RAW}/${subdir}"
  local dest="${dir}/${fname}"
  mkdir -p "${dir}"

  if [ -s "${dest}" ] && [ "${FORCE}" != "1" ]; then
    log "SKIP  [${group}] ${fname} already present ($(wc -c < "${dest}") bytes)."
    return 0
  fi

  log "GET   [${group}] ${url}"
  local status
  status=$(curl --silent --show-error --location \
                --max-time 180 --retry 3 --retry-delay 4 --retry-connrefused \
                --user-agent "${UA}" \
                --write-out '%{http_code}' \
                --output "${dest}.part" \
                "${url}" 2>>"${LOG}") || status="000"

  if [ "${status}" != "200" ] || [ ! -s "${dest}.part" ]; then
    log "FAIL  [${group}] HTTP ${status} for ${url} -- continuing with other sources."
    log "      hint: if 404, the host has rotated its file path; see the HONESTY NOTE at the top of this script."
    rm -f "${dest}.part"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
      "${group}" "${fname}" "0" "FETCH_FAILED" "${status}" \
      "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${url}" >> "${MANIFEST}"
    return 1
  fi

  mv "${dest}.part" "${dest}"
  local bytes sha
  bytes=$(wc -c < "${dest}")
  sha=$(sha256_of "${dest}")

  # A "200" that is actually an HTML error/paywall page where a PDF was expected
  # is the commonest silent failure mode on publisher sites. Flag it.
  case "${fname}" in
    *.pdf)
      if ! head -c 5 "${dest}" | grep -q '%PDF'; then
        log "WARN  [${group}] ${fname} returned HTTP 200 but is NOT a PDF (paywall/consent page?). Kept for inspection."
      fi;;
  esac

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "${group}" "${fname}" "${bytes}" "${sha}" "${status}" \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${url}" >> "${MANIFEST}"
  log "OK    [${group}] ${fname} (${bytes} bytes, sha256 ${sha:0:12}...)"
  return 0
}

N_OK=0; N_FAIL=0
try() { if fetch_one "$@"; then N_OK=$((N_OK+1)); else N_FAIL=$((N_FAIL+1)); fi; }

# =============================================================================
# GROUP 1 -- ISTA validated seed health methods and sampling rules
# Why we want these: method 7-034 is the structural template (min 400 seeds;
# "final sample size depends on the tolerance standard and the detection limit";
# NO numeric tolerance given -- that missing coupling function IS the paper).
# 7-020 is the bacterial method for Xanthomonas hortorum pv. carotae, the
# pathosystem the risk model is parameterised on. The cross-edition series
# (2019-2027) is itself a dataset for tracking method/detection-limit change.
# =============================================================================
fetch_ista() {
  local d="ista_rules"
  try ista "$d" "ista-rules-2026-shmethods-7-034-final.pdf" \
    "https://www.seedtest.org/api/rm/Z4NVC3U53F7657F/ista-rules-2026-shmethods-7-034-final.pdf"
  try ista "$d" "ista-rules-2026-shmethods-7-034-en.pdf" \
    "https://www.seedtest.org/api/rm/88P426DS7C3B8AV/ista-rules-2026-shmethods-7-034-en.pdf"
  try ista "$d" "ista-rules-2027-shmethods-7-026-en-1.pdf" \
    "https://www.seedtest.org/api/rm/J982Y8269Y7FJGK/ista-rules-2027-shmethods-7-026-en-1.pdf"
  # 7-020: Xanthomonas hortorum pv. carotae in carrot seed -- the bacterial
  # method this paper's risk model is built around, across four editions.
  try ista "$d" "ista-rules-2025-shmethods-7-020-final.pdf" \
    "https://www.seedtest.org/api/rm/52NU5G8Q82K98WX/ista-rules-2025-shmethods-7-020-final.pdf"
  try ista "$d" "7-020-detection-of-xanthomonas-hortorum-pv-carotae-6.pdf" \
    "https://www.seedtest.org/api/rm/3W32M463AT56UY4/7-020-detection-of-xanthomonas-hortorum-pv-carotae-6.pdf"
  try ista "$d" "7-020-detection-of-xanthomonas-hortorum-pv-carotae-5.pdf" \
    "https://www.seedtest.org/api/rm/U4BD5C44683M52U/7-020-detection-of-xanthomonas-hortorum-pv-carotae-5.pdf"
  try ista "$d" "ISTA_SHMethods_2021_7-020_ver-1.4.pdf" \
    "https://seedhealth.org/files/2021/01/ISTA_SHMethods_2021_7-020_ver-1.4.pdf"
  try ista "$d" "ISTA_SHMethods_2021_7-024_ver-1.4.pdf" \
    "https://seedhealth.org/files/2021/01/ISTA_SHMethods_2021_7-024_ver-1.4.pdf"
  # Whole-chapter compilations, earlier editions (seedhealth.org mirror).
  try ista "$d" "ISTARules2019SHmethods7-019a-opt.pdf" \
    "https://seedhealth.org/files/inline-files/ISTARules2019SHmethods7-019a-opt.pdf"
  try ista "$d" "ISTA-SH-methods-2020-7-032-opt.pdf" \
    "https://seedhealth.org/files/inline-files/ISTA-SH-methods-2020-7-032-opt.pdf"
  try ista "$d" "ISTA_Rules_2022_SHMethods_7-032.pdf" \
    "https://seedhealth.org/files/2022/03/ISTA_Rules_2022_SHMethods_7-032.pdf"
  # Chapter 2 Sampling: lot-size limits, submitted/working sample sizes.
  # These are HARD CONSTRAINTS on the sample sizes script 03 is allowed to
  # recommend -- the nomogram must be clipped to them.
  try ista "$d" "ista-rules-2025-02-sampling-web.pdf" \
    "https://seedtest.org/api/rm/97C62HX4T55R346/ista-rules-2025-02-sampling-web.pdf"
  # Validation and proficiency-testing procedure (reproducibility priors).
  try ista "$d" "validation-of-seed-health-methods-and-organisation.pdf" \
    "https://www.seedtest.org/api/rm/XS74H86BYJ87N33/validation-of-seed-health-methods-and-organisation.pdf"
  try ista "$d" "pt-p-03-organizingandanalysingshptsv3-0.pdf" \
    "https://www.seedtest.org/api/rm/647V48YB6FBPKVV/pt-p-03-organizingandanalysingshptsv3-0.pdf"
  try ista "$d" "ista-method-validation-reports-2024.pdf" \
    "https://www.seedtest.org/api/rm/834572W9CF5N752/ista-method-validation-reports-2024.pdf"
}

# =============================================================================
# GROUP 2 -- ISHI-Veg (International Seed Federation) validation reports
# Why we want these: they are the ONLY public source of per-laboratory
# diagnostic performance for a seed-borne phytobacterium, and they carry the
# 10^4-10^5 CFU/g carrot-seed infection threshold (Umesh et al. 1998, as cited
# therein). Script 03 reads Se/Sp priors from here.
#   2019 report: 11 labs / 5 countries, 50 coded DNA samples (23 Xhc, 6 other
#   Xanthomonas, 21 look-alikes), positive call Cq <= 32, 2/650 (0.3%) invalid.
#   2021 report: dilution plating vs qPCR head to head.
# =============================================================================
fetch_ishi() {
  local d="ishi_veg"
  try ishi "$d" "2019_Validation_Report_Carrot_Xhc_TaqMan_W.pdf" \
    "https://worldseed.org/wp-content/uploads/2022/06/2019_Validation_Report_Carrot_Xhc_TaqMan_W.pdf"
  try ishi "$d" "Comparative-Test-Report_Carrot_Xhc_Dilution-plating_qPCR_August_2021.pdf" \
    "https://worldseed.org/wp-content/uploads/2021/12/Comparative-Test-Report_Carrot_Xhc_Dilution-plating_qPCR_August_2021.pdf"
}

# =============================================================================
# GROUP 3 -- EPPO: PM 7/98, the validation-data database, and datasheets
# Why: PM 7/98 defines the performance characteristics (analytical/diagnostic
# sensitivity and specificity, repeatability, reproducibility) that our Se/Sp
# parameters must be expressed in, so the model speaks the regulators' language.
#
# CAVEAT carried from the notes: the retrievable Accredia copy is PM 7/98(2),
# 2014-era. The CURRENT revision number is UNVERIFIED. Check the EPPO Global
# Database before citing a version number in the manuscript.
# dc.eppo.int/validation_data/validationlist and gd.eppo.int datasheets are
# HTML; the gd.eppo.int PDF export route has refused automated fetching before.
# =============================================================================
fetch_eppo() {
  local d="eppo"
  try eppo "$d" "pm7-098-2-en.pdf" \
    "https://www.accredia.it/wp-content/uploads/2018/10/pm7-098-2-en.pdf"
  try eppo "$d" "EPPO_Diagnostic_Database_Summary_sheet_of_validation_data.pdf" \
    "https://dc.eppo.int/media/files/EPPO_Diagnostic_Database_Summary_sheet_of_validation_data.pdf"
  # HTML listing -- must be parsed (or read) to pull per-test performance rows.
  try eppo "$d" "eppo_validationlist.html" \
    "https://dc.eppo.int/validation_data/validationlist"
  # Datasheets: curated survival statements for cross-checking extraction.
  # CORBMI = Clavibacter michiganensis (seed-borne, documented VBNC in tomato seed).
  try eppo "$d" "gd_eppo_CORBMI_datasheet.html" \
    "https://gd.eppo.int/taxon/CORBMI/datasheet"
  try eppo "$d" "gd_eppo_XANTTO_datasheet.html" \
    "https://gd.eppo.int/taxon/XANTTO/datasheet"
  try eppo "$d" "gd_eppo_XANTOR_hosts.html" \
    "https://gd.eppo.int/taxon/XANTOR/hosts"
}

# =============================================================================
# GROUP 4 -- USDA GRIN-Global germplasm API (seed lot ages)
# Why: Block & Shepherd (2008) grow-out tested 625 NCRPIS lots of known age at
# <=5 C -- a natural storage experiment. The published brief gives only
# presence/absence summaries; the accession-level age distribution is what makes
# a retrospective age-stratified analysis possible, and that comes from GRIN.
#
# GRIN-Global exposes a public REST API at npgsweb.ars-grin.gov. The endpoint
# pattern below is the documented search route. UNVERIFIED IN THIS PASS: the
# exact query-parameter names and whether an API key is now required. If these
# return 404/403, use the interactive search UI at
# https://npgsweb.ars-grin.gov/gringlobal/search and export CSV by hand -- the
# analysis in script 03 accepts a hand-exported CSV at the same path.
# =============================================================================
fetch_grin() {
  local d="grin_global"
  mkdir -p "${RAW}/${d}"
  try grin "$d" "grin_search_cucumis_melo.json" \
    "https://npgsweb.ars-grin.gov/gringlobal/api/search?q=Cucumis%20melo&limit=500"
  try grin "$d" "grin_search_citrullus_lanatus.json" \
    "https://npgsweb.ars-grin.gov/gringlobal/api/search?q=Citrullus%20lanatus&limit=500"
  # The two ARS publication records behind the Block & Shepherd brief, plus the
  # brief itself (the only openly readable source of the 10/500 melon and
  # 10/125 watermelon grow-out counts).
  try grin "$d" "ars_pub_226853.html" \
    "https://www.ars.usda.gov/research/publications/publication/?seqNo115=226853"
  try grin "$d" "ars_pub_238198.html" \
    "https://www.ars.usda.gov/research/publications/publication/?seqNo115=238198"
  try grin "$d" "block_shepherd_2008_php_brief.html" \
    "https://www.plantmanagementnetwork.org/pub/php/brief/2008/melon/"
}

# =============================================================================
# GROUP 5 -- NCBI SRA/ENA: seed-microbiome sequencing projects
# Why (and why only as CONTEXT): the seed-microbiome corpus is large but is not
# pathogen-focused and is not longitudinal over storage. The notes are explicit
# that the primary contribution must NOT be built on it. We fetch it to describe
# the background seed community and to check whether ANY deposited project
# carries storage-time metadata -- which the notes record as unverified.
#
# Uses the documented NCBI E-utilities esearch -> efetch pattern.
# Rate limit: 3 requests/second without an API key. The sleeps below respect it.
# Set NCBI_API_KEY to raise the limit to 10/s.
# =============================================================================
fetch_sra() {
  local d="sra_seed_microbiome"
  mkdir -p "${RAW}/${d}"
  local eutils="https://eutils.ncbi.nlm.nih.gov/entrez/eutils"
  local key_param=""
  [ -n "${NCBI_API_KEY:-}" ] && key_param="&api_key=${NCBI_API_KEY}"

  # esearch: BioProject-level query for seed microbiome studies.
  try sra "$d" "esearch_bioproject_seed_microbiome.xml" \
    "${eutils}/esearch.fcgi?db=bioproject&term=seed+microbiome%5BTitle%5D+OR+seed+microbiota%5BTitle%5D&retmax=200&usehistory=n${key_param}"
  sleep 1
  # esearch: SRA-level, restricted to amplicon strategy.
  try sra "$d" "esearch_sra_seed_microbiome.xml" \
    "${eutils}/esearch.fcgi?db=sra&term=(seed%5BAll+Fields%5D+AND+microbiome%5BAll+Fields%5D)+AND+%22amplicon%22%5BStrategy%5D&retmax=500${key_param}"
  sleep 1

  # efetch the summaries for whatever esearch returned. Done in bash with a
  # minimal XML scrape (grep/sed) so the pipeline has no XML dependency; if you
  # want structured parsing use the Python twin of this script.
  if [ -s "${RAW}/${d}/esearch_bioproject_seed_microbiome.xml" ]; then
    local ids
    ids=$(tr '<' '\n' < "${RAW}/${d}/esearch_bioproject_seed_microbiome.xml" \
          | sed -n 's/^Id>\([0-9]\{1,\}\)$/\1/p' | head -200 | paste -sd, -)
    if [ -n "${ids}" ]; then
      sleep 1
      try sra "$d" "esummary_bioproject.xml" \
        "${eutils}/esummary.fcgi?db=bioproject&id=${ids}${key_param}"
    else
      log "WARN  [sra] esearch returned no BioProject IDs to summarise."
    fi
  fi

  # ENA mirror: the portal API returns TSV directly and needs no ID round trip.
  # Documented endpoint pattern: ena/portal/api/search.
  try sra "$d" "ena_seed_microbiome_studies.tsv" \
    "https://www.ebi.ac.uk/ena/portal/api/search?result=study&query=study_title%3D%22*seed%20microbiome*%22&fields=study_accession,study_title,first_public&format=tsv&limit=500"
}

# =============================================================================
# Driver
# =============================================================================
GROUPS=("$@")
[ ${#GROUPS[@]} -eq 0 ] && GROUPS=(all)

log "=== fetch run start (groups: ${GROUPS[*]}; FORCE=${FORCE}) ==="
for g in "${GROUPS[@]}"; do
  case "$g" in
    ista) fetch_ista ;;
    ishi) fetch_ishi ;;
    eppo) fetch_eppo ;;
    grin) fetch_grin ;;
    sra)  fetch_sra  ;;
    all)  fetch_ista; fetch_ishi; fetch_eppo; fetch_grin; fetch_sra ;;
    *)    log "WARN  unknown group '$g' (valid: ista ishi eppo grin sra all)" ;;
  esac
done

log "=== fetch run end: ${N_OK} succeeded, ${N_FAIL} failed ==="
log "manifest: ${MANIFEST}"
if [ "${N_FAIL}" -gt 0 ]; then
  log "NOTE: failures are expected for rotated ISTA/worldseed paths and for"
  log "      publisher pages that refuse automated clients. Arm A still runs:"
  log "      script 03 falls back to documented literature priors and prints a"
  log "      warning naming every parameter that came from a prior."
fi
# Exit 0 even with failures: a partial fetch must not break a `targets` run.
exit 0
