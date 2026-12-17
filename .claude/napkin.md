# Napkin Runbook

## Curation Rules
- Re-prioritize on every read.
- Keep recurring, high-value notes only.
- Max 10 items per category.
- Each item includes date + "Do instead".
- No secrets, tokens or personal data: this repository is public.

## Images : à relire avant chaque modification ou aperçu d'image (Highest Priority)
1. **[2026-12-15] Ne jamais envoyer une image ou un aperçu sans l'avoir vérifié en zoom**
   Do instead, à chaque fois :
   - formes tracées (cercles, anneaux, courbes) en anticrénelage (cairo), jamais `ImageDraw.ellipse` brut ;
   - proportions d'origine gardées : jamais de `resize` vers une taille fixe qui déforme (les sources ne sont pas toutes en 2:3) ;
   - aperçu aux mêmes mesures que l'app (taille, marges, dégradés, décalages) ;
   - zoom ×2 sur au moins deux zones (contours, détourage, petit et grand personnage) avant d'envoyer ;
   - superposition chiffrée quand des images doivent s'aligner (pieds, tête, objets) ;
   - comparer avec la version précédente pour repérer une régression (couleurs, visage, accessoires, côté du bracelet).

## Suivi des erreurs entre deux versions (Highest Priority)
1. **[2026-12-15] Garder les rapports d'erreur non résolus et questionner Yen sur le test réel**
   Do instead: tenir dans RAPPELS.md la section « Erreurs ouvertes » (date, build, symptôme, rapport, hypothèse). À chaque nouvelle version installée, s'il restait une erreur ouverte au build précédent, demander à Yen comment ça s'est passé sur l'iPhone (question précise par erreur : quand, quel geste, à quelle fréquence) avant de chercher une correction. Rien à demander si le dernier build n'avait aucune erreur.
2. **[2026-12-15] Messages de commit au format Conventional Commits**
   Do instead: `feat(rangs): …`, `fix(progres): …`, `ci: …`, `test: …`, `docs: …`, `perf: …` ; description en français après le préfixe.

## Execution & Validation (Highest Priority)
1. **[2026-12-14] No local Swift compiler: CI is the compiler**
   Do instead: push to main, then read `out/tests.txt` from the `tests` release for `error:` lines before touching anything else.
2. **[2026-12-14] project.yml holds two CFBundleShortVersionString (app + widget extension)**
   Do instead: read the version with `grep -m1`; bump both values together.
3. **[2026-12-14] The candidate IPA must contain the signed widget extension**
   Do instead: after `candidat`, download the IPA via the REST asset API and check `PlugIns/MuscuWidgets.appex/_CodeSignature` exists.

4. **[2026-12-15] Test UI en échec ou app qui se ferme : lire les rapports avant de corriger**
   Do instead: télécharger du release `tests` : tests.txt, plantages.txt, crash-*.txt (rapports .ips du simulateur) et la vidéo .mp4 (planche horodatée ffmpeg). Corriger seulement une cause vue dans ces rapports, jamais à l'aveugle. Les tests tournent en Debug : les temps mesurés sont plus lents que sur l'iPhone (Release).

5. **[2026-12-15] Jamais de LazyVGrid dans une List (iOS 26)**
   Do instead: Grid ou rangées de HStack. Le calendrier de Progrès (LazyVGrid dans une List) faisait planter l'app sous le SDK iOS 26 : boucle `UICollectionView _updateVisibleCellsNow` puis assertion (rapport crash-*.txt).

6. **[2026-12-15] Fluidité des Rangs : mesure non bloquante sur le simulateur GitHub (pas de GPU, Release ≈ Debug)**
   Do instead: lire les lignes MESURE (ouverture, p95, max, slow) à chaque build et les comparer au build précédent ; le jugement final se fait sur l'iPhone de Yen. Repères 15/12 en Release : ouverture 4,4 s, p95 18 ms, max 410 ms.

7. **[2026-12-16] Une zone surlignée par muscle, jamais partagée**
   Do instead: « torsoFront » = poitrine (haut du buste), « abs » = abdos (bas du buste). Le crunch et les relevés de jambes affichaient la poitrine parce que les deux muscles partageaient torsoFront. Vérifier la planche `render.py` des exercices touchés avant d'envoyer.

8. **[2026-12-16] Pas de gestes imbriqués (onTapGesture parent + enfant) : deux vrais boutons séparés**
   Do instead: la photo et la pastille du niveau étaient un onTapGesture dans un autre ; le robot de test touchait la photo et partait sur les Rangs (vu sur la capture 06-profil + journal complet). Photo = Button, pastille = Button posé en overlay. Une hypothèse non vérifiée (« feuille présentée trop tôt ») m'a coûté une compilation : lire la capture d'échec AVANT de corriger.

