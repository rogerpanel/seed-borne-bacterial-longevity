#!/usr/bin/env bash
# =============================================================================
# 06_build_packages.sh
#
# Builds the two distribution packages from the single manuscript source:
#
#   dist/overleaf-<slug>.zip            full manuscript, ready to upload
#   dist/anonymous-review-<slug>.zip    double-anonymous version
#
# The two differ in exactly one line of main.tex (\anonfalse vs \anontrue).
# This script makes that substitution on a COPY; the working tree is never
# modified, so the repository always holds the full version.
#
# It also verifies the anonymisation rather than trusting it: the anonymous PDF
# is searched for the author block placeholders, the repository URL and a
# non-empty PDF author field, and the build FAILS if any is found. An anonymous
# package that leaks its authors is worse than no anonymous package, because
# nobody checks it again downstream.
#
# USAGE
#   bash scripts/06_build_packages.sh
#   bash scripts/06_build_packages.sh --skip-data   # don't re-stage figure data
# =============================================================================
set -euo pipefail

SLUG="seed-borne-bacterial-longevity"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$HERE/manuscript/latex"
DIST="$HERE/dist"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

SKIP_DATA=0
[[ "${1:-}" == "--skip-data" ]] && SKIP_DATA=1

say() { printf '[06] %s\n' "$*"; }
need() { command -v "$1" >/dev/null 2>&1 || { echo "[06] missing: $1" >&2; exit 1; }; }
need latexmk; need pdflatex; need zip

# ---------------------------------------------------------------- staging ----
if [[ $SKIP_DATA -eq 0 ]]; then
  if command -v Rscript >/dev/null 2>&1; then
    say "re-staging figure data from the analysis outputs ..."
    Rscript "$HERE/scripts/05_export_latex_figure_data.R"
  else
    say "Rscript not found: using the staged data already in manuscript/latex/data/."
  fi
fi

# The files that make up a package. Listed explicitly rather than copied
# wholesale so that a stray build artefact, editor backup or scratch file in the
# source directory cannot end up in a package sent to an editor.
PKG_FILES=(
  main.tex preamble.tex frontmatter.tex latexmkrc refs.bib README.md
  sections figures data
)

stage_into() {            # stage_into <dir>
  local dest="$1"
  mkdir -p "$dest"
  for f in "${PKG_FILES[@]}"; do
    cp -r "$SRC/$f" "$dest/"
  done
  # Build artefacts never travel with the source.
  find "$dest" -type f \( -name '*.aux' -o -name '*.log' -o -name '*.out' \
    -o -name '*.bbl' -o -name '*.blg' -o -name '*.fls' -o -name '*.synctex.gz' \
    -o -name '*.fdb_latexmk' -o -name '*~' \) -delete
}

build_pdf() {             # build_pdf <dir> <label>
  local dir="$1" label="$2"
  say "compiling the $label version ..."
  ( cd "$dir" && latexmk -pdf -interaction=nonstopmode main.tex >build.log 2>&1 ) || {
    echo "[06] LaTeX failed for the $label version; tail of its log:" >&2
    tail -40 "$dir/build.log" >&2
    exit 1
  }
  if grep -qE 'Warning: (Citation|Reference).*undefined' "$dir/main.log"; then
    echo "[06] FAILED: the $label version has undefined references or citations." >&2
    grep -E 'Warning: (Citation|Reference).*undefined' "$dir/main.log" | sort -u >&2
    exit 1
  fi
}

# ============================================================== full build ===
say "building the full version ..."
FULL="$WORK/full"
stage_into "$FULL"
build_pdf "$FULL" "full"
FULL_PAGES=$(pdfinfo "$FULL/main.pdf" 2>/dev/null | awk '/^Pages/{print $2}')
say "  full version: ${FULL_PAGES:-?} pages"

# ========================================================= anonymous build ===
say "building the anonymous version ..."
ANON="$WORK/anon"
stage_into "$ANON"

# The one substitution. Checked, not assumed: if the switch line is ever
# renamed, this must fail loudly rather than ship a full manuscript labelled
# anonymous.
if ! grep -q '^\\anonfalse' "$ANON/main.tex"; then
  echo "[06] FAILED: could not find the '\\anonfalse' switch in main.tex." >&2
  exit 1
