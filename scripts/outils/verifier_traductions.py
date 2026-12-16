#!/usr/bin/env python3
"""Cherche le texte français qui resterait affiché dans l'app en anglais.

Liste chaque chaîne Swift qui ressemble à du français (accents ou mots courants)
et qui n'a pas de traduction dans en.lproj/Localizable.strings.
Usage : python3 scripts/outils/verifier_traductions.py [--strict]
--strict : code de sortie 1 s'il reste des chaînes non traduites (pour la CI).
"""
import re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "Muscu37"
EN = SRC / "en.lproj" / "Localizable.strings"

SPEC = re.compile(r"%(\d+\$)?(lld|ld|d|@|f|\.\d+f|lf|li|i|u|llu)")
def norm(s: str) -> str:
    return SPEC.sub("§", s.replace("%%", "%"))

def keys():
    txt = EN.read_text(encoding="utf-8")
    return {norm(m.group(1).encode().decode("unicode_escape").encode("latin-1").decode("utf-8"))
            for m in re.finditer(r'^"((?:[^"\\]|\\.)*)"\s*=', txt, re.M)}

FR_WORDS = re.compile(r"\b(le|la|les|des|du|de|une|un|et|ou|pour|sans|avec|séance|séances|série|séries|repos|semaine|jour|jours|fait|faire|aujourd|exercice|étape|toucher|réglages|annuler|terminer|enregistrer|passer|suivant|précédent|ajouter|supprimer|modifier|fermer|ouvrir|choisir|aucun|aucune|tout|tous|déjà|encore|rien|plus|moins|mois|année|poids|charge|reps|niveau|rang)\b", re.I)
ACCENT = re.compile(r"[éèêàâùûôîïçœÉÈÀÇ]")
LIT = re.compile(r'(?<![\w#])"((?:[^"\\\n]|\\.)*)"')
LOC_CALL = re.compile(r'(String\(localized:|\bL\(|Text\(|Button\(|Label\(|Toggle\(|Section\(|navigationTitle\(|confirmationDialog\(|alert\(|Picker\(|Stepper\(|TextField\(|Link\(|Menu\(|NavigationLink\(|LocalizedStringKey\(|accessibilityLabel\(Text\(|accessibilityHint\(Text\(|LocalizedStringKey = .*|title: |message: )\s*$')
SKIP_CALL = re.compile(r'(accessibilityIdentifier|Image|systemName|UserDefaults|forKey|Color|named|print|fatalError|assert|precondition|NSPredicate|hex|URL|key:|\.id\(|bundle|Notification|Logger|os_log|AppStorage|SceneStorage|ofType|withExtension|forResource|launchArguments|contains\("-)\s*\(?\s*$')

def interp_to_spec(s):
    # \(expr) → § (balanced parentheses)
    out, i = [], 0
    while i < len(s):
        if s.startswith("\\(", i):
            depth, j = 1, i + 2
            while j < len(s) and depth:
                depth += {"(": 1, ")": -1}.get(s[j], 0); j += 1
            out.append("§"); i = j
        else:
            out.append(s[i]); i += 1
    return "".join(out).replace('\\"', '"').replace("\\n", "\n")

# Mots identiques en anglais : pas besoin de traduction
SAME = {"Biceps", "Triceps", "Obliques", "Quadriceps", "Muscu 3/7", "MUSCU 3/7", "Pause", "≈ 2 min", "Date",
        "Shrugs", "Squat", "Leg extension", "Leg curl", "Face pull", "Hip thrust", " min", "Superset", "Champion",
        "Titan", "Chrome", "Gong", "Normal", "Motivation", "Vibrations", "3/7 × 2 cycles · ", "§ kcal", "Cycle §"}

def unbalanced(raw):
    """Littéral coupé par des guillemets dans une interpolation : \\(a ?? "b") n'est pas analysable ici."""
    depth, i = 0, 0
    while i < len(raw):
        if raw.startswith("\\(", i): depth += 1; i += 2; continue
        if depth and raw[i] == "(": depth += 1
        elif depth and raw[i] == ")": depth -= 1
        i += 1
    return depth != 0

def main():
    k = keys()
    missing = []
    for f in sorted(SRC.rglob("*.swift")):
        for n, line in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            code = line.split("//")[0] if '"' not in line.split("//")[0][-1:] else line
            stripped = line.strip()
            if stripped.startswith("//") or stripped.startswith("///"):
                continue
            for m in LIT.finditer(line):
                raw = m.group(1)
                before = line[:m.start()]
                if "//" in before and not '"' in before.split("//")[0][-1:]:
                    if before.find("//") < m.start() and before.count('"') % 2 == 0 and "//" in before.split('"')[-1]:
                        continue
                if SKIP_CALL.search(before):
                    continue
                if unbalanced(raw):
                    continue
                s = interp_to_spec(raw)
                if s in SAME:
                    continue
                text = SPEC.sub("", s)
                if not (ACCENT.search(text) or FR_WORDS.search(text) or LOC_CALL.search(before)):
                    continue
                if re.fullmatch(r"[a-z0-9_.\-]+", text):   # identifiants, symboles SF
                    continue
                if not re.search(r"[A-Za-zÀ-ÿ]{3}", text):
                    continue
                if norm(s) in k:
                    continue
                if "verbatim" in before[-12:]:
                    continue
                missing.append((f.relative_to(ROOT), n, s))
    # Textes d'autorisation (Santé, appareil photo…) : aussi traduits
    plist = (SRC / "en.lproj" / "InfoPlist.strings").read_text(encoding="utf-8")
    for key in re.findall(r"^\s+(NS\w+UsageDescription):", (ROOT / "project.yml").read_text(encoding="utf-8"), re.M):
        if f'"{key}"' not in plist:
            missing.append((pathlib.Path("Muscu37/en.lproj/InfoPlist.strings"), 0, key))
    for f, n, s in missing:
        print(f"{f}:{n}: {s!r}")
    print(f"\n{len(missing)} chaîne(s) française(s) sans traduction anglaise")
    if "--strict" in sys.argv and missing:
        sys.exit(1)

main()
