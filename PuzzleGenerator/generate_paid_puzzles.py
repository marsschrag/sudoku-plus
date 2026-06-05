"""
Sudoku Plus — Paid Pack Generator
===================================
Generates paid_puzzles1.json with 50 puzzles of each variant.
These become pack_02 for each variant in the app.

Usage:
  python3 generate_paid_puzzles.py          # full run (~40 min)
  python3 generate_paid_puzzles.py --test   # test run (5 each, fast)
"""

import json, time, random, sys
from datetime import datetime, timezone
from generate_puzzles import gen_one, VARIANTS

TEST_MODE = "--test" in sys.argv
PACK_SIZE = 5 if TEST_MODE else 50

# 10 easy / 10 medium / 15 hard / 15 extreme  (totals 50)
_DIFFS_FULL = ["easy"] * 10 + ["medium"] * 10 + ["hard"] * 15 + ["extreme"] * 15
_DIFFS_TEST = ["easy", "medium", "hard", "extreme", "extreme"]
DIFFS = _DIFFS_TEST if TEST_MODE else _DIFFS_FULL

if __name__ == "__main__":
    random.seed()

    print("=" * 54)
    print("  Sudoku Plus — Paid Pack Generator")
    print(f"  Mode: {'TEST' if TEST_MODE else 'FULL'}")
    print(f"  Puzzles per variant: {PACK_SIZE}")
    print("=" * 54)

    output = {
        "meta": {
            "generated_at": datetime.now(timezone.utc).isoformat(),
            "version": "1.0",
            "variants": VARIANTS,
            "pack_size": PACK_SIZE,
            "daily_size": 0,
        },
        "packs": {v: {} for v in VARIANTS},
        "daily": {v: [] for v in VARIANTS},
    }

    for variant in VARIANTS:
        print(f"\n  {variant}...", flush=True)
        diffs = list(DIFFS)
        random.shuffle(diffs)
        results = []
        t0 = time.time()
        for i, diff in enumerate(diffs):
            print(f"    {i + 1}/{len(diffs)}", end="\r", flush=True)
            pid = f"p02_{variant}_{i + 1:03d}"
            try:
                entry = gen_one(variant, diff)
                entry["id"] = pid
                results.append(entry)
            except Exception as e:
                print(f"\n    !! {i + 1} failed: {e}")
        elapsed = time.time() - t0
        print(f"    {len(results)}/{len(diffs)} done  ({elapsed:.0f}s)          ")
        output["packs"][variant]["pack_02"] = results

    outfile = "paid_puzzles1.json"
    with open(outfile, "w") as f:
        json.dump(output, f)

    total = sum(len(output["packs"][v].get("pack_02", [])) for v in VARIANTS)
    kb = len(json.dumps(output)) / 1024

    print("\n" + "=" * 54)
    print(f"  Output:         {outfile}")
    print(f"  Total puzzles:  {total}")
    print(f"  File size:      {kb:.1f} KB")
    print("=" * 54)
    print("""
Next steps:
  1. Drop paid_puzzles1.json into Xcode (check 'Add to target')
  2. In App Store Connect, create 4 non-consumable IAPs at $0.99 each:
       com.yourname.sudokuplus.pack.standard.02
       com.yourname.sudokuplus.pack.killer.02
       com.yourname.sudokuplus.pack.butterfly.02
       com.yourname.sudokuplus.pack.mini.02
  3. Replace "yourname" in IAPManager.swift with your real bundle prefix
  4. For Simulator testing: File > New > StoreKit Configuration File in Xcode
""")
