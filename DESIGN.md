# DESIGN.md · Muscu 3/7

Règles de design de l'app, à respecter pour tout nouvel écran (format inspiré d'Awesome DESIGN.md).
Maquettes de référence : « Muscu 3/7 – Maquettes retenues v2 » (seuls les écrans validés y figurent).

## La maquette validée est ce qui est codé (2.21, demandé le 02/01/2027)
- Chaque écran validé est comparé à la vraie image, zone par zone, avant le « Build » ; tout écart restant est dit, même petit.
- Barre du bas : `BarreOnglets`, pilule blanche opaque de 62 pt à 22 pt du bas (8 sur un iPhone SE), icônes au trait, onglet ouvert en rouge sur gris ; sur les trois pages d'onglet seulement, absente des pages ouvertes ensuite.
- Icônes dans un rond : poids medium, jamais bold. Croix de fermeture : 14 pt. Choix côte à côte : `Segments` (38 pt).
- Pause du coach : `RondPause` rouge de 94 pt (réduit sur SE), sans texte. Zone : du haut jusqu'aux ronds 3 à 7 en série, tout le milieu ailleurs ; les bords de 56 pt changent de page ; glisser marche partout.
- Rangs : route de la planche 74, un médaillon tous les 160 pt, aucune carte. Disque du haut = `Récompenses` (Disques, Barres).
- Plein écran : Muscles et Modifier à la hauteur du nom et de la charge du premier exercice ; ronds de 25 pt en 3/7.
- Voix du coach : une phrase finit au moins 1 s avant le son suivant ; toute action la coupe ; trop longue, elle n'est pas dite. Le compte passe toujours avant.
- Muscles en phrase : « Pectoraux, trapèzes, biceps » (`Anatomy.phrase`).

## Pages (2.20) : ces règles priment sur les parties plus anciennes de ce fichier
- Un seul fond clair (`T.bg`) partout, cartes blanches à coins de 24 pt, marges de 20 pt. Pas de capitales espacées : petits titres en `.sectionLabel()`.
- Une seule action rouge par écran : la prochaine attendue (ex. « Séance suivante », « Reprendre la série »). Noir : terminer sans urgence. Gris ou blanc : le reste. « Refaire » garde toujours son icône.
- Briques communes dans `Composants.swift` : `RondEtat` (vert, jaune, gris, numéro), `Etiquette`, `BoutonBlanc`, `.croix {}`, `.retourGlisse()`.
- Navigation : Progrès = calendrier puis six lignes qui ouvrent chacune leur page ; Profil (photo) = une seule liste de huit lignes, sans page « Réglages » ; « Mes disques » par le rond en haut de Rangs, même vide.
- Retour : glisser de gauche à droite, n'importe où, sauf coach, guide, recadrage, étape suivante et ressenti. Un formulaire modifié demande avant de perdre.
- Coach : glisser à gauche ou à droite change de page depuis partout, sans jamais mettre en pause ; toucher le bonhomme, le nom ou le grand chiffre met en pause (rond rouge centré, pas de mot « En pause »). Le grand chiffre dit ce qui reste, comme la voix. Le décompte de départ montre le geste. Chrono d'échauffement, de repos et de vélo : toucher = pause. « Machine prise » arrête le décompte.
- Flamme : jamais de halo ni de tache derrière. Muscles : toujours les images de l'app (`MuscleBoard`).
- Explications longues derrière un « i » ou une page (« Comment ça marche »).

## Ambiance
Claire, énergique, sportive (esprit Nike Training / App Store). Un seul accent : framboise. Beaucoup de blanc, de grands titres condensés, des cartes arrondies.

## Couleurs
| Rôle | Valeur |
|---|---|
| Accent (boutons principaux, anneaux, chiffres clés) | `#D7193F` framboise |
| Accent doux (fonds de pastilles) | `#FBE3E8` |
| Accent foncé | `#A3112F` |
| Fond | `#F4F4F2` |
| Cartes | `#FFFFFF` |
| Texte | `#0B0B0C` ; secondaire `#5C5C60` |
| Séparateurs | `#EDEDE9` |
| Réussi / en partie / non fait | `#1E8E4A` / `#8A5A00` / `#5C5C60` |
| Muscle principal / de soutien | `#D7193F` / `#F59AAE` |

