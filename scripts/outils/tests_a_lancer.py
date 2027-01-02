#!/usr/bin/env python3
"""Règle 16 : quels parcours du robot lancer pendant le codage, selon les fichiers modifiés.
Usage : python3 scripts/outils/tests_a_lancer.py [référence git]  (par défaut origin/main) → liste pour « inputs[seuls] »
        python3 scripts/outils/tests_a_lancer.py --verifier      → tout fichier a sa ligne, tout test nommé existe
Les tests de logique passent toujours tous (24 s). Le test global du « Build » reste complet."""
import glob, os, re, subprocess, sys
ALERTE, RELECTURE, PLAFOND = 350, 400, 450  # lignes par fichier : signalé, puis découpage à proposer, puis envoi bloqué
TABLE = {  # noms de fichiers : parcours
    "TodayView TodaySeance AccueilQuestions AccueilCarte AccueilListe Avancement LancementCoach StoreFile Rattrapage": "SeanceUITests/testAbandonnerPuisRestaurer SeanceUITests/testSeanceEnregistreeResteAffichee SeanceUITests/testAutreSeanceEnCours",
    "PleinEcran EtapePlein FinPlein": "AccueilTests",
    "Essai EssaiView EssaiSeries EssaiVue": "EssaiGuideTests",
    "CatchUpSheet": "SeanceUITests/testSeanceContinueeSansLAppli SeanceUITests/testReprendreSansRienCocher",
    "ReturnSheet AdviceSheet ConseilSheet StoreConseils": "SeanceUITests/testRetourApresUnePause SeanceUITests/testChargesARevoir",
    "CarteEtape GlisserLigne Annulation ResultSheet Volume": "EditionTests/testGlisserUneEtape EditionTests/testGlisserUnExerciceDePartout EditionTests/testRetirerAujourdhuiPuisRemettre EditionTests/testTempoDUnExercice",
    "StepFeelSheet EtapeSuivante MachinePrise ChargeCapsule CoachFin StoreSeance VeloOuvert": "SeanceUITests/testCotesPuisFinDEtape SeanceUITests/testArreterLEtapeNoteCeQuiEstFait",
    "CoachView CoachPages CoachRepos CoachPoste CoachEngine CoachSeries CoachChronos CoachFeuilles CoachActivite MemoBubble MemoView": "SeanceUITests/testCotesPuisFinDEtape SeanceUITests/testCompteDesSeries EchauffementTests/testChronoQuiMonteEtFait AuditBoutonsTests/testCoachAllerRefaireSerie",
    "CoachGestes": "CoachBordsTests GlissementCoachTests",
    "CoachAuto Tempo": "SeriesAutoTests EditionTests/testTempoDUnExercice",
    "MiniCoachBar": "SeanceUITests/testAbandonnerPuisRestaurer",
    "CardioFields": "VeloTests AuditBoutonsTests/testAjouterLesDeuxVelos",
    "Program ProgrammeModele": "SeanceUITests/testCotesPuisFinDEtape VeloTests EchauffementTests/testChargesDApprocheSuiventLaCharge",
    "ProgramViews EditeurEtape Bibliotheque": "EditionTests SeanceUITests/testCreerExerciceUnCote AuditBoutonsTests/testAjouterLesDeuxVelos",
    "ProgressScreen ProgresPages ProgresCharges PoidsPage CardioPage CalendarCard CalendrierVues MonthScroller LogEditor EntryEditor StoreJournal SessionSummarySheet": "AuditBoutonsTests/testCalendrierPrecedentSuivant AuditBoutonsTests/testSeancePasseeAnnulerEnregistrerSupprimer ParcoursTests",
    "Serie SerieView FlammePage RappelSerie": "FlammeTests SeanceUITests/testAcheterUnGlacon",
    "BarreOnglets": "AuditBoutonsTests/testNiveauOuvreLesRangs ParcoursTests",
    "RanksView RangBadge Recompenses Rewards Celebration FinSeance NouveauNiveau Tourbillon Demolition Chiffres Semaine BarreChargee": "AuditBoutonsTests/testNiveauOuvreLesRangs ParcoursTests",
    "ProfileView EnTete DataSheets": "SauvegardeTests AuditBoutonsTests/testPhotoRecadrer AuditBoutonsTests/testReinitialiserEtExporter AuditBoutonsTests/testNiveauOuvreLesRangs",
    "SettingsView SantePage VoixPage PageReglages Absences Rappels RappelsView Reglages Relances Recap": "AuditBoutonsTests/testReglagesAbsenceEtapeAide SauvegardeTests SeriesAutoTests/testReglageSeriesAuto",
    "ReglagesSauvegarde Sauvegarde StoreSauvegarde": "SauvegardeTests SeanceUITests/testImporter AuditBoutonsTests/testReinitialiserEtExporter",
    "Store Modeles ModelesFichier RootView Muscu37App Theme Composants Localizable": "ParcoursTests SeanceUITests/testAbandonnerPuisRestaurer SauvegardeTests",
    # Couverts par la logique, ou pas testables dans le simulateur
    "Repos AnimData Anatomy MusclesViews ExerciseAnim Sound SonsFichiers Haptics VoixCoach Sante SanteCalories SanteEcriture SanteCorrection SanteCoffre CorrigerSante Renouvellement": "",
}
CARTE = {f: t.split() for fs, t in TABLE.items() for f in fs.split()}
nom = lambda p: os.path.splitext(os.path.basename(p))[0]
if "--verifier" in sys.argv:
    src = "\n".join(open(f).read() for f in glob.glob("Muscu37UITests/*.swift"))
    err = [f"sans ligne dans la table : {f}" for f in map(nom, glob.glob("Muscu37/*.swift")) if f not in CARTE]
    err += [f"fichier disparu : {f}" for f in CARTE if f != "Localizable" and not os.path.exists(f"Muscu37/{f}.swift")]
    for t in sorted({t for v in CARTE.values() for t in v}):
        c, _, m = t.partition("/")
        if not re.search(rf"class {c}\b", src) or m and not re.search(rf"func {m}\(", src): err.append(f"test introuvable : {t}")
    for t in re.findall(r"^Muscu37UITests/(\w+/\w+)", open("scripts/outils/robot_nuit.txt").read(), re.M):
        if not re.search(rf"func {t.split('/')[1]}\(", src): err.append(f"robot_nuit.txt, test introuvable : {t}")
    err += [f"{f} : « @testable import Muscu37 » manque" for f in glob.glob("Muscu37Tests/*.swift") if "@testable import Muscu37" not in open(f).read()]
    taille = {f: sum(1 for _ in open(f)) for f in glob.glob("Muscu37*/*.swift") if nom(f) != "AnimData"}  # dessins écrits par un script
    err += [f"{f} : {n} lignes, plafond {PLAFOND} dépassé. Proposition : python3 scripts/outils/decouper.py {f}" for f, n in taille.items() if n > PLAFOND]
    for f, n in taille.items():
        if RELECTURE < n <= PLAFOND: print(f"À DÉCOUPER : {f} ({n} lignes, envoi bloqué à {PLAFOND}) → python3 scripts/outils/decouper.py {f}", file=sys.stderr)
        elif ALERTE < n <= RELECTURE: print(f"Bientôt trop long : {f} ({n} lignes)", file=sys.stderr)
    # Langue dont des textes sont plus longs que l'anglais : ses images sont testées aussi (les clés sont en français)
    paires = re.findall(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', open("Muscu37/en.lproj/Localizable.strings").read(), re.M)
    en, ci = dict(paires), open(".github/workflows/livraison.yml").read()
    for d in glob.glob("Muscu37/*.lproj"):
        l = os.path.basename(d)[:-6]
        if l == "en": continue
        f = f"{d}/Localizable.strings"
        textes = {k: k for k in en} if l == "fr" else dict(re.findall(r'^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";', open(f).read(), re.M)) if os.path.exists(f) else {}
        if any(len(v) > len(en.get(k, v)) for k, v in textes.items()) and not re.search(rf'LANGUES="[^"]*\b{l}\b', ci):
            err.append(f"langue « {l} » plus longue que l'anglais : l'ajouter à LANGUES (livraison.yml) avec ses images de référence")
    # Un parcours passé à la nuit ne doit emporter aucun bouton : chaque identifiant qu'il touche est touché par un test d'avant publication
    TEXTES = {"chrono", "conseils-echauffement", "serie-detail"}  # rien à toucher : vus dans les images
    nuit = {t.split("/")[-1] for t in re.findall(r"^Muscu37UITests/(\S+)", open("scripts/outils/robot_nuit.txt").read(), re.M)}
    corps = {m[1]: m[2] for m in re.finditer(r"func (test\w+)\(.*?\{\n(.*?)\n    \}", src, re.S)}
    garde = src
    for n in nuit: garde = garde.replace(corps.get(n, "\0"), "")
    avant = "\n".join([garde] + [open(f).read() for f in glob.glob("Muscu37Tests/*.swift")])
    app = "\n".join(open(f).read() for f in glob.glob("Muscu37/*.swift"))
    # shortcut: un identifiant cité compte comme touché ; relire BoutonsTests si un bouton semble oublié
    for i in sorted({i for n in nuit for i in re.findall(r'\["([a-z][A-Za-z0-9-]+)"\]', corps.get(n, ""))} - TEXTES):
        cherche = f'"{i}"' if f'"{i}"' in app else f'"{i.rsplit("-", 1)[0]}-'   # « retirer-poulPecs » : écrit "retirer-\\(x)" dans l'appli
        if cherche in app and cherche not in avant: err.append(f"{cherche} n'est plus touché avant publication : l'ajouter à BoutonsTests")
    print("\n".join(err) or "Table complète"); sys.exit(bool(err))
ref = next((a for a in sys.argv[1:] if a[0] != "-"), "origin/main")
modifies = subprocess.run(["git", "diff", "--name-only", ref, "--", "Muscu37", "Muscu37UITests"], capture_output=True, text=True, check=True).stdout.split()
choix = set()
for f in modifies:
    if f.startswith("Muscu37UITests/"): choix |= set(re.findall(r"final class (\w+): RobotTestCase", open(f).read())) if os.path.exists(f) else set()
    else: choix |= set(CARTE.get(nom(f), []))
# Une classe entière contient ses tests
choix = {t for t in choix if "/" not in t or t.split("/")[0] not in choix}
print(" ".join(sorted("Muscu37UITests/" + t for t in choix)))