## Shell & Command Reliability
1. **[2026-12-15] macos-26 runners: queues of 15 min then « not acquired by Runner » (3 fois le 15/12) → passé sur macos-15 + Xcode 26 choisi par xcode-select**
   Previous: **[2026-12-14] macOS runners can stay queued 15 min then fail ("not acquired by Runner")**
   Do instead: `gh run rerun <id> --failed`; this is GitHub capacity, not a code error.
2. **[2026-12-14] GitHub GraphQL is blocked in this session (`gh release download` fails with 403)**
   Do instead: use REST: `gh api repos/GiantPopey/muscu37/releases/tags/<tag>` then `gh api -H "Accept: application/octet-stream" .../releases/assets/<id>`.
3. **[2026-12-14] Third-party repos are not reachable through `gh api`**
   Do instead: `git clone --depth 1` the public repo, or WebFetch the raw file.

## Domain Behavior Guardrails
1. **[2026-12-14] Free Apple ID sideloading (Sideloadly) drops the HealthKit entitlement**
   Do instead: surface the HealthKit error reason in the UI (check the "entitlement" text before code 4, both look like "denied"); confirmed 2026-12-14: app never appears in Santé › Sources. Use the Raccourcis route or the paid developer account.
2. **[2026-12-14] Free Apple ID: the widget extension uses a second App ID (limit 10 per 7 days)**
   Do instead: warn the user before installing builds that add new targets.

## User Directives
1. **[2026-12-14] Never build or push without the user's explicit "Build"**
   Do instead: commit locally only and wait.
2. **[2026-12-14] Load changes are advice, never automatic**
   Do instead: always ask before changing a load; the user can still enter other values afterwards.
3. **[2026-12-14] App language follows the phone's language**
   Do instead: every string (dates, relances, notifications) goes through the FR/EN string catalog; never hard-code a locale.
4. **[2026-12-14] Design canvases keep only retained screens**
   Do instead: make a new canvas version rather than piling up rejected options.

- Coloriage des muscles : remplir chaque zone par watershed avec les traits/gris (<=206) comme zone interdite, jamais par « pixel le plus proche » (débordait sur les zones voisines). Toujours lancer scripts/muscles/check.py (0 défaut attendu) et regarder la planche des 25 exercices zoomée avant de livrer. Tibial antérieur ≠ mollets ; tenseur du fascia lata ≠ adducteurs.
5. **[2026-12-14] Rappels à Yen**
   Do instead: au début de chaque session, lire RAPPELS.md et rappeler les points qui tombent à ce moment-là ; avant toute grosse fonctionnalité, proposer « grill me » ; ajouter dans RAPPELS.md tout nouveau point à lui rappeler et cocher ce qui est fait.