## Typographie
- Titres d'écran et chiffres : système, poids heavy, largeur condensée (`T.display`), souvent en MAJUSCULES.
- Étiquettes de section : caption, heavy, MAJUSCULES, interlettrage 1.2, gris secondaire.
- Chiffres qui bougent (minuteurs, charges) : chiffres à chasse fixe.

## Composants
- Cartes : coins 24 pt continus, fond blanc, pas d'ombre (sauf éléments flottants).
- Bouton principal : capsule framboise pleine, texte blanc ; un seul par écran.
- Bouton secondaire : capsule claire, texte encre.
- Barre du bas : Aujourd'hui, Rangs, Progrès (voir 2.21).
- Avatar : anneau d'XP aux couleurs du rang + pastille du niveau ; silhouette grise sans photo.
- Série : badge blanc en haut à droite de la photo (onglets Aujourd'hui, Progrès, Rangs), flamme + nombre de semaines ; un toucher ouvre la feuille de série. Pas de grande carte dans les en-têtes.
- Flamme : forme ondulée unique (référence validée) ; en grand, 38 dessins en boucle à 12 par seconde (`flamme.bin`), immobile dans le petit badge ; 18 paliers ; états halo (contour doré + rayons), faible, glace (glaçon réaliste), braise, éteinte (flamme grise immobile). Immobile sous « Réduire les animations » et sous le coach.
- En-têtes : titre et ligne de date sur une seule ligne (réduction de taille plutôt que retour à la ligne).
- Éléments flottants : mini-barre du coach (matériau translucide, coins 20 pt) et bulle du mémo (cercle framboise 56 pt).
- Coach : anneau de minuteur façon Horloge ; décompte des 5 dernières secondes en framboise. Échauffement : chrono seul qui monte (sans anneau), « conseillé : 5 à 10 min » sous le chiffre, aucun signal, pas de « +15 s », grand bouton « Fait ». Mini-barre en repos : titre du repos, puis « Ensuite : … ». Vélo : cardio, pas de muscles ; pastille « Cœur et poumons », fiche CardioCard (dessin plat cœur et poumons, deux calques `cardio_base` et `cardio_coeur` : battement ≈ 72/min, respiration 4 s, 6 %), image générée par Z-Image Turbo (Hugging Face) puis détourée, petit cœur framboise sur la poitrine du croquis. Étape sur Aujourd'hui : sous le titre, une ligne framboise des muscles principaux (point + « · ») qui ouvre la planche de l'étape. Fin d'étape avec record battu : titre « Nouveau record ! », détail « exercice · charge · +XP », jackpot. Fin du vélo : ressenti d'abord, chiffres repliés derrière « Ajouter mes chiffres (facultatif) ».
- Fin d'étape (2.15) : une carte par exercice, résultat déjà rempli (« Corriger » l'ouvre), cinq ressentis sur une ligne ; la dernière réponse ouvre la suite. « Passer » pour ne pas répondre ; « Continuer » seulement pour le vélo, une étape vide, ou après « Corriger » (l'avance automatique s'arrête).
- Étape suivante (2.15) : même feuille ; exercices animés dans l'ordre, « 1 · En premier » (contour framboise) puis « 2 · Ensuite » (encre) ; « J'y suis, démarrer » ; « Machine prise ? » propose les autres étapes.
- Charge en séance (2.15) : capsule « − poids + » (coach et étape suivante), un cran = 2,5 kg (5 kg pour les grosses machines) ; toucher le poids ouvre le clavier sur place. « − + » aussi en plein écran, pas dans la liste.
- Réglages (2.15) : six lignes, pastille rose (`T.accentSoft`) et ce qu'on y trouve sous le nom ; explications derrière un petit « i », jamais de long texte affiché.
- Vélo : deux entrées dans la bibliothèque (« Vélo tranquille », « Vélo fractionné ») ; le type ne change pas dans l'éditeur (retirer et ajouter l'autre). Menu « Cardio » : Durée ou Répétitions (avec la durée totale), puis Semaines (3 lignes).
- Séries automatiques (3/7) : interrupteur « Auto » dans l'en-tête du coach (à côté de « Fin »), barre des répétitions + « Encore n » puis « Dernière ! » (même compte que la voix) sous les ronds 3-7, « Je n'y arrive plus » et « +5 s » en capsules, « Série finie » en contour rouge ; pause = grande icône rouge sur l'animation ; décompte 3 s en grand chiffre rouge « Pose ton téléphone » ; étalonnage = encadré rouge avec « Démarrer » (plein) et « Passer (auto 4 s) » (gris). Réglages › Échauffement et séance : « Réinitialiser le tempo appris » en rouge sous « Tempo », alerte de confirmation (Réinitialiser / Annuler).
- Records du vélo : même bandeau « Nouveau record ! », détail « Vélo · 312 kcal » ou « Vélo · 9 km ».
- Sauvegarde automatique (Profil, sous « Mes données ») : ligne « Dossier des copies » (nom du dossier en gris à droite) et lien « Restaurer une sauvegarde » ; liste des copies par date complète, confirmation rouge « Restaurer » avant de remplacer. Aucun message après une copie (silencieuse). La note de « Mes données » renvoie vers la sauvegarde automatique.
- Récap du dimanche : notification « Ta semaine » à 19 h, une ligne « 3/4 séances · 40 min de cardio · série de 5 semaines · 1 record », parties vides omises ; interrupteur dans la section « Chaque semaine » de Réglages › Motivation.

