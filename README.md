# Muscu 3/7

[![Livraison](https://github.com/GiantPopey/muscu37/actions/workflows/livraison.yml/badge.svg?branch=main)](https://github.com/GiantPopey/muscu37/actions/workflows/livraison.yml)
[![Version](https://img.shields.io/github/v/release/GiantPopey/muscu37?label=version&color=d7193f)](https://github.com/GiantPopey/muscu37/releases/latest)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/GiantPopey/muscu37/badge)](https://scorecard.dev/viewer/?uri=github.com/GiantPopey/muscu37)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-black)

Carnet d'entraînement de musculation pour iPhone, construit autour de la méthode 3/7, des super-sets et de séries lourdes. Tout reste sur le téléphone : pas de compte, pas de serveur.

[Installer](INSTALL.md) · [Fonctions](#fonctions) · [Nouveautés](CHANGELOG.md) · [Sécurité](SECURITY.md) · [Publier une version](RELEASING.md) · [Contribuer](#contribuer)

<p align="center">
  <img src="docs/captures/aujourdhui.jpg" width="160" alt="Aujourd'hui : la séance du jour, étape par étape, avec les muscles travaillés">
  <img src="docs/captures/echauffement.jpg" width="160" alt="Échauffement libre : un chrono et des conseils">
  <img src="docs/captures/coach.jpg" width="160" alt="Coach : série par série, avec l'animation de l'exercice">
</p>
<p align="center">
  <img src="docs/captures/velo.jpg" width="160" alt="Vélo fractionné : minute forte, cœur qui bat">
  <img src="docs/captures/calendrier.jpg" width="160" alt="Progrès : calendrier des séances et cardio de la semaine">
  <img src="docs/captures/rangs.jpg" width="160" alt="Rangs : XP, niveaux et rangs illustrés">
</p>

<p align="center"><sub>Captures prises par le robot de test à chaque version (données fictives).</sub></p>

## Fonctions
- **Langue** : français ou anglais, selon le téléphone.
- **Aujourd'hui** : séance suivante dans la file (quel que soit le jour), en liste ou en plein écran (une étape à la fois, exercices animés), avec les muscles de la séance, charges préremplies, résultat de chaque exercice (réussi, en partie, pas fait), remplacement ponctuel, reprise d'une séance commencée.
- **Coach** : échauffement libre (chrono, conseillé 5 à 10 min, « Fait » quand tu as fini), « Nouveau record ! » dès la fin de l'étape, guide série par série, chrono de séance, minuteur façon Horloge (Pause, +15 s, Passer) avec décompte des 5 dernières secondes même écran verrouillé, réduction en mini-barre, Live Activity sur l'écran verrouillé, la Dynamic Island et en StandBy. Chaque série et chaque repos sont chronométrés.
- **Vélo** : tranquille ou fractionné sur une seule page (minutes fortes en framboise), annonces vocales, cœur et poumons plutôt que muscles, entraînement « Vélo » à part dans Santé, calories, résistance et distance facultatives.
- **Muscles** : animation de l'exercice et planche anatomique (homme ou femme) avec les portions travaillées.
- **Reprise** : après une pause, choix de la séance et conseil de baisse des charges selon la durée de l'arrêt.
- **Charges** : ressenti après chaque exercice ; l'app propose de monter ou de baisser seulement après plusieurs séances, et rien ne change sans accord.
- **Programme** : modifiable (ordre, type d'étape, exercices), bibliothèque avec icônes et exercices personnels.
- **Rangs** : XP, records de charge et du vélo, niveaux, 10 rangs illustrés dévoilés progressivement, barres d'haltérophilie à débloquer.
- **Progrès** : calendrier (semaine, mois, année), courbes des charges, pesées, historique.
- **Motivation** : récap du dimanche soir (séances, cardio, série, records), relances après quelques jours sans séance (3 tons), son de récompense désactivable, pause vacances.
- **Santé** : pesées importées (Feelfit…), apports du jour (CalAI…), séances enregistrées comme entraînements.
- **Rappels** : notifications de séance et de pesée (jours, heure, fréquence, date de fin ou sans fin).
- **Sauvegarde** : copie automatique après chaque séance dans un dossier choisi (iCloud Drive conseillé, 10 copies gardées) et restauration ; export / import JSON (programme et exercices personnels compris).

## Installation
Sans Mac, avec un identifiant Apple gratuit : voir **[INSTALL.md](INSTALL.md)**.

## Structure du code
| Fichier | Rôle |
|---|---|
| `Muscu37/Program.swift`, `ProgrammeModele.swift` | Programme par défaut, exercices, icônes, formats et étapes du coach ; types du programme |
| `Muscu37/Store.swift`, `Modeles.swift`, `ModelesFichier.swift` | Enregistrement et programme modifiable ; types des données |
| `Muscu37/StoreFile.swift`, `StoreConseils.swift` | File des séances, abandon et restauration ; charges conseillées |
| `Muscu37/StoreSeance.swift`, `StoreJournal.swift`, `StoreSauvegarde.swift` | Rattrapage et records d'étape ; journal, absences, pesées ; export, import validé, restauration |
| `Muscu37/Sauvegarde.swift`, `Recap.swift` | Copies automatiques dans un dossier choisi ; récap du dimanche soir |
| `Muscu37/Rewards.swift` | XP, niveaux, rangs et barres à débloquer |
| `Muscu37/RootView.swift`, `TodayView.swift`, `TodaySeance.swift`, `CarteEtape.swift`, `EnTete.swift`, `LancementCoach.swift` | Ouverture, onglets, séance du jour, cartes des étapes, en-tête |
| `Muscu37/ResultSheet.swift`, `StepFeelSheet.swift`, `EtapeSuivante.swift`, `CardioFields.swift`, `AdviceSheet.swift`, `CatchUpSheet.swift`, `ReturnSheet.swift` | Résultat, ressenti, vélo, charges à revoir, rattrapage, retour après une pause |
| `Muscu37/CoachEngine.swift`, `CoachAuto.swift`, `CoachChronos.swift`, `CoachFin.swift`, `CoachActivite.swift` | Moteur du coach (indépendant de l'écran) : pages, séries automatiques, chronos, fin, écran verrouillé |
| `Muscu37/CoachView.swift`, `CoachPages.swift`, `CoachGestes.swift`, `CoachFeuilles.swift`, `MiniCoachBar.swift`, `MemoBubble.swift` | Écran du coach, ses pages, ses gestes, mémo, mini-barre |
| `Shared/CoachActivity.swift`, `MuscuWidgets/` | Live Activity, Dynamic Island et leurs boutons |
| `Muscu37/ProgramViews.swift`, `EditeurEtape.swift`, `Bibliotheque.swift` | Modification du programme et bibliothèque d'exercices |
| `Muscu37/RanksView.swift`, `RangBadge.swift`, `Recompenses.swift` | Parcours des rangs, badges animés, récompenses, barres |
| `Muscu37/ProgressScreen.swift`, `CalendarCard.swift`, `SessionSummarySheet.swift` | Courbes, pesées, historique ; calendrier ; résumé d'une séance |
| `Muscu37/SettingsView.swift`, `ProfileView.swift`, `ReglagesSauvegarde.swift` | Santé, son du minuteur, motivation ; profil ; sauvegarde |
| `Muscu37/Sound.swift`, `Muscu37/Sons/` | Sonneries, décompte, sons de récompense, niveau et rang |
| `Muscu37/Anatomy.swift`, `MusclesViews.swift` | Muscles travaillés et poses ; planches anatomiques et fiches |
| `scripts/outils/tests_a_lancer.py`, `decouper.py` | Table « fichier modifié → parcours du robot », plafond de lignes ; proposition de découpage |
| `Muscu37/en.lproj`, `fr.lproj` | Traductions (anglais) et messages de relance par langue |
| `Muscu37/Relances.swift`, `*.lproj/Relances.json` | Messages de relance et « Tu es toujours là ? » (3 tons) |
| `Muscu37/Sante.swift` | Connexion à Santé |
| `RAPPELS.md` | Ce que Claude doit rappeler à Yen (relu à chaque session) |
| `Muscu37/Rappels.swift`, `Muscu37/RappelsView.swift` | Calcul et écrans des rappels |
| `Muscu37/Muscu37App.swift` | Démarrage, notifications |
| `project.yml` | Description du projet Xcode (XcodeGen) |
| `Muscu37Tests/`, `Muscu37UITests/` | Tests automatiques |
| `web/index.html` | Version web (même programme, sans rappels), publiée comme page Claude |
| `.github/workflows/livraison.yml` | Chaîne de livraison : tests, compilation, contrôles de sécurité, publication |
| `.github/workflows/sidestore-healthkit.yml`, `scripts/sidestore-healthkit/` | SideStore avec le correctif Santé (pré-version) |
| `DESIGN.md`, `ETAT.md`, `.claude/napkin.md` | Règles de design, état du projet, carnet d'erreurs |

## Tests
- `Muscu37Tests` : logique du programme, suggestions de charge, XP, sons, sécurité et fuzzing des imports.
- `Muscu37UITests` : parcours complet sur iPhone simulé, avec captures publiées dans la release **tests**.

## Versions et sécurité
- Historique : [CHANGELOG.md](CHANGELOG.md)
- Mesures, tests et veille : [SECURITY.md](SECURITY.md)

## Contribuer
- Branches : le travail se fait sur une branche, puis une demande de fusion (pull request) vers `main` ; la fusion n'est possible que si les tests passent.
- Messages : format [Conventional Commits](https://www.conventionalcommits.org/fr/v1.0.0/) (`feat`, `fix`, `perf`, `docs`, `test`, `ci`, `chore`…), description en français.
- Vérifications locales avant chaque envoi : `git config core.hooksPath .githooks` (format du message, recherche de secrets).
- Les tests tournent par étapes (logique → parcours → fluidité) ; pour relancer une seule étape : *Actions › Livraison › Run workflow › etape*.

## Licence
Tous droits réservés © 2026 GiantPopey : le code est public pour consultation, pas pour réutilisation. Détails et contenus de tiers dans [LICENSE](LICENSE).
