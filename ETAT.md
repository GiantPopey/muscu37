# État du projet · Muscu 3/7

Mis à jour le 02/01/2027. À relire au début de chaque session de travail, et à mettre à jour avant chaque « Build ».

## Livré (dernière version : 2.20.0, publiée le 01/01)
- 2.0 → 2.1 : nouvelle interface, programme modifiable, coach + Live Activity, rangs, calendrier, relances, FR/EN, file de séances.
- 2.4 → 2.7 : rangs illustrés, Santé (SideStore HK), volume par muscle, cardio lu dans Santé, programme haut/bas A/B de Yen par défaut.
- 2.8.0 : série de semaines (flamme 18 paliers, glaçons, rattrapage, décharge), XP plafonnés à 1000/semaine, rangs recalés.
- 2.8.1 : version dans Réglages ; jours de Progrès cliquables ; apports Santé du jour choisi.
- 2.8.2 : séance supprimée dans l'app = supprimée dans Santé ; « Apports du jour · Santé ».
- 2.9.0 : étape cardio au vélo (20 min en Haut A, fractionné en Haut B), bonus avant le rang Régulier, compte pour la validité ensuite.
- 2.9.1 : vélo sans charge, fractionné segmenté (fort/facile), calories et résistance facultatives (calories dans Santé).
- 2.9.2 : durée du vélo réglable (20/40/60 min, 6/8/10 répétitions), jackpot en fin de vélo, vélo sur une seule page (animation dans l'anneau du minuteur, écran framboise en minute forte, la fin du dernier minuteur valide l'étape), champs encadrés, ressenti au souffle.
- 2.9.3 : suivi du vélo (courbe calories/résistance/durée/distance), distance, vélo coché à la main avec ses minutes, entraînement « Vélo » à part dans Santé, édition d'une séance adaptée au vélo, voix anglaise.
- 2.9.4 : échauffement en chrono qui monte avec « Fait » (vibration à 5 min conseillées), temps noté dans la séance au-delà de 3 min ; réglage de durée retiré ; fin du vélo allégée (chiffres repliés), « Mise en route », cohérences relevées sur les captures (durée estimée, % fait, badge Force, mini-barre, calendrier, texte Santé, pluriels, détail « En partie ») ; vélo = cœur et poumons (pastille, fiche, cœur sur le croquis), noms simples des pectoraux.
- 2.9.5 : muscles principaux sous le titre de chaque étape, « Nouveau record ! » en fin d'étape dans le coach, échauffement libre (chrono sans anneau, conseillé 5 à 10 min, aucun signal), vélo à son heure réelle dans Santé.
- Chaîne de livraison (20/12) : compilation candidate sans CodeQL (CodeQL Swift le lundi seulement), captures du robot nommées par la CI (`scripts/outils/nommer_captures.py`), 3 essais pour récupérer le code, Dependabot pip chaque semaine pour les outils de la CI.
- Vitrine du README (6 captures du robot) et modèles GitHub « Signaler un bug » / « Proposer une idée » (20/12).
- 2.13 (codée le 22/12, branche feat/flamme-glissante) : flamme sur 7 jours glissants (danger 2 jours, rattrapage une fois sur 14 jours, glaçon 5 jours un seul par arrêt, pauses), écran de la flamme refait, flocons, fin de séance expliquée, table des niveaux C, export des glaçons/décharges/remontées.
- 2.13.1 : retirer un exercice ajouté pour aujourd'hui seulement ne propose plus « Dans le programme ».
- 2.14 (codée le 22/12, branche feat/seance-restaurable, publication au « Build ») : compte à rebours, côtés gauche/droite et repos, « Fin » d'une étape, abandon restaurable 24 h, inactivité déduite, séance finie affichée 24 h, import par fichier ou « Coller », glaçon au rang, rattrapage orange ; revue des boutons et des pages du 23/12 (30 points validés sur maquettes : séries comptées sans les repos, série sautée jamais comptée, confirmations, Progrès réordonné).
- Chantier tests (24/12, branche chore/tests-legers, seul changement visible : le titre « Échauffement et séance » n'est plus coupé) : un fichier par sujet (450 lignes au plus), 18 parcours du robot dans le test global et 33 la nuit, remplacés par des tests de logique et d'image, gestes communs du robot, 2e essai signalé « instable », contrôle « tests » final sur Linux, un groupe et des rapports par branche.
- 2.15.0 (publiée le 25/12) : le coach enchaîne sur l'étape suivante, ressenti en une touche, charge touchable et −/+ au même endroit, réglages courts.
- 2.16.0 (publiée le 26/12, v2.16.0) : accueil en liste ou en plein écran, étape quittée sans rien perdre, changement de poste en liquide, flamme animée (`Shared/FlammeAnim.swift`, `Muscu37/flamme.bin`), page de la flamme, notifications dans 3 tons, guide, jour de repos, une seule police. Suite : 2.17 = récompenses et fêtes.
- 2.16.2 (publiée le 27/12, v2.16.2) : l'app plantait à l'ouverture avec une séance ouverte depuis plus de 6 h (défaut arrivé dans la 2.16.0).
- 2.16.1 (publiée le 26/12, v2.16.1) : retours de Yen sur la 2.16.
- 2.17.0 (codée et relue le 27/12, branche feat/217-recompenses, « Build » le 27/12) : fin de séance liquide, animations de niveau et de rang, disque et défi de la semaine, lignes glissées comme dans Mail, annulation pendant 10 s, numéro d'étape à cocher ou décocher.
- 2.18.0 (publiée le 28/12, v2.18.0) : essai guidé à la place du guide, fin de séance à la barre avec ses sons, tempo demandé une seule fois et corrigeable à chaque repos, calories dans Santé (accès coupé, vélo estimé et appris, séances passées), séances qui passent minuit. La voix du coach (3 tons, 2 voix, 2 langues) est pour la 2.19, à partir du 31/12.
- 2.19.0 publiée le 31/12 (PR 46) : calculs de Santé (`SanteEcriture.swift` : calories par moment actif, deux vélos, contrôle et réécriture d'une ligne perdue, direct retrouvé), repos simplifié, carillon de fin de série, changement de jour à la vitesse du doigt. À vérifier sur l'iPhone, le simulateur n'ayant pas Santé : calories avec vélo, app fermée en pleine séance.
- 2.20.0 (publiée le 01/01, v2.20.0, PR 47) : toutes les pages redessinées selon les écrans validés, navigation de Progrès et du Profil, retour en glissant, pause au toucher. Codée en 6 lots par des agents (accueil, étapes, rangs et flamme, Profil, Progrès, ouverture et éditeur), deux relectures neuves (aucun défaut grave, 16 petits corrigés). Nouveaux fichiers : `Composants.swift`, `CoachRepos`, `ChargeCapsule`, `MemoView`, `AccueilQuestions`, `EditeurEtape`, `ProgresPages`, `ProgresCharges`, `PoidsPage`, `CardioPage`, `CalendrierVues`, `EntryEditor`. Ensuite : 2.21 Santé, voix et guide ; 2.22 récap et partage.
- 2.21.0 (publiée le 02/01, v2.21.0, PR 49) : voix du coach (`VoixCoach`, `VoixPage`, 236 sons `coach-*.mp3`), guide en six parties, correction des séances dans Santé (`SanteCorrection`, `SanteCoffre`, `CorrigerSante`), barre du bas, route des rangs et récompenses, et les corrections de la revue des écrans de la 2.20. Codée en 4 lots, puis contrôle des 129 écrans par un Claude neuf. Ensuite : 2.22 contours des muscles, taille des noms, partage (planche 77, à valider) ; 2.23 récap du dimanche.
- Détail : CHANGELOG.md.

## Prochain lot (décidé le 18/12)
1. Moins de code : code mort, doublons, `Store.swift` découpé ; bilan de lignes avant/après. Règle « ponytail » à chaque lot.
2. Retour arrière sûr : l'app ne réécrit jamais un fichier de données illisible, ignore les valeurs inconnues, sauvegarde avant migration ; action GitHub « Retour arrière » qui republie une ancienne version sous un numéro plus haut.
3. Chaîne plus rapide : un seul passage sur Mac (l'IPA des tests de la PR est reprise à la publication), appels réseau réessayés ; fait le 19/12 : dans une demande de fusion, un commit qui ne touche que des documents (.md, docs/, .claude/) reprend le résultat du dernier commit testé avec succès. Règle d'envoi : un seul envoi par lot (bilan des tests annulés à faire au prochain lot).
- **Jusque-là : ne pas réinstaller une version antérieure à 2.9.0** (elle ne lit pas l'étape cardio et repartirait de données vides).

## Validé, pas encore fait
- Revue du 19/12 (tout validé), par lots :
  - 2.10 (publiée le 20/12, v2.10.0 ; 2.10.1 corrige le choix du dossier des copies ; 2.10.2 corrige les touchers rapides et le glisser vers le bas du coach, ajoute deux vélos dans la bibliothèque, la ligne « Dernière » et l'audit des boutons au robot ; 2.10.3 : Santé sans double comptage du vélo, suppression fiable)
  - 2.12 (codée le 21/12, branche feat/tempo-sauvegarde) : tempo appris dans les copies et l'export, tempo de départ par partie du corps, bord droit sans mesure, « Réinitialiser le tempo appris », audit des boutons 2e passe ; puis tempo d'un exercice (A Réinitialiser, B Résultat, C glissement), Réglages dans export/reset/copies, retirer/ajouter un exercice « aujourd'hui seulement » ou « dans le programme » (étape du programme masquée ce jour-là + version du jour : Block.sauf / Block.base, enum Edition).
  - 2.11 (codée le 21/12, branche feat/211) : séries automatiques en 3/7 (interrupteur « Auto » en haut, « Terminer » → « Fin » ; tempo appris, départ 4 s/rép., +5 %/série ; étalonnage facultatif avec Démarrer / Passer ; décompte 3 s ; pause par l'animation ; « Série finie » / « Je n'y arrive plus » seulement en Auto ; animation au tempo), calories estimées pour Santé (pas de montre). : sauvegarde automatique (dossier choisi une fois dans Fichiers, iCloud Drive › Muscu37 conseillé ; copie silencieuse après chaque séance seulement ; 10 copies gardées ; « Restaurer une sauvegarde » avec confirmation), records du vélo (calories et distance, même type et même durée prévue, chiffres notés seulement, +30 XP), récap du dimanche à 19 h (désactivable, actif par défaut), Store.swift découpé en 4 fichiers.
  - Reporté : widget de série, mode sombre, personnages des rangs (versions suivantes) ; 2.11 : retour arrière simple et widget.
  - Sans code : 10 min de test sur l'iPhone pour fermer les vieilles erreurs ouvertes (2.4 à 2.8).
- Widget de série sur l'écran d'accueil (lot séparé, risque App Group avec SideStore).
- Vitrine du README (captures Aujourd'hui, Progrès, Rangs) : toutes les 2 semaines, seulement s'il y a eu une nouvelle version.
- Personnages des rangs redessinés (ChatGPT) : quand Yen envoie les images, `scripts/rangs/make_assets.py` puis contrôle d'alignement.
- Planches anatomiques sans filigrane : quand Yen les envoie.
- Plus tard : mode sombre.

## Décisions à retenir
- « Build » = autorisation complète (push, PR, fusion après tests, publication). Avant « Build » : branches et PR brouillon pour tester seulement.
- Branches jamais supprimées ; fusion en « merge commit » titrée « chore: fusion de … » ; `main` jamais supprimée ni réécrite.
- Aucun prénom ni nom dans les commits, PR, branches, versions ; licence « tous droits réservés » (GiantPopey).
- Les changements de charge sont des conseils, jamais automatiques. L'app suit la langue du téléphone.
- Chaque nouvel exercice : animation et muscles validés par Yen avant livraison.

## Fichiers à tenir à jour
`ETAT.md` (ce fichier), `DESIGN.md`, `.claude/napkin.md` (erreurs à ne pas refaire), `RAPPELS.md` (rappels et erreurs ouvertes).
