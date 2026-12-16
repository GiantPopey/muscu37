# Rappels pour Yen

Tout ce que Claude doit te rappeler. Claude relit ce fichier au début de chaque session Muscu 3/7 et te signale les points qui tombent à ce moment-là. Il coche ou retire un point quand c'est fait.

## À chaque grosse fonctionnalité
- [ ] **Dire « grill me » avant de commencer.** Claude te pose les questions numérotées, avec sa réponse recommandée, jusqu'à ce que tout soit clair. Il ne code qu'ensuite. Si tu oublies, Claude te le propose.

## À faire maintenant
- [x] **LocalDevVPN installé** (AltStore PAL, source https://localdevvpn-repo.surge.sh/repo.json) — ne jamais le supprimer, déchargement des apps désactivé.
- [x] **Santé fonctionne** (15/12/2026) avec SideStore HK (Nightly cd260851) + Muscu 3/7 v2.1.0.
- [ ] **Réimporter la sauvegarde** dans la nouvelle app si ce n'est pas fait, puis supprimer l'ancienne app. **Avant toute réinstallation** : exporter ses données (Progrès › Sauvegarde), puis les réimporter dans la nouvelle app.
- [ ] **Ancienne icône dans les notifications** : redémarrer l'iPhone.

## Quand tu les auras
- [ ] **Apple Watch** : le jour où tu en as une, réactive Santé dans Réglages de l'app pour autoriser la lecture du pouls. Une séance notée après coup sera alors confirmée et rapportera ses XP complets.
- [ ] **Envoyer les planches anatomiques sans filigrane** (homme et femme, licences achetées). Claude relancera alors le coloriage et `scripts/muscles/check.py`, puis contrôlera les 25 exercices zoomés.

## Régulièrement
- [ ] **Laisser LocalDevVPN activé et ouvrir SideStore de temps en temps** : il renouvelle l'app tous les 7 jours. À partir de la v2.2, l'app te prévient elle-même 48 h, 24 h et 3 h avant l'expiration.
- [ ] **Exporter ses données de temps en temps** : si l'app est supprimée, elles sont perdues.
- [ ] **Compte Apple gratuit** : 3 apps installées au maximum de cette façon, SideStore compris. 10 identifiants d'app par 7 jours : chaque nouvelle cible, comme un widget, en consomme un.

## Prochain build (décidé le 16/12)
- 1 : bouton d'aide en petit « ? » dans l'en-tête (plus de bulle flottante).
- 2 : onglets des séances Haut A / Bas A / Haut B / Bas B (au lieu de Lun/Mar/Jeu/Sam).
- 3 : confirmation avant de changer de semaine A/B.
- 5 : zones à toucher ≥ 44 pt (calendrier, points de répétitions, pastilles).
- Retour à la validation (validé par Yen sur visuel) : exercice validé → onde sur le rond ; étape terminée → bandeau « Étape N terminée » (+XP, ou « Pas d'XP : étape faite trop vite »). Sur le bandeau d'étape ou d'exercice terminé : vibration, son de réussite façon casino (son original, généré), confettis qui apparaissent puis disparaissent. Les confettis ne bloquent jamais le défilement ni les touches ; le bandeau disparaît seul après quelques secondes. Respecter les réglages « Son des récompenses » et « Animations et confettis ».
- Refusés : 6, 7, 8, 9, 10. Plus tard : 4 mode sombre (version 10), 16 modèles de bug, version web.

## Règle de livraison (16/12)
- Branches : une branche par lot de travail, nommée par sujet (ex. `feat/retour-validation`) ; ne jamais supprimer une branche après fusion (elle garde l'histoire du projet) ; fusion par commit de fusion, pas d'écrasement. Ne jamais supprimer ni réécrire main.
- « Build » = autorisation complète : envoyer la branche, ouvrir la demande de fusion, la fusionner dès que les tests passent, sans attendre Yen. La publication suit automatiquement (pas de validation manuelle : Yen ne la souhaite pas pour l'instant, il est seul sur le projet).

## Plus tard (en attente de ton feu vert)
- [x] Nouveaux rangs dans l'esprit JoJo (bébé → M. Olympia, poses de compétition, trophée aux 3 derniers) : 10 personnages + animation de pose au toucher (rangs 4 à 10), intégrés le 15/12, à vérifier sur l'iPhone après le prochain build.

## Erreurs ouvertes (à vérifier sur l'iPhone après installation)
- ~~15/12, v2.2.0 — Page Rangs, à-coups au défilement.~~ Fermée le 16/12 : « Fluide » sur l'iPhone de Yen.
- ~~**16/12, v2.3.0 — Repos absents dans les supersets de force.**~~ Fermée le 16/12 : Yen confirme que les repos étaient là avec « Fait » ; c'était bien le glissement qui les sautait. Corrigé (glisser = avancer comme « Fait »). À revérifier au prochain essai sur l'iPhone.
- ~~**16/12, v2.3.0 — Décocher un exercice ne retirait pas l'XP.**~~ Fermée 16/12 (Yen : OK).
- **16/12, v2.4.0 — Yen ne gagne pas d'XP du tout.** Pistes : étapes cochées sur Aujourd'hui sans le coach ou trop vite (XP refusée), plafond de 2 séances / 24 h. La 2.5.0 affiche la raison dans le bandeau ; demander à Yen ce qu'il lit, ou son export (Profil › Mes données) pour calculer.
- ~~**16/12, v2.3.0 — Deuxième séance du même jour écrasait la première.**~~ Fermée 16/12 (Yen : OK).
- **17/12, v2.5.1 — Toucher les bords gauche/droite du coach marche « quand ça veut ».** Causes trouvées : un doigt qui bouge un peu annulait le toucher, et un toucher fait pendant que la page tourne (0,16 s) était ignoré. Corrigé (toucher dès la pose, tolérance 16 pt, touchers rejoués) avec 10 tests CoachBordsTests. À revérifier sur l'iPhone.
- **17/12, v2.5.1 — Du français dans l'app en anglais.** Corrigés : 4 textes sans traduction, nom de séance brut (programme, relances), autorisation appareil photo. Test LangueAnglaiseTests + contrôle en CI. Demander à Yen où il en voit encore (capture).
- **À vérifier au prochain essai — Entraînement en direct (iOS 26).** La Concentration Fitness s'active-t-elle au lancement du coach et se coupe-t-elle à la fin ? Une seule séance dans Santé ? (pas testable dans le simulateur)
