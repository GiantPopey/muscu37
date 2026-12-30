# Rappels pour Yen

Tout ce que Claude doit te rappeler. Claude relit ce fichier au début de chaque session Muscu 3/7 et te signale les points qui tombent à ce moment-là. Il coche ou retire un point quand c'est fait.

## À chaque grosse fonctionnalité
- [ ] **Dire « grill me » avant de commencer.** Claude te pose les questions numérotées, avec sa réponse recommandée, jusqu'à ce que tout soit clair. Il ne code qu'ensuite. Si tu oublies, Claude te le propose.

## À faire maintenant
- [ ] **Chantier tests (validé le 24/12)** : réduire le robot (règles 14 à 18 de `.claude/napkin.md`), puis 1 ou 2 Mac, 2e essai, relance par part. Bilan après 3 versions, et reparler de l'adhésion Apple.
- Au prochain lot : bilan des envois et des tests (annulés, minutes de Mac perdues) depuis la règle « un seul envoi par lot ».
- [x] **Après l'installation de la 2.10** : Profil › Sauvegarde automatique › « Dossier des copies » › iCloud Drive › créer « Muscu37 » › Ouvrir. Puis faire une séance et vérifier qu'une copie apparaît dans « Restaurer une sauvegarde ».
- SideStore « -22410 » à la connexion : choisir le serveur Anisette n° 5 « SideStore (New) » (fonctionne le 19/12), puis se reconnecter.
- [ ] **Ne pas réinstaller une version antérieure à 2.9.0** tant que le lot « retour arrière sûr » n'est pas livré : elle ne lit pas l'étape cardio et repartirait de données vides.
- [x] **LocalDevVPN installé** (AltStore PAL, source https://localdevvpn-repo.surge.sh/repo.json) — ne jamais le supprimer, déchargement des apps désactivé.
- [x] **Santé fonctionne** (15/12/2026) avec SideStore HK (Nightly cd260851) + Muscu 3/7 v2.1.0.
- [ ] **Réimporter la sauvegarde** dans la nouvelle app si ce n'est pas fait, puis supprimer l'ancienne app. **Avant toute réinstallation** : exporter ses données (Progrès › Sauvegarde), puis les réimporter dans la nouvelle app.
- [ ] **Ancienne icône dans les notifications** : redémarrer l'iPhone.

## Quand tu les auras
- [ ] **Apple Watch** : le jour où tu en as une, réactive Santé dans Réglages de l'app pour autoriser la lecture du pouls. Une séance notée après coup sera alors confirmée et rapportera ses XP complets.
- [ ] **Envoyer les planches anatomiques sans filigrane** (homme et femme, licences achetées). Claude relancera alors le coloriage et `scripts/muscles/check.py`, puis contrôlera les 25 exercices zoomés.

## Régulièrement
- [ ] **Tous les mois (3e samedi, rappel sur l'iPhone) : revue d'amélioration de l'app.** Claude ne la lance qu'après ton « revue Muscu ». Prochaine : 16/01/2027.
- [ ] **Laisser LocalDevVPN activé et ouvrir SideStore de temps en temps** : il renouvelle l'app tous les 7 jours. À partir de la v2.2, l'app te prévient elle-même 48 h, 24 h et 3 h avant l'expiration.
- [ ] **Exporter ses données de temps en temps** : si l'app est supprimée, elles sont perdues. À partir de la 2.10 : une copie automatique après chaque séance, une fois le dossier choisi.
- [ ] **Compte Apple gratuit** : 3 apps installées au maximum de cette façon, SideStore compris. 10 identifiants d'app par 7 jours : chaque nouvelle cible, comme un widget, en consomme un.

## Fait en 2.5.0 (décidé le 16/12)
- Aide « ? » dans l'en-tête, onglets Haut A / Bas A / Haut B / Bas B, confirmation du changement de semaine, zones à toucher ≥ 44 pt, retour à la validation (onde, bandeau, vibration, son, confettis).
- Refusés : 6, 7, 8, 9, 10.

## Livré en 2.6.0 (décidé le 17/12)
- Déjà prêt sur la branche `fix/coach-bords-et-anglais` : bords du coach fiables + 10 tests, textes français dans l'app en anglais (+ test en anglais, contrôle CI), icône calendrier en double retirée, relance auto des lancements en échec.
- Planche des muscles : nouvelles portions jambier antérieur (+ extenseurs des orteils) et péroniers, sur les planches homme et femme ; zone adducteurs à dessiner.
- Programme : relevés de pointes (jambier antérieur, péroniers en soutien des mollets) en Bas A et Bas B ; un exercice adducteurs ; un exercice de rotation pour les obliques ; pectoral haut 2 fois par semaine (développé incliné en Haut B).
- Volume par muscle et par semaine, méthode « fractionnelle » (série en soutien = 0,5), affiché dans l'app.
- Cardio, option 2 : lire dans Santé les sorties (Strava) et afficher les minutes de cardio de la semaine dans Progrès, objectif OMS 150 min.

## Vitesse des livraisons (décidé le 17/12)
- Après une fusion, les tests ne sont pas refaits si la demande de fusion les a réussis sur le même contenu (arbre Git identique).
- Fluidité : le lundi soir, après CodeQL (décidé le 26/12), et à la demande (Run workflow › etape = fluidite) ; plus à chaque build. Non bloquante, donc verte même hors objectif : lire `MESURE` dans `fluidite.txt` et envoyer le résultat à Yen chaque semaine (le 21/12 : ouverture des Rangs 4,3 s et 6,8 s pour 2,5 s visées, blocage 709 ms pour 250 ; le 28/12, lancé à 3 h 25 : 5,5 s et 7,2 s, blocages 626 et 301 ms, sur un Mac sans carte graphique ; personne ne l'avait signalé).
- CodeQL Swift tourne dans « candidat », sur le même Mac que la fabrication de l'app ; le job « codeql » ne tourne plus que le lundi.
- Parcours : animations 4 fois plus rapides en mode test (sauf mesure de fluidité).
- Après chaque build, donner à l'utilisateur les chiffres d'attente : tableau « Temps de ce lancement » du job « temps ».

## Titres de livraison (décidé le 17/12)
- Aucun prénom ni nom propre dans les titres : commits, demandes de fusion, branches, versions. Le contrôle des messages de commit le refuse.
- Renommage de la 2.7.0 : l'ancienne branche `feat/programme-yen` et la copie `sauvegarde/avant-renommage-2.7.0` gardent l'état d'avant (même contenu), pour revenir en arrière. Un ancien commit de main garde le prénom dans son titre : main ne se réécrit jamais.

## Version web : en pause (décidé le 17/12)
- Après le Build de la 2.6.1, plus de développement sur la version web. Depuis la 2.7.0, la version web garde l'ancien programme et ne connaît pas les 14 nouveaux exercices : une sauvegarde de l'iPhone qui les contient y sera importée sans eux. Ses tests et son fuzzing restent dans la chaîne (quelques secondes, sur Linux) pour qu'aucun changement commun ne la casse.

## Version 10
- Mode sombre.
- Cardio, option 1 : étape « Cardio » à la fin de Haut A et Haut B (≈ 20 min de vélo ou rameur, minuteur), comptée comme les autres étapes.
- Plus tard aussi : modèles de rapport de bug (16), version web.

## Règle de livraison (16/12)
- Branches : une branche par lot de travail, nommée par sujet (ex. `feat/retour-validation`) ; ne jamais supprimer une branche après fusion (elle garde l'histoire du projet) ; fusion par commit de fusion, pas d'écrasement. Ne jamais supprimer ni réécrire main.
- Branches de travail (17/12) : je peux les envoyer sur GitHub et ouvrir une demande de fusion en brouillon AVANT le « Build », pour faire tourner les tests seulement. Rien n'est fusionné ni publié sans « Build ».
- « Build » = autorisation complète : envoyer la branche, ouvrir la demande de fusion, la fusionner dès que les tests passent, sans attendre Yen. La publication suit automatiquement (pas de validation manuelle : Yen ne la souhaite pas pour l'instant, il est seul sur le projet).

## Plus tard (en attente de ton feu vert)
- Abandonné le 20/12 : roue dentée des réglages en haut du profil (ne plus la proposer).
- [x] Nouveaux rangs dans l'esprit JoJo (bébé → M. Olympia, poses de compétition, trophée aux 3 derniers) : 10 personnages + animation de pose au toucher (rangs 4 à 10), intégrés le 15/12, à vérifier sur l'iPhone après le prochain build.

## Prochaine version (idées de Yen du 24/12 ; il en partagera d'autres : attendre la liste complète, puis « grill me » et maquettes)
- [ ] Bouton « Glaçon · 300 XP » : reflet qui le traverse, comme un miroir de dessin animé, et du volume (comme les icônes d'iPhone).
- [x] Achat du glaçon : la question « Acheter un glaçon pour 300 XP ? » existe, Yen la voit : ne rien modifier (24/12).
- [ ] Page de la flamme : ne plus écrire la couleur (« flamme orange »), l'animation la montre déjà. À la place de « couleur suivante dans … jours », une phrase motivante avec la date (« Continue jusqu'au … pour découvrir une nouvelle flamme ! »).
- [ ] Calendrier des 28 jours : montrer la date du jour et la semaine en cours.
- [ ] Taille de la flamme : rendre visible qu'elle a grandi ou rapetissé (aujourd'hui, 3 tailles, une par semaine) ; mouvement plus marqué.
- [ ] Notification la veille ou le jour où la flamme s'éteint, pour proposer un glaçon et garder sa série. Dans les 3 tons (gentil, taquin, coach), en français et en anglais.
- [ ] Animation de changement de niveau (et de rang) à revoir, par exemple en vidéo avec Kling.
- [ ] Validé le 24/12, prochaine version : XP qui défilent en fin de séance ; « Presque » (« Encore 40 XP pour le niveau 14 ») ; flamme qui grandit en direct en fin de séance ; « Au programme » allégé (étape en cours ouverte, les autres sur une ligne).
- [ ] Validé le 24/12, version suivante : coffre de la semaine (3 séances, cosmétique, jamais vide ni payant) ; défi de la semaine personnalisé ; démarrer depuis une notification.
- [ ] Notification de la flamme validée : glaçon en réserve = rien à faire ; pas de glaçon et assez d'XP = en acheter un ou séance ; sinon séance avant minuit. 3 tons.
- [ ] Rang : essai Kling Recrue → Apprenti (coût donné à Yen avant de lancer). Niveau simple : animation dans l'appli.
- [ ] **Répartition (24/12, 20:39)** : 2.15 = simplicité + flamme, 2.16 = récompenses et fêtes. Pas de code avant la validation des visuels (maquettes 1 à 8 et animation 9 envoyées le 24/12).
- [ ] 2.15, à valider sur visuels : (1) écran « Étape suivante » du coach, deux exercices animés, « 1 · En premier » ; (2) « Comment c'était ? » en une touche par exercice ; (3) poids touchable dans le coach, clavier sur place (clavier gardé, − / + jugés superflus) ; (4) « Au programme », piste A ; (5) réglages courts ; (6) guide de première ouverture, « Passer », revient sauf « Ne plus afficher » ; (7) page de la flamme ; (8) notification.
- [x] Essai Kling 4.5 Recrue → Apprenti réussi le 24/12 : 4 775 crédits (1,74 $), environ 0,4 Mo dans l'appli. Restent 8 changements de rang (environ 38 200 crédits, 14 $) : attendre l'accord.
- [ ] **Réponses du 25/12 (00:14)** : 1, 6 et 8 validés. (2) validé, l'alerte « Étape validée trop vite… sans XP » reste. (3) poids touchable ET boutons − / + (cran de l'exercice, 2,5 ou 5 kg). (4) deux vues au choix, Liste et Cartes ; autres vues proposées (plein écran, carnet, mosaïque). (5) réglages courts validés, icônes à revoir. (7) page validée, bouton du glaçon à revoir (trop « cheap ») ; garder la barre qui se remplit avec les XP. Kling : en attente, les personnages vont peut-être changer.
- [ ] **Réponses du 25/12 (00:41)** : planches 2, 3, 5 (pastilles roses) et bouton du glaçon A validés. Accueil : vues « Liste » et « Plein écran » (pas « Cartes ») ; toucher le nom d'un exercice montre ses muscles. Proposé, à valider : planches 10 et 11 (en-tête « Haut A ⌄ » qui range les autres séances, les muscles et « Modifier » ; accueil différent en séance, séance finie, jour de repos).
- [ ] Flamme façon encre japonaise animée par Kling 4.5 : brouillon 480p fait (891 crédits, 0,32 $), cœur jaune parasite effacé, boucle de 1 s, une seule vidéo teintée pour toutes les couleurs. Style à valider. Ne pas écrire « heart » dans la demande à Kling.
- [ ] Six feux originaux proposés le 25/12 (vidéo 13) : Ruban, Tornade, Estampe, Lotus, Phénix, Encre noire. Choix attendu avant Kling (891 crédits par animation, environ 2 770 crédits restants).
- [ ] **Flamme choisie (25/12, 02:45)** : la flamme actuelle de l'app, animée comme dans son GIF (langues qui montent, flammèches qui se détachent). Refaite avec Kling (891 crédits, environ 1 870 restants) : boucle parfaite de 3 s, 38 dessins, 3 formes (contour, milieu, cœur) à convertir en tracés et à dessiner avec les 18 paliers de `Shared/Flamme.swift`. Sources : `maquettes/simple/src/flamme-app` et branche `tmp/kling`. Remplace le Ruban. Vidéo 14 à valider.
- [x] **Réponses du 25/12 (14:52)** : flamme de la vidéo 14 validée (2.16) ; découpage validé : 2.15 = coach et réglages, 2.16 = flamme, notification et guide, 2.17 = récompenses et fêtes.
- [x] **Accueil décidé le 25/12 (18:23), pour la 2.16** : version A des planches 15 et 16 (carte compacte, jours visibles, muscles écrits une fois, bandeaux seulement si utiles, une seule carte « Reprendre »). Toucher un nom = muscles ; le reste de la ligne ouvre l'étape. Vue « Liste » à la première ouverture, puis le choix est retenu. Remarques traitées sur la planche 18, à valider : silhouette de la séance dans la carte (la toucher ouvre la planche complète) ; en « Plein écran », toutes les étapes défilent sans démarrer. Jour de repos : seulement si les jours sont choisis dans les Rappels.
- [x] **Accueil, décidé le 25/12 (20:35)** : buste moyen (134 points), bas du dessin aligné sur le bas de « Démarrer » (planche 23) ; « Plein écran » C1 clair, une étape par écran. À valider : planche 24 et vidéo 25 (superset : un seul dessin bouge à la fois, 2 répétitions chacun, « 2 tours : 1 → 2 → 1 → 2 » ; un côté à la fois : dessin retourné, pastilles Gauche framboise / Droite bleu ; à droite : Profil, Muscles, Modifier avec les pictogrammes de l'app ; charge en capsule sous chaque exercice).
- [x] **Accueil, décidé le 25/12 (21:08)** : icône « Muscles » = bras contracté (planche 28 C) ; question « Étape 2 commencée » seulement si au moins une série est faite ; toucher un rond ouvre la fiche « Aller à cette série / Recommencer ». Design de l'accueil terminé, en attente du feu vert pour coder la 2.16.
- [x] **Chaîne de livraison (décidé le 25/12, codé dans la 2.16)** : les parcours tournent même si la logique échoue ; 2e essai aussi en logique (« instable ») ; CodeQL Swift le lundi soir seulement (décidé le 25/12 au soir) ; Snyk et Sonar sautés (gris) tant qu'il n'y a pas de clé ; notes de version = seulement les contrôles passés.
- [ ] **Snyk et Sonar en place depuis le 25/12.** Snyk : rouge seulement pour une faille grave ; ses remarques sur l'app (fichiers « non protégés ») sont fausses, la protection iOS est choisie exprès pour que le coach écrive écran verrouillé. Sonar : couverture des tests pas envoyée ; fausse alerte à écarter dans Sonar (web/app.js, photo de profil, déjà nettoyée par `esc`). CodeQL : avant chaque version et le lundi soir.
- [ ] **Notes publiées de la 2.15** : la phrase sur CodeQL est à corriger à la main sur GitHub (interdit depuis la session).
- [x] **Étape commencée puis quittée** : lancer une autre étape garde les séries finies, mais l'étape reste « À faire » et repart à la série 1. À corriger en 2.16 : demander, garder « En partie », reprendre à la bonne série.
- [ ] **2.17 complète (27/12)** : récompenses validées et codées (pages 50 à 52), relue par le second Claude, app d'essai 310 envoyée. Attend son essai sur une vraie séance, puis « Build ». À regarder : écrans de fin, défilement, coup sec, numéro à décocher.
- [ ] **Version suivante (relecture du 27/12)** : « Modifier » › Enregistrer doit renuméroter une séance commencée, comme le glissement (`renumeroter`) ; tests de `fete`, `lachee` et du format du défi.
- [ ] Séance qui passe minuit (28/12, proposé pour la 2.18) : la flamme s'affiche « éteinte » entre minuit et l'enregistrement, puis « allumée » au lieu de « sauvée » ; test d'une séance commencée à 23 h 45.
- [ ] Vélo fait après minuit dans la nuit de dimanche à lundi (28/12, vu sur l'iPhone, proposé pour la 2.18) : `Series.cardioApp` le compte dans la semaine de la séance ; le compter au jour réel (`BlockTiming.end`), y compris dans le récap.
- [ ] **2.18, validé le 28/12 (03:10). Rien à coder avant que les écrans soient validés** :
  1. Santé, autorisation d'écriture manquante : prévenir, avec le chemin pour l'activer (Santé › Partage › Apps › Muscu 3/7). Cause : « Active Energy » coupé en écriture, échec masqué par `try? addSamples` dans Sante.swift (`saveWorkout`, `saveBike`, `stopLive`). iOS ne réaffiche pas sa fenêtre pour un accès déjà refusé ; `authorizationStatus(for:)` dit l'état en écriture. Vérifié : dans `saveBike`, calories et distance partent dans le même envoi, donc un refus des calories peut faire perdre la distance aussi ; les envoyer séparément.
  2. Vélo : estimer les calories (durée, poids, tranquille ou fractionné) si elles ne sont pas saisies ; la saisie reste prioritaire. Aujourd'hui `kcalEstimees` renvoie nil pour le vélo. Pistes du Compendium 2024 : tranquille 5,0 MET (code 01216), minutes fractionnées 8,8 MET (01305), moins 1 MET de repos. Une estimation ne fait jamais de record.
  3. Compléter dans Santé les calories des séances déjà enregistrées, dont celle du 27/12, sans doublon. Attention : `HKHealthStore.add(_:to:)` ne change pas `totalEnergyBurned` (doc Apple) ; comparer avec réécrire l'entraînement (créer le nouveau, puis retirer l'ancien), à essayer sur iPhone. Ne toucher qu'aux entraînements écrits par l'app et sans calories.
  4. Progrès : « vs semaine précédente » est faux quand la pesée d'avant est plus ancienne (`weekly()` compare au point précédent, quelle que soit sa date). Afficher la vraie date.
- [ ] **2.18, écrans validés le 28/12 (03:28), maquettes 53 et 54** : essai guidé (2 séries, titre « Fais ta première séance pour de faux »), proposé aussi UNE fois à ceux qui ont déjà l'app ; flamme « en sursis » après minuit ; alerte Santé ; « Compléter » touché à la main ; calories du vélo ; date de la pesée. Vélo d'après minuit au jour réel : écran 5 validé.
- [ ] **2.18 codée (28/12), attend « Build »**. À vérifier sur l'iPhone : son des 5 dernières secondes entre deux étapes (et écran verrouillé), son et vibrations de la fin de séance, alerte Santé, « Compléter » (d'abord regarder une séance dans Forme), vélo du 27/12 (94 kcal et 6,95 km à noter), essai guidé.
- [ ] **2.19, guide refait (demandé le 28/12, 15:54)** : reprendre l'essai guidé avec la voix du coach, le tempo (« Plus lent / Plus vite », « Série finie »), la différence entre Force et 3/7, le choix liste ou plein écran, et les autres nouveautés. Écrans à valider avant de coder. Validé le 28/12 (21:29) : parcours en 6 parties (vue, Force, 3/7, tempo, voix, ressenti et fin), environ 3 min, chaque partie relançable seule dans Réglages › Aide, reproposé une seule fois après la mise à jour (« Du nouveau : la voix du coach »). Écrans envoyés : planche 57, avis attendu.
- [ ] **2.19, deux vélos dans une séance** : « Compléter » donne au second les calories et les km notés du premier (relecture du 29/12) ; choisir l'entrée d'après ses horaires.
- [ ] **2.19, app fermée en pleine séance (validé le 29/12, 03:36 ; ne rien coder avant son accord)** : vérifier si l'entraînement en direct reste orphelin dans Santé et fait un doublon ; au retour, le reprendre au lieu d'en laisser un sans séance.
- [ ] **En attente de ses réponses (29/12)** : Q33 à Q35 (écrans du guide, planche 57 ; vue et voix gardées ; noms « Paul » et « Koraly »).
- [ ] **2.19, liste avant « Compléter » (principe validé le 29/12, 03:37 ; rien à coder pour l'instant)** : séances à cocher, calories prévues par ligne, lignes de Santé sans séance avec « Retirer de Santé », puis résultat. Écrans : planche 58, validés le 29/12 (Q40).
- [ ] **2.19, calories de muscu avec une pause (vu le 29/12 sur l'iPhone ; validé le 29/12, Q41 ; rien à coder avant son accord)** : Santé retire du total la part de l'échantillon qui tombe pendant la pause du vélo (613 kcal écrites, 499 affichées). Écrire un échantillon par période active ; corriger aussi la séance déjà complétée. Séance sans horaires d'étapes : le temps du vélo reste compté dans la muscu (environ 140 kcal de trop le 20/12).
- [ ] **2.19, Santé fiable même app fermée ou mise à jour (plan validé le 29/12, 04:10, Q42 et Q43 ; ne rien coder avant son accord)** : la séance de l'app fait foi, Santé n'en est qu'une copie.
  1. Calories par période active (horaires de chaque étape), vélo et pauses exclus ; vélo sans horaires : sa durée retirée de la muscu.
  2. Au retour, `recoverActiveWorkoutSession` (iOS 26) ; sinon la séance continue sans entraînement en direct.
  3. Contrôle à la fin et à l'ouverture suivante : une ligne muscu, une par vélo, étiquette et calories ; ligne manquante réécrite, ligne sans étiquette retirée seule, avec un petit message, seulement si Muscu 3/7 l'a écrite, sans étiquette, aux mêmes heures qu'une séance ; sinon, demander.
  4. `finishWorkout()` peut rendre nil sans erreur depuis iOS 26.4 (forums Apple 825838) : `stopLive`, `saveWorkout` et `saveBike` l'ignorent aujourd'hui.
- [x] « Compléter » essayé sur l'iPhone le 29/12 : 4 lignes complétées, étiquettes gardées.
- [ ] **Strava par WorkoutPort (demandé le 29/12, 22:08 ; avis attendu)** : WorkoutPort envoie seul ce qui arrive dans Santé, à son ouverture ou quand iOS le permet ; aucun lien direct connu vers l'app. Piste 2.19 : à la fin totale de la séance, après le contrôle des lignes Santé, lancer un raccourci choisi (`shortcuts://run-shortcut?name=…`) qui ouvre WorkoutPort. Santé ne doit être écrit qu'une fois, avant l'envoi : une ligne réécrite pourrait partir deux fois.
- [ ] **2.19, retours sur la 2.18.1 (30/12, 14:42 ; rien à coder avant son accord)**
  - Son à la fin d'une série automatique (aujourd'hui : vibration seule, `Haptics.alert(sound: false)`). Trois sons envoyés (13), choix attendu.
  - Repos : plus de « 3,4 s par rép. », seulement « Plus lent » et « Plus vite » ; plus de « Réduire » ni « Pause » en bas ; toucher le minuteur met en pause ou reprend. Écrans : planche 59, avis attendu.
  - Récap du dimanche jamais vu : ce n'est qu'une notification à 19 h, sans page dans l'app. Mini-vidéo avec les muscles travaillés, peu travaillés ou oubliés (12, 14 s) : séries réellement faites, 10 et plus = bien, moins de 5 = peu ; visible aussi dans Progrès. Avis attendu.
  - Récap du dimanche, nouvelle direction (30/12, 14:52) : pas le style de la fin de séance ; encourageant, chiffré, ce qui a marché puis ce qui demande plus d'effort, récompense à la hauteur, interactif. Prototype envoyé (maquettes/recap, 6 écrans : jours, deviner les tonnes, 3 cartes, corps à toucher, défi, médaille à frapper fer/bronze/argent/or selon 1 à 4 séances, +10/20/40/80 XP).
    15 idées aimées (30/12, 15:01), rangées ainsi : dans le parcours, tonnes et image qui change (1), moment fort animé (2, 4), répétitions (3), surnom (8), match contre la semaine d'avant (9), muscles (10), défi (7), médaille à collectionner (5), niveau suivant (13), coffre qui ne s'ouvre que si le défi est tenu (6) ; à la demande, effort et repos (11), ressenti (12), partage sans poids ni calories (14) ; fin 2027, film de l'année (15). Prototype v2 envoyé. Semaine vide : encourager, jamais gronder. Avis attendu ; rien à coder.
- [ ] **2.19, voix du coach** : fin choisie 7C (faite en 2.18). Voix et notifications partagent le même ton. La phrase d'accroche finit toujours avant le premier nombre (repos, changement de machine, téléphone posé), plus 1 s de calme après un décompte. Voix d'homme plus militaire : 3 essais envoyés (« 10 - Trois voix militaires » : Sid V8kvppYJoYqSL61Tr8Dn, Jacob L. qQ6yw8h6WDUGtFoZPHRq, Paul K ecxPjiGTvAfpGEams6ec), choix attendu. Rappel programmé le 31/12 à 10:20 ; textes à valider avant d'enregistrer.
- [ ] **Retours sur la 2.17 (28/12, 03:28), pour la 2.18** :
  - Minuteur liquide (`EtapeSuivante`) : pas de son sur les 5 dernières secondes ; il n'appelle jamais `SoundKit.countdown`, et sa notification a le son par défaut. Même décompte que les autres repos, annulé par +30 s, saisie de charge et départ anticipé.
  - Compte vocal décalé d'une seconde à la première série (étalonnage), bon à la deuxième. Cause probable : la voix de synthèse d'iOS se charge au premier mot. Non reproduit.
  - Voix anglaise différente : `SoundKit.say` utilise la voix de l'iPhone dans les deux langues ; seul le vélo a Koraly (ElevenLabs F1toM6PcP54s45kOOAyV, eleven_v4). Nombres 7 à 1 et « dernière » enregistrés en français et en anglais, à valider ; restent « On commence par… », « Maintenant, … », « Repos, N secondes ».
  - Fin de séance : sons des XP qui montent, de chaque ligne, du total et de la fin ; trois propositions envoyées (vidéos 5A, 5B, 5C), choix attendu.
- [ ] **2.18, décidé le 28/12 (03:53)** : son 5A « Pluie de pièces » ; Koraly pour tout le compte, en français et en anglais (compte et phrases). Fin d'un repos ou d'un changement de machine : 1 s de calme, puis la voix lance la série (« Allez, on y va ! 3, 2, dernière. Super, repose-toi ! 15 secondes »), phrases variées, encouragement au changement de machine en fin d'étape. Démo « 8 - Coach vocal », à valider. Crédits ElevenLabs : remis à zéro le 31/12, ne pas dépasser (compte à l'usage).
  - Fin de séance : la flamme et les XP restants manquaient de punch ; propositions 7A et 7B, choix attendu.
  - Tempo : demandé une seule fois par exercice, puis gardé (`Tempo.connu`), mais redemandé à chaque exercice nouveau. Proposé : demander une seule fois en tout, partir ensuite du tempo de la même partie du corps, et corriger d'un toucher (« Plus lent », « Plus vite ») au premier repos. À valider.
- [ ] **2.18, décidé le 28/12 (04:06)** : tempo demandé une seule fois en tout, puis « Plus lent / Plus vite » au premier repos ; réglage « Voix du coach » : complète (par défaut), compte seulement, muette ; fin de séance 7B (bandes) sauf si 7C ou 7D lui plaît plus.
  - Voix du coach : 3 tons (gentil, taquin, coach sévère : ceux des notifications, `Relances.tones`), voix de femme (Koraly) ou d'homme (Paul K, ecxPjiGTvAfpGEams6ec, choisi le 28/12), en français et en anglais. Séries de 3 à 7, compte au tempo de l'utilisateur, jamais un enregistrement continu.
  - Essai de Koraly à 2,5, 3,4 et 5,1 s par répétition envoyé le 28/12 ; tempos validés. 2.19 : « tic » discret au milieu de chaque répétition au-delà de 4,5 s (essai 11D envoyé). Pas de « Plus lent / Plus vite » gardé (+15 %, −13 %). Tic du 11D validé. Ajouté à la 2.18 le 28/12 (13:03) : tempo corrigé à chaque repos, 5 dernières séries, série finie seule non comptée.
  - Règle : la voix suit le coach. Toute action (repos passé, série finie plus tôt, pause, autre étape) coupe la phrase en cours ; la suivante part de la nouvelle situation ; une phrase trop longue pour le temps restant est remplacée par une courte ou sautée ; le compte passe toujours avant.
  - Coût : environ 15 phrases par ton tiennent dans les 10 000 crédits du mois (après le 31/12).
- [ ] **Idée validée pour une prochaine version (27/12, 21:00), à cadrer avec lui avant tout code** : programme adapté au profil.
  - Douleurs et incapacités : un ou plusieurs muscles ou zones, une ou plusieurs gênes (règles douloureuses, endométriose, lombaires, jambe atrophiée d'un côté ou des deux…). Sans remplacer un professionnel de santé.
  - Sport pratiqué (boxe anglaise ou thaïe, rugby, athlétisme, judo, escalade, golf, tennis…) : muscles utiles renforcés, de façon homogène ou non, avec une limite pour ne pas créer de déséquilibre.
  - Tout s'appuie sur des études et des livres spécialisés, cités. Un profil sera sans doute nécessaire ; données de santé : sur le téléphone seulement, facultatives, effaçables.
  - Décidé à 21:31 : le sport d'abord ; dossier de recherche et recueil des informations discutés dans une autre conversation (« Muscu 3/7 · Sports et profil »), sur les 4 sports les plus pratiqués au monde et l'haltérophilie ; données de santé sur le téléphone seulement.
- [ ] **Mac gratuits gardés (décidé le 26/12)** : mesurer l'attente de la 2.17, en reparler si elle dépasse encore 30 min.
- [ ] **Retours sur la 2.16, codés dans la 2.16.1** (branche fix/retours-216). Reste à vérifier par Yen : Santé avec vélo, notification du glaçon, points 2.14 et 2.15 (liste envoyée le 26/12), et toute la 2.16.1.
- [ ] Défaut rare, ancien (relecture du 26/12) : « Refaire » une séance enregistrée dont un exercice n'a jamais eu de charge ouvre l'ancienne séance au lieu du champ à remplir.
- [ ] **Essai guidé (accepté le 26/12)** : redemandé le 27/12, proposé pour la 2.18 ; images à préparer. Le guide fait essayer chaque page sans rien enregistrer (ni séance, ni XP, ni Santé), puis propose « Lancer une vraie séance » ou « Continuer à explorer ».
- [ ] **Écran entre deux étapes, pour la 2.17 (décidé le 26/12, planche 41)** : retirer « J'y suis, démarrer » (toucher l'écran démarre ; garder une action VoiceOver) ; « Machine prise ? » et « +30 s » sur une ligne. Superset A : petites cartes de 92, chiffre de 185. Exercice seul A : carte large de 186, dessin à droite, chiffre de 185.
- [ ] **2.17, décidé le 27/12 (planches 42 à 45)** : minuteurs inchangés (42 refusée) ; 43 : seulement le décompte de départ ; 44 : tout, avec « Étape 2/6 » ; pas de « ⋯ » ni d'aide en plein écran ; liste : conseil de charge discret, dessins animés, plus de « Dernière fois » ; glisser d'un jour à l'autre reste au plein écran ; anglais du sport revu, « Noter » = « Rate » ; « Ne plus afficher » jamais coché tout seul ; toucher le numéro d'une étape la coche et ouvre le ressenti (la flèche et le reste de la ligne la déplient) ; semaine en cours en capsule au calendrier. Codé, à montrer en vrais écrans.
- [ ] **2.17, décidé le 27/12 au matin** : tout reste dans la 2.17, récompenses comprises (pas de version entre les deux). Glissement refait avec le rendu de Mail (page d'essai 48 : A restaurer d'un côté et supprimer de l'autre, ou B bouton « Restaurer » gardé), choix du 27/12 (10:00) : B, avec confirmation pour supprimer, deux vibrations différentes au passage du cran (codé, `GlisserLigne.swift`) ; « Restaurer » rose pâle ; après une suppression ou une restauration, bandeau « Annuler » 10 s, ou un coup sec du téléphone vers la gauche (`Annulation.swift`, sens corrigé après l'essai du 27/12, force validée ; vibrations validées) ; barre du coach comprise. « Passer à 42,5 kg ? » s'applique d'un seul toucher dans la liste.
- [ ] **Début de la 2.17 (décidé le 26/12)** : mettre à jour les outils d'analyse (demandes Dependabot 25 et 26 ; 10 alertes wcmatch et mcp dans semgrep.txt et mobsfscan.txt, outils seulement, rien dans l'app).
- [ ] **À vérifier sur l'iPhone après la 2.16** : glisser d'une étape à l'autre pendant un repos (le chrono continue), la fluidité des mouvements d'exercice (60 images par seconde), le bouton plein écran ou liste, le liquide du changement de poste, la flamme animée, la notification de la flamme avec « Prendre un glaçon », le guide puis « Revoir le guide ».
- Limite : rien qui pousse à sauter un repos ou à cocher une série non faite.

## À rappeler à Yen à chaque livraison, tant que ce n'est pas réglé (décidé le 20/12)
- [ ] Bandeau « Nouveau record ! » (et sa notification) : pas encore vu fonctionner sur l'iPhone.
- [ ] **2.14, à vérifier sur l'iPhone (demandé par Yen le 24/12)** : (1) « Fin » › « Abandonner l'étape » : « Oui » = « En partie », reprise à la première série non faite ; « Non » = repart de zéro, les autres étapes ne bougent pas. (2) Abandonner la séance puis « Restaurer » (24 h) : étapes, charges et séries reviennent. (3) Fentes : voix gauche puis droite, 2 s pour changer en « Auto », repos après les deux jambes de 15, 20, 25 puis 30 s. (4) Santé après une restauration : une seule séance, coupure de plus de 30 min non comptée.
- [ ] « Au programme » plus épuré (trop touffu depuis les muscles à chaque étape) : les pistes A, B et C du 20/12 n'ont pas convaincu Yen. Proposer de nouvelles pistes, en maquettes.

## Lot en cours (22/12)
- 2.14 codée sur feat/seance-restaurable. PR brouillon pour les tests ; publication au « Build ».
- 2.13 codée sur feat/flamme-glissante : flamme en 7 jours glissants, table des niveaux C, écran de la flamme et flocons, fin de séance, export des glaçons/décharges/remontées. PR brouillon pour les tests ; publication au « Build ».
- Essai du 22/12 : robot sur deux simulateurs en parallèle → 30 min comme avant, et 7 tests sensibles au temps en échec (bords du coach, séries auto, sauvegarde, échauffement). Abandonné.

## Erreurs ouvertes (à vérifier sur l'iPhone après installation)
- **22/12, v2.13.0 — « Discard » effaçait toute la séance ; pas de repos entre les séries de fentes ; après « Terminer et enregistrer », la liste paraissait vide.** Corrigé en 2.14. À vérifier : « Fin » › Abandonner l'étape (Oui, Non), abandon puis « Restaurer », voix des côtés et du compte à rebours, repos des fentes, séance cochée après l'enregistrement, une seule séance dans Santé après une restauration (durée et calories sans la coupure).
- **23/12 — « Je n'y arrive plus » suivi de « Continuer » notait « Tout réussi ».** Corrigé en 2.14 : la fiche propose le résultat des séries finies. À vérifier.
- **22/12, v2.13.1 — Échauffement du bas proposé deux fois, charge d'approche pas mise à jour coach réduit.** Corrigé en 2.14, avec une montée progressive pour la Force. À vérifier.
- **À vérifier après la 2.13 — Flamme sur 7 jours.** Après l'installation, la flamme est recalculée sur tout l'historique : le nombre de jours et l'échéance paraissent justes ? La séance du dimanche compte avec celle du lundi ; écran de la flamme (frise, bonus de la semaine, glaçons) ; flocons sur la flamme glacée ; carte de fin de séance ; rappels la veille et le jour de l'échéance ; niveau recalculé (nouvelle table).
- **22/12, v2.13.0 — Retirer un exercice ajouté « pour aujourd'hui seulement » proposait aussi « Dans le programme ».** Corrigé en 2.13.1 (une seule proposition, au glisser comme dans Modifier). Fermé le 24/12 : vérifié sur l'iPhone. Le reste de retirer / ajouter : ~~vérifié le 22/12~~.
- ~~À vérifier après la 2.12 — Réglages et tempo d'un exercice, pause de « Je n'y arrive plus ».~~ Fermée le 22/12 : vérifiée sur l'iPhone.
- **À vérifier après la 2.12 — Tempo.** Le tempo appris est dans les copies automatiques et l'export (restauration : il repart de là) ; le bord droit du coach ne le fausse plus ; « Réinitialiser le tempo appris » (Réglages › Échauffement et séance) remet 4 s ; un exercice nouveau part du tempo de sa partie du corps (haut, bas, abdos).
- **À vérifier après la 2.11 — Séries automatiques en 3/7.** Étalonnage (Démarrer / Passer), décompte de 3 s, voix qui compte, animation au tempo, pause par l'animation, « Série finie », « Je n'y arrive plus », interrupteur « Auto » ↔ réglage ; calories estimées dans Santé.
- **20/12, v2.10.2 — Santé : séance de test supprimée restée dans Santé (5 min) ; la musculation comptait aussi le vélo (1 h 52 au lieu d'environ 1 h 32).** Corrigé en 2.10.3. À revérifier : une séance avec vélo, puis comparer les durées dans Forme ; supprimer une séance et vérifier qu'elle disparaît de Santé (au plus tard à la réouverture de l'app). Les entraînements déjà écrits ne changent pas (le test de 5 min se supprime à la main dans Santé).
- ~~20/12, v2.10.0 — « Dossier des copies » ne s'ouvre pas (se clique mal, rien ne se passe).~~ Fermée le 20/12 : vérifiée sur l'iPhone en 2.10.2 (avec le glisser vers le bas, les deux vélos et la ligne « Dernière »).
- ~~20/12, v2.10.0 — Bords du coach : touchers rapides droite/gauche/droite parfois ignorés.~~ Fermée le 20/12 : vérifiée sur l'iPhone en 2.10.2 (avec le glisser vers le bas, les deux vélos et la ligne « Dernière »).
- **À vérifier après la 2.9.5 — Record et notification.** Bandeau « Nouveau record ! » à la fin d'une étape où tu bats ta charge ; échauffement : chrono seul, sans anneau ni vibration ; vélo à la bonne heure dans Santé.
- ~~À vérifier après la 2.9.4 — Échauffement chronométré.~~ Fermée le 20/12 : vérifiée sur l'iPhone.
- ~~18/12, v2.9.0 — Vélo : champ kg inutile, fractionné illisible (barre non segmentée, fort/facile pas distingués, « Next » faux).~~ Fermée le 20/12 : vérifiée sur l'iPhone.
- ~~15/12, v2.2.0 — Page Rangs, à-coups au défilement.~~ Fermée le 16/12 : « Fluide » sur l'iPhone de Yen.
- ~~**16/12, v2.3.0 — Repos absents dans les supersets de force.**~~ Fermée le 16/12 : Yen confirme que les repos étaient là avec « Fait » ; c'était bien le glissement qui les sautait. Corrigé (glisser = avancer comme « Fait »). À revérifier au prochain essai sur l'iPhone.
- ~~**16/12, v2.3.0 — Décocher un exercice ne retirait pas l'XP.**~~ Fermée 16/12 (Yen : OK).
- **16/12, v2.4.0 — Yen ne gagne pas d'XP du tout.** Pistes : étapes cochées sur Aujourd'hui sans le coach ou trop vite (XP refusée), plafond de 2 séances / 24 h. La 2.5.0 affiche la raison dans le bandeau ; demander à Yen ce qu'il lit, ou son export (Profil › Mes données) pour calculer.
- ~~**16/12, v2.3.0 — Deuxième séance du même jour écrasait la première.**~~ Fermée 16/12 (Yen : OK).
- **17/12, v2.5.1 — Toucher les bords gauche/droite du coach marche « quand ça veut ».** Causes trouvées : un doigt qui bouge un peu annulait le toucher, et un toucher fait pendant que la page tourne (0,16 s) était ignoré. Corrigé (toucher dès la pose, tolérance 16 pt, touchers rejoués) avec 10 tests CoachBordsTests. À revérifier sur l'iPhone.
- **17/12, v2.5.1 — Du français dans l'app en anglais.** Corrigés : 4 textes sans traduction, nom de séance brut (programme, relances), autorisation appareil photo. Test LangueAnglaiseTests + contrôle en CI. Demander à Yen où il en voit encore (capture).
- **À vérifier au prochain essai — Entraînement en direct (iOS 26).** La Concentration Fitness s'active-t-elle au lancement du coach et se coupe-t-elle à la fin ? Une seule séance dans Santé ? (pas testable dans le simulateur)
- ~~18/12, v2.7.0 — Nouveau programme Haut/Bas présent ?~~ Fermée le 18/12 : Yen voit « Haut A · Bas A · Haut B · Bas B ».
- **18/12, v2.7.0 — Progrès : jours des vues Semaine et Mois qui ne réagissent pas (ou « quand ça veut »), repas de Santé absents de la vue Jour.** Corrigé en 2.8.0 (vrais boutons, repas du jour lus dans Santé). À revérifier sur l'iPhone, surtout les repas (pas de données Santé dans le simulateur).
- **À vérifier après la 2.8.0 — Série et niveau recalculés.** La série affichée correspond-elle aux semaines réelles ? Le niveau recalculé (nouveaux seuils) paraît-il juste ?
