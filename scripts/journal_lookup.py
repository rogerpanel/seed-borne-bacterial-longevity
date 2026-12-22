#!/usr/bin/env python3
"""Look up a journal in the RUDN / RCSI White List workbook.

Usage:
    python3 -I scripts/journal_lookup.py "PLANT DISEASE"
    python3 -I scripts/journal_lookup.py --subject "PLANT SCIENCE" --min-points 40
    python3 -I scripts/journal_lookup.py --rebuild-shortlist

The workbook is NOT redistributed with this repository: it is an internal RUDN
document. Put your own copy at the path below, or pass --workbook.

Column indices are 0-based positions in sheet "Список":
    1  Название                     journal name (may hold several names, '|'-separated)
    2  ISSNs
    3  Уровень Белого списка        White List level, 1 (best) to 4
    4  Исключен из БС РЦНИ          exclusion flag: 'Исключен' or 'Внимание ...'
    5  Причина исключения           reason text
    6  Подлежит стимулированию      eligible for publication incentive payments
    7  Категория журнала (РУДН)     RUDN category A-I
    8  Количество баллов            points to the author team
   12  SNIP 2023
   17  JIF 2023
   18  JIF percentile
   24  Страна издательства
"""
from __future__ import annotations

import argparse
import csv
import os
import sys

DEFAULT_WORKBOOK = os.environ.get(
    "RUDN_WORKBOOK",
    os.path.expanduser("~/journaldata/journals.xlsx"),
)

COLS = {
    "name": 1, "issn": 2, "level": 3, "flag": 4, "reason": 5,
    "incentive": 6, "category": 7, "points": 8, "snip": 12,
    "jif": 17, "jif_pct": 18, "scopus_subj": 22, "wos_subj": 23, "country": 24,
}


def load_rows(path: str):
    try:
        import openpyxl
    except ImportError:
        sys.exit("openpyxl is required: pip install openpyxl")
    if not os.path.exists(path):
        sys.exit(
            f"Workbook not found at {path}.\n"
            "Pass --workbook /path/to/list.xlsx or set RUDN_WORKBOOK.\n"
            "A pre-extracted shortlist for this project is in "
            "data/rudn_journal_shortlist.csv and needs no workbook."
        )
    wb = openpyxl.load_workbook(path, read_only=True, data_only=True)
    if "Список" not in wb.sheetnames:
        sys.exit(f"Sheet 'Список' not in workbook; found {wb.sheetnames}")
    ws = wb["Список"]
    it = ws.iter_rows(values_only=True)
    next(it, None)  # header
    for row in it:
        yield row


def fmt(row) -> str:
    def g(key):
        v = row[COLS[key]]
        return "" if v is None else str(v)

    cat = g("category") or "(none)"
    flag = g("flag")
    warn = ""
    if flag.startswith("Исключен"):
        warn = "  *** EXCLUDED FROM THE WHITE LIST — scores nothing ***"
    elif flag.startswith("Внимание"):
        warn = "  [caution: Elsevier open-access charges — submit via subscription route]"
    return (
        f"{g('name')}\n"
        f"  ISSN            {g('issn')}\n"
        f"  White List lvl  {g('level')}\n"
        f"  RUDN category   {cat}\n"
        f"  Points          {g('points') or '0'}\n"
        f"  SNIP 2023       {g('snip')[:6]}\n"
        f"  JIF 2023        {g('jif')}   (percentile {g('jif_pct')[:5]})\n"
        f"  Incentive       {g('incentive')}\n"
        f"  Country         {g('country')}\n"
        f"{warn}"
    )


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("query", nargs="*", help="journal name or fragment (case-insensitive)")
    ap.add_argument("--workbook", default=DEFAULT_WORKBOOK)
    ap.add_argument("--subject", help="filter on Scopus or WoS subject category text")
    ap.add_argument("--min-points", type=float, default=None)
    ap.add_argument("--exclude-flagged", action="store_true",
                    help="drop rows excluded from the White List")
    ap.add_argument("--csv", metavar="PATH", help="write matches to CSV instead of printing")
    args = ap.parse_args()

    if not args.query and not args.subject:
        ap.error("give a journal name, or --subject")

    needle = " ".join(args.query).upper()
    matches = []
    for row in load_rows(args.workbook):
        name = (row[COLS["name"]] or "").upper()
        if needle and needle not in name:
            continue
        if args.subject:
            subj = " ".join(
                str(row[COLS[k]] or "") for k in ("scopus_subj", "wos_subj")
            ).upper()
            if args.subject.upper() not in subj:
                continue
        pts = row[COLS["points"]]
        if args.min_points is not None and (pts is None or float(pts) < args.min_points):
            continue
        if args.exclude_flagged and str(row[COLS["flag"]] or "").startswith("Исключен"):
            continue
        matches.append(row)

    matches.sort(key=lambda r: -(r[COLS["points"]] or 0))

    if args.csv:
        with open(args.csv, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(list(COLS))
            for r in matches:
                w.writerow([r[i] for i in COLS.values()])
        print(f"{len(matches)} rows -> {args.csv}")
        return 0

    if not matches:
        print("No match. Journal names in the workbook are upper-case and sometimes hold "
              "several variants separated by '|'; try a shorter fragment.")
        return 1
    for r in matches[:40]:
        print(fmt(r))
        print("-" * 72)
    if len(matches) > 40:
        print(f"... and {len(matches) - 40} more; use --csv to get them all.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
