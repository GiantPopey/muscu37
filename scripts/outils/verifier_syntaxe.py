#!/usr/bin/env python3
"""Contrôle de syntaxe Swift sans Mac (tree-sitter) : détecte accolades oubliées, parenthèses, etc.
Usage : python3 scripts/outils/verifier_syntaxe.py [fichiers.swift…]  (par défaut : tout le projet)
Sortie non nulle s'il y a une erreur. Ne remplace pas la compilation : seulement la syntaxe."""
import sys, glob
try:
    import tree_sitter_swift as tss
    from tree_sitter import Language, Parser
except ImportError:
    print("tree-sitter absent : pip install tree-sitter tree-sitter-swift (contrôle sauté)"); sys.exit(0)
parser = Parser(Language(tss.language()))
files = sys.argv[1:] or [f for d in ("Muscu37", "Muscu37Tests", "Muscu37UITests", "MuscuWidgets", "Shared")
                         for f in glob.glob(f"{d}/**/*.swift", recursive=True)]
bad = 0
for f in files:
    src = open(f, "rb").read()
    tree = parser.parse(src)
    errs = []
    def walk(n):
        if n.type == "ERROR" or n.is_missing:
            errs.append(n)
            return
        for c in n.children: walk(c)
    walk(tree.root_node)
    for n in errs[:3]:
        l, c = n.start_point
        line = src.split(b"\n")[l].decode(errors="replace").strip()
        print(f"{f}:{l+1}:{c+1}: {'manque ' + n.type if n.is_missing else 'syntaxe'} → {line[:100]}")
    bad += bool(errs)
print(f"{len(files)} fichiers, {bad} avec erreur(s)")
sys.exit(1 if bad else 0)
