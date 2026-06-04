"""
Sudoku Plus — Puzzle Generator
================================
Generates puzzle packs and daily pools for all 5 variants.
Output: puzzles.json — drop directly into your Xcode project.

Variants:
  standard   Classic 9x9 Sudoku
  killer     9x9 with cage sum clues (no given digits)
  butterfly  Four overlapping 9x9 grids on a 12x12 board, digits 1-9
  mini       6x6 Sudoku
  irregular  9x9 with jigsaw-shaped regions

Usage:
  python3 generate_puzzles.py              # test run  (~3 min, 5 puzzles each)
  python3 generate_puzzles.py --full       # full run  (~2-4 hrs, 30+365 each)

Note on irregular: it's the slowest variant (~10-30s per puzzle) because
the jigsaw solver is more expensive. Run --fast to skip irregular during
development and add it in a separate pass.
"""

import json, random, copy, sys, time
from datetime import datetime, timezone

FULL_MODE  = "--full"  in sys.argv
FAST_MODE  = "--fast"  in sys.argv   # skip irregular
PACK_SIZE  = 30  if FULL_MODE else 3
DAILY_SIZE = 365 if FULL_MODE else 5
VARIANTS   = ["standard", "killer", "butterfly", "mini"] + \
             ([] if FAST_MODE else ["irregular"])

REMOVE = {"easy": 35, "medium": 45, "hard": 52}


# ══════════════════════════════════════════════════════════
#  SHARED
# ══════════════════════════════════════════════════════════

def empty(size=9):
    return [[0]*size for _ in range(size)]

def shuffled(seq):
    lst = list(seq); random.shuffle(lst); return lst


# ══════════════════════════════════════════════════════════
#  STANDARD VALIDATOR / FILLER / SOLVER
# ══════════════════════════════════════════════════════════