- iloader ne repère les apps que par leur nom affiché exact (CFBundleDisplayName == "SideStore") pour y placer le fichier de jumelage. Renommer SideStore HK casse cette détection : passer par « Exporter » puis « Select File » dans SideStore, ou garder le nom "SideStore" dans un prochain build.
- SideStore Nightly cd260851 + iOS 26.5 + LocalDevVPN 1.1.5 (AltStore PAL) : (1) iloader place un fichier double Lockdown + Remote Pairing → choisir le protocole dans Settings › Pairing File Management (appui long sur la carte › Set as Preferred) ; (2) Lockdown échoue (Broken pipe, bug connu #1720) → Remote Pairing ; (3) SideStore ne détecte pas le tunnel (N/A) → Connection Config › Device IP = 10.7.0.1 ; (4) connexion Apple : On-Device Anisette coupé + serveur mac-ani.jkcoxson.com + Fetch › Save as Overrides + Reset adi.pb.
- Installer une IPA dans SideStore Nightly : toujours « + › Fichier », jamais « + › URL » (bug : en URL l'identifiant attendu = nom du fichier). Muscu 3/7 : garder l'extension (Register App ID for Each Extension) pour la Live Activity. Santé confirmé le 15/12/2026.
- Page Rangs : pas de TimelineView sur tout le chemin, pas de flou ni d'ombre animés en direct (images floutées préparées : rangN_near/_hint/_shadow, marge 64 px autour des 512 px). Test RangsPerformanceTests : sonde d'images dans l'app (frame-probe), lignes « MESURE » dans out/tests.txt.
- Décompte de repos : un seul fichier son (5 bips à 1 s + fin) programmé avec play(atTime:), jamais un bip par seconde (activation de session audio = retard variable).
- Muscles combinés : masques par groupe (mg_h_*, mg_f_*) + planche face/dos (anat_fb_*), teinte SwiftUI (template). Générés par /home/claude/muscles/masks_fb.py.
- Compilation de l'app sur macos-26 (Xcode 26, SDK iOS 26) : barre d'onglets Liquid Glass flottante automatique ; `liquidGlass()` (Theme.swift) pour le mini-coach, repli sur matériau avant iOS 26. Ne pas ajouter UIDesignRequiresCompatibility.
- [2026-12-16] Séance ouverte = 6 h max depuis son début (Draft.startedAt/isOpen), pas « le même jour » ; rappels à 4 h, 5 h, 5 h 45 puis enregistrée et fermée (closeStaleDrafts, vérifié chaque minute et au retour dans l'app). Une seule séance à la fois : launchCoach demande « L'enregistrer / L'effacer ». (Avant : 24 h.) Rattrapage déclaré : 20 XP par étape, sans bonus parfait ni record, temps d'absence ≥ moitié du prévu ; plafond 2 séances récompensées / 24 h (Rewards.maxPaidPer24h).
- [2026-12-15] Rangs : badges immobiles ; un toucher (onTapGesture seulement, pour ne pas bloquer le défilement) joue rangN → _mid1 → _mid2 → _pose en coupes franches (~85 ms, jamais de fondu : bras fantômes), pose tenue 2,2 s, retour. Rangs 1-3 : effet seul. Do instead : régénérer les images avec `python3 scripts/rangs/make_assets.py <sources>` (cadre commun par rang = images alignées), jamais à la main. Personnages hauts : hauteur 1,6 × le médaillon (bébé 1,18), pieds à 0,41 × size sous le centre. Le personnage va dans un `.overlay` du cercle, jamais dans le même ZStack (le ZStack grossissait les anneaux jusqu'à 300 pt, vu sur la vidéo de CI). Pas d'animation `repeatForever` en test UI (Store.isUITest) : XCTest attend que l'app soit au repos. Pas de `.drawingGroup()` sur la page entière (texture géante : 18 s de gel à l'ouverture sur le simulateur sans GPU). Pour diagnostiquer un test UI lent : regarder la vidéo .mp4 du release `tests` avec un horodatage (ffmpeg drawtext).
- Rappel SideStore : Renouvellement.swift lit ExpirationDate dans embedded.mobileprovision et programme 3 notifications (48 h, 24 h, 3 h avant). Courbe XP (2.8.0) : seuils de rang calés sur 1000 XP/semaine (Rewards.rankXP), Titan à 156 000 XP (3 ans), niveau 100 à 205 523 XP.
- Animations d'exercices : source unique scripts/animations/spec.py → `python3 gen_swift.py` écrit Muscu37/AnimData.swift (ne pas éditer à la main). `python3 check.py` (longueurs, sol, appuis fixes, genou/coude, fluidité, rails) avant tout commit ; AnimTests rejoue les mêmes contrôles en Swift. Rail = trajet droit imposé par une machine (cinématique inverse), sinon arcs naturels et départs/arrêts progressifs.
- Erreur évitée : une réécriture d'Anatomy.swift avait supprimé ExerciseAnimation/MuscleSheet encore utilisés par le coach. Après toute grosse suppression, chercher les symboles encore référencés (script de symboles non définis).
- Échauffement : libre (un minuteur + conseils P.warmupTips), une fois par partie du corps (P.region : « haut »/« bas », abdos seuls = rien) ; Draft.warmed garde les parties faites. Plus de séries d'approche imposées.
- Lancer le coach : kgReady() refuse si une charge manque (sauf Store.bodyweight) → vibration d'erreur, champ entouré de rouge, défilement jusqu'au champ.

- **Sans compilateur ici** : `python3 scripts/outils/verifier_syntaxe.py` (tree-sitter) avant chaque envoi. Pièges Swift vus : une variable locale qui porte le nom d'une propriété (`let store = store`) masque la propriété dans TOUT le bloc, même avant sa déclaration (erreur) ; ne jamais redéclarer une variable du même bloc (`let dd = dd`) ; dans `Task {}` capturer une copie `let` des `var`.
- Le contrôle tree-sitter ne voit pas les types : `Character(x ?? "?")` et `Character(Character)` sont ambigus pour le compilateur → écrire le type (`Unicode.Scalar(UInt8(63))`, `Character("x")`).
- fast-check 5 : `fc.assert` et `fc.sample` renvoient une promesse → les attendre (`await`), sinon les « ok » s'affichent avant l'échec.
- Brouillon → prêt à fusionner : `gh api -X POST repos/GiantPopey/muscu37/pulls/N/ccr/ready_for_review` (GraphQL bloqué).
- Un test de sécurité se valide en le faisant échouer exprès (protection retirée le temps d'un essai) : le premier test navigateur ne voyait pas une injection qui ne s'exécutait pas.
- Rangs : rang 10 = niveau 80 (≈ 63 000 XP) ; `-rangs-debloques` charge 220 séances fictives pour mesurer la page tout débloquée.
