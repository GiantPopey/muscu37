# Sécurité de Muscu 3/7

## Surface d'attaque
- App iPhone **100 % locale** : aucun serveur, aucun compte, aucun appel réseau, aucune bibliothèque tierce (uniquement les frameworks d'Apple).
- Données : séances, charges et pesées, dans un seul fichier JSON du dossier de l'app, chiffré par iOS.
- Seule entrée externe : le texte collé dans « Importer la sauvegarde », strictement validé.
- Aucune porte dérobée, aucun compte de secours, aucun accès à distance : il n'existe aucun mécanisme pour accéder aux données hors du téléphone.

## Référentiel
OWASP Mobile Top 10 (2024) et OWASP MASVS. Détail des mesures par version dans `CHANGELOG.md`.

## Tests automatiques (workflow « Tests de sécurité »)
| Outil | Éditeur | Ce qu'il vérifie |
|---|---|---|
| CodeQL (security-extended) | GitHub | Failles dans le code Swift |
| Semgrep (OWASP Top 10, Swift, secrets, GitHub Actions) | Semgrep | Mauvaises pratiques, secrets, chaîne CI |
| Gitleaks | Gitleaks | Secrets dans le dépôt |
| mobsfscan | OWASP MobSF | Règles MASVS sur le code |
| MobSF | OWASP MobSF | Analyse du binaire .ipa, score AppSec |

Rapports publiés dans la release **securite** ; résultats CodeQL dans l'onglet Security.

## Veille
- Dépendances de l'app : aucune bibliothèque tierce, donc aucun CVE de dépendance à suivre. Les failles d'iOS lui-même sont corrigées par les mises à jour d'Apple : garder l'iPhone à jour.
- Chaîne de compilation : Dependabot surveille les actions GitHub ; les scans tournent chaque lundi avec les dernières règles.

## Signaler une faille
Ouvrir une alerte privée dans l'onglet Security › « Report a vulnerability ».
