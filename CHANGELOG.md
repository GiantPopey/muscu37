# Historique des versions

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/), numérotation [SemVer](https://semver.org/lang/fr/).
Chaque version compilée est publiée dans les Releases GitHub (`build-N`) avec son empreinte SHA-256.


## À venir

## [2.21.0] – 2027-01-02
### Nouveautés
- La voix du coach : Chloé, James ou aucune. Elle compte tes répétitions, annonce le côté et t'encourage, en français et en anglais, dans le ton que tu choisis (gentil, taquin, sévère).
- Nouveau guide en six parties, avec la voix. Chaque partie se relance seule dans Profil › Aide.
- Barre du bas : une pilule blanche toujours lisible, avec des icônes plus fines.
- Rangs : une route plus courte, sans cartes au-dessus. Touche le disque en haut pour voir tes disques, ton défi et tes barres.
- Séries par muscle : sept grands groupes, le détail au toucher.
- Santé : les séances aux mauvaises calories se corrigent une par une, l'ancien et le nouveau chiffre sous les yeux.
- Export : tes rappels, ton profil, ta photo et ta barre peuvent partir avec le reste.
### Corrections
- Pause : un gros rond rouge au centre, pendant une série, l'échauffement, le repos et le vélo. Toucher le milieu met en pause, les bords changent de page.
- Plein écran : Muscles et Modifier à côté du premier exercice.
- « Reprendre » demande la charge manquante avant d'ouvrir le coach.
- Charges réduites après une pause : le pourcentage se règle toujours.
- Résumé : rond jaune pour une étape trop rapide, raison sans flamme en une ligne, durées en heures et minutes.
- Santé : une séance abandonnée n'y laisse plus de ligne.
- Icônes plus fines partout, et la bulle d'explication s'ouvre sous le mot.

## [2.20.0] – 2027-01-01
### Nouveautés
- Toutes les pages sont redessinées : un seul fond clair, des cartes blanches, et une seule couleur vive, celle de la prochaine chose à faire.
- Progrès : le calendrier, puis six lignes avec ton chiffre du moment (charges, séries par muscle, cardio, poids, repas, toutes les séances). Chacune ouvre sa page.
- Profil : tous les réglages dans une seule liste, derrière ta photo. Santé et Mes données ont leur page.
- Glisse vers la droite, n'importe où, pour revenir à la page précédente.
- Série automatique : touche le bonhomme, le nom ou le grand chiffre pour mettre en pause, et encore pour reprendre. Le grand chiffre dit ce qu'il reste, comme la voix.
- Le décompte de départ te montre le geste à faire.
- « Mes disques » est toujours accessible, en haut de Rangs, même sans disque.
- « Machine prise ? » ouvre une vraie liste, et le décompte attend ton choix.
- Mémo de la méthode : l'essentiel d'abord, chaque règle s'ouvre au toucher.
- Glisse une étape pour en ajouter une juste après.
- Séance passée : la dernière série et les minutes de vélo se corrigent aussi.
- Étape faite en partie : tu peux dire pourquoi (douleur, manque de temps, machine prise).
- Calendrier : touche un jour prévu pour démarrer sa séance.
### Corrections
- Coach : glisser à gauche ou à droite marche depuis tout l'écran, même en pause et pendant le repos. Les boutons sous le doigt l'empêchaient parfois.
- Plus de tache rouge derrière la flamme.
- « Réduire les animations » arrête aussi les dessins des exercices.

## [2.19.0] – 2026-12-31
### Nouveautés
- Un carillon sonne à la fin de chaque série, différent du son de fin de repos.
- Repos plus simple : touche le chrono pour mettre en pause ou reprendre. Il ne reste que « Plus lent », « + 15 s » et « Plus vite ».
### Corrections
- Rangs : ton pion s'arrête juste avant le cercle du prochain rang tant qu'il n'est pas gagné. À 97 %, il était déjà dedans.
- Santé : les calories de la musculation ne perdent plus la part qui tombait pendant la pause du vélo, et un vélo sans horaires n'est plus compté deux fois.
- Santé : deux vélos dans une séance gardent chacun leurs calories et leur distance.
- Santé : si une séance n'arrive pas complète dans Santé, l'app ajoute ce qui manque. Une séance que tu effaces toi-même dans Santé reste effacée.
- Santé : si l'app se ferme en pleine séance, l'entraînement en direct reprend.
- Santé : une séance restée ouverte et enregistrée en lançant la suivante arrive bien dans Santé.
- Plein écran : deux glissements rapides changent bien de deux jours, à la vitesse du doigt.
- « Réduire les animations » s'applique aussi à la flamme en danger, à la barre de niveau et aux récompenses.

## [2.18.1] – 2026-12-29
### Corrections
- Santé : dans le Profil, l'accès coupé aux calories et le bouton « Compléter » s'affichent enfin. Un seul passage à la fois, pour ne jamais compter une séance deux fois.
- Santé : une séance supprimée puis refaite le même jour ne disparaît plus de Santé.

## [2.18.0] – 2026-12-28
### Nouveautés
- Essai guidé : une séance pour de faux en 2 minutes, avec le coach, le repos et ton ressenti. Rien n'est enregistré. Proposé une fois à l'ouverture, puis dans Réglages › Aide ; il remplace le guide.
- Fin de séance : le total claque, les disques se chargent sur une barre, elle est soulevée, la flamme gagne un jour, et elle retombe. Le tout en son, des jetons qui montent avec les XP jusqu'au dernier choc.
- Tempo : demandé une seule fois en tout. Un exercice nouveau part au rythme de la même partie du corps ; « Plus lent » et « Plus vite » le corrigent à chaque repos, pour tous les exercices.
- Santé : l'app prévient quand l'accès aux calories est coupé, avec le chemin pour l'activer, et complète les séances passées qui n'en ont pas.
- Vélo : calories estimées si tu ne les notes pas. L'estimation suit tes derniers vélos notés.
### Corrections
- Séance qui passe minuit : la flamme reste affichée « en sursis » au lieu de s'éteindre, et n'est plus annoncée comme un rattrapage.
- Cardio de la semaine : un vélo fait après minuit compte le jour où tu pédales, comme dans Santé.
- Étape suivante : les 5 dernières secondes sonnent, comme pour les autres repos.
- « Modifier » pendant une séance : les séries déjà faites suivent leur étape.
- Progrès : l'écart de poids donne la vraie date de la pesée d'avant quand elle est ancienne.
- Tempo : il suit tes 5 dernières séries au lieu de 30, une série finie toute seule ne le fausse plus, et le réglage « − / + » ne s'ajoute plus à chaque série.
- Santé : un accès coupé aux calories ne fait plus perdre la distance du vélo.

## [2.17.0] – 2026-12-27
### Nouveautés
- Fin de séance : le liquide monte avec tes XP jusqu'à la ligne du niveau suivant, et l'app dit combien il en manque.
- Nouveau niveau : le rouge de la page est aspiré et remplit le chiffre. Nouveau rang : l'ancien niveau explose, le nouveau sort en or, puis ton personnage prend sa nouvelle pose.
- Disque de la semaine, dans Rangs : 3 séances en donnent un, à garder dans « Mes disques ». Le défi de la semaine, tiré de tes ressentis, lui ajoute un bord doré.
- Glisser une étape, un exercice, une séance abandonnée ou la barre du coach vers la gauche : même geste que dans Mail, avec deux vibrations. À fond, c'est comme toucher le bouton.
- Annuler pendant 10 secondes après avoir retiré, supprimé, décoché ou restauré : le bouton, ou un coup sec du téléphone vers la gauche.
- Liste : toucher le numéro d'une étape la coche et demande ton ressenti ; le retoucher la décoche.
- « Passer à 42,5 kg ? » : un seul toucher change la charge.
- Entre deux étapes : décompte plus grand, cartes plus petites, « Machine prise ? » et « + 30 s » sur une ligne.
- Calendrier et flamme : la semaine en cours est surlignée, arrondie aux deux bouts.
### Corrections
- Guide : « Ne plus afficher » ne se coche plus tout seul.
- Plein écran : « Étape 2/6 ».
- Anglais relu avec le vocabulaire du sport (« Rate », « Weight », « Workout »…).

## [2.16.2] – 2026-12-27
### Corrections
- L'app se refermait à l'ouverture quand une séance était restée ouverte plus de 6 h. Elle s'ouvre, et la séance est enregistrée avec ce qui était fait.

## [2.16.1] – 2026-12-26
### Nouveautés
- Entre deux étapes : l'écran se vide pendant 2 min, le temps de souffler et d'aller à la machine. L'étape suivante démarre à la fin, ou dès que tu touches l'écran ; « +30 s » donne du temps.
- Liste : l'étape s'ouvre sous sa ligne, une seule à la fois, sans fenêtre.
- Plein écran : glisser à gauche ou à droite change de jour, et un bouton change de semaine (A ou B).
- « Refaire l'étape », en liste et en plein écran. L'ancien résultat reste tant que la nouvelle n'est pas terminée ; les XP ne comptent qu'une fois.
- Séance abandonnée : la glisser vers la gauche la supprime pour de bon, après confirmation.
- Changement de poste d'un superset : l'anneau du repos revient.
- Les séances s'appellent « Haut 1, Bas 1, Haut 2, Bas 2 » : les lettres A et B sont réservées aux semaines.
### Corrections
- Coach : la dernière série se passe aussi en glissant ou en touchant le bord droit, sans être comptée.
- Coach : les bords répondent dès le décompte de départ.
- La ligne « Dernière : … » est de retour sur l'accueil.
- Guide : plus de points de progression, chaque bulle s'affiche sur son écran.
- Réglages : la version seule, sans numéro de compilation.

## [2.16.0] – 2026-12-26
### Nouveautés
- Aujourd'hui, plus simple : une carte avec un seul bouton et les muscles de la séance, puis les étapes en liste. Toucher un nom montre ses muscles, toucher la ligne ouvre l'étape.
- « Plein écran » : une étape par écran, on glisse vers le haut pour voir la suite. Les exercices bougent l'un après l'autre, dans l'ordre de la séance, côté gauche puis côté droit.
- Commencer une autre étape garde les séries déjà faites : l'étape quittée devient « En partie » et reprend à la bonne série.
- Changement de poste d'un superset : grand décompte sur tout l'écran ; le toucher le coupe.
- Flamme en mouvement ; sa page dit quand elle va grandir, avec un calendrier daté et un glaçon à prendre d'un toucher.
- Rappels de la flamme dans ton ton (gentil, taquin ou coach), avec « Démarrer » et « Prendre un glaçon ».
- Guide des premières ouvertures : quatre bulles, « Passer » ou « Ne plus afficher » ; Réglages › Aide le fait revenir.
- Jour sans séance prévue dans Rappels : l'accueil propose de se reposer.
- Une seule police partout ; la charge conseillée s'affiche sous le poids et ne change rien sans ton accord.
### Corrections
- Terminer la séance pendant le vélo garde les minutes pédalées ; un vélo oublié s'arrête à la fin prévue.
- Séance oubliée : elle finit à ta dernière action, et elle est écrite dans Santé même si iOS avait fermé l'app.
### Technique
- Sans effet visible : les parcours du robot tournent même si un test de logique échoue, un test de logique raté est rejoué une fois, CodeQL passe le lundi soir, Snyk et SonarQube Cloud avant chaque version.

## [2.15.0] – 2026-12-25
### Nouveautés
- Coach : après une étape, « Étape suivante » montre les exercices animés, leur ordre et leur charge, puis enchaîne ; « Machine prise ? » propose une autre étape.
- « Comment c'était ? » : une touche par exercice suffit ; le résultat est déduit des séries faites, « Corriger » le change.
- Charge : toucher le poids ouvre le clavier, « − » et « + » changent d'un cran ; la série automatique attend pendant la saisie.
- Réglages plus courts : six entrées, explications derrière un « i ».
### Technique
- Sans effet visible : un fichier par sujet, écrans comparés à leur image en français et en anglais, test global réduit de 51 à 19 parcours du robot (les 32 autres la nuit après une version).

## [2.14.0] – 2026-12-23
### Nouveautés
- 3/7 en « Auto » : la voix compte à rebours au début de chaque répétition (« 3, 2, dernière »), et l'écran dit la même chose (« Encore 2 », « Dernière ! »).
- Exercices à un côté : pastille « Gauche » (framboise) ou « Droite » (bleu), côté annoncé par la voix, 2 s pour changer de jambe ou de bras. En Force et en classique aussi, chaque série se fait à gauche puis à droite. Case « Un côté à la fois » à la création d'un exercice ; « Rotation à la poulie » rejoint la liste.
- Vrai repos entre les séries à un côté : 15 s, et 15, 20, 25 puis 30 s pour les fentes.
- « Fin » dans le coach : « Abandonner l'étape » (garder les séries faites, ou effacer cette étape seulement) ou « Terminer et enregistrer la séance ». Une étape gardée en partie se reprend à la première série pas encore faite.
- « Séance en cours » reste visible quand le coach est réduit ; « Abandonner la séance » demande confirmation, puis « Restaurer » remet tout pendant 24 h, même le lendemain.
- Plus de 30 min sans action (app fermée, séance restaurée plus tard) : ce temps ne compte ni dans la durée, ni dans les calories, ni dans Santé, sauf la durée prévue des étapes que tu déclares faites entre-temps.
- Séance enregistrée : elle reste affichée, cochée, pendant 24 h, avec « Séance suivante » et « Refaire » (même semaine A ou B).
- Import : « Importer un fichier… » ou « Coller », sans champ de texte.
- Glaçon : achetable dès 300 XP gagnés dans le rang (le niveau peut baisser, jamais le rang) ; le bouton se remplit de bleu à mesure.
- Frise de la flamme : le rattrapage est en orange.
- Échauffement d'une étape de Force : une montée progressive sur l'exercice, en une ligne (10 rép. à 40 %, 6 à 60 %, 3 à 80 % de ta charge), en plus des autres conseils.
- Coach : l'en-tête compte les séries finies de l'étape, sans les repos (« 1/8 séries », « 2/6 minutes fortes » au vélo) ; la charge suivante est écrite pendant le repos ; « Fin » partout.
- Aujourd'hui : un seul bouton pour la séance en cours (« Reprendre », puis « Enregistrer » quand toutes les étapes sont notées). Séance enregistrée : durée réelle et muscles vraiment travaillés.
- « Tu as continué sans l'appli ? » : boutons toujours visibles, charges dans des cases ; « Reprendre » garde les étapes cochées et rouvre le coach au bon endroit ; tout coché, il ne reste que « Terminer et enregistrer ». Durée : les étapes cochées comptent pour leur durée prévue, le reste de l'absence est déduit.
- Vélo arrêté avant la fin : les minutes pédalées sont gardées, « En partie ».
- Progrès : charges sous le calendrier, « Volume prévu par muscle » ; exporter reste dans Profil. « Tempo d'un exercice » est dans Réglages › Échauffement et séance.
- « Revenir au programme d'usine » ne s'applique qu'avec « Enregistrer ».
### Corrections
- Série sautée (bord droit, glissement) : elle n'est plus comptée comme faite ; revenir en arrière ne retire plus les séries finies.
- « Arrêter » de la mini-barre pose la question de « Fin » au lieu d'enregistrer la séance ; « Terminer et enregistrer » demande confirmation s'il reste des étapes.
- « % fait » compte aussi les étapes cochées à la main. Mini-barre et écran verrouillé de l'échauffement : le chrono monte, « Pause » et « Fait » seulement.
- Glisser la mini-barre pour « Arrêter » : la barre suit enfin le doigt. Retour après une pause : boutons du conseil l'un sous l'autre.
- Coach fermé tout seul après une longue absence : cette fermeture ne compte plus comme une action (durée juste, « Tu as continué sans l'appli ? » s'affiche).
- Étape gardée « En partie » puis notée réussie à la main : elle passe à « Validé ».
- Exercice coché sans charge connue : la case reste vide, plus de « 0 kg » repris la fois suivante.
- Charge d'un exercice remplacé : le coach montre celle que tu as notée.
- Boutons renommés : « Retirer du programme », « L'abandonner (restaurable 24 h) », « Non fait » partout, « Étape 3 arrêtée ».
- Étape arrêtée avec « Je n'y arrive plus » : l'écran « Comment c'était ? » propose « En partie » (ou « Non fait ») d'après les séries finies, au lieu de « Tout réussi », qui pouvait faire monter la charge à tort.
- Échauffement proposé une seule fois par partie du corps, même si une étape a été cochée à la main ou si l'échauffement a été interrompu après 3 minutes.
- Charges d'approche de l'échauffement : elles suivent la charge changée quand le coach est réduit.
- « Recommencer la séance » effaçait tout sans confirmation : remplacé par l'abandon restaurable.
- Les séries à un côté faites en classique étaient comptées pour moitié à la clôture automatique.
### Tests
- Côtés et repos, étape gardée, effacée et reprise, abandon et restauration, inactivité déduite, séance affichée 24 h, exercice à un côté exporté, règle d'achat du glaçon.
- Série sautée ou refaite, cycle avec une série sautée, vélo gardé en partie.
- Parcours robot : compte des séries, autre séance en cours, séance continuée sans l'appli, retour après une pause, charges à revoir, programme d'usine, fentes et « Fin », abandon et restauration, séance enregistrée et « Refaire », import, création d'un exercice, achat d'un glaçon.

## [2.13.1] – 2026-12-22
### Corrections
- Retirer un exercice ajouté « pour la séance d'aujourd'hui seulement » ne propose plus « Dans le programme » (il n'y est pas) : une seule proposition, au glisser d'Au programme comme dans Modifier.
- Flamme pas encore allumée (ou éteinte) avec une séance sur les 7 derniers jours : « Encore une séance d'ici samedi 26 pour l'allumer ».
- Titre de la flamme : « Allumée depuis 3 jours », et dessous « Depuis le 20 décembre · flamme orange · couleur suivante dans 19 jours ».
- « aucune séance » au lieu de « 0 séance » (en anglais « no workouts ») ; bouton d'achat d'un glaçon en bleu, comme les glaçons de la frise.

## [2.13.0] – 2026-12-22
### Nouveautés
- La série devient la **flamme sur 7 jours glissants** : 2 séances valides (une par jour au plus) sur les 7 derniers jours la gardent allumée, et elle grandit d'un jour chaque jour. La séance du dimanche et celle du lundi comptent ensemble (avant, la semaine calendaire les séparait).
- Sous 2 séances, la flamme est **en danger 2 jours** : une séance la sauve (une fois tous les 14 jours), puis il faut 2 nouvelles séances dans les 7 jours. Sinon un **glaçon** la protège 5 jours (un seul par arrêt), sinon elle s'éteint. Absences et semaine de décharge acceptée la mettent en pause.
- Écran de la flamme refait d'après les maquettes : jours, couleur et prochaine couleur, « Flamme · n séances sur 7 jours » avec l'échéance (« Garde ta flamme : une séance d'ici vendredi 25 », en rouge la veille quand plus aucun filet ne reste), « Bonus de la semaine » (lundi → dimanche) séparé, glaçons, frise des 28 derniers jours, règles.
- Flamme glacée : le bloc reste fixe, des flocons gros et petits tombent devant. En danger : la flamme pâlie bouge à peine et le badge clignote.
- Rappels la veille de l'échéance (19 h) et le jour même (12 h).
- Fin de séance : une carte dit pourquoi la séance ne compte pas pour la flamme (étapes faites, étape validée trop vite, étiquette « Trop rapide »), ou que la flamme est sauvée et quelle est la prochaine échéance.
- Niveaux : nouvelle table, chaque niveau demande un peu plus que le précédent (300 XP au niveau 1, ≈ 5 100 au niveau 100, 208 000 en tout). Les rangs gardent leurs niveaux et arrivent plus tôt.
- Couleurs de la flamme tous les 21 jours (légendaire à 364), barres Framboise à 28 jours de flamme, Volcan à 182, Aurore à 364 ; décharge proposée tous les 84 jours.
- Export « Séances, charges et XP » : emporte aussi les glaçons achetés, les décharges et les remontées de charge ; l'import garde les étapes trop rapides, l'heure des séances et le plafond d'XP (même flamme et mêmes XP après un aller-retour).
- Une absence peut commencer au plus 2 jours dans le passé.
### Tests
- Moteur de la flamme (allumage, dimanche + lundi, une séance par jour, danger et rattrapage, rattrapage une fois sur 14 jours, glaçon 5 jours et un seul par arrêt, pauses, décharge, flamme dorée, paliers, rappels), table des niveaux, aller-retour de l'export.
- Parcours robot de la feuille de la flamme allumée, en danger et glacée ; la fin de séance du parcours complet affiche l'explication.

## [2.12.0] – 2026-12-21
### Nouveautés
- Le tempo appris des séries automatiques est copié dans les sauvegardes automatiques et l'export : une restauration repart de ce tempo (au lieu de 4 s) et l'app continue d'apprendre. À l'import, seuls les exercices pas encore appris sur ce téléphone le reprennent.
- Exercice nouveau : son tempo de départ est celui des exercices de la même partie du corps (haut, bas ou abdos), sinon celui de tous, sinon 4 s.
- Retirer ou ajouter un exercice pose la même question que l'ajout d'une étape : « Pour la séance d'aujourd'hui seulement » ou « Dans le programme ». Dans Au programme, glisser un exercice vers la gauche propose « Retirer » (et « Tempo » pour un exercice 3/7 déjà mesuré) ; dans Modifier, le « − » et « Ajouter un 2e exercice » posent la question. Une étape changée pour aujourd'hui porte « Modifiée aujourd'hui » : la toucher (ou ↺ dans Modifier) la remet comme au programme. Retirer le dernier exercice retire l'étape.
- Tempo d'un seul exercice remis à zéro : par glissement dans Au programme, dans la feuille « Résultat » de l'exercice, ou dans Réinitialiser › Tempo d'un exercice. Il repart du tempo de sa partie du corps.
- Réglages (sons, vibrations, relances, échauffement, séries auto, « − / + » du tempo…) : nouvelle ligne dans Exporter et Réinitialiser, et copiés dans les sauvegardes automatiques. « Connecter à Santé » reste à refaire sur chaque téléphone.
- Réinitialiser « Séances, charges et XP » efface aussi le tempo appris (« Tempo appris compris », comme dans l'export).
- Réglages › Échauffement et séance : « Réinitialiser le tempo appris » (avec confirmation) remet tous les exercices à 4 s par répétition et le réglage « − / + » à zéro ; l'étalonnage est reproposé.
### Corrections
- Séries automatiques : « Je n'y arrive plus » met la série en pause pendant la question ; avant, elle continuait derrière l'alerte et pouvait passer au repos. « Reprendre la série » repart avec le décompte de 3 s.
- Exporter : l'import se trouve dans Profil › Mes données (le texte indiquait Progrès).
- Chaîne de livraison : un rapport vide n'empêche plus l'envoi des captures du robot.
- Le bord droit du coach ne compte plus comme série chronométrée (il faussait le tempo).
### Tests
- Tempo par partie du corps, tempo dans l'export, l'import et la restauration ; parcours robot de « Réinitialiser le tempo appris ».
- Supprimé : l'écran « photo en grand » et son bouton « Recadrer », que rien n'ouvrait (toucher la photo ouvre directement le recadrage).
- Audit des boutons, 2e passe (chaque bouton touché, son effet vérifié) : séance passée (Supprimer → confirmation, Annuler, Enregistrer), coach (Aller à cette série, Recommencer cette série, ronds 3-7), photo (Recadrer, Annuler, Choisir), Réinitialiser (Effacer la sélection) et Exporter la sélection.

## [2.11.0] – 2026-12-21
### Nouveautés
- Séries automatiques en 3/7 (option, désactivée par défaut) : chaque série dure ses répétitions × ton tempo (+5 % par série), la voix compte, l'animation suit le tempo, le repos s'enchaîne. Interrupteur « Auto » dans l'en-tête du coach (étapes 3/7), même option que Réglages › Échauffement et séance.
- Tempo appris seul, exercice par exercice (30 dernières séries), d'après tes « Fait », fins plus tôt, « +5 s » et pauses ; départ à 4 s par répétition ; « − / + » le décale de 0,5 s.
- Série d'étalonnage facultative pour un exercice jamais chronométré : rien ne tourne avant « Démarrer » (ton rythme, puis « Fait ») ou « Passer (auto 4 s) ».
- Décompte de 3 s avant la première série d'une étape et à la reprise après une pause (« Pose ton téléphone »), toucher l'écran pour partir tout de suite.
- En mode Auto : toucher l'animation met en pause (grande icône, la toucher relance) ; « Série finie » (fin plus tôt) ; « Je n'y arrive plus » arrête l'étape (« En partie », la charge ne monte pas) ; « +5 s ».
- Santé : calories actives estimées pour la musculation (sans montre), selon le format (3/7 5,8 MET, force 6,0, classique 3,5) et ta dernière pesée ; le vélo garde ses calories notées.
### Tests
- Tempo appris, séries 3/7 avec répétitions, calories estimées ; parcours robot des séries automatiques et du réglage.

## [2.10.3] – 2026-12-20
### Corrections
- Santé : l'entraînement « Musculation » ne compte plus le temps du vélo (déjà compté dans son entraînement « Vélo »). Vélo au début ou à la fin : la musculation est raccourcie ; vélo au milieu : pause.
- Santé : une séance supprimée retire son entraînement même s'il était encore en cours d'écriture, ou si la séance n'avait pas d'horaires ; la suppression est retentée à chaque ouverture de l'app pendant 7 jours.
- Réglages › Santé : le texte ne promet plus que Strava reprend les séances (Strava n'importe que celles de l'app Exercice d'Apple).
### Tests
- Plage de la musculation sans le vélo (début, fin, milieu).

## [2.10.2] – 2026-12-20
### Nouveautés
- Bibliothèque › Cardio : « Vélo tranquille » et « Vélo fractionné ». Chacun crée une étape de cardio (minuteur, sans charge) ; le bouton « Cardio » de l'étape règle la durée (20, 40, 60 min) ou les répétitions (6, 8, 10, durée totale affichée) et les semaines.
- Le vélo dit son type partout : « Vélo tranquille » / « Vélo fractionné », et sous la carte « 20 min · allure tranquille » ou « 6 × (1 min fort, 1 min facile) · 20 min » (au lieu de « Vélo · 20 min · fractionné »).
- Aujourd'hui : ligne « Dernière : Bas B · hier · 6 étapes sur 6 » sous la carte de séance ; la toucher ouvre cette séance.
### Corrections
- Coach : des touchers rapides alternés sur les bords (droite, gauche, droite…) ne sont plus perdus. Ils étaient comptés au lieu d'être mis en file : droite puis gauche s'annulaient, et un toucher sur la première ou la dernière page effaçait les suivants.
- Ajouter le vélo depuis la bibliothèque créait une étape de musculation 3/7 (avec charges) au lieu d'une étape de cardio.
- Coach : glisser vers le bas pour réduire le coach marche du premier coup. Le glissement était mesuré sur la page qui descend avec le doigt, donc compté à moitié : il fallait parfois glisser deux fois plus loin.
### Tests
- Touchers alternés rapides sur les bords ; la barre réduite rouvre le coach.
### Documentation
- INSTALL.md réécrit de bout en bout : PC (iTunes sous Windows, iloader), AltStore PAL et LocalDevVPN, SideStore HK et ses réglages (serveur Anisette n° 5), Muscu 3/7 (extensions, Santé, dossier des copies), mise à jour, réinstallation avec restauration, erreurs connues.
- Audit des boutons : badge de niveau, bulle d'aide, calendrier (précédent, suivant, retour), absence, nouvelle étape, interrupteur de la bulle — chacun touché, son effet vérifié.

## [2.10.1] – 2026-12-20
### Corrections
- « Dossier des copies » ouvre bien le sélecteur de dossier (l'écran Profil avait déjà un sélecteur pour la photo, et un seul peut s'ouvrir par écran).
### Tests
- Le parcours robot « Sauvegarde et récap » ouvre et ferme le sélecteur de dossier.

## [2.10.0] – 2026-12-20
### Nouveautés
- Sauvegarde automatique : après chaque séance enregistrée, une copie silencieuse de toutes les données va dans un dossier choisi une fois dans Fichiers (iCloud Drive › Muscu37 conseillé). Les 10 dernières copies sont gardées. Profil › « Restaurer une sauvegarde » liste les copies par date, avec confirmation avant de remplacer les données.
- Records du vélo : calories et distance, comparées aux vélos du même type (tranquille ou fractionné) et de même durée prévue, seulement quand les chiffres sont notés. +30 XP et « Nouveau record ! · Vélo · 312 kcal ».
- Récap du dimanche soir à 19 h : séances faites sur prévues, minutes de cardio, série de semaines et records de la semaine. Désactivable dans Réglages › Motivation (actif par défaut).
### Corrections
- L'import d'une sauvegarde garde les séances de vélo (elles étaient écartées).
### Interne
- Store.swift découpé en quatre fichiers (séance, journal, sauvegarde), sans changement de logique.
### Tests
- Records du vélo, récap du dimanche, nom des copies ; parcours robot « Sauvegarde et récap » avec captures.

## [2.9.5] – 2026-12-19
### Nouveautés
- « Nouveau record ! » dès la fin de l'étape dans le coach (charge réussie plus lourde que toutes les précédentes), au lieu d'attendre la fin de la séance.
- Chaque étape d'Aujourd'hui affiche ses muscles principaux sous son titre (« Pectoraux · Grand dorsal · Trapèzes », « Cœur et poumons » pour le vélo) ; un toucher ouvre la planche de l'étape.
- Échauffement libre : un simple chrono qui monte, sans anneau, avec « conseillé : 5 à 10 min » ; plus aucune vibration ni notification.
### Corrections
- Santé : le vélo est placé à son heure réelle (fin de l'étape chronométrée), plus en fin de séance.
### Tests
- Records d'étape (battre, égaler, en partie), heure de fin réelle d'une étape.

## [2.9.4] – 2026-12-19
### Modifications
- Échauffement : un chrono qui monte (0:00, 0:01…) remplace le compte à rebours. « Fait » l'arrête et passe au premier exercice. Une vibration à 5 min, la durée conseillée ; le chrono continue ensuite. Pause et reprise comme les autres minuteurs ; l'écran verrouillé affiche aussi le chrono qui monte.
- Le temps d'échauffement est noté dans la séance (« Échauffement · 6 min ») s'il dépasse 3 min, pauses exclues (c'est le temps du chrono) ; avant, l'échauffement compte comme sauté. Il reste dans la durée de l'entraînement dans Santé, pas dans « Cardio de la semaine ».
- Réglages : la durée de l'échauffement disparaît, et le texte qui annonçait encore des séries d'approche est corrigé.
- Fin du vélo : le ressenti d'abord ; calories, résistance, distance (et durée) repliées derrière « Ajouter mes chiffres (facultatif) ». La ligne du vélo sur Aujourd'hui ne demande plus rien.
- Vélo = cœur et poumons, plus de muscles des jambes : pastille « Cœur et poumons » dans « Muscles à travailler » (Haut A et Haut B), fiche « Cardio : cœur et poumons » avec un dessin animé (le cœur bat, les poumons respirent ; immobile sous « Réduire les animations »), aussi pendant le vélo (nouveau bouton « Muscles travaillés ») et sous la planche des muscles du jour ; petit cœur framboise qui bat sur le croquis à la place de la cuisse ; le vélo ne compte plus dans le volume par muscle.
- Noms simples des pectoraux : haut, milieu, bas des pectoraux.
- Le début du vélo fractionné s'appelle « Mise en route » (« Échauffement » est réservé au chrono de début de séance).
### Corrections
- Durée estimée d'une séance : 5 min d'échauffement conseillé (au lieu de 10 ou 15), et rien quand la séance n'a pas d'échauffement (vélo seul).
- « Séance en cours · N % fait » compte le vélo validé.
- Badge « Force » seulement sur une séance qui a une étape de force.
- Mini-barre pendant un repos : la suite (« Ensuite : … ») au lieu de « Repos » deux fois.
- Calendrier : la séance du jour est « Prévue » (plus « Pas faite » avant la fin de la journée) ; en anglais, « 0 workouts ».
- Profil › Santé : le texte dit que le vélo est enregistré comme « Vélo ».
- Séance enregistrée : un exercice fait en partie dit où on s'est arrêté ; le vélo montre ses chiffres au lieu de « 0 kg ».
- Pluriels accordés (« 1 séance », « 4 séances ») au lieu de « séance(s) » ; la note sous un exercice tient sur 3 lignes.
### Tests
- Parcours du robot sur l'échauffement (chrono qui monte, pause, « Fait »), avec captures ; test du seuil de 3 min.
- Parcours du vélo : « Mise en route », champs repliés, « 100 % fait », pas de badge « Force » ; test de la durée estimée.

## [2.9.3] – 2026-12-19
### Ajouts
- Progrès : courbe du vélo à la place des kg, au choix calories, résistance, durée ou distance.
- Fin du vélo : distance (km) facultative, envoyée à Santé.
- Vélo coché sans le coach : la fiche demande la durée (celle prévue par défaut), les calories, la résistance et la distance ; ces minutes comptent dans « Cardio de la semaine ».
- Santé : le vélo devient un entraînement « Vélo » à part (calories et distance), à côté de la musculation ; il n'est pas compté deux fois dans « Cardio de la semaine ».
- Annonces du vélo tranquille en anglais avec la même voix (Koraly).
### Corrections
- Modifier une séance enregistrée : le vélo montre durée, calories, résistance et distance, avec le ressenti au souffle, plus « Charge ».
- « Cardio de la semaine » dit quand un vélo n'est pas compté (validé trop vite, sans minutes notées).
- « départ … kg » est traduit en anglais.
- Fête proportionnée : un exercice validé donne un bandeau, un tic et une petite vibration ; une étape terminée a toujours les confettis et le jackpot, même sans XP (la raison reste affichée).
- Vélo validé : sa ligne indique « Fait » et ses valeurs, plus « Toutes les séries réussies ».
### Tests
- Nouveau parcours du robot sur le vélo fractionné (lancement sans charge, minute forte, retour au calme, fin d'étape avec les champs du vélo), avec captures.

## [2.9.2] – 2026-12-18
### Ajouts
- Durée du vélo réglable dans « Modifier le programme » (menu de l'étape) : 20, 40 ou 60 min à allure tranquille ; 6, 8 ou 10 répétitions en fractionné. « Cardio de la semaine » compte la durée choisie.
- Vélo tranquille : une voix annonce chaque quart du temps (« Encore 15 minutes », « Encore 10 minutes », « Encore 5 minutes, dernier effort ! »), voix enregistrée en français, voix de l'iPhone en anglais ; muette si le son est coupé.
- Fin du vélo : après les 5 tics du décompte, le son « jackpot » remplace le son de fin habituel (dans le même enregistrement, sans chevauchement).
### Corrections
- Vélo sur une seule page : l'animation est au centre de l'anneau du minuteur, et la fin du dernier minuteur (ou « Terminer le vélo ») valide l'étape. Plus de page « 20 min de vélo faites » ni de « 0 kg ».
- Fractionné : tout l'écran passe en framboise pendant les minutes fortes et reste clair pendant les minutes faciles.
- Le fractionné ne demande plus de charge pour lancer le coach (le vélo tranquille passait seulement parce qu'une séance avait déjà été notée).
- Le bouton du bas dit « Passer » entre les morceaux du fractionné et « Terminer le vélo » au dernier, plus « Passer le repos ».
- L'exercice s'appelle « Vélo » (plus « Vélo d'appartement », qui n'a pas de sens à la salle).
- Fin du vélo : calories et résistance dans une carte, avec les mêmes petites cases que les charges (unité à côté, la dernière fois en gris) ; le ressenti se juge au souffle (« Je pouvais encore parler »…), plus en répétitions.

## [2.9.1] – 2026-12-18
### Ajouts
- Fin de l'étape vélo : calories affichées par le vélo et résistance (forte et facile en fractionné), facultatives ; la valeur de la dernière fois sert de repère. Les calories partent dans Santé avec la séance (et en sont retirées si la séance est supprimée).
### Corrections
- Plus de champ « kg » sur le vélo.
- Fractionné : la barre de l'étape a une case par morceau, de largeur proportionnelle à sa durée ; minutes fortes en framboise, faciles en encre. Le titre « FORT 3/6 » ou « FACILE 3/6 » et l'anneau prennent la même couleur, et le téléphone vibre au début de chaque minute forte.
- « Ensuite » annonce le morceau suivant (minute facile, retour au calme), plus directement la fin de l'étape.

## [2.9.0] – 2026-12-18
### Ajouts
- Étape cardio en fin de Haut A et Haut B : 20 minutes de vélo d'appartement, à allure tranquille (Haut A) ou en fractionné (Haut B : 4 min d'échauffement, 6 × [1 min fort, 1 min facile], 4 min de retour au calme). Le coach enchaîne les minuteurs, puis on valide l'étape.
- Animation du vélo : les pieds tournent sur le cercle des pédales ; jambe du fond en gris, les deux quadriceps coloriés (rouge terne pour la cuisse du fond). Le moteur d'animation sait faire des tours complets, plus seulement des allers-retours.
- Avant le rang Régulier, l'étape cardio est un bonus (elle rapporte des XP mais n'entre pas dans la validation de la séance) ; à partir de Régulier, elle compte comme les autres étapes.
- Progrès, « Cardio de la semaine » : le vélo des séances s'ajoute aux activités de Santé ; le fractionné compte double (règle de l'OMS : une minute intense vaut deux minutes modérées). La section s'affiche aussi sans Santé.
- Programme modifié avant cette version : le vélo est ajouté une fois en fin de Haut A et Haut B (on peut le retirer, il ne revient pas).
### Changements
- Le cardio ne compte pas dans le volume par muscle et ne déclenche pas d'échauffement.

## [2.8.2] – 2026-12-18
### Corrections
- Progrès, en anglais : la section des apports s'appelle « Day's intake · Health » au lieu de « Today's intake · Health », puisqu'elle suit le jour ouvert dans le calendrier.
- Supprimer une séance retire aussi son entraînement de Santé. L'entraînement en direct ne commence ni ne finit à la seconde près comme la séance, et la recherche, trop stricte, ne le trouvait pas. Les entraînements portent maintenant l'identifiant de leur séance ; pour les anciens, l'app cherche celui qui chevauche les horaires de la séance. Les entraînements de séances déjà supprimées restent à effacer à la main dans Santé.

## [2.8.1] – 2026-12-18
### Ajouts
- Réglages, « À propos » : version de l'app et numéro de compilation.
### Changements
- Progrès : les repas de Santé ne sont plus dans la carte du calendrier. La section « Apports du jour · Santé » suit le jour ouvert en vue Jour et revient à aujourd'hui dans les autres vues.

## [2.8.0] – 2026-12-17
### Ajouts
- Série de semaines avec sa flamme : un badge (flamme et nombre de semaines) en haut à droite de la photo de profil, sur Aujourd'hui, Rangs et Progrès ; le toucher ouvre la feuille de la série (grande flamme, séances de la semaine, glaçons, décharge, 12 dernières semaines, règles). Un écran de série en grand suit la séance qui garde la semaine, chaque nouvelle couleur, la braise rallumée et la flamme légendaire. 2 séances valides dans la semaine gardent la série (une séance est valide quand au moins la moitié des étapes sont faites). 3 séances : +100 XP ; 4 séances : +250 XP et une auréole dorée la semaine suivante.
- La flamme grandit sur 3 semaines, puis change de couleur toutes les 3 semaines ; braises, étincelles puis rayons s'ajoutent jusqu'à la flamme légendaire à 52 semaines. Seules les pointes bougent ; elle reste fixe avec « Réduire les animations ».
- Glaçons : un glaçon sauve tout seul une semaine manquée. Un gagné toutes les 2 semaines à 3 séances ou plus, ou acheté 300 XP (jamais au prix d'un niveau), 2 au plus.
- Rattrapage : sans glaçon, une séance le lundi ou le mardi compte pour la semaine manquée et rallume la braise.
- Décharge : toutes les 12 semaines, une semaine allégée est proposée ; acceptée, elle protège la série. Une absence (vacances, blessure) de 4 jours ou plus dans la semaine la protège aussi.
- Rappels : samedi soir s'il manque des séances pour garder la série, mardi soir si la braise est encore à rallumer.
### Changements
- XP : au plus 1000 XP par semaine, bonus compris ; au plus 2 séances comptent sur 24 h, pour l'XP comme pour la série.
- Rangs calés sur ce rythme maximal : Apprenti en 1 semaine, Régulier 3, Solide 6, Costaud 10, Athlète environ 4 mois, Élite environ 7 mois, Champion 1 an, Légende 2 ans, Titan 3 ans au plus tôt. Les niveaux sont régulièrement espacés dans chaque rang.
- Tout l'historique est recalculé avec ces règles : le niveau affiché peut changer.
- Profil : « semaines d'affilée » montre la série en cours ; les barres débloquées par une série comptent la meilleure série.
### Corrections
- Progrès, vue Année : toucher un mois ouvre la vue Mois sur ce mois.
- Progrès, vues Semaine et Mois : toucher un jour ouvre la vue Jour, à coup sûr (chaque jour est un vrai bouton ; maintenir le jour d'une séance permet toujours de la modifier ou de la supprimer).
- Progrès, vue Jour : les repas enregistrés dans Santé ce jour-là (calories, protéines, glucides, lipides) s'affichent sous la séance ; avant, seuls ceux d'aujourd'hui étaient lus, en haut de la page.

## [2.7.0] – 2026-12-17
### Ajouts
- Nouveau programme de départ, en deux séances Haut et Bas : séance du haut le lundi et le jeudi, séance du bas le mardi et le samedi. Un seul bloc Force par séance (haut lourd en semaine A, bas lourd en semaine B), tout le reste en 3/7 pour la masse.
- 14 exercices ajoutés à la bibliothèque, avec leur nom réel, leurs muscles principaux et de soutien, leur charge de départ et leur animation : tirage horizontal assis à la poulie, tirage vertical prise serrée, curl biceps à la barre, curl marteau aux haltères, triceps à la poulie paumes vers le bas et paumes vers le haut, élévations latérales aux haltères, rotation du buste à la poulie basse, haussements d'épaules à la barre, super squat (machine guidée), fentes alternées au hack squat, mollets debout au super squat, abducteurs (machine), flexions latérales au banc à 45°.
- Noms précisés : « Écarté à la poulie haute » (ex-« Poulie pecs »), « Développé épaules assis aux haltères ».
### À savoir
- Pour passer au nouveau programme si tu avais modifié le tien : Aujourd'hui › Modifier › Rétablir le programme d'origine (tout en bas).
- Les lombaires et le grand droit de l'abdomen sont travaillés en soutien (soulevé de terre roumain, haussements d'épaules, rotations et flexions latérales), sans exercice dédié.
- Animations : adducteurs et abducteurs assis à la machine ; rotation du buste face à toi, deux mains sur la poignée, la carrure qui pivote ; super squat face à la machine et mollets dos au rail, la barre suit les épaules ; flexions latérales de profil, une main sur la hanche, l'autre bras tendu avec le poids ; haussements d'épaules sans que la tête monte.

## [2.6.1] – 2026-12-17
### Corrections
- Coach : toucher les bords ne se bloque plus après plusieurs appuis (un geste interrompu laissait un état qui faisait passer les touchers suivants pour des glissements ; sécurité si une page ne finit pas de tourner).
- Coach : le minuteur du repos affiche toujours tous ses chiffres (« 0:1… »).
- Noms saisis ou importés (prénom, exercices perso, motifs) : caractères invisibles et inversions du sens d'écriture retirés ; la limite compte les caractères visibles, pour qu'un émoji ne soit jamais coupé en deux et que l'iPhone et le web acceptent les mêmes noms.
- Version web : une sauvegarde piégée (objet à la place d'un nombre, exercice nommé « __proto__ ») est refusée proprement au lieu de faire planter l'import.
### Sécurité
- Fuzzing : des milliers de textes et de fichiers aléatoires ou piégés (émojis, écritures arabe et japonaise, caractères de contrôle, injections HTML et SQL, nombres géants) envoyés à l'import, aux noms et aux traductions, sur l'iPhone et sur le web ; dans un vrai navigateur, ces pièges sont tapés dans le prénom, le nouvel exercice, les répétitions et l'import, puis tous les écrans sont parcourus à la recherche d'une injection.
- Analyse de code CodeQL (web et workflows) à chaque demande de fusion, en plus de celle de l'app à chaque version.
- Chaque version publiée joint sa preuve de provenance signée (Sigstore, `Muscu37.ipa.intoto.jsonl`).
### Outils
- Test : 12 touchers rapides tout contre le bord, puis un toucher à deux doigts, et les bords répondent encore.

## [2.6.0] – 2026-12-17
### Ajouts
- Planche des muscles : nouvelles zones jambier antérieur (avec les extenseurs des orteils), péroniers et adducteurs, sur les planches homme et femme.
- Programme de départ : relevés de pointes en Bas A et Bas B ; adducteurs (machine ou poulie) en superset avec la poulie fessiers (Bas A) ; rotation à la poulie pour les obliques (Haut B) ; développé incliné en Haut B la semaine A, pour travailler le pectoral haut 2 fois par semaine.
- Progrès : volume par muscle (séries par semaine, méthode fractionnelle), avec la zone conseillée de 10 à 20 séries et le nombre de séances où chaque muscle est principal.
- Progrès : minutes de cardio de la semaine lues dans Santé (Strava, Forme), objectif de 150 minutes.
- Version web au niveau de l'app : séance du jour, coach, résultats, XP et rangs, calendrier, poids, charges, programme, profil, export/import au même format.
### Corrections
- Coach : toucher les bords gauche et droit marche à tous les coups (un léger mouvement du doigt reste un toucher ; les touchers rapides ne sont plus perdus).
- Anglais : textes restés en français (suppression d'une séance, modification d'une séance enregistrée, « Refaire cette série », nom de séance dans le programme et les relances, sous-titre des étapes classiques, autorisation de l'appareil photo).
- Calendrier : l'icône « Aller à une date » en double est retirée.
### Outils
- Animations des 3 nouveaux exercices. 10 tests des bords du coach ; test de l'app en anglais qui relève tout texte resté en français ; contrôle des traductions avant chaque commit et dans la chaîne.
- Relance automatique aussi quand un lancement échoue à cause d'une tâche annulée faute de Mac.
- Si tu as modifié ton programme, les nouveaux exercices ne s'y ajoutent pas d'eux-mêmes : « Modifier » ou « Revenir au programme de départ ».

## [2.5.1] – 2026-12-16
### Corrections
- Chaîne : Gitleaks et Syft (inventaire des composants) utilisent leur binaire officiel publié sur GitHub (version fixée, empreinte vérifiée) au lieu de Docker Hub, qui refusait l'accès ; MobSF réessaie 3 fois.
- Contient toutes les nouveautés de la 2.5.0, qui n'a pas pu être publiée à cause de cette panne.

## [2.5.0] – 2026-12-16
### Ajouts
- Retour à la validation : onde sur le rond d'un exercice validé ; bandeau « exercice validé » ou « étape terminée » avec l'XP gagnée, ou la raison s'il n'y en a pas ; vibration, son de réussite façon casino et confettis (selon les réglages). Le bandeau ne bloque jamais l'écran et disparaît seul.
- Petit « ? » dans l'en-tête d'Aujourd'hui pour le mémo de la méthode (à la place de la bulle flottante).
### Modifications
- Onglets des séances : Haut A, Bas A, Haut B, Bas B (au lieu des jours).
- Changer de semaine A/B demande confirmation.
- Zones à toucher d'au moins 44 pt : jours du calendrier, chiffres des répétitions, pastille de semaine.
- Toucher la photo de profil ouvre directement le recadrage.
- Calendrier : « Revenir à aujourd'hui » sous le titre (ne chevauche plus les onglets Jour/Semaine/Mois/Année).
- Coach : toucher les bords de l'écran pour changer de page réagit à coup sûr (bande plus large, prioritaire sur le glissement).
### Outils
- Tests par étapes (logique → parcours → fluidité), un rapport par étape, relance d'une seule étape.
- Notes de version tirées du CHANGELOG ; RELEASING.md, INSTALL.md, README avec badges et captures.
- Toutes les actions GitHub verrouillées sur une version exacte ; note OpenSSF Scorecard chaque semaine.
- Vérifications locales avant envoi (format des messages, secrets, syntaxe Swift) dans .githooks.
- Tableau des étapes de test (logique, parcours, fluidité) sur la page de chaque lancement.
- Chaîne plus fiable : relance automatique quand GitHub n'a pas de Mac libre, envoi des rapports retenté et non bloquant, transitions coupées pendant les tests de parcours.

## [2.4.0] – 2026-12-16
### Ajouts
- En-tête figé avec grande photo sur Aujourd'hui, Rangs et Progrès ; photo agrandie et recadrable ; appareil photo, galerie ou fichiers.
- Coach : pages qui s'écartent comme des cartes (glisser ou toucher les bords), barre de progression par série cliquable, « Puis : » pour l'exercice suivant, chiffres des répétitions touchables.
- Progrès : vues Jour, Semaine, Mois, Année avec flèches, calendrier plein écran qui défile de haut en bas, aller à une date.
- Séances enregistrées modifiables (aujourd'hui et passées) : résultat, charge, ressenti, cocher, décocher, exercices en plus (sans XP).
- Étapes pour une seule séance ou dans le programme ; au plus 8 étapes rapportent de l'XP.
- Vacances et blessures : périodes avec confirmation la veille, sans relance ; visibles dans le calendrier ; export et réinitialisation à part.
- Entraînement en direct sur l'iPhone (iOS 26) : déclenche la Concentration Fitness, séance écrite une fois dans Santé.
- Réinitialisation et export au choix des données ; bouton d'aide réactivable dans le Profil.
### Modifications
- Une séance enregistrée garde au plus son XP ; records sur la charge enregistrée.
- Séances prévues dans l'ordre du programme (une séance manquée décale les suivantes).
- Mémo : repos des supersets et alternance A/B corrigés.
- Une séance ne reste pas ouverte plus de 6 h (rappels à 4 h, 5 h, 5 h 45).
### Corrections
- Une deuxième séance le même jour n'écrase plus la première.
- Décocher un exercice le retire vraiment (et son XP).
- Glisser dans le coach ne saute plus les repos des supersets.
- Supprimer une séance retire aussi l'entraînement de Santé.

## [2.1.0] – 2026-12-14
### Ajouts
- Langue : l'app suit la langue du téléphone (français ou anglais), y compris les messages de relance.
- File de séances : la séance proposée est celle qui suit la dernière faite, quel que soit le jour ; la semaine A/B change quand le cycle des séances est terminé.
- Après plus de 7 jours sans séance : choix « Continuer », « Recommencer le cycle » ou « Choisir une autre séance ». Après 14 jours : conseil de baisse des charges (2 % par semaine d'arrêt, entre 10 % et 40 %, pourcentage modifiable après 20 semaines), puis remontée progressive. Rien ne change sans accord.
- Échauffement en début de séance : cardio léger, puis 2 séries d'approche à ~50 % et ~70 % (réglable, se passe d'un toucher).
- Chronomètre de séance ; chaque série, repos et étape est chronométré (durée totale, temps actif, moyennes dans le résumé).
- Coach réductible en mini-barre (la séance continue) ; bouton « Terminer » : enregistrer ou abandonner.
- Enregistrement sans question : chaque série validée est gardée ; carte « Séance en cours » ; séance non terminée clôturée automatiquement le lendemain, avec son résumé.
- « Tu es toujours là ? » dans le ton choisi après plusieurs minutes sans action sur une série.
- Muscles travaillés : animation de l'exercice (squat, biceps, développé incliné) et planche anatomique homme ou femme avec les portions principales et de soutien pour les 25 exercices.
- Avatar avec anneau d'XP aux couleurs du rang et pastille du niveau ; silhouette neutre sans photo.
- Mémo de la méthode en bulle, en bas à droite de l'écran Aujourd'hui.
- Nouveaux sons de récompense, de niveau et de rang (originaux, façon jeu mobile) ; « Long bip » par défaut en fin de repos.
### Modifications
- Décompte des 5 dernières secondes de chaque repos, avec bip et vibration à chaque seconde ; l'app le joue même écran verrouillé (session audio en arrière-plan pendant le coach). La notification de secours part 5 s avant la fin avec tout le décompte.
- La flèche du coach réduit au lieu de fermer.
### Corrections
- Pas de son ni de vibration en fin de repos dans certains cas ; animation du minuteur saccadée pendant les bips (le son ne bloque plus l'affichage).
- Page Rangs très lente : les animations ne tournent plus hors de l'écran, les ombres sont calculées une seule fois.
- Santé : message clair quand l'installation n'a pas l'autorisation Santé (au lieu de « Accès refusé »).
### Outils
- Chaîne « SideStore avec Santé » : compile SideStore 0.6.4 avec le correctif HealthKit (10 lignes) et le publie en pré-version.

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