## Illustrations
- Animations d'exercice : bonhomme noir façon sticker (contour blanc), muscle travaillé en framboise, poids gris, boucle sans son, rythme 2 s / 1 s.
- Planches anatomiques : illustrations sous licence (homme, femme), portions coloriées sans déborder des traits.
- Vélo (cardio), page du coach : une seule page par morceau minuté ; l'animation (118 pt) est au centre de l'anneau de 290 pt, au-dessus du chrono (56 pt) ; pas de page finale « Fait ». Minute forte du fractionné : tout le fond en framboise, titre, « Ensuite », libellé d'étape, durée, anneau et barre en blanc ; l'intérieur de l'anneau devient un disque blanc (marge 12 pt) pour garder chrono et cuisse rouge lisibles ; boutons inchangés. Minute facile : fond clair habituel, titre et anneau à l'encre. Fin d'étape : calories et résistance dans une carte blanche, une ligne par valeur avec la même case que les charges (fond T.bg, rayon 8, 58 pt, chiffre en gras, unité « kcal » / « niv. » à droite) ; dernière valeur en gris dans la case ; ressenti décrit au souffle.
- Fêtes : exercice validé = bandeau + tic + vibration légère ; étape terminée = bandeau + confettis + jackpot (toujours, la raison « pas d'XP » reste en gris) ; séance terminée = voir « Récompenses (2.17) ».
- Champs du vélo (`CardioFields`, partout : fin d'étape, vélo coché à la main, édition d'une séance) : durée (si demandée), calories, résistance (forte/facile), distance ; même case que les charges. Progrès : sélecteur segmenté Calories / Résistance / Durée / Distance au-dessus de la courbe du vélo.
- Voix du vélo tranquille : voix ElevenLabs « Koraly » (modèle eleven_v4, ton encourageant), fichiers `Sons/voix-N.mp3` (45, 30, 20, 15, 10, 5) et `voix-N-fin.mp3` (5, 10, 15, suivis de « Dernier effort ! »), coupés au ras de la voix, à −16 LUFS, mono 96 kb/s. Anglais : même voix, fichiers `voix-en-N(-fin).mp3`.
- Vélo (cardio) : pédalage circulaire, cuisse proche en framboise, jambe éloignée en gris et sa cuisse en framboise terne (`#9E3A4C`) pour la profondeur.
- Rangs : personnages façon JoJo, poses de culturisme du bébé à Mr. Olympia, trophée aux 3 derniers rangs ; immobiles, un toucher joue la pose (coupes franches, jamais de fondu).
- Route des rangs (2.19, planche 63) : le rouge et le pion « Toi » avancent sur la partie visible entre deux cercles ; le pion s'arrête 12 pt avant le prochain cercle et n'y entre que rang gagné (il en ressort de l'autre côté).

## Vocabulaire
« Étape » (pas « bloc »), « Force » (pas « lourd »), « Superset », « 3/7 », « Classique ». Tutoiement, phrases courtes.

## Mouvement et son
Animations courtes et douces ; rien ne tourne hors de l'écran. Sons désactivables séparément (minuteur, récompenses). La musique baisse mais ne s'arrête pas.

## Contrôle avant livraison (iOS)
Repris d'Anti-UI Slop (Uizze, MIT/Apache-2.0), points utiles pour une app SwiftUI :
- **États** : chaque écran qui affiche des données prévoit chargement, vide, erreur, succès et, si besoin, permission refusée (Santé, notifications) et hors ligne. Ne jamais indiquer un état par la couleur seule.
- **Une seule couleur d'accent** (framboise #D7193F) ; arrondis pris dans une seule échelle ; pas d'emoji dans l'interface ; pas de dégradé sans raison de marque ; un seul libellé par action ; aucun bouton inerte.
- **Accessibilité** : texte agrandi (Dynamic Type) sans coupure, Réduire les animations respecté avec une version sans animation aussi utilisable, zones tactiles d'au moins 44 pt, libellés VoiceOver.
- **Natif d'abord** : pile de navigation, feuilles, menus et alertes système ; geste de retour par balayage et zones sûres préservés ; clavier pris en compte.
- **Textes longs** : noms d'exercices, e-mails et valeurs longues restent lisibles sur le plus petit iPhone.
- **Vérification** : je regarde moi-même le rendu (captures du parcours de test, planches zoomées) avant de livrer ; un problème non résolu est signalé, jamais présenté comme réussi.

## Retirer / ajouter un exercice (2.12)
- Même question partout que l'ajout d'étape : « Pour la séance d'aujourd'hui seulement » / « Dans le programme » (confirmationDialog).
- Au programme : glisser une rangée vers la gauche → « Tempo » gris (exercice 3/7 déjà mesuré) et « Retirer » framboise, voir « Lignes glissées (2.17) ».
- Étape changée pour aujourd'hui : pastille « Modifiée aujourd'hui » (framboise sur rose) à côté du titre ; la toucher → « Remettre l'étape comme au programme ? ». Dans Modifier : exercice barré gris + ↺.
- Tempo d'un exercice : Réinitialiser › « Tempo d'un exercice » (liste, s/rép. à droite) ; feuille Résultat : « Tempo appris : x s/rép. · Réinitialiser » sous le sous-titre.
- Exporter / Réinitialiser : « Séances, charges et XP » avec « Tempo appris compris » en dessous ; ligne « Réglages » (engrenage) « Sons, relances, séries auto… ».

## Règles de progression validées le 22/12 (codées en 2.13)
Marqueurs : ✚ nouveau, ✎ modifié. « Flamme » remplace « série » dans tout le texte de l'app.

### Séance valide
- Au moins la moitié des étapes prévues faites ; une étape « trop rapide » (moins de la moitié du temps prévu, ou cochée sans coach) ne compte pas.
- Cardio : compte pour valider une séance à partir du rang Régulier ; ✎ ce moment est calculé avec les achats retirés.
- ✚ Fin de séance : dire quand une étape était trop rapide ou quand la séance ne compte pas pour la flamme.

### XP et niveaux
- 20 XP par étape faite, +20 si parfaite, +30 par record ; au plus 8 étapes payées par séance, 2 séances payées sur 24 h glissantes.
- Bonus du lundi au dimanche : +100 XP à 3 séances valides, +250 XP à 4 ; plafond 1 000 XP par semaine, bonus compris.
- ✎ Table des niveaux (variante C) : niveau 1 = 300 XP, puis chaque niveau demande plus que le précédent et l'écart grandit (≈ +10 au début, +88 à la fin) ; XP du niveau n = 300 + 10·(n−1) + c·(n−1)(n−2)/2, c ≈ 0,795, total 208 000 XP au bout du niveau 100.
- Rangs : mêmes plages de niveaux qu'aujourd'hui (Recrue 1-3 … Titan 80-100) ; ils arrivent donc plus tôt (Champion ≈ 26 semaines au plafond au lieu d'un an).
- ✎ Les XP affichés repartent de 0 à chaque niveau.
- ✎ Une seule réserve d'XP (progression et achats) ; ✚ un achat est refusé s'il ferait baisser le niveau. Achats passés gardés tels quels.

### Flamme (7 jours glissants)
- ✎ Allumée tant que les 7 derniers jours comptés ont au moins 2 séances valides ; ✚ au plus 1 séance par jour compte. Compteur en jours.
- ✎ Jours comptés : les jours d'absence et d'une semaine de décharge acceptée sont retirés (pause). ✚ Une absence peut commencer au plus 2 jours dans le passé.
- ✎ Rattrapage : sous 2 séances, la flamme passe « en danger » 2 jours ; une séance la sauve et ne compte que pour la période ratée ; il faut ensuite 2 nouvelles séances dans les 7 jours (D3). Rattrapage gratuit au plus une fois tous les 14 jours (D2).
- ✎ Glaçon : utilisé quand le rattrapage échoue ou n'est pas disponible ; protège 5 jours ; un seul par arrêt (D1) ; prix 300 XP ; +1 toutes les 2 semaines calendaires à 3 séances ou plus ; 2 au plus.
- Jours glacés ou en pause : la flamme tient sans grandir. Allumée ou en danger : +1 jour.
- Flamme dorée la semaine qui suit une semaine à 4 séances.
- ✎ Décharge proposée tous les 84 jours de flamme ; elle protège ses 7 jours.
- ✎ Seuils en jours : couleurs de la flamme (palier tous les 21 jours, légendaire à 364), barres (Framboise 28 jours, Volcan 182), récap du dimanche.
- ✚ Échéance toujours affichée (« Garde ta flamme : une séance d'ici jeudi »), en rouge la veille quand aucun filet ne reste ; notifications la veille et le jour J.
- ✎ Tout est recalculé sur l'historique (flamme actuelle comprise).

### Écran de la flamme
- De haut en bas (2.16) : carte de la flamme (« 31 jours sans lâcher », prochain changement avec sa date, échéance en framboise, taille d'avant / « Tu es ici » / prochaine), carte du glaçon, calendrier, bonus de la semaine, règles.
- Glaçon : carte blanche, seul l'objet est en relief ; capsule encre « 300 XP » si l'achat est possible, sinon barre bleue des XP du rang ; un rayon passe sur le glaçon, jamais sur le bouton.
- Calendrier : 4 semaines datées, semaine en cours en rose, aujourd'hui cerclé ; légende seulement pour ce qui est présent (glaçon, pause, rattrapage).
- Animations : allumée, elle danse et lâche des étincelles ; en danger, flamme pâlie deux fois plus lente et badge qui clignote ; glacée, bloc et flamme fixes, flocons gros et petits qui tombent ; tout s'arrête avec « Réduire les animations ».
- Moteur (Serie.swift) : jours comptés = jours sans pause ; décrochage vérifié en fin de journée (jamais aujourd'hui) ; après un rattrapage ou un dégel, les séances d'avant ne comptent plus et 7 jours de grâce laissent le temps de faire 2 séances.

### Sauvegardes
- ✚ L'export « Séances, charges et XP » emporte aussi les glaçons achetés, les décharges et la remontée des charges ; import sans doublon ; anciens exports lisibles ; test aller-retour (même flamme, mêmes XP).

## Séance (2.14)
- Un côté à la fois : pastille pleine « GAUCHE » (framboise) ou « DROITE » (bleu 2F6FDB) à côté du nombre de répétitions ; compte et barre de la même couleur. Changement de côté : grand « 2 » bleu, pastille, « Change de jambe », toucher pour partir. Toujours la gauche d'abord.
- En-tête du coach : « Étape 1 ⏱ 0:04 », dessous « 1/8 séries » (finies sur le total de l'étape, jamais les repos). Barre : noir = fini, rouge = en cours, clair = à faire ou sauté. Repos : « Ensuite : exercice », dessous la charge en framboise puis la série.
- Un bouton dit son résultat : « Retirer du programme », « Continuer la séance », « L'abandonner (restaurable 24 h) ». Un seul mot par résultat : Réussi, En partie, Non fait. Rien n'est enregistré ni effacé sans question s'il reste quelque chose à perdre.
- Feuille avec une liste et des boutons (« Tu as continué sans l'appli ? ») : boutons fixes en bas, jamais au bout de la liste ; une valeur modifiable a sa case grise.
- « Fin » : menu à deux choix (étape ou séance), toucher à côté pour continuer ; la question « Enregistrer l'étape N ? » n'apparaît que s'il y a au moins une série finie. Résultat par exercice : aucune série finie = Non fait, au moins une = En partie, toutes = Réussi ; jamais la série en cours.
- Cartes à un bouton : titre toujours entier (« Séance en cours »), quitte à rétrécir ; vérifier la capture, un test ne voit pas un « … ».
- Échauffement d'une étape de Force : deux conseils généraux + une ligne par exercice, de plus en plus lourd (10 rép. à 40 %, 6 à 60 %, 3 à 80 %).

## Aujourd'hui (2.16)
- Carte : nom de la séance (SF Pro, 34 pt), une ligne grise (« 81 min · Force 4×8 », « 42 min · 3 sur 6 », « Terminée en 81 min »), un seul bouton (« Démarrer », « Reprendre », « Étape 3 », « Enregistrer », « Refaire » en gris), un trait par étape. Muscles à droite : 134 × 102 pt, buste les jours du haut, jambes les jours du bas, bas du dessin aligné sur le bas du bouton.
- Lignes affichées seulement quand elles servent : « Séance abandonnée », « 2 charges à revoir » (charges en framboise avec une flèche dans la liste), « Prochaine séance ».
- Liste : deux noms par étape, sans soulignement (muscles au toucher), charge à droite ; coche verte = faite, rond framboise = la suivante ; « 3/20 » pendant l'étape, « En partie · 3/20 » une fois laissée. Le reste de la ligne déplie l'étape sous elle, une seule à la fois, la flèche tournée vers le bas (26/12) : dessins, charges, « Noter », bouton de l'étape.
- Plein écran : fond clair, une étape par écran ; un seul dessin bouge à la fois (deux répétitions chacun, l'autre à 30 %), dessin retourné et pastille bleue pour la droite ; Profil, Muscles (bras contracté) et Modifier à droite ; traits verticaux à gauche. Pas de texte sur l'ordre ni sur les 30 s.
- Étape quittée pour une autre : une question, seulement si une série est faite ; rien n'est perdu dans les deux cas. Glisser d'une étape à l'autre n'arrête jamais le coach.
- Semaine A/B : toucher « Semaine B ⇆ » dans l'en-tête, avant de commencer.
- Noms : chiffres pour les séances (Haut 1, Bas 1, Haut 2, Bas 2), lettres pour les semaines (A : Force 4×5, B : 4×8) ; décidé le 26/12.
- Entre deux étapes : l'écran est un liquide framboise qui baisse pendant 2 min et balance d'un bord à l'autre comme dans un verre (1,5 s par aller-retour) ; titre et chiffre blancs dans le liquide, encre au-dessus ; cartes des exercices avec leur charge. L'étape démarre à la fin ou au toucher ; « +30 s ». Le liquide évoque la pause pour boire : entre les deux machines d'un superset, c'est l'anneau du repos (décidé le 26/12).
- Charge conseillée en plein écran : « ↑ Passer à 22,5 kg ? » en rose sous le poids ; la toucher ouvre la raison et deux choix, rien ne change sans réponse.
- Plein écran ou liste : le même bouton double (carré / trois traits), vue affichée en blanc ; à droite de « Les 6 étapes » en liste, en haut à droite en plein écran (planche 37 B, 26/12). Jamais de trois traits seuls : on croit à un menu.
- Fin de séance : dernier écran du plein écran, ce qui reste (toucher y va), « Terminer et enregistrer » en encre, ou « Bravo » et « Enregistrer » en framboise ; « Abandonner la séance » en gris dessous.
- Boutons du bas et traits de gauche centrés sur l'écran entier, comme la barre d'onglets.
- Jour de repos : seulement si des jours sont choisis dans Rappels et si la flamme ne risque rien.
- Essai guidé (2.18, remplace le guide) : `Essai` (étapes) et `EssaiView` (écrans), jamais branchés au Store ni au coach. Bandeau rose « Essai · Rien n'est enregistré · Passer » en haut de chaque écran ; une bulle blanche courte (rayon 24) par écran, aucune sur la 2e série ; « Démarrer » éclairé sur le vrai accueil. Repos 10 s, étape suivante 15 s.
- Fin de séance (2.18) : `BarreChargee` dessine tout selon le temps écoulé depuis le total ; les sons (`xp-1` à `xp-4`, `fin-barre`, `fin-total`) sont mélangés en un seul enregistrement calé sur l'animation ; sans flamme gagnée, pas de barre. Animations réduites ou récompenses coupées : image finale, sans son.
- Repos entre deux séries (2.19, planche 59) : toucher le chrono met en pause ou reprend ; une seule rangée « Plus lent » · « +15 s » · « Plus vite » (seulement « +15 s » après une série sans compte), aucun chiffre de tempo à l'écran (VoiceOver le dit). Ni « Réduire » ni « Pause » en bouton. L'échauffement, le vélo et le minuteur libre gardent leurs boutons. Carillon `serie` à la fin de chaque série.

## Lignes glissées (2.17)
- Rendu de Mail (`GlisserLigne.swift`) : la ligne se teinte et s'arrondit, boutons ronds de 44 pt avec leur nom dessous. Cran à 52 % de la largeur : la ligne saute de 12 pt puis résiste, l'icône rejoint le doigt.
- Deux vibrations : coup net au passage du cran, plus doux au retour. À fond = toucher le bouton ; la question reste.
- Un geste vertical appartient toujours au défilement (geste UIKit).
- Bandeau noir « … · Annuler », 10 s, après une suppression, une restauration ou une étape décochée ; coup sec du téléphone vers la gauche = le même bouton.

## Récompenses (2.17)
- Un écran à la fois après une séance : XP, niveau, disque de la semaine, résumé, flamme. Rien gagné : pas d'écran d'XP.
- Fin de séance : liquide framboise qui monte par paquets (étapes, toutes réussies, records, semaine) jusqu'aux tirets du niveau suivant ; « Encore N XP ».
- Niveau : « Tourbillon », page claire. Rang : « Démolition », page noire, or, disques ; seule fête extravagante, elle reste rare. « Réduire les animations » ou animations coupées : la dernière image, tout de suite.
- Disque de la semaine : 3 séances valides ; couleur et dessin selon le numéro de la semaine ; bord doré si le défi est réussi. Jamais de hasard ni d'achat.
- Défi : une montée de charge déjà conseillée par les ressentis, sinon 2 échauffements. Il ne pousse jamais à sauter un repos ni à cocher une série non faite.
