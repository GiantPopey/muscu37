# Sécurité de Muscu 3/7

## Signaler une faille
Merci de ne pas ouvrir de ticket public. Utilise le signalement privé de GitHub :
**[Signaler une vulnérabilité](https://github.com/GiantPopey/muscu37/security/advisories/new)** (onglet Security › Report a vulnerability).
Indique la version (Profil › à propos), les étapes pour reproduire et l'impact. Réponse sous 7 jours ; la correction est publiée dans une nouvelle version, notée dans `CHANGELOG.md`.

Versions prises en charge : la dernière version publiée seulement.

## Surface d'attaque
- App iPhone **100 % locale** : aucun serveur, aucun compte, aucun appel réseau, aucune bibliothèque tierce (uniquement les frameworks d'Apple).
- Données : séances, charges et pesées, dans un seul fichier JSON du dossier de l'app, chiffré par iOS.
- Entrées externes : le texte collé dans « Importer la sauvegarde » et, si l'utilisateur l'active, les données de Santé (pesées, apports) ; les deux sont validées.
- Santé : accès limité aux pesées, apports et entraînements, demandé à l'activation et révocable dans Santé ; aucune donnée ne quitte le téléphone.
- Aucune porte dérobée, aucun compte de secours, aucun accès à distance : il n'existe aucun mécanisme pour accéder aux données hors du téléphone.

## Référentiel
OWASP Mobile Top 10 (2024) et OWASP MASVS. Détail des mesures par version dans `CHANGELOG.md`.

## Quand les contrôles s'exécutent (workflow « Livraison »)
| Moment | Contrôles | Mode |
|---|---|---|
| Avant commit (poste de dev) | Gitleaks via pre-commit | local |
| Chaque modification du code | Tests unitaires + fuzzing + parcours iPhone simulé, CodeQL (sur un autre Mac, en même temps), Gitleaks, Semgrep | en parallèle, bloquants |
| Nouvelle version | Compilation du candidat, puis MobSF (score ≥ 80, 0 grave), SBOM ; Snyk et SonarQube Cloud si leur clé existe (sinon sautés, en gris) | en parallèle après la compilation |
| Publication | Validation manuelle, attestation de provenance (Sigstore), SBOM joint | séquentiel, bloquée si un contrôle échoue |
| Chaque lundi soir | Tous les contrôles, CodeQL compris, sur la version en production | planifié |

Hors périmètre, faute d'objet : DAST et tests d'API (aucun serveur, aucune API), scan d'images de conteneurs, IaC, WAF/RASP, admission controller (l'app ne tourne pas dans un cluster).

La sécurité est d'abord appliquée à l'écriture du code (OWASP MASVS / Mobile Top 10) ; les contrôles la vérifient.

## Contrôles
| Outil | Éditeur | Ce qu'il vérifie |
|---|---|---|
| CodeQL (security-extended) | GitHub | Failles dans le code Swift |
| Semgrep (OWASP Top 10, Swift, secrets, GitHub Actions) | Semgrep | Mauvaises pratiques, secrets, chaîne CI |
| Gitleaks | Gitleaks | Secrets dans le dépôt |
| mobsfscan | OWASP MobSF | Règles MASVS sur le code |
| MobSF | OWASP MobSF | Analyse du binaire .ipa, score AppSec |
| Syft | Anchore | Inventaire des composants (SBOM SPDX) |
| Attestation de provenance | GitHub / Sigstore | Preuve que le .ipa sort de cette chaîne |
| Snyk Code | Snyk | SAST (actif avec le secret `SNYK_TOKEN`) |
| SonarQube Cloud | SonarSource | SAST et qualité du code (actif avec le secret `SONAR_TOKEN`) |

Rapports publiés dans la release **securite** ; résultats CodeQL dans l'onglet Security.

## Environnements
| Environnement | Où | Données | Cloisonnement |
|---|---|---|---|
| Test | Machines GitHub éphémères (macOS / Linux) et iPhone simulé, recréés à chaque passage | Fictives : l'app démarre en mode test (`-uitest`) avec des données vierges | Machines détruites après chaque passage ; aucun accès aux données réelles |
| Validation | Compilations `build-N` + captures du parcours automatisé, puis contrôle sur l'iPhone | Aucune donnée réelle tant que l'app n'est pas installée | Rien n'est installé sans action manuelle |
| Production | L'iPhone de l'utilisateur | Réelles, uniquement sur le téléphone (chiffrées par iOS) | Aucune liaison avec GitHub ni avec un serveur ; la version web garde ses propres données |

## Veille
- Dépendances de l'app : aucune bibliothèque tierce, donc aucun CVE de dépendance à suivre. Les failles d'iOS lui-même sont corrigées par les mises à jour d'Apple : garder l'iPhone à jour.
- Chaîne de compilation : Dependabot surveille les actions GitHub ; les scans tournent chaque lundi avec les dernières règles.
