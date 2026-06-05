"""
Add 20 extreme-difficulty puzzles to each variant's pack_01 in puzzles.json.
Run: python3 add_extreme_puzzles.py
"""

import json, random, sys, time
from generate_puzzles import gen_one, VARIANTS

EXTREME_COUNT = 20
JSON_PATH = "puzzles.json"

random.seed()

print("="*54)
print("  Sudoku Plus — Extreme Pack Appender")
print(f"  Adding {EXTREME_COUNT} extreme puzzles to each of {len(VARIANTS)} variants")
print("="*54)

with open(JSON_PATH) as f:
    data = json.load(f)

for variant in VARIANTS:
    pack = data["packs"][variant]["pack_01"]
    start_idx = len(pack) + 1
    print(f"\n  {variant}  (currently {len(pack)} puzzles)...", flush=True)
    t0 = time.time()
    added = 0
    for i in range(EXTREME_COUNT):
        idx = start_idx + i
        pid = f"p01_{variant}_{idx:03d}"
        print(f"    {i+1}/{EXTREME_COUNT}", end="\r", flush=True)
        try:
            entry = gen_one(variant, "extreme")
            entry["id"] = pid
            pack.append(entry)
            added += 1
        except Exception as e:
            print(f"\n    !! puzzle {i+1} failed: {e}")
    elapsed = time.time() - t0
    print(f"    {added}/{EXTREME_COUNT} done  ({elapsed:.0f}s)          ")

with open(JSON_PATH, "w") as f:
    json.dump(data, f)

total = sum(len(data["packs"][v]["pack_01"]) for v in VARIANTS)
kb = len(json.dumps(data)) / 1024
print("\n" + "="*54)
print(f"  Saved: {JSON_PATH}")
print(f"  Total pack puzzles: {total}  ({EXTREME_COUNT*len(VARIANTS)} extreme added)")
print(f"  File size: {kb:.1f} KB")
print("="*54)
