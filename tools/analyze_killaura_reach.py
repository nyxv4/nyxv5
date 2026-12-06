#!/usr/bin/env python3
"""Offline analysis for killaura calibration CSVs.

Reads the CSV written by the killaura calibration logger and estimates
the distance at which the server's hit rate starts dropping — i.e. the
measured ServerAcceptedReach instead of an assumed one.

Usage:
    python tools/analyze_killaura_reach.py newvape/killaura_cal.csv
    python tools/analyze_killaura_reach.py cal.csv --bucket 1 --min-hits 3

How it works:
  * Rows are grouped per target (userId+name) and ordered by time.
  * A "hit" is inferred when a target's hp is lower on a later row than on
    the previous row for that target. The attack on the earlier row is
    credited at that row's distStuds.
  * Hit rate is computed per distance bucket. The estimated reach is the
    largest bucket distance whose hit rate stays at or above --threshold.
"""

import argparse
import csv
import sys
from collections import defaultdict


def load_rows(path):
    rows = []
    with open(path, newline="", encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            try:
                rows.append({
                    "time": float(r["time"]),
                    "seq": int(r["seq"]),
                    "key": (r["userId"], r["name"]),
                    "dist": float(r["distStuds"]),
                    "pred": float(r["predOffsetStuds"]),
                    "ping": int(r["pingMs"]),
                    "hp": float(r["hp"]),
                })
            except (KeyError, ValueError) as e:
                print(f"skipping malformed row: {r} ({e})", file=sys.stderr)
    rows.sort(key=lambda r: (r["key"], r["time"]))
    return rows


def attribute_hits(rows):
    """Return list of (dist, hit) per attack with an observable outcome.

    Rows are already grouped by target and sorted by time. Attack j's
    outcome is decided by comparing hp on row j vs row j+1 for the same
    target: a drop means attack j (at row j's distance) registered a hit.
    The final attack per target has no observable outcome and is skipped.
    """
    credited = []
    last = {}
    for r in rows:
        prev = last.get(r["key"])
        if prev is not None:
            credited.append((prev["dist"], r["hp"] < prev["hp"] - 1e-6))
        last[r["key"]] = r
    return credited


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv", help="path to killaura calibration CSV")
    ap.add_argument("--bucket", type=float, default=1.0, help="distance bucket size in studs (default 1)")
    ap.add_argument("--min-samples", type=int, default=3, help="min attacks in a bucket to trust its rate (default 3)")
    ap.add_argument("--threshold", type=float, default=0.5, help="hit-rate threshold for 'accepted' (default 0.5)")
    args = ap.parse_args()

    rows = load_rows(args.csv)
    if not rows:
        print("no data rows found")
        return 1

    credited = attribute_hits(rows)
    buckets = defaultdict(lambda: [0, 0])  # dist bucket -> [hits, total]
    for dist, hit in credited:
        if dist is None:
            continue
        b = int(dist // args.bucket) * args.bucket
        buckets[b][1] += 1
        if hit:
            buckets[b][0] += 1

    print(f"{'dist<=':>7} {'hits':>5} {'attacks':>8} {'hitrate':>8}")
    last_good = None
    drop_at = None
    for b in sorted(buckets):
        hits, total = buckets[b]
        rate = hits / total if total else 0.0
        flag = ""
        if total >= args.min_samples:
            if rate >= args.threshold:
                last_good = b + args.bucket
            elif drop_at is None:
                drop_at = b
                flag = "  <-- hit rate drops here"
        print(f"{b + args.bucket:7.1f} {hits:5d} {total:8d} {rate:8.0%}{flag}")

    print()
    if last_good is not None:
        print(f"estimated ServerAcceptedReach ~= {last_good:.1f} studs")
        print("set libraries/killaura.lua Config.ServerAcceptedReach to this value")
    else:
        print("not enough data to estimate reach (need more attacks per bucket)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
