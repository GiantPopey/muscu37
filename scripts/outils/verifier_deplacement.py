#!/usr/bin/env python3
"""Prouve qu'un découpage de fichiers ne fait que déplacer du code : mêmes lignes avant et après.
Usage : python3 scripts/outils/verifier_deplacement.py [référence git]  (par défaut origin/main)
Ignorés : lignes vides, imports, mot « private », lignes « extension X { », accolades seules et commentaires."""
import subprocess, sys, glob, re, collections
ref = sys.argv[1] if len(sys.argv) > 1 else "origin/main"
def git(*a): return subprocess.run(["git", *a], capture_output=True, text=True, check=True).stdout
def lignes(t):
    for l in t.split("\n"):
        l = l.strip().replace("private ", "")
        if l and l != "}" and not re.match(r"import |//|extension \w+ \{$", l): yield l
avant, apres = collections.Counter(), collections.Counter()
for f in git("ls-tree", "-r", "--name-only", ref, "Muscu37", "Muscu37Tests", "Muscu37UITests").split("\n"):
    if f.endswith(".swift"): avant.update(lignes(git("show", f"{ref}:{f}")))
for f in glob.glob("Muscu37*/**/*.swift", recursive=True): apres.update(lignes(open(f).read()))
for l, n in (avant - apres).items(): print("perdue  ", n, l[:140])
for l, n in (apres - avant).items(): print("ajoutée ", n, l[:140])
print(sum(avant.values()), "lignes avant,", sum(apres.values()), "après")
sys.exit(avant != apres)
