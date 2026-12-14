# Muscu 3/7

Carnet d'entraînement de musculation pour iPhone, construit autour de la méthode 3/7, des super-sets et de séries lourdes.

## Fonctions
- **Programme** : 4 séances (lundi haut A, mardi bas A, jeudi haut B, samedi bas B), alternance semaine A / B pour les blocs lourds (haut 4×5 et bas 4×8, puis l'inverse).
- **Coach** : guide série par série ; les repos (15 s, 30 s, 1 min 30, 2 min 30) démarrent seuls, avec bip, vibration et notification même écran verrouillé. Reprend où il en était si l'app est fermée.
- **Charges** : préremplies depuis la dernière séance du même format ; propose d'augmenter après une séance réussie.
- **Progrès** : courbes des charges par exercice, pesées avec moyenne par semaine, historique des séances.
- **Santé** : pesées importées (Feelfit…), apports du jour (CalAI…), séances enregistrées comme entraînements.
- **Rappels** : notifications de séance et de pesée (jours, heure, fréquence, date de fin ou sans fin).
- **Réglages** : son et vibrations désactivables ; le bip baisse la musique (Spotify…) au lieu de la couper.
- **Sauvegarde** : export / import JSON, compatible avec la version web.

## Installation (sans Mac)
1. Télécharger `Muscu37.ipa` dans la dernière version publiée ([Releases](../../releases/latest)) et vérifier son empreinte (`Muscu37.ipa.sha256`).
2. L'installer avec [Sideloadly](https://sideloadly.io) et un identifiant Apple gratuit (valable 7 jours, puis réinstaller).

## Structure du code
| Fichier | Rôle |
|---|---|
| `Muscu37/Program.swift` | Programme, exercices, formats et étapes du coach |
| `Muscu37/Store.swift` | Données, sauvegarde chiffrée, validation des imports |
| `Muscu37/SessionView.swift` | Écran Séance |
| `Muscu37/CoachView.swift` | Coach plein écran |
| `Muscu37/ProgressScreen.swift` | Écran Progrès |
| `Muscu37/SettingsView.swift` | Réglages son et vibrations |
| `Muscu37/Sante.swift` | Connexion à Santé |
| `Muscu37/Rappels.swift`, `Muscu37/RappelsView.swift` | Calcul et écrans des rappels |
| `Muscu37/Muscu37App.swift` | Démarrage, notifications, son, vibrations |
| `project.yml` | Description du projet Xcode (XcodeGen) |
| `Muscu37Tests/`, `Muscu37UITests/` | Tests automatiques |
| `web/index.html` | Version web (même programme, sans rappels), publiée comme page Claude |
| `.github/workflows/livraison.yml` | Chaîne de livraison : tests, compilation, contrôles de sécurité, publication |

## Tests
- `Muscu37Tests` : logique du programme et sécurité des imports.
- `Muscu37UITests` : parcours complet sur iPhone simulé, avec captures publiées dans la release **tests**.

## Versions et sécurité
- Historique : [CHANGELOG.md](CHANGELOG.md)
- Mesures, tests et veille : [SECURITY.md](SECURITY.md)
