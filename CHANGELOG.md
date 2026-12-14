# Historique des versions

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), numérotation [SemVer](https://semver.org/lang/fr/).
Chaque version compilée est publiée dans les Releases GitHub (`build-N`) avec son empreinte SHA-256.

## [2.0.0] – 2026-12-14
### Ajouts
- Nouvelle interface claire et framboise : onglets Aujourd'hui, Rangs et Progrès ; écran d'ouverture animé d'une seconde ; nouvelle icône « Framboise ».
- Profil : photo (gardée sur le téléphone, chiffrée par iOS), prénom, chiffres clés et tous les réglages.
- Programme modifiable : ordre des étapes, type (Force, 3/7, classique), exercices retirés ou ajoutés, bibliothèque d'exercices avec icônes, création de ses propres exercices.
- Séance : chaque exercice est « réussi », « en partie » (où l'on s'est arrêté) ou « pas fait » (raison facultative) ; l'étape se valide seule ; remplacement d'un exercice pour la séance.
- Ressenti après chaque exercice (trop facile → très difficile) et suggestions de charge prudentes, à valider avant la séance.
- Reprise d'une séance commencée : reprendre, recommencer ou garder ce qui est fait.
- Coach façon Horloge : anneau fluide, Pause, Quitter, +15 s ; Live Activity sur l'écran verrouillé, dans la Dynamic Island et en StandBy, avec boutons Pause, +15 s et Passer.
- 6 sonneries, nombre de répétitions, décompte 3-2-1, baisse de la musique au choix.
- XP, niveaux, 10 rangs illustrés (révélés progressivement), barres d'haltérophilie à débloquer par rareté, récompenses animées avec son désactivable.
- Calendrier semaine, mois et année ; messages de relance après quelques jours sans séance (3 tons, 106 messages, pause vacances).
- Mémo de la méthode en cartes, accessible par le bouton « ? ».
### Modifications
- « Lourd » devient « Force » ; les blocs deviennent des « étapes ».
### Corrections
- Santé : le message d'erreur s'effaçait aussitôt ; la raison exacte du refus est maintenant affichée et le bouton reste visible pendant la demande. Entrée de configuration Santé vide retirée.
### Sécurité
- Programme et exercices importés validés (identifiants, bornes, nombre d'éléments) ; photo de profil stockée avec la protection de fichiers iOS.
### Tests
- Règle des suggestions de charge, calcul des XP et des records, fichiers son répétés, nettoyage du programme, construction de la séance ; parcours UI refait pour la nouvelle interface.

## [1.6.0] – 2026-12-14
### Ajouts
- Connexion facultative à Santé (Réglages › Santé) :
  - pesées importées automatiquement (ex. Feelfit), une saisie manuelle du même jour restant prioritaire, marquées d'un cœur ;
  - apports du jour affichés dans Progrès (calories, protéines, glucides, lipides ; ex. CalAI) ;
  - chaque séance enregistrée comme entraînement « Musculation » (visible dans Forme, et dans Strava s'il est relié à Santé), de la première action à l'enregistrement.
### Sécurité
- Accès Santé limité aux 6 types utiles (moindre privilège), autorisation demandée à l'activation, données lues et écrites uniquement sur le téléphone ; valeurs importées bornées.
### Tests
- Fusion des pesées Santé / saisies manuelles et rejet des valeurs absurdes.

## [1.5.0] – 2026-12-14
### Modifications
- Rappels : période « Début / Fin » avec un interrupteur « Toujours » quand il n'y a pas de date d'arrêt.
### Outillage (chaîne DevSecOps)
- Chaîne de livraison unique organisée en graphe : contrôles indépendants en parallèle, étapes dépendantes en séquence.
- À chaque modification du code (pas pour la seule documentation) : tests fonctionnels, Gitleaks et Semgrep en parallèle ; une nouvelle modification annule le passage devenu obsolète.
- Nouvelle version seulement : compilation du candidat, puis CodeQL, MobSF, SBOM (Syft), Snyk et SonarQube Cloud en parallèle.
- Publication bloquée si un contrôle échoue, puis validation manuelle (environnement « production ») ; provenance du .ipa attestée (Sigstore) ; SBOM joint à la version.
- Contrôle hebdomadaire de la version en production.
- Fuzzing de l'import (2 000 entrées aléatoires ou malformées par passage).
- Contrôle des secrets avant commit (pre-commit + Gitleaks) pour un poste de développement.

## [1.4.0] – 2026-12-14
### Ajouts
- Rappels de séance et de pesée (Réglages › Rappels) : notifications de l'app, jours de la semaine, heure, fréquence (chaque semaine à toutes les 4 semaines), période avec date de début et date de fin, ou « Toujours » (sans arrêt) par un interrupteur, activation rapide, aperçu des prochains rappels.
- Les rappels de séance indiquent la séance du jour (ex. « Lundi : Haut A »).
### Modifications
- « Rappels de la méthode » devient « Mémo de la méthode » pour ne pas confondre avec les nouveaux rappels.
### Tests
- 6 tests des rappels (jours, heure, toutes les 2 semaines, date de fin, sans fin, valeurs bornées) et création d'un rappel dans le parcours automatisé.
### Version web 1.4.0
- Même design épuré que l'app (une action principale, sans badge, icônes, minuteur pleine largeur, regroupements), mêmes règles de validation des imports, « Mémo de la méthode ». Source dans `web/index.html`.
### Sécurité
- Valeurs des rappels bornées à la lecture (jours 1–7, heure 0–23, fréquence 1–4 semaines).

## [1.3.0] – 2026-12-14 · étiquette v1.3.0
### Tests
- Tests unitaires : étapes du coach (3/7, unilatéral, lourd), alternance des semaines, formatage du chrono.
- Tests de sécurité des imports : dates invalides, jours et formats inconnus, charges hors limites, injection de texte, fichier trop gros.
- Parcours complet automatisé sur iPhone simulé avec captures d'écran (séance, coach, repos, saisie, réglages, minuteur, enregistrement, progrès).
### Sécurité
- Binaire sans chemin de recherche @rpath (alerte MobSF levée).
- Suppression des symboles limitée à la version Release.
### Corrections (trouvées par les captures des tests)
- Minuteur en cours affiché sur toute la largeur au lieu d'être écrasé sur petit écran.
- Échelle des graphiques lisible avec un seul point.
### Outillage
- Étiquettes de version (v1.0.0, v1.1.0, v1.2.0, v1.3.0) créées automatiquement par la compilation.
- Rapport Semgrep de nouveau publié.

## [1.2.0] – 2026-12-14 · compilation build-7
### Design
- Une seule action principale par écran : seul le prochain bloc à faire a le bouton « Lancer le coach » plein, les autres sont en contour.
- Badge « LOURD » supprimé : l'information passe en texte rouge dans la ligne du bloc.
- Regroupement : jour et semaine ensemble, rappels de la méthode à part ; poids, nouvelle pesée et dernières pesées en trois groupes distincts.
- Vraies icônes système à la place des caractères (croix du minuteur).
- Chiffres à chasse fixe pour les charges et les pesées.

## [1.1.0] – 2026-12-14 · compilations build-5 et build-6
### Sécurité
- Validation stricte des sauvegardes importées : taille max 2 Mo, dates, jours, formats et charges contrôlés, entrées invalides ignorées (OWASP Mobile M4).
- Charges saisies bornées entre 0 et 500 kg.
- Fichier de données chiffré par iOS (Data Protection, `completeUntilFirstUserAuthentication`) (M9).
- Claviers tiers interdits dans l'app (MASVS-PLATFORM).
- Manifeste de confidentialité Apple : aucun suivi, aucune donnée collectée (M6).
- App Transport Security sans exception ; l'app n'utilise pas le réseau (M5).
- Symboles de débogage retirés du binaire (M7).
- Chaîne de compilation : actions GitHub épinglées par empreinte de commit, plus d'action tierce pour publier, jeton GitHub non écrit sur le disque, droits minimaux (M2).
- Tests de sécurité automatiques à chaque compilation et chaque lundi : CodeQL, Semgrep, Gitleaks, mobsfscan, MobSF.
- Veille Dependabot sur les actions GitHub.
### Ajouts
- Réglages son et vibrations ; bip qui baisse la musique au lieu de la couper.
- Icône haltère.

## [1.0.0] – 2026-12-14 · compilation build-2
### Ajouts
- Première version : programme 4 séances, coach minuté (3/7, lourd, classique), charges préremplies, semaines A/B, notifications de fin de repos, graphiques de progression, pesées, import/export des données.
