# DESIGN.md · Muscu 3/7

Règles de design de l'app, à respecter pour tout nouvel écran (format inspiré d'Awesome DESIGN.md).
Maquettes de référence : « Muscu 3/7 – Maquettes retenues v2 » (seuls les écrans validés y figurent).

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
- Cartes : coins 18 pt continus, fond blanc, pas d'ombre (sauf éléments flottants).
- Bouton principal : capsule framboise pleine, texte blanc ; un seul par écran.
- Bouton secondaire : capsule claire, texte encre.
- Barre d'onglets façon App Store : Aujourd'hui, Rangs, Progrès.
- Avatar : anneau d'XP aux couleurs du rang + pastille du niveau ; silhouette grise sans photo.
- Éléments flottants : mini-barre du coach (matériau translucide, coins 20 pt) et bulle du mémo (cercle framboise 56 pt).
- Coach : anneau de minuteur façon Horloge ; décompte des 5 dernières secondes en framboise.

## Illustrations
- Animations d'exercice : bonhomme noir façon sticker (contour blanc), muscle travaillé en framboise, poids gris, boucle sans son, rythme 2 s / 1 s.
- Planches anatomiques : illustrations sous licence (homme, femme), portions coloriées sans déborder des traits.
- Rangs : personnages sur montures (style à finaliser, pas de 3D).

## Vocabulaire
« Étape » (pas « bloc »), « Force » (pas « lourd »), « Superset », « 3/7 », « Classique ». Tutoiement, phrases courtes.

## Mouvement et son
Animations courtes et douces ; rien ne tourne hors de l'écran. Sons désactivables séparément (minuteur, récompenses). La musique baisse mais ne s'arrête pas.