def valid_std(grid, r, c, num, size=9, bh=3, bw=3):
    if num in grid[r]: return False
    for i in range(size):
        if grid[i][c] == num: return False
    br, bc = (r//bh)*bh, (c//bw)*bw
    for rr in range(br, br+bh):
        for cc in range(bc, bc+bw):
            if grid[rr][cc] == num: return False
    return True

def fill_std(grid, size=9, bh=3, bw=3):
    for r in range(size):
        for c in range(size):
            if grid[r][c] == 0:
                for num in shuffled(range(1, size+1)):
                    if valid_std(grid, r, c, num, size, bh, bw):
                        grid[r][c] = num
                        if fill_std(grid, size, bh, bw): return True
                        grid[r][c] = 0
                return False
    return True

def count_std(grid, size=9, bh=3, bw=3, limit=2):
    count = [0]
    def _s(g):
        for r in range(size):
            for c in range(size):
                if g[r][c] == 0:
                    for num in range(1, size+1):
                        if valid_std(g, r, c, num, size, bh, bw):
                            g[r][c] = num; _s(g)
                            if count[0] >= limit: return
                            g[r][c] = 0
                    return
        count[0] += 1
    _s([row[:] for row in grid])
    return count[0]

def carve(solution, removals, size=9, bh=3, bw=3, count_fn=None):
    if count_fn is None:
        count_fn = lambda g: count_std(g, size, bh, bw)
    puzzle = copy.deepcopy(solution)
    for r, c in shuffled([(r,c) for r in range(size) for c in range(size)]):
        if removals <= 0: break
        bak = puzzle[r][c]; puzzle[r][c] = 0
        if count_fn(puzzle) == 1:
            removals -= 1
        else:
            puzzle[r][c] = bak
    return puzzle


# ══════════════════════════════════════════════════════════
#  STANDARD
# ══════════════════════════════════════════════════════════

def gen_standard(diff="medium"):
    sol = empty(); fill_std(sol)
    puz = carve(sol, REMOVE[diff])
    return {"puzzle": puz, "solution": sol}


# ══════════════════════════════════════════════════════════
#  MINI (6×6)
# ══════════════════════════════════════════════════════════

def gen_mini(diff="medium"):
    sol = empty(6); fill_std(sol, 6, 2, 3)
    remove = {"easy": 18, "medium": 22, "hard": 26}[diff]
    puz = carve(sol, remove, 6, 2, 3)
    return {"puzzle": puz, "solution": sol, "size": 6}


# ══════════════════════════════════════════════════════════
#  KILLER
# ══════════════════════════════════════════════════════════

def make_cages(solution):
    size = 9
    done = [[False]*size for _ in range(size)]
    cages = []
    def adj(r,c):
        return [(r+dr,c+dc) for dr,dc in [(-1,0),(1,0),(0,-1),(0,1)]
                if 0<=r+dr<size and 0<=c+dc<size]
    for r in range(size):
        for c in range(size):
            if done[r][c]: continue
            cage = [(r,c)]; done[r][c] = True
            target = random.randint(2,4)
            front = [n for n in adj(r,c) if not done[n[0]][n[1]]]
            while len(cage) < target and front:
                pr,pc = random.choice(front)
                if not done[pr][pc]:
                    cage.append((pr,pc)); done[pr][pc] = True
                front = list({n for cell in cage for n in adj(*cell)
                              if not done[n[0]][n[1]]})
            total = sum(solution[cr][cc] for cr,cc in cage)
            cages.append({"cells": [[cr,cc] for cr,cc in cage], "sum": total})
    for r in range(size):
        for c in range(size):
            if not done[r][c]:
                cages.append({"cells":[[r,c]],"sum":solution[r][c]})
    return cages

def gen_killer(diff="medium"):
    sol = empty(); fill_std(sol)
    return {"puzzle": empty(), "solution": sol, "cages": make_cages(sol)}


# ══════════════════════════════════════════════════════════
#  BUTTERFLY (12×12, four overlapping 9×9 sub-grids)
# ══════════════════════════════════════════════════════════
#
#  Sub-grids (row_offset, col_offset):
#    A = (0, 0)  rows 0-8,  cols 0-8
#    B = (0, 3)  rows 0-8,  cols 3-11
#    C = (3, 0)  rows 3-11, cols 0-8
#    D = (3, 3)  rows 3-11, cols 3-11
#
#  Each sub-grid independently satisfies standard 9×9 sudoku rules.

_BUTTERFLY_GRIDS = [(0, 0), (0, 3), (3, 0), (3, 3)]

def butterfly_cands(g, r, c):
    cands = set(range(1, 10))
    for (ro, co) in _BUTTERFLY_GRIDS:
        if not (ro <= r < ro+9 and co <= c < co+9):
            continue
        for cc in range(co, co+9):
            cands.discard(g[r][cc])
        for rr in range(ro, ro+9):
            cands.discard(g[rr][c])
        br = ro + ((r - ro) // 3) * 3
        bc = co + ((c - co) // 3) * 3
        for rr in range(br, br+3):
            for cc in range(bc, bc+3):
                cands.discard(g[rr][cc])
    return cands

def fill_butterfly(g):
    best = None
    for r in range(12):
        for c in range(12):
            if g[r][c] == 0:
                cands = butterfly_cands(g, r, c)
                if not cands:
                    return False
                if best is None or len(cands) < len(best[2]):
                    best = (r, c, cands)
                    if len(cands) == 1:
                        break
        if best and len(best[2]) == 1:
            break
    if best is None:
        return True
    r, c, cands = best
    for num in shuffled(cands):
        g[r][c] = num
        if fill_butterfly(g):
            return True
        g[r][c] = 0
    return False

def count_butterfly(g, limit=2):
    count = [0]
    def _s(g):
        if count[0] >= limit:
            return
        best = None
        for r in range(12):
            for c in range(12):
                if g[r][c] == 0:
                    cands = butterfly_cands(g, r, c)
                    if not cands:
                        return
                    if best is None or len(cands) < len(best[2]):
                        best = (r, c, cands)
                        if len(cands) == 1:
                            break
            if best and len(best[2]) == 1:
                break
        if best is None:
            count[0] += 1
            return
        r, c, cands = best
        for num in cands:
            g[r][c] = num
            _s(g)
            if count[0] >= limit:
                g[r][c] = 0
                return
            g[r][c] = 0
    _s([row[:] for row in g])
    return count[0]

def gen_butterfly(diff="medium"):
    remove = {"easy": 62, "medium": 80, "hard": 92}[diff]
    for _ in range(20):
        sol = empty(12)
        if not fill_butterfly(sol):
            continue
        puz = carve(sol, remove, 12, count_fn=count_butterfly)
        return {"puzzle": puz, "solution": sol}
    raise RuntimeError("butterfly fill failed")


# ══════════════════════════════════════════════════════════
#  IRREGULAR
# ══════════════════════════════════════════════════════════

def make_regions():
    """9 connected regions of exactly 9 cells each."""
    size=9
    def nbrs(idx):
        r,c=divmod(idx,size)
        return [nr*size+nc for dr,dc in[(-1,0),(1,0),(0,-1),(0,1)]
                for nr,nc in[(r+dr,c+dc)] if 0<=nr<size and 0<=nc<size]

    for _ in range(200):
        regions=[-1]*(size*size)
        rcells=[[] for _ in range(size)]
        seeds=shuffled(range(size*size))[:size]
        for i,s in enumerate(seeds):
            regions[s]=i; rcells[i].append(s)
        fronts=[set() for _ in range(size)]
        for i in range(size):
            for n in nbrs(seeds[i]):
                if regions[n]==-1: fronts[i].add(n)
        remaining=size*size-size
        stalls=0
        while remaining>0:
            eligible=[(len(rcells[i]),i) for i in range(size)
                      if len(rcells[i])<size and fronts[i]]
            if not eligible:
                for i in range(size): fronts[i]=set()
                for cell in range(size*size):
                    if regions[cell]==-1:
                        for n in nbrs(cell):
                            ri=regions[n]
                            if ri!=-1 and len(rcells[ri])<size:
                                fronts[ri].add(cell)
                eligible=[(len(rcells[i]),i) for i in range(size)
                          if len(rcells[i])<size and fronts[i]]
                if not eligible:
                    stalls+=1
                    if stalls>5: break
                    continue
            _,reg=min(eligible)
            placed=False
            for cell in shuffled(fronts[reg]):
                if regions[cell]==-1:
                    regions[cell]=reg; rcells[reg].append(cell); remaining-=1
                    fronts[reg].discard(cell)
                    for n in nbrs(cell):
                        if regions[n]==-1: fronts[reg].add(n)
                    placed=True; break
            if not placed:
                fronts[reg]={c for c in fronts[reg] if regions[c]==-1}
        for cell in range(size*size):
            if regions[cell]==-1:
                under=[i for i in range(size) if len(rcells[i])<size]
                if under:
                    reg=min(under,key=lambda i:len(rcells[i]))
                    regions[cell]=reg; rcells[reg].append(cell)
        if all(r>=0 for r in regions) and all(len(rc)==size for rc in rcells):
            return regions
    raise RuntimeError("make_regions failed")

def build_region_lookup(regions):
    size=9
    rm=[[] for _ in range(size)]
    for idx,reg in enumerate(regions): rm[reg].append(idx)
    return [rm[regions[i]] for i in range(size*size)]

def valid_irreg(g,r,c,num,regions,cl,size=9):
    if not valid_std(g,r,c,num,size): return False
    for idx in cl[r*size+c]:
        rr,rc=divmod(idx,size)
        if g[rr][rc]==num: return False
    return True

def fill_irreg(g,regions,cl,size=9):
    for r in range(size):
        for c in range(size):
            if g[r][c]==0:
                for num in shuffled(range(1,size+1)):
                    if valid_irreg(g,r,c,num,regions,cl):
                        g[r][c]=num
                        if fill_irreg(g,regions,cl): return True
                        g[r][c]=0
                return False
    return True

def count_irreg(g,regions,cl,size=9,limit=2):
    count=[0]
    def _s(g):
        for r in range(size):
            for c in range(size):
                if g[r][c]==0:
                    for num in range(1,size+1):
                        if valid_irreg(g,r,c,num,regions,cl):
                            g[r][c]=num; _s(g)
                            if count[0]>=limit: return
                            g[r][c]=0
                    return
        count[0]+=1
    _s([row[:] for row in g])
    return count[0]

def gen_irregular(diff="medium"):
    for _ in range(15):
        try: regions=make_regions()
        except: continue
        cl=build_region_lookup(regions)
        sol=empty()
        if not fill_irreg(sol,regions,cl): continue
        puz=carve(sol,REMOVE[diff],count_fn=lambda g:count_irreg(g,regions,cl))
        return {"puzzle":puz,"solution":sol,"regions":regions}
    raise RuntimeError("irregular failed")


# ══════════════════════════════════════════════════════════
#  DISPATCH
# ══════════════════════════════════════════════════════════

GENS = {
    "standard":  gen_standard,
    "killer":    gen_killer,
    "butterfly": gen_butterfly,
    "mini":      gen_mini,
    "irregular": gen_irregular,
}

def gen_one(variant, diff="medium"):
    data = GENS[variant](diff)
    data["variant"] = variant
    data["difficulty"] = diff
    return data


# ══════════════════════════════════════════════════════════
#  MAIN
# ══════════════════════════════════════════════════════════

if __name__=="__main__":
    random.seed()

    print("="*54)
    print("  Sudoku Plus — Puzzle Generator")
    print(f"  Mode: {'FULL' if FULL_MODE else 'TEST'}"
          f"{'  (no irregular)' if FAST_MODE else ''}")
    print(f"  Variants: {', '.join(VARIANTS)}")
    print(f"  Pack size: {PACK_SIZE}  |  Daily pool: {DAILY_SIZE}")
    print("="*54)

    output = {
        "meta": {
            "generated_at": datetime.now(timezone.utc).isoformat(),
            "version": "1.0",
            "variants": VARIANTS,
            "pack_size": PACK_SIZE,
            "daily_size": DAILY_SIZE,
        },
        "packs":  {v:{} for v in VARIANTS},
        "daily":  {v:[] for v in VARIANTS},
    }

    diffs_pack  = (["easy"]*10+["medium"]*12+["hard"]*8)[:PACK_SIZE]
    diffs_daily = (["easy"]*80+["medium"]*185+["hard"]*100)[:DAILY_SIZE]
    random.shuffle(diffs_daily)

    for section, size, diffs in [("Starter Packs", PACK_SIZE, diffs_pack),
                                   ("Daily Pools",   DAILY_SIZE, diffs_daily)]:
        print(f"\n[ {section} ]\n")
        for variant in VARIANTS:
            print(f"  {variant}...", flush=True)
            results=[]
            t0=time.time()
            for i,diff in enumerate(diffs):
                print(f"    {i+1}/{size}", end="\r", flush=True)
                pid = f"{'daily' if section=='Daily Pools' else 'p01'}_{variant}_{i+1:03d}"
                try:
                    entry=gen_one(variant,diff)
                    entry["id"]=pid
                    results.append(entry)
                except Exception as e:
                    print(f"\n    !! {i+1} failed: {e}")
            elapsed=time.time()-t0
            print(f"    {len(results)}/{size} done  ({elapsed:.0f}s)          ")
            if section=="Starter Packs":
                output["packs"][variant]["pack_01"]=results
            else:
                output["daily"][variant]=results

    outfile="puzzles.json"
    with open(outfile,"w") as f:
        json.dump(output,f)

    total = sum(len(output["packs"][v].get("pack_01",[])) for v in VARIANTS) + \
            sum(len(output["daily"][v]) for v in VARIANTS)
    kb = len(json.dumps(output))/1024

    print("\n"+"="*54)
    print(f"  Output:         {outfile}")
    print(f"  Total puzzles:  {total}")
    print(f"  File size:      {kb:.1f} KB")
    print("="*54)
    print("""
Next steps:
  --fast flag skips irregular for quicker dev runs
  --full flag generates 30 packs + 365 daily puzzles

  Xcode setup:
    1. Drag puzzles.json into your project navigator
    2. Check 'Add to target' in the dialog
    3. Load in Swift:
         let url = Bundle.main.url(forResource: "puzzles",
                                   withExtension: "json")!
         let data = try Data(contentsOf: url)

  Daily puzzle Swift snippet:
    let dayOfYear = Calendar.current.ordinality(
        of: .day, in: .year, for: .now) ?? 1
    let index = (dayOfYear - 1) % dailyPool.count
    let todaysPuzzle = dailyPool[index]
""")
