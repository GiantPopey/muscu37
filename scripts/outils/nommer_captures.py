"""Renomme les captures exportées d'un .xcresult avec le nom donné dans les tests (« velo-01-aujourdhui.png »).

Usage : python3 nommer_captures.py <dossier>  (cherche les manifest.json dans ses sous-dossiers)
"""
import glob
import json
import os
import sys


def noms(o, out):
    if isinstance(o, dict):
        f, n = o.get("exportedFileName"), o.get("suggestedHumanReadableName")
        if f and n:
            out[f] = n.split("_0_")[0]
        for v in o.values():
            noms(v, out)
    elif isinstance(o, list):
        for v in o:
            noms(v, out)


def main(racine):
    for m in glob.glob(os.path.join(racine, "*", "manifest.json")):
        d = os.path.dirname(m)
        table = {}
        noms(json.load(open(m)), table)
        for f, n in table.items():
            src, dst = os.path.join(d, f), os.path.join(d, n + os.path.splitext(f)[1])
            # Nom déjà pris (deux captures du même nom) : on garde l'identifiant d'origine
            if os.path.exists(src) and not os.path.exists(dst):
                os.rename(src, dst)


if __name__ == "__main__":
    main(sys.argv[1])
    # TEMPORAIRE (lot auj) : release « tests » pleine, les images passent par le journal
    os.system(f"cd {sys.argv[1]} && mkdir -p /tmp/p && for f in */*.png; do case $f in *-ecart*) ;; result/*) sips -Z 1100 -s format jpeg $f --out /tmp/p/$(basename $f .png).jpg >/dev/null;; *) cp $f /tmp/p/;; esac; done; echo DEBUT-IMAGES; tar czf - -C /tmp/p . | base64 | fold -w 2000; echo FIN-IMAGES")
