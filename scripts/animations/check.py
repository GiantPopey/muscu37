"""Contrôle les 22 animations décrites dans spec.py (longueurs, sol, appuis, articulations, fluidité, rails).
Usage : python3 check.py   → code de sortie 1 s'il reste un défaut."""
import re, os, sys
from engine import S, check, hi_ok
src = open(os.path.join(os.path.dirname(__file__), "../../Muscu37/Anatomy.swift")).read()
prim = {m.group(1): re.findall(r'"(\w+)"', m.group(2)) for m in re.finditer(r'"(\w+)": \(\[([^\]]*)\]', src)}
bad = 0
for ex in S:
    e = check(ex) + ([] if hi_ok(ex, prim.get(ex, [])) else ["partie colorée ≠ muscle principal"])
    print(f"{ex:10s} {'OK' if not e else '; '.join(e)}"); bad += bool(e)
sys.exit(1 if bad else 0)
