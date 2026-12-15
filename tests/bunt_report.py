"""Sums up a tests/bunt_report.gd play-by-play: how bunts came off the bat and how they ended.
    godot --headless --fixed-fps 60 --path . -s tests/bunt_report.gd -- minutes=20 > bunt.log
    python tests/bunt_report.py bunt.log
"""
import re
import sys
from collections import Counter

lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().splitlines()
plays = []
cur = None
empty = True   # bases empty before this pitch
for ln in lines:
    if "half inning starts" in ln:
        empty = True
    m = re.search(r"play over, bases \[(.*?)\]", ln)
    if m:
        empty = all(x.strip() == "-1" for x in m.group(1).split(","))
    if "] bunt" in ln:
        cur = {"fielded": None, "result": None, "foul": False, "batted": None, "empty": empty}
        plays.append(cur)
        continue
    if cur is None:
        continue
    m = re.search(r"BATTED la=(-?\d+) ev=([\d.]+) land=([\d.]+) hang=([\d.]+) ang=(-?\d+)", ln)
    if m and cur["batted"] is None:
        cur["batted"] = tuple(float(x) for x in m.groups())
    elif ("fielded by" in ln or "caught by" in ln) and cur["fielded"] is None:
        cur["fielded"] = ln.split(" by ")[1].strip()
        if "caught by" in ln:
            cur["result"] = "POP OUT"
    elif "error:" in ln and cur["result"] is None:
        cur["error"] = True
    elif "] foul" in ln or "foul bunt" in ln:
        cur["foul"] = True
        cur = None
    elif "AB_RESULT" in ln and cur["result"] is None:
        cur["result"] = ln.split("AB_RESULT ")[1].split()[0]
    elif "play over" in ln:
        cur = None

misses = sum("BUNT MISSED" in ln for ln in lines)
n = len(plays)
print(f"bunts {n}, missed {misses}, foul {sum(p['foul'] for p in plays)}")
fair = [p for p in plays if not p["foul"]]
res = Counter(p["result"] for p in fair)
print("fair bunts:", len(fair), dict(res))
solo = [p for p in fair if p["empty"]]
print("  with the bases empty:", len(solo), dict(Counter(p["result"] for p in solo)))
print("fielded by:", dict(Counter(p["fielded"] for p in fair)))
print("errors:", sum(1 for p in fair if p.get("error")))
b = [p["batted"] for p in plays if p["batted"]]
if b:
    for i, name in enumerate(["launch", "speed", "first bounce", "hang", "angle"]):
        v = sorted(x[i] for x in b)
        print(f"{name:12s} min {v[0]:6.1f}  median {v[len(v)//2]:6.1f}  max {v[-1]:6.1f}")
