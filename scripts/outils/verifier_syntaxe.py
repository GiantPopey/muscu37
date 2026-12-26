#!/usr/bin/env python3
"""Contrôle de syntaxe Swift sans Mac (tree-sitter) : détecte accolades oubliées, parenthèses, etc.
Usage : python3 scripts/outils/verifier_syntaxe.py [fichiers.swift…]  (par défaut : tout le projet)
Sortie non nulle s'il y a une erreur. Ne remplace pas la compilation : seulement la syntaxe."""
import sys, glob, re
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
    # « $0 » dans une fermeture à paramètres nommés : accepté par la syntaxe, refusé par le compilateur (26/12)
    def dollars(n, nomme):
        if n.type == "lambda_literal": nomme = any(c.type == "lambda_function_type" for c in n.children)
        if nomme and not n.children and re.fullmatch(rb"\$\d", src[n.start_byte:n.end_byte]): errs.append(n)
        for c in n.children: dollars(c, nomme)
    dollars(tree.root_node, False)
    for n in errs[:3]:
        l, c = n.start_point
        line = src.split(b"\n")[l].decode(errors="replace").strip()
        print(f"{f}:{l+1}:{c+1}: {'manque ' + n.type if n.is_missing else 'syntaxe'} → {line[:100]}")
    bad += bool(errs)
print(f"{len(files)} fichiers, {bad} avec erreur(s)")
sys.exit(1 if bad else 0)
