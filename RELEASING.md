# Publier une version

Tout est automatique ; il suffit de changer le numéro de version.

## Étapes
1. Travailler sur une branche, ouvrir une demande de fusion vers `main` : les tests tournent (logique, puis parcours même si la logique échoue). CodeQL Swift passe le lundi soir seulement.
2. Avant de fusionner, dans la même branche :
   - mettre le nouveau numéro dans `project.yml` (`CFBundleShortVersionString`, aux deux endroits), selon [SemVer](https://semver.org/lang/fr/) :
     correctif → `2.4.1`, nouveautés → `2.5.0`, changement qui casse les données → `3.0.0` ;
   - ajouter la section `## [2.5.0] – AAAA-MM-JJ` en tête de [CHANGELOG.md](CHANGELOG.md) (Ajouts, Modifications, Corrections).
3. Fusionner. La chaîne `Livraison` voit une version nouvelle et :
   - compile le candidat (`release candidat`) une fois les tests verts ;
   - lance MobSF et SBOM, plus Snyk et SonarQube Cloud si leur clé existe ;
   - attend la **validation manuelle** (environnement `production`) ;
   - atteste la provenance du `.ipa` et publie la version `v2.5.0` avec, comme notes, la section du CHANGELOG.
4. Sur l'iPhone : exporter ses données, puis installer (voir [INSTALL.md](INSTALL.md)).

## Si quelque chose échoue
- Rapports des tests : release `tests` (un fichier par étape : `logique.txt`, `parcours.txt`, `fluidite.txt`, captures, journal).
- Relancer une seule étape : *Actions › Livraison › Run workflow › etape*.
- « Aucune machine Mac libre en 15 min » (job annulé) : *Re-run failed jobs*, ça ne refait que l'étape annulée.
