# Muscu 3/7

Carnet d'entraînement de musculation pour iPhone, construit autour de la méthode 3/7, des super-sets et de séries lourdes.

## Fonctions
- **Langue** : français ou anglais, selon le téléphone.
- **Aujourd'hui** : séance suivante dans la file (quel que soit le jour), en étapes (Force, supersets 3/7, classique), charges préremplies, résultat de chaque exercice (réussi, en partie, pas fait), remplacement ponctuel, reprise d'une séance commencée.
- **Coach** : échauffement, guide série par série, chrono de séance, minuteur façon Horloge (Pause, +15 s, Passer) avec décompte des 5 dernières secondes même écran verrouillé, réduction en mini-barre, Live Activity sur l'écran verrouillé, la Dynamic Island et en StandBy. Chaque série et chaque repos sont chronométrés.
- **Muscles** : animation de l'exercice et planche anatomique (homme ou femme) avec les portions travaillées.
- **Reprise** : après une pause, choix de la séance et conseil de baisse des charges selon la durée de l'arrêt.
- **Charges** : ressenti après chaque exercice ; l'app propose de monter ou de baisser seulement après plusieurs séances, et rien ne change sans accord.
- **Programme** : modifiable (ordre, type d'étape, exercices), bibliothèque avec icônes et exercices personnels.
- **Rangs** : XP, niveaux, 10 rangs illustrés dévoilés progressivement, barres d'haltérophilie à débloquer.
- **Progrès** : calendrier (semaine, mois, année), courbes des charges, pesées, historique.
- **Motivation** : relances après quelques jours sans séance (3 tons), son de récompense désactivable, pause vacances.
- **Santé** : pesées importées (Feelfit…), apports du jour (CalAI…), séances enregistrées comme entraînements.
- **Rappels** : notifications de séance et de pesée (jours, heure, fréquence, date de fin ou sans fin).
- **Sauvegarde** : export / import JSON (programme et exercices personnels compris).

## Installation (sans Mac)
1. Télécharger `Muscu37.ipa` dans la dernière version publiée ([Releases](../../releases/latest)) et vérifier son empreinte (`Muscu37.ipa.sha256`).
2. L'installer avec [Sideloadly](https://sideloadly.io) et un identifiant Apple gratuit (valable 7 jours ; le renouvellement automatique de Sideloadly évite de réinstaller à la main).
3. Pour l'accès à Santé avec un identifiant gratuit : SideStore avec le correctif Santé, voir [scripts/sidestore-healthkit/LISEZMOI.md](scripts/sidestore-healthkit/LISEZMOI.md).

## Structure du code
| Fichier | Rôle |
|---|---|
| `Muscu37/Program.swift` | Programme par défaut, exercices, icônes, formats et étapes du coach |
| `Muscu37/Store.swift` | Données, programme modifiable, suggestions de charge, sauvegarde chiffrée, validation des imports |
| `Muscu37/Rewards.swift` | XP, niveaux, rangs et barres à débloquer |
| `Muscu37/RootView.swift`, `TodayView.swift`, `Sheets.swift` | Ouverture, onglets, séance du jour, résultats, ressenti, reprise |
| `Muscu37/CoachEngine.swift`, `CoachView.swift` | Moteur du coach (indépendant de l'écran) et écran du coach, mémo |
| `Shared/CoachActivity.swift`, `MuscuWidgets/` | Live Activity, Dynamic Island et leurs boutons |
| `Muscu37/ProgramViews.swift` | Modification du programme et bibliothèque d'exercices |
| `Muscu37/RanksView.swift` | Parcours des rangs, badges animés, récompenses, barres |
| `Muscu37/ProgressScreen.swift` | Calendrier, courbes, pesées, historique, sauvegarde |
| `Muscu37/SettingsView.swift` | Profil, Santé, son du minuteur, motivation |
| `Muscu37/Sound.swift`, `Muscu37/Sons/` | Sonneries, décompte, sons de récompense, niveau et rang |
| `Muscu37/Session.swift` | Mini-barre du coach, bulle du mémo, résumé de séance, reprise après une pause |
| `Muscu37/Anatomy.swift` | Muscles travaillés, planches anatomiques, animations d'exercice |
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
