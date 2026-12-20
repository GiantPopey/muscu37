# Installer Muscu 3/7 sur l'iPhone

L'app n'est pas sur l'App Store : on l'installe soi-même avec un identifiant Apple gratuit, grâce à **SideStore** (version « HK », qui sait demander Santé à Apple).
Il faut un PC **une seule fois** (étape A). Ensuite tout se fait sur l'iPhone.

Ton mot de passe Apple et les codes de connexion ne se saisissent **que** dans iloader et dans SideStore, jamais ailleurs.

| Outil | Où | À quoi il sert |
|---|---|---|
| iTunes (Windows seulement) | PC | Fournit le pilote qui permet au PC de parler à l'iPhone |
| [iloader](https://github.com/nab138/iloader) | PC | Pose SideStore et le fichier de jumelage sur l'iPhone |
| AltStore PAL (UE) | iPhone | Boutique alternative officielle, pour installer LocalDevVPN |
| LocalDevVPN | iPhone | Permet à SideStore de signer les apps sur l'iPhone |
| SideStore HK | iPhone | Installe et renouvelle Muscu 3/7, avec Santé |

## A. Sur le PC (une fois)
1. **Windows** : installer iTunes (le pilote de l'iPhone est fourni avec). Sur Mac, rien à installer ; sur Linux, `usbmuxd` est souvent déjà là.
2. Installer **iloader** depuis sa page GitHub ou iloader.app uniquement (ce sont les seules sources officielles).
3. Brancher l'iPhone en USB, le déverrouiller, accepter « Faire confiance à cet ordinateur ».
4. Dans iloader : se connecter avec son identifiant Apple, choisir **Installer SideStore** (version **Nightly**, jamais « Stable »). iloader pose aussi le fichier de jumelage (sinon : Gérer le fichier de jumelage › Placer).

## B. Sur l'iPhone : LocalDevVPN (une fois)
LocalDevVPN n'est plus sur l'App Store depuis le 10/12/2026.
- **Déjà installé un jour ?** App Store › ton compte › Achats › le retélécharger.
- **Sinon (UE)** : installer **AltStore PAL** depuis le site altstore.io dans Safari (iPhone dans l'UE, iOS 17.4 ou plus, compte App Store de l'UE, sans VPN ; Apple affiche plusieurs avertissements à accepter ; voir sur le site s'il y a un abonnement). Dans AltStore PAL : Sources › **+** › `https://localdevvpn-repo.surge.sh/repo.json`, puis installer LocalDevVPN (éditeur Coxson Engineering LLC).
- Ouvrir LocalDevVPN et l'**activer**. Ne pas le supprimer ensuite.

## C. Sur l'iPhone : SideStore (une fois)
1. Ouvrir SideStore, se connecter avec le même identifiant Apple.
2. Réglages qui marchent (iOS 26.5) :
   - **Settings › Pairing File Management** : appui long sur « Remote Pairing File » › **Set as Preferred**.
   - **Settings › Connection Config** : Use Local VPN activé, **Device IP = 10.7.0.1**.
   - **Serveur Anisette : n° 5 « SideStore (New) »** (c'est celui qui marche depuis le 19/12/2026).
3. Remplacer SideStore par **SideStore HK** (nécessaire pour Santé) : télécharger `SideStore-0.7.0-nightly-cd260851-HealthKit.ipa` depuis la pré-version « sidestore-healthkit » du dépôt, puis SideStore › My Apps › **+** › **Fichier** (pas URL). Le nom sous l'icône devient **SideStore HK**. Se reconnecter avec l'identifiant Apple. Pour SideStore HK lui-même, choisir « Remove App Extensions ».
   Détails et retour arrière : [scripts/sidestore-healthkit/LISEZMOI.md](scripts/sidestore-healthkit/LISEZMOI.md).

## D. Installer Muscu 3/7
1. Télécharger `Muscu37.ipa` dans les [versions publiées](../../releases/latest) (ou le fichier envoyé par Claude).
2. LocalDevVPN activé › SideStore HK › My Apps › **+** › **Fichier** › `Muscu37.ipa`.
3. À la question des extensions : **Keep App Extensions (Register App ID for Each Extension)** (widget et chrono sur l'écran verrouillé).

## E. Dans Muscu 3/7 (une fois)
1. **Santé** : Profil › Connecter à Santé › activer, puis accepter la fenêtre d'Apple.
2. **Sauvegarde automatique** (2.10.1 ou plus) : Profil › Sauvegarde automatique › **Dossier des copies** › Explorer › iCloud Drive › créer « Muscu37 » › l'ouvrir › **Ouvrir**. Après chaque séance, une copie y est rangée (les 10 dernières sont gardées).

## Mettre à jour
1. Par précaution : Profil › Mes données › Exporter mes données… (ou vérifier qu'une copie récente est dans « Restaurer une sauvegarde »).
2. Refaire l'étape D avec la nouvelle version : tes données restent.

## Réinstaller après suppression de l'app
Refaire D, puis E. Ensuite Profil › **Restaurer une sauvegarde** › choisir la copie la plus récente › confirmer.

## Erreurs connues
- **SideStore « -22410 » à la connexion** : choisir le serveur Anisette n° 5 « SideStore (New) », puis se reconnecter.
- **Installation refusée en passant par une URL** : toujours **+** › **Fichier**.
- **Lockdown « Broken pipe »** : Remote Pairing File en préféré (étape C.2).
- **Rien ne s'installe ni ne se renouvelle** : LocalDevVPN est-il activé ?

## Bon à savoir
- Avec un identifiant gratuit, les apps expirent au bout de 7 jours : SideStore HK les renouvelle depuis l'iPhone (LocalDevVPN activé), sans PC.
- Un identifiant gratuit permet 10 identifiants d'app par 7 jours : éviter les installations répétées d'apps différentes.
- Vérifier l'origine du fichier : `gh attestation verify Muscu37.ipa -R GiantPopey/muscu37`.
