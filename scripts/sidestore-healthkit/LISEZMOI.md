# SideStore avec Santé (HealthKit)

**Pourquoi ?** Avec un identifiant Apple gratuit, les outils d'installation (Sideloadly, SideStore stock) ne demandent pas à Apple d'activer Santé pour l'app : le profil de signature revient sans Santé, et iOS refuse l'accès avant même d'afficher la demande.

**Le correctif** (`healthkit.patch`, 10 lignes, repris de [scootsy/HIIT](https://github.com/scootsy/HIIT), licence MIT) ajoute la capacité HealthKit (`HK421J6T7P`) à la liste de ce que SideStore demande à Apple, pour les comptes gratuits et payants. Il ne touche ni à la connexion Apple, ni au réseau. `check/main.swift` vérifie la liste avant chaque build.

**État** : **confirmé le 15/12/2026** sur iPhone (iOS 26.5) avec un compte Apple gratuit : la fenêtre d'autorisation Santé s'affiche et Muscu 3/7 apparaît dans Santé.

## Installation (une fois)

1. Sur le PC : installer [iloader](https://github.com/nab138/iloader) (outil libre), brancher l'iPhone, se connecter avec son identifiant Apple **dans iloader** (personne d'autre ne le voit), choisir « Installer SideStore ».
2. Sur l'iPhone : installer LocalDevVPN, l'activer, ouvrir SideStore et s'y connecter avec le même identifiant. **LocalDevVPN a été retiré de l'App Store le 10/12/2026.** Dans l'UE, l'installer depuis AltStore PAL avec la source https://localdevvpn-repo.surge.sh/repo.json (miroir de adp.se2crid.me, qui ne répond plus ; paquet signé par Apple, éditeur Coxson Engineering LLC), ou le retélécharger via App Store › compte › Achats s'il a déjà été installé. Ne pas le supprimer ensuite.
3. Télécharger `SideStore-0.7.0-nightly-cd260851-HealthKit.ipa` depuis la pré-version « sidestore-healthkit » du dépôt. Dans SideStore : My Apps → **+** → **Fichier** (pas URL : en URL, SideStore prend le nom du fichier pour l'identifiant et refuse). Le nom sous l'icône devient **SideStore HK**.
4. Installer Muscu 3/7 avec SideStore HK (My Apps → **+** → `Muscu37.ipa`). C'est à ce moment que SideStore demande Santé à Apple.
5. Dans Muscu 3/7 : Profil → Santé → activer. La fenêtre d'autorisation d'Apple doit s'afficher.

**Renouvellement** : SideStore renouvelle les apps depuis l'iPhone (VPN activé), sans PC.

**Retour arrière** : réinstaller le SideStore officiel (Nightly) avec iloader de la même façon.

## Réglages SideStore qui ont marché (15/12/2026, iPhone iOS 26.5)
- SideStore installé par iloader : **Nightly** (jamais « Stable » = 0.6.4, connexion cassée). Jumelage placé par iloader (Gérer le fichier de jumelage › Placer).
- Settings › Pairing File Management : appui long sur « Remote Pairing File » › **Set as Preferred** (Lockdown échoue en « Broken pipe »).
- Settings › Connection Config : Use Local VPN activé, **Device IP = 10.7.0.1**.
- Connexion Apple : User Customizations › On-Device Anisette **désactivé**, serveur **n° 5 « SideStore (New) »** (depuis le 19/12/2026 ; mac-ani.jkcoxson.com donnait « -22410 »), Anisette Client Configuration › Remote Server Sync › **Fetch** puis **Save as Overrides**, Reset adi.pb, fermer et rouvrir SideStore.
- Installer les IPA par My Apps › « + » › **Fichier** (pas URL : cette version prend alors le nom du fichier pour identifiant et refuse l'installation).
- Extensions : SideStore HK → « Remove App Extensions » ; Muscu 3/7 → « Keep App Extensions (Register App ID for Each Extension) » pour garder le widget et la Live Activity.
- Après le remplacement par SideStore HK, il faut se reconnecter avec l'identifiant Apple.
