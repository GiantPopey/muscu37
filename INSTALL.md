# Installer Muscu 3/7 sur l'iPhone (sans Mac)

L'app n'est pas sur l'App Store : on l'installe soi-même avec un identifiant Apple gratuit.
Les étapes 1 à 3 ne se font qu'une fois.

## 1. Installer SideStore (avec le correctif Santé)
SideStore installe et renouvelle les apps depuis l'iPhone. La version « avec Santé » permet à Muscu 3/7 de lire tes pesées et d'écrire tes séances dans Santé.
Voir [scripts/sidestore-healthkit/LISEZMOI.md](scripts/sidestore-healthkit/LISEZMOI.md).

## 2. Activer LocalDevVPN
SideStore a besoin de LocalDevVPN pour signer les apps sur l'iPhone. Ouvre LocalDevVPN et active-le avant chaque installation ou renouvellement.

## 3. Télécharger l'app
Dans les [versions publiées](../../releases/latest), télécharge `Muscu37.ipa` (et, si tu veux vérifier, `Muscu37.ipa.sha256`).

## 4. Installer
Dans SideStore : **+** › **Fichier** › choisis `Muscu37.ipa`, puis saisis toi-même ton identifiant Apple si on te le demande.

## Mettre à jour
1. Dans l'app : **Profil › Mes données › Exporter mes données…** (par précaution).
2. Recommence les étapes 3 et 4 avec la nouvelle version : tes données restent.

## Bon à savoir
- Avec un identifiant gratuit, l'app doit être renouvelée tous les 7 jours (SideStore le fait, LocalDevVPN activé).
- Tes données restent sur l'iPhone. Si l'app est supprimée, elles sont perdues : exporte-les de temps en temps.
- Vérifier l'origine du fichier : `gh attestation verify Muscu37.ipa -R GiantPopey/muscu37`.
