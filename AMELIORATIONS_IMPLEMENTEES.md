# Ameliorations implementees

Date : 18 mai 2026

## Corrections appliquees

### Script de reparation controlee des couts d'operations

Fichier cree :
- `agrisense-backend/scripts/repair-operation-cost-aggregates.js`

Scripts npm ajoutes :
- `npm run repair:operation-costs`
- `npm run repair:operation-costs:apply`

Le script :
- fonctionne en dry-run par defaut ;
- liste les operations dont les agregats economiques ne correspondent pas aux lignes ressources ;
- corrige uniquement avec `--apply` ;
- ne modifie pas les snapshots d'intrants, main-d'oeuvre, equipements, stocks ou mouvements ;
- met a jour uniquement les agregats dans `operation_agricole`.

Colonnes corrigees par le script :
- `cout_main_oeuvre`
- `cout_main_oeuvre_permanente`
- `cout_main_oeuvre_occasionnelle`
- `cout_equipement`
- `cout_intrants`
- `cout_operation`
- `cout_total_operation`

Justification : ces colonnes sont des agregats derives. Les lignes ressources restent la source auditable de detail.

### Reparation de la base locale

Dry-run avant correction :
- Operations incoherentes : 4.
- Operations concernees : 9, 10, 12, 103.

Application :
- Operations corrigees : 4.
- Operations incoherentes apres correction : 0.

Details :
- operation 9, parcelle 19, Preparation du sol : total calcule 220.00 MAD.
- operation 10, parcelle 21, Recolte : total calcule 1533.00 MAD.
- operation 12, parcelle 27, Recolte : total calcule 1533.00 MAD.
- operation 103, parcelle 28, Irrigation : total calcule 84.00 MAD.

### Verification BD apres correction

Controles effectues :
- Stocks negatifs : 0.
- Plans actifs dupliques : 0.
- Operations planifiees executees sans operation reelle : 0.
- Operations reelles issues de planification sans operation planifiee : 0.
- Operations executees encore visibles dans l'accueil : 0.
- Parcelles sans culture associee : 0.
- Agregats de couts restants incoherents : 0.

## Fichiers modifies

- `agrisense-backend/scripts/repair-operation-cost-aggregates.js`
- `agrisense-backend/package.json`
- `AUDIT_AGRISENSE_COMPLET.md`
- `AMELIORATIONS_IMPLEMENTEES.md`
- `RECOMMANDATIONS_FUTURES.md`

## Impact fonctionnel

Les couts historiques affiches dans les operations, historiques, calendriers reels et tableaux de bord peuvent maintenant s'appuyer sur des agregats coherents avec les ressources saisies.

Le script reste reutilisable pour auditer la base sans mutation, puis appliquer une correction controlee si une incoherence similaire reapparait.

## Tests et validations

Resultats de validation finale :
- `npm run typecheck` : reussi.
- `npm run build` : reussi.
- `npm test -- --runInBand` : reussi, 3 suites et 16 tests passes. Les logs 400/429/500 observes sont ceux des tests du filtre HTTP et sont attendus.
- `flutter analyze` : reussi, aucune issue.
- `flutter test` : reussi, 26 tests passes.
- `flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002` : reussi, build web genere.

Smoke tests BD/API :
- Login compte demo `demo.riche@agrisense.test` : reussi via API.
- Stocks negatifs : 0.
- Plans actifs dupliques : 0.
- Operations planifiees executees sans operation reelle : 0.
- Operations reelles issues de planification sans operation planifiee : 0.
- Operations executees encore visibles dans l'accueil : 0.
- Operations reelles issues de la planification : 1.
- Agregats economiques restants incoherents : 0.

Smoke test UI web :
- Build Flutter servi temporairement en local sur `127.0.0.1:8090`, puis serveur arrete apres test.
- Connexion au compte demo riche : reussie.
- Accueil : charge avec parcelles et contexte exploitation.
- Planification : charge avec selection de parcelle et calendrier actif.
- Operations agricoles : charge avec acces calendrier des realisations et historique.
- Calendrier des realisations : affiche une vraie vue calendrier avec selection de parcelle.
- Historique : affiche une liste d'operations realisees par parcelle.
- Intrants & Stocks : charge les articles de stock.
- Main-d'oeuvre : charge les salaries permanents avec cout horaire et CNSS.
- Equipements & materiels : charge les equipements permanents et couts horaires.
- Erreurs console pendant ce parcours : aucune erreur ou alerte relevee.