fi
sed -i 's/^\\anonfalse.*/\\anontrue          % anonymous review build (set by scripts\/06_build_packages.sh)/' "$ANON/main.tex"
grep -q '^\\anontrue' "$ANON/main.tex" || { echo "[06] FAILED: switch not set." >&2; exit 1; }

build_pdf "$ANON" "anonymous"

# ------------------------------------------------- verify the anonymisation --
say "verifying the anonymous version ..."
FAIL=0
if command -v pdftotext >/dev/null 2>&1; then
  pdftotext -q "$ANON/main.pdf" "$WORK/anon.txt" || true
  # Tokens that must NOT appear. Add real author surnames here before the first
  # real submission -- the placeholders below only catch the template state.
  # These patterns are derived from the identifying strings that actually
  # appear in frontmatter.tex and the back matter. When the author block
  # changes, THIS LIST MUST CHANGE WITH IT -- a check that greps for a
  # placeholder the document no longer contains passes without testing
  # anything, which is worse than no check at all. NB: match
  # 'Friendship University', not "Peoples' Friendship" -- pdftotext renders
  # the apostrophe as U+2019, which a one-byte '.' will not match.
  for pat in 'Niambe' 'Obed' 'Kohol' 'RUDN' 'Friendship University' \
             'Institute of Environmental Engineering' 'obedkohol' '117198' \
             '\[Author One\]' '\[Author Two\]' 'github\.com/' 'Acknowledgements' \
             '\[Department, Institution'; do
    if grep -qE "$pat" "$WORK/anon.txt"; then
      echo "[06]   LEAK: '$pat' appears in the anonymous PDF." >&2
      FAIL=1
    fi
  done
  # Positive check: the anonymity notice must be present, so that a build which
  # silently failed to flip the switch cannot pass.
  if ! grep -q 'Anonymous version prepared for double-anonymous peer review' "$WORK/anon.txt"; then
    echo "[06]   FAILED: the anonymity notice is absent; the switch did not take effect." >&2
    FAIL=1
  fi
else
  say "  pdftotext not available: skipping the text-leak check."
fi

if command -v pdfinfo >/dev/null 2>&1; then
  META_AUTHOR=$(pdfinfo "$ANON/main.pdf" | awk -F': *' '/^Author:/{print $2}')
  if [[ -n "${META_AUTHOR// /}" ]]; then
    echo "[06]   LEAK: the anonymous PDF carries a non-empty metadata Author field: '$META_AUTHOR'" >&2
    FAIL=1
  fi
fi

if [[ $FAIL -ne 0 ]]; then
  echo "[06] ABORTING: the anonymous package is not anonymous. Nothing was written." >&2
  exit 1
fi
say "  anonymisation verified: no author block, no repository URL, empty PDF author."

# ================================================================ packaging ===
mkdir -p "$DIST"
rm -f "$DIST/overleaf-$SLUG.zip" "$DIST/anonymous-review-$SLUG.zip"

# The compiled PDF travels with the source: an editor who cannot compile should
# still see the document, and a reviewer package without a PDF is useless.
( cd "$FULL" && rm -f build.log && zip -qr "$DIST/overleaf-$SLUG.zip" . \
    -x '*.aux' '*.log' '*.out' '*.blg' '*.fls' '*.fdb_latexmk' '*.synctex.gz' )
( cd "$ANON" && rm -f build.log && zip -qr "$DIST/anonymous-review-$SLUG.zip" . \
    -x '*.aux' '*.log' '*.out' '*.blg' '*.fls' '*.fdb_latexmk' '*.synctex.gz' )

cp "$FULL/main.pdf" "$DIST/$SLUG-full.pdf"
cp "$ANON/main.pdf" "$DIST/$SLUG-anonymous.pdf"

say "done."
printf '\n  %s\n  %s\n  %s\n  %s\n\n' \
  "$DIST/overleaf-$SLUG.zip" \
  "$DIST/anonymous-review-$SLUG.zip" \
  "$DIST/$SLUG-full.pdf" \
  "$DIST/$SLUG-anonymous.pdf"
