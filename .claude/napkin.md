# Napkin Runbook

## Curation Rules
- Re-prioritize on every read.
- Keep recurring, high-value notes only.
- Max 10 items per category.
- Each item includes date + "Do instead".
- No secrets, tokens or personal data: this repository is public.

## RÈGLES DE LIVRAISON : À LIRE EN PREMIER (validées le 2026-12-23)
Avant de coder (demandé par Yen le 2026-12-31)
A. Planche ou maquette : la passer d'abord à la liste d'Unslop (heydamir/unslop, `references/signs.md`) et aux principes d'apple-design (emilkowalski/skills), puis la dessiner et la montrer.
B. Plan de version : le faire relire par un Claude neuf (idée d'Elephant-Goldfish) AVANT que Yen demande de coder ; lui montrer ce que la relecture change ; il confirme les éléments ; il demande alors le code. Une idée reçue pendant le codage repasse par A et B.
Pendant le codage
1. Compilation, tests unitaires (tous) et parcours modifiés (robot) tournent en même temps, sur 1 à 4 Mac selon la taille du lot (1 ou 2 pour une petite correction). Branche `tmp/…`, jamais le test global.
2. Un défaut trouvé se vérifie avec le seul test concerné (`inputs[seuls]`). Nommer chaque classe : « Muscu37Tests » seul ne lance rien et finit au vert avec un parcours (vu le 28/12) ; compter les « passed » de `logique.txt` avant de dire que la logique est verte. Une vue branchée (Santé, réseau) se teste elle-même avec une lecture remplacée, pas seulement son dessin ; jamais de `.task` ni `.onAppear` sur un `Group { if … }` : absent de l'écran, il ne part pas (2.18.0, « Compléter » invisible).
3. Corrections regroupées par cause, envoyées en une fois.
4. Une idée qui arrive quand le lot est prêt va dans la version suivante, sauf demande contraire de Yen.

Au « Build »
5. Un seul test global, sur un seul Mac gratuit (environ 30 min) ; à répartir seulement si sa durée redevient un problème. Pas de Mac payant.
6. Les parcours modifiés passent en premier.
7. Le test global va jusqu'au bout, puis tous les échecs sont corrigés ensemble.
8. Un test raté a droit à un 2e essai ; s'il passe, il est signalé « instable », jamais caché.
9. Seule la part ratée est relancée si la correction ne touche que les tests ; si l'appli change, test global refait.

Après chaque version
10. Donner attente, durée, nombre d'échecs et causes, comparés à la version d'avant.
11. Chaque échec évitable devient une règle ou un contrôle automatique.
12. Bilan après 3 versions : garder, changer ou retirer des règles ; reparler du Mac payant si l'attente dépasse 30 min par version.

Contrôle
13. Un second Claude (agent neuf, qui n'a pas suivi le travail) vérifie les règles 1 à 12 avant le test global et avant la publication, sur les vrais lancements GitHub et non sur un résumé. Écart = arrêt, correction, et Yen est prévenu. Son verdict figure dans le message de livraison.
Le second Claude sert : le dire à Yen à chaque fois, avec ses tokens et leur part du code + build de la version.

Moins de robot (validées le 2026-12-24)
14. Un parcours du robot par usage important (15 à 20) ; le reste devient un test de logique. Aucun parcours retiré sans test qui le remplace, et liste montrée à Yen avant.
15. Tests par image : l'écran est affiché seul et comparé à l'image validée (titre coupé, bouton caché).
16. Pendant le codage, table « fichier modifié → tests à lancer » : `python3 scripts/outils/tests_a_lancer.py` donne la liste pour `inputs[seuls]`. Un fichier = un sujet. Le test global reste complet au « Build ».
17. Un test signalé « instable » deux fois est réparé ou remplacé avant la version suivante.
18. Lots de 10 points au plus.
19. Taille des fichiers (appli et tests) : signalé à 350 lignes ; à 400, un relecteur propose le découpage (`python3 scripts/outils/decouper.py Fichier.swift`, consignes affichées, à suivre) ; envoi bloqué à 450.

Plusieurs agents (validées le 2026-12-24)
20. Lots indépendants seulement (fichiers différents), 3 agents au plus. Claude principal = chef d'orchestre : il répartit, relit, assemble, tranche ; un choix qui change l'appli va à Yen.
21. Chaque agent a sa copie du projet, sa branche `tmp/<lot>` et son propre Mac ; il lance ses tests quand il veut. Personne n'arrête ni n'attend le test d'un autre (un groupe par demande, rapports préfixés `<lot>--` dans la release « tests »). GitHub gratuit : 5 Mac en même temps au plus.
22. Après l'assemblage, un test commun, puis le second Claude (règle 13). Donner à Yen les tokens de chaque agent et le temps gagné.
23. Une demande ciblée qui ne lance aucun test échoue (écrire `Muscu37Tests/Classe`). Une image différente parce que GitHub a changé d'iPhone ou d'iOS : « IMAGE À REVOIR », non bloquant, références à refaire avec l'image jointe au rapport.
24. Une image par langue dès qu'une traduction est plus longue que l'anglais (contrôlé) : la classe ImagesTests est relancée dans cette langue.

Leçons du 24/12 (chacune a son contrôle)
- Base donnée aux agents sans l'avoir compilée : 4 imports perdus, 3 agents bloqués. Do instead: compilation verte sur un Mac AVANT de lancer des agents sur une base ; consignes dans `decouper.py`.
- Dernière petite correction envoyée au test global sans avoir été compilée : échec en 1 min, puis 30 min d'attente (26/12). Do instead: rien n'entre dans le test global sans une compilation ciblée réussie du même commit.
- IPA envoyé à Yen sans sa version dans le nom (2.16, signalé le 26/12). Do instead: copier `Muscu37.ipa` en `Muscu37 X.Y.Z.ipa` après `sha256sum -c`, envoyer cette copie.
- `inputs[seuls]=Muscu37Tests` sans classe : compile, ne lance rien, échoue (26/12). Do instead: écrire toutes les classes (`Muscu37Tests/Classe …`).
- Contrôle « tests » vert sans test complet (étape seule, demande vide). Do instead: à chaque changement de la chaîne, écrire la liste des façons d'être vert (Mac annulé, étape seule, demande vide ou mal écrite, contenu déjà testé, documents seuls) et vérifier chacune ; le second Claude la refait.
- Parcours retiré du test global avec des boutons que plus rien ne touchait. Do instead: `tests_a_lancer.py --verifier` refuse un bouton que seuls des parcours de nuit citent ; il voit une citation, pas le toucher : relire BoutonsTests.
- Titre coupé en français, invisible sur les images anglaises. Do instead: images dans chaque langue plus longue (règle 24) ; petit titre pour toute page de réglages.
- Une zone à toucher en `Button` avale le glissement de page (coach, 2.20). Do instead: `.onTapGesture` + trait de bouton, geste de page prioritaire, et un parcours qui glisse depuis le centre.
- Trois lots en parallèle ont rempli la release « tests » (1 000 fichiers, 31/12). Do instead: images d'un lot dans `images.tar` (livraison.yml) ; `mac.sh rapports` le déballe.
- Deux lots traduisent la même clé autrement : à la fusion, garder la DERNIÈRE ligne (c'est elle qui comptait) et comparer les valeurs à la version publiée (« day flame » devenu « flame days », 01/01).
- La maquette validée est ce qui est codé (02/01/2027) : des changements validés avaient disparu de la 2.20. Do instead: exporter chaque écran validé seul (image et mesures), donner ce fichier au codeur, comparer maquette et vraie image zone par zone, puis faire contrôler TOUS les écrans par un Claude neuf avant le « Build ».
- Un texte changé d'après une maquette a cassé un parcours du robot, vu seulement au test global (02/01). Do instead: à chaque texte changé, chercher l'ancien dans `Muscu37UITests` (`grep`), et lancer les parcours trouvés avant le « Build ».
- Une marge mesurée après le premier dessin ramenait le plein écran à l'étape 1 sur un petit iPhone. Do instead: lire la zone sûre dans un `GeometryReader`, pas dans un `@State`.
- Rapports GitHub accumulés sans limite. Do instead: tout ce que la chaîne enregistre a une durée de vie écrite dès le départ (3 jours pour les rapports de lots).

Adhésion Apple à 99 $ : en reparler après 3 versions.

Leçons des 11 lancements rouges de la 2.14 (6 = robot imprécis, 3 = vrai défaut de la mini-barre, 1 compilation, 1 langue)
- Toucher, faire défiler, écrire : jamais à la main dans un test. Do instead: fonctions communes (élément entier et au-dessus des boutons fixes et de la barre d'onglets, clavier ouvert, valeur relue après saisie). À écrire avec la règle 14.
- Même test rouge 3 fois de suite (créer un exercice, charge d'approche) : corrigé à l'aveugle. Do instead: après 2 échecs, regarder la vidéo ou la capture avant toute correction.
- Texte attendu en dur dans un test de logique : le Mac de test est en anglais. Do instead: comparer des nombres, ou `L("…")`.
- Expression trop complexe dans un `body` : la compilation abandonne (ce n'est pas la taille du fichier). Do instead: découper en fonctions ; la CI liste les pages à plus d'une seconde de compilation (`lents.txt`), à découper avant l'échec.
- Découpage de fichiers : déplacer sans réécrire, puis `python3 scripts/outils/verifier_deplacement.py` (mêmes lignes avant et après).
- Attente de 3 s trop courte sur un Mac lent. Do instead: 8 s au moins.
Suivi : chaque minute jusqu'à ce qu'un Mac soit alloué, puis toutes les 5 min ; écrire à Yen dès qu'un Mac est alloué ou qu'une demande est annulée.
État : règles 14 à 24 en place, 2e essai installé, 18 parcours du robot dans le test global et 33 la nuit. Reste : relance de la seule part ratée. Rapports de nuit : noter le résultat dans les 3 jours (effacés ensuite).

## User Directives (Highest Priority)
1. **[2026-12-20] Rappels à chaque livraison**
   Do instead: à chaque livraison (IPA envoyée), relire « À rappeler à Yen à chaque livraison » dans RAPPELS.md et lui rappeler chaque point non réglé ; ne plus proposer la roue dentée des réglages (abandonnée).
2. **[2026-12-19] Un seul envoi par lot ; bilan des tests à la prochaine évolution**
   Do instead: travailler en local, pousser une fois le lot prêt (ou pour des captures demandées) ; jamais pendant des tests en cours ; documents à jour AVANT le « Build ». Annulation automatique gardée. Au prochain lot : bilan (envois, tests annulés, minutes de Mac perdues).
3. **[2026-12-18] Le minimum de code, à chaque lot (« ponytail »)**
   Do instead: charger la compétence ponytail avant d'écrire une ligne ; réutiliser l'existant, supprimer avant d'ajouter, rien « pour plus tard ». Toute PR qui fait grossir le code dit pourquoi ; le message de livraison donne les lignes avant/après. Pas de plafond bloquant.
4. **[2026-12-18] Pas de « Build » sans documents à jour**
   Do instead: avant chaque fusion, mettre à jour ETAT.md, DESIGN.md (si l'interface change), ce napkin (leçons du lot) et RAPPELS.md ; la revue code-review-and-quality le vérifie.
5. **[2026-12-16] « Build » = autorisation complète**
   Do instead: push, PR, fusion « merge commit » titrée « chore: fusion de … » dès que les tests passent, publication automatique. Avant « Build » : branches + PR brouillon pour tester seulement. Branches jamais supprimées ; main jamais supprimée ni réécrite.
6. **[2026-12-17] Aucun prénom ni nom dans les titres de livraison**
   Do instead: commits Conventional Commits en français (auteur « Yen » / yen@users.noreply.github.com, refusé par le hook s'il apparaît dans le titre) ; idem PR, branches, versions.
7. **[2026-12-14] Rappels et « grill me »**
   Do instead: lire RAPPELS.md en début de session ; proposer « grill me » avant toute grosse fonctionnalité ; après chaque installation, demander comment se sont passées les erreurs ouvertes.
8. **[2026-12-17] Chiffres d'attente après chaque build**
   Do instead: tableau attente/durée par job (job « temps ») + total dans le message de livraison.
9. **[2026-12-14] Charges = conseils ; langue = celle du téléphone**
   Do instead: ne jamais changer une charge sans accord ; toute chaîne passe par Localizable.strings (Int → %lld, String → %@), `verifier_traductions.py --strict`.

## Images : à relire avant chaque modification ou aperçu d'image
1. **[2026-12-15] Ne jamais envoyer une image ou un aperçu sans l'avoir vérifié en zoom**
   Do instead: formes en anticrénelage (cairo) ; proportions d'origine gardées ; aperçu aux mesures de l'app ; zoom ×2 sur deux zones ; superposition chiffrée quand des images doivent s'aligner ; comparer avec la version précédente.
2. **[2026-12-17] Comparaison d'images : positionnement absolu**
   Do instead: dans une page de comparaison, placer les calques en `position:absolute` (le flex décalait la superposition et faussait le tracé de la flamme).
3. **[2026-12-16] Muscles : une zone par muscle, coloriage par watershed**
   Do instead: traits/gris (≤206) en zone interdite, jamais « pixel le plus proche » ; `scripts/muscles/check.py` (0 défaut) puis planche des 25 exercices zoomée. torsoFront = poitrine, abs = abdos.
4. **[2026-12-16] Animations : source unique spec.py**
   Do instead: `gen_swift.py` écrit AnimData.swift (jamais à la main) ; `check.py` avant tout commit. Pédalage : mode `pedal` (temps linéaire, AnimEngine.k).
5. **[2026-12-15] Rangs : images régénérées par script**
   Do instead: `python3 scripts/rangs/make_assets.py <sources>` (cadre commun) ; personnage dans un `.overlay` du cercle ; coupes franches, jamais de fondu.

## Execution & Validation
1. **[2026-12-20] Un bouton testé seulement « il existe » a laissé passer « Dossier des copies » qui n'ouvrait rien**
   Do instead: dans le parcours robot, toucher chaque nouveau bouton et vérifier son effet (écran, sélecteur, valeur changée), capture comprise ; avant d'ajouter un `.fileImporter`, `.sheet`, `.photosPicker`, `.confirmationDialog` ou `.alert`, chercher ceux déjà posés sur l'écran parent et ses ancêtres. Au robot : dans une liste, faire défiler avant de chercher un bouton du bas (il n'existe pas encore) ; un identifiant posé sur un bloc remplace ceux de ses enfants (chercher l'enfant par son texte). Pendant un audit, chercher aussi les écrans jamais ouverts (`grep -n "nom = true"` pour chaque `isPresented: $nom`) : PhotoViewer l'était (21/12).
2. **[2026-12-20] main exige la vérification « tests » : une PR de documents seule restait bloquée**
   Do instead: pas de filtre de chemins sur pull_request ; `deja-teste` reconnaît les PR « documents seulement » (comparées à main) et saute les tests en quelques secondes.
3. **[2026-12-19] Revue des captures du robot avant chaque « Build »**
   Do instead: télécharger toutes les captures (nommées par la CI depuis le 20/12 : `result-velo-01-aujourdhui.png`), planches de 3, comparer textes, chiffres et libellés d'un écran à l'autre (FR et EN) ; 9 incohérences trouvées ainsi le 19/12.
4. **[2026-12-19] Le vérificateur local ne voit pas l'isolement des acteurs**
   Do instead: une fonction de protocole/extension qui lit un réglage `@MainActor` (ex. `Sante.enabled`) doit être marquée `@MainActor` ; préférer les types de format explicites (`IntegerFormatStyle<Int>()`) dans les fonctions génériques.
5. **[2026-12-19] Tout nouvel écran a son parcours robot, avec captures**
   Do instead: ajouter un test UI (argument de lancement `-uitest` + réglage dédié, ex. `-velo`) qui ouvre l'écran, l'assert et prend des captures ; les vérifier en zoom avant le « Build ». Le vélo est resté 3 versions sans test : ses bugs ne sont apparus que sur l'iPhone.
6. **[2026-12-14] Pas de compilateur Swift ici : la CI compile**
   Do instead: robot jamais en parallèle (essai 22/12 : pas plus rapide, tests de toucher et de minuteur en échec) ; données de test du robot : dernière séance à plus de 7 jours → poser `pauseAsked` (sinon la feuille « Retour après une pause » cache tout) ; moteur logique nouveau (flamme, 22/12) : le porter en Python dans /tmp et rejouer chaque scénario de test et chaque donnée du robot avant l'envoi ; pas de `if let (a, b) = …` (écrire `if let r = …`), pas d'affectation dans un `body` (la sortir dans une fonction) ; après tout changement de signature, `grep -rn "nom(" Muscu37 Muscu37Tests Muscu37UITests` (tests compris : `warmup(region:minutes:)` oublié dans un test a cassé la CI le 19/12) ; `verifier_syntaxe.py` avant chaque envoi ; pas de longues chaînes filter/map avec 5 conditions et interpolation (« unable to type-check in reasonable time », 19/12) : boucles simples, mais il ne voit ni les types ni le placement des attributs (`@discardableResult` au-dessus d'un `static let` est passé, 18/12) ; relire les attributs à la main ; dans une fermeture d'un test, écrire `self.app` (refusé sinon, 21/12) ; avant d'appeler un type de l'app, vérifier son nom par grep (pas de compilateur local : `Recap` n'existait pas, c'était `RecapDimanche`) ; glisser une rangée : `coordinate.press(forDuration:thenDragTo:)` depuis un texte, pas `swipeLeft()` (qui a touché le rond) ; erreurs dans `tests.txt` du release `tests`.
7. **[2026-12-18] Données : un ancien build ne lit pas un nouveau fichier**
   Do instead: une valeur d'enum inconnue fait échouer tout `DataFile` et `load()` repart à vide puis `save()` écrase. Tout ajout de cas d'enum stocké = décodage tolérant + jamais d'écrasement d'un fichier illisible.
8. **[2026-12-15] Test UI en échec : lire les rapports avant de corriger**
   Do instead: tests.txt, plantages.txt, crash-*.txt, vidéo .mp4 et capture d'échec du release `tests` ; corriger une cause vue, jamais à l'aveugle.
9. **[2026-12-14] Deux CFBundleShortVersionString dans project.yml (app + widget)**
   Do instead: lire avec `grep -m1`, changer les deux.
10. **[2026-12-14] L'IPA doit contenir le widget signé**
   Do instead: après publication, télécharger par l'API REST, `sha256sum -c`, vérifier 2 `_CodeSignature/CodeResources`.

## Shell & Command Reliability
0. **[2026-12-21] Après un échec de tests : relance ciblée, puis un seul passage complet**
   Do instead: corriger, pousser, annuler aussitôt le lancement « Livraison » de la PR (`POST …/actions/runs/ID/cancel`), puis `POST …/workflows/livraison.yml/dispatches -f ref=BRANCHE -f 'inputs[seuls]=Muscu37UITests/Classe/testX …'` avec seulement les tests ratés (lus dans tests.txt). Contrôle « tests ciblés » : ne publie rien, ne compte pas pour la fusion. Une fois vert : relancer le lancement annulé (`…/runs/ID/rerun`) pour le passage complet. Surveiller toutes les ~2 min, pas 10. [2026-12-22] N'annuler qu'une fois le Mac démarré (étapes visibles dans la tâche « tests ») : une tâche annulée en file d'attente est relancée par relance.yml et annule la relance ciblée. S'il ne reste qu'un ou deux échecs dans des tests neufs, laisser simplement tourner le passage complet.
0. **[2026-12-21] Captures de référence pour une maquette sans gaspiller de Mac**
   Do instead: branche tmp/ partant de main (version déjà publiée, donc rien n'est publié), un seul test de captures, livraison.yml limité à ce test, puis Run workflow › etape = parcours (≈ 8 min).
1. **[2026-12-18] Sons générés par ElevenLabs (connecteur)**
   Do instead: `creative_list_voices` (languages fr) → `creative_generate_speech` (eleven_v4, generations_count 1, même flow_id) ; ~50-90 crédits par courte phrase ; télécharger le `preview_url` par curl (domaine elevenlabsusercontent.com autorisé) ; ffmpeg : couper les blancs, `loudnorm` −16 LUFS, vérifier chaque fichier (un clip court peut rester trop bas : corriger au volume + alimiter).
2. **[2026-12-14] GraphQL bloqué (`gh release download`, `gh pr` : 403)**
   Do instead: REST seulement : `gh api …/releases/tags/<tag>` puis `-H "Accept: application/octet-stream" …/releases/assets/<id>` ; PR prête : `POST …/pulls/N/ccr/ready_for_review` ; fusion : `PUT …/pulls/N/merge -f merge_method=merge`.
3. **[2026-12-15] Pas de Mac libre en 15 min ou panne réseau GitHub**
   Do instead: capacité GitHub, pas une erreur de code ; relance.yml relance seul (2 fois) ; sinon `POST …/actions/runs/<id>/rerun-failed-jobs`.
4. **[2026-12-18] Groupe de concurrence par branche**
   Do instead: `livraison-${{ github.event_name }}-${{ github.head_ref || github.ref }}` ; un groupe commun annulait les PR en parallèle.
5. **[2026-12-14] Dépôts tiers inaccessibles par `gh api`**
   Do instead: `git clone --depth 1` ou WebFetch du fichier brut ; inspecter avant toute installation, rien sans accord.

## Domain Behavior Guardrails
0. **[2026-12-26] `Store.init` ne doit jamais atteindre `Store.shared` (app qui plante à chaque ouverture, 2.16.0 et 2.16.1)**
   Do instead: ce qui traite les séances à l'ouverture est appelé par `Muscu37App.init`, après la création du Store ; `day.blocks(week)` sans date lit `Store.shared`. Tout nouvel état trouvé à l'ouverture a son parcours robot (`-oubliee`), car les tests de logique créent un `Store()` à part et ne voient pas ce défaut.
1. **[2026-12-23] Marques de séries : chaque `TimeMark` porte sa place `i` dans l'étape**
   Do instead: compter les séries par `CoachEngine.seriesFinies` / `faites` (jamais `at`, ni le nombre de marques) ; une série refaite remplace la marque de même `i`, une série sautée n'en laisse pas. Tout nouveau test qui crée des marques pour « reprendre » donne `i`.
1. **[2026-12-21] Maquettes : partir d'une vraie capture, pas de mémoire**
   Do instead: reconstituer l'écran à partir d'une capture du robot (mêmes éléments : ronds 3-7, « Muscles travaillés », « Puis »), le dessin de l'exercice produit par scripts/animations/render.py, et comparer côte à côte avant d'envoyer.
2. **[2026-12-20] Un geste sur une vue qui bouge avec le doigt se mesure dans le repère de l'écran**
   Do instead: `DragGesture(coordinateSpace: .global)` dès que la vue a un `.offset` lié au glissement ; sur un `Button`, `.highPriorityGesture` (en `.simultaneousGesture`, la mini-barre ne bougeait pas, 23/12) ; un test robot qui échoue « parfois » sur un geste est un bug à chercher, pas un test instable.
3. **[2026-12-20] Un seul `.fileImporter` / `.fileExporter` par écran**
   Do instead: SwiftUI ignore un second sélecteur dans la même hiérarchie (ex. dans une Section sous un parent qui en a déjà un) : réutiliser celui du parent avec un mode (`pickFolder`) et les types qui changent ; tester son ouverture au robot (bouton « Annuler »).
4. **[2026-12-19] Vélo = cœur et poumons, jamais des muscles**
   Do instead: `Anatomy.map["velo"]` reste vide ; `Anatomy.cardio(exs)` ajoute la pastille / la fiche `CardioCard` ; croquis `hi=["heart"]` (même tracé dans render.py et ExerciseAnim.swift, HEART=(0.6,-2.5), battement double coup à 1,2 Hz). Fiche : calques `cardio_base` + `cardio_coeur` (masque du cœur ; ne jamais réduire le cœur sous 1, sinon trou).
5. **[2026-12-19] Données du vélo : un seul bloc de champs, un seul calcul de minutes**
   Do instead: champs = `CardioFields` + protocole `CardioData` (Entry et ExRes) ; minutes comptées = `Series.minutes(e, in:)` (minutes notées, sinon prévues si pas trop vite). Ne jamais nommer une propriété `min` dans Entry/ExRes : elle masque `min()` (d'où `mins`).
6. **[2026-12-18] Cardio : durée rangée dans le bloc**
   Do instead: vélo tranquille = `reps` en minutes (20/40/60) ; fractionné = `sets` répétitions (`intervals`, 1 → 6). Tout passe par `P.minutes(b)` (pas, barre, « Cardio de la semaine ») ; ne pas recoder 20 min ailleurs.
7. **[2026-12-18] Cardio : une étape qui finit par un minuteur se valide à la fin du minuteur**
   Do instead: pas de page « Fait » ajoutée après les morceaux minutés ; `enter()` sans étape suivante appelle `complete()` (feuille de ressenti). Garder `isSegment` pour barre, « Ensuite » et bouton du bas.
8. **[2026-12-15] SideStore Nightly : installer par « + › Fichier », jamais URL**
   Do instead: garder le nom « SideStore » (iloader) ; Remote Pairing ; Device IP 10.7.0.1 ; extension gardée pour la Live Activity.
9. **[2026-12-14] Compte Apple gratuit : 10 identifiants d'app par 7 jours**
   Do instead: prévenir avant tout build qui ajoute une cible (widget, App Group).
10. **[2026-12-22] Flamme et XP**
   Do instead: flamme en jours glissants dans Serie.swift (`Series.compute` : positions des jours comptés, `plancher` après rattrapage ou dégel, décrochage jamais vérifié aujourd'hui) ; bonus et plafond d'XP restent par semaine calendaire ; table des niveaux `Rewards.cost` (C) ; 2 séances payées / 24 h ; tout recalculé depuis l'historique. L'import doit garder `fast`, `start`, `xpCap`, `order` (sinon flamme et XP changent après un aller-retour).
