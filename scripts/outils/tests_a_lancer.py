#!/usr/bin/env python3
"""Règle 16 : quels parcours du robot lancer pendant le codage, selon les fichiers modifiés.
Usage : python3 scripts/outils/tests_a_lancer.py [référence git]  (par défaut origin/main) → liste pour « inputs[seuls] »
        python3 scripts/outils/tests_a_lancer.py --verifier      → tout fichier a sa ligne, tout test nommé existe
Les tests de logique passent toujours tous (24 s). Le test global du « Build » reste complet."""
import glob, os, re, subprocess, sys
ALERTE, PLAFOND = 350, 400  # lignes par fichier : le relecteur propose un découpage, puis l'envoi est bloqué
TABLE = {  # noms de fichiers : parcours
    "TodayView TodaySeance LancementCoach StoreFile Rattrapage": "SeanceUITests/testAbandonnerPuisRestaurer SeanceUITests/testSeanceEnregistreeResteAffichee SeanceUITests/testAutreSeanceEnCours",
    "CatchUpSheet": "SeanceUITests/testSeanceContinueeSansLAppli SeanceUITests/testReprendreSansRienCocher",
    "ReturnSheet AdviceSheet StoreConseils": "SeanceUITests/testRetourApresUnePause SeanceUITests/testChargesARevoir",
    "CarteEtape ResultSheet Volume": "EditionTests/testRetirerAujourdhuiPuisRemettre EditionTests/testTempoDUnExercice",
    "StepFeelSheet CoachFin StoreSeance": "SeanceUITests/testCotesPuisFinDEtape SeanceUITests/testArreterLEtapeNoteCeQuiEstFait",
    "CoachView CoachPages CoachEngine CoachChronos CoachFeuilles CoachActivite MemoBubble": "SeanceUITests/testCotesPuisFinDEtape SeanceUITests/testCompteDesSeries EchauffementTests/testChronoQuiMonteEtFait AuditBoutonsTests/testCoachAllerRefaireSerie",
    "CoachGestes": "CoachBordsTests",
    "CoachAuto Tempo": "SeriesAutoTests EditionTests/testTempoDUnExercice",
    "MiniCoachBar": "SeanceUITests/testAbandonnerPuisRestaurer",
    "CardioFields": "VeloTests AuditBoutonsTests/testAjouterLesDeuxVelos",
    "Program ProgrammeModele": "SeanceUITests/testCotesPuisFinDEtape VeloTests EchauffementTests/testChargesDApprocheSuiventLaCharge",
    "ProgramViews Bibliotheque": "EditionTests SeanceUITests/testCreerExerciceUnCote AuditBoutonsTests/testAjouterLesDeuxVelos",
    "ProgressScreen CalendarCard MonthScroller LogEditor StoreJournal SessionSummarySheet": "AuditBoutonsTests/testCalendrierPrecedentSuivant AuditBoutonsTests/testSeancePasseeAnnulerEnregistrerSupprimer ParcoursTests",
    "Serie SerieView": "FlammeTests SeanceUITests/testAcheterUnGlacon",
    "RanksView RangBadge Recompenses Rewards Celebration": "AuditBoutonsTests/testNiveauOuvreLesRangs ParcoursTests",
    "ProfileView EnTete DataSheets": "AuditBoutonsTests/testPhotoRecadrer AuditBoutonsTests/testReinitialiserEtExporter AuditBoutonsTests/testNiveauOuvreLesRangs",
    "SettingsView Absences Rappels RappelsView Reglages Relances Recap": "AuditBoutonsTests/testReglagesAbsenceEtapeAide SauvegardeTests SeriesAutoTests/testReglageSeriesAuto",
    "ReglagesSauvegarde Sauvegarde StoreSauvegarde": "SauvegardeTests SeanceUITests/testImporter AuditBoutonsTests/testReinitialiserEtExporter",
    "Store Modeles ModelesFichier RootView Muscu37App Theme Localizable": "ParcoursTests SeanceUITests/testAbandonnerPuisRestaurer SauvegardeTests",
    # Couverts par la logique, ou pas testables dans le simulateur
    "AnimData Anatomy MusclesViews ExerciseAnim Sound Sante Renouvellement": "",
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
        if ALERTE < n <= PLAFOND: print(f"À découper bientôt : {f} ({n} lignes, plafond {PLAFOND})", file=sys.stderr)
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
