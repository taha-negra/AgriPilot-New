# Rapport audit DB / Backend / Frontend - 2026-06-01

## Perimetre audite

- Base PostgreSQL locale `AgriSense`.
- Backend NestJS / TypeORM / PostgreSQL dans `agrisense-backend`.
- Frontend Flutter dans `agrisense_mobile_clean`.
- Flux controles : planification vers realisation, operations realisees, stocks, recoltes, lots de recolte, ventes, dashboard economique et couts.

## Constats principaux

### Base de donnees

Points controles et etat apres correction :

- Stocks negatifs : 0.
- Lots de recolte negatifs : 0.
- Lignes orphelines `operation_intrant` : 0.
- Lignes orphelines `operation_equipement` : 0.
- Lignes orphelines `operation_main_oeuvre` : 0.
- Operations planifiees executees sans operation reelle liee : 0.
- Operations reelles issues de la planification sans operation planifiee source : 0.
- Plans actifs dupliques par parcelle : 0.
- Operations executees encore visibles dans l'accueil : 0.
- Operations reelles sans date : 0.
- Recoltes avec quantite mais sans lot de stock : 0 apres correction.
- Ventes avec lot ou recolte source manquant : 0.
- Agregats de couts d'operation incoherents : 0.

### Probleme corrige

Deux operations historiques de recolte avaient une quantite recoltee mais aucune entree `recolte` / `lot_recolte` associee :

- `operation_agricole.id_operation = 10`
- `operation_agricole.id_operation = 272`

Elles ont ete reparees via l'API existante `PUT /operations/:id`, afin d'utiliser la logique metier normale. Les lots crees sont :

- operation 10 -> `lot_recolte` TOM-2026-001, 2.500 tonne, exploitation 7.
- operation 272 -> `lot_recolte` TOM-2026-002, 2.800 tonne, exploitation 27.

## Corrections backend appliquees

### RecolteService

Fichier : `agrisense-backend/src/recolte/recolte.service.ts`

Correction de `createFromOperation()` :

- L'ancien code essayait de lire `operation_agricole.id_exploitation`.
- Or `operation_agricole` ne possede pas cette colonne.
- La correction recupere maintenant l'exploitation via la parcelle :
  `operation_agricole -> parcelle.id_exploitation`.

Effet :

- La creation automatique d'une recolte depuis une operation de recolte ne declenche plus l'erreur SQL `column o.id_exploitation does not exist`.
- Le lot de recolte est correctement rattache a l'exploitation source.

### OperationService

Fichier : `agrisense-backend/src/operation/operation.service.ts`

Corrections appliquees :

- Normalisation plus robuste des libelles d'operation accentues ou mal encodes.
- Reconnaissance de `Recolte`, `Récolte` et cas mojibake/encoding degrade.
- Validation explicite de la recolte :
  - quantite recoltee > 0 ;
  - unite de recolte obligatoire ;
  - mode de recolte obligatoire.

## Verifications API

Endpoints verifies avec succes :

- `GET /operations/exploitation/55/historique`
- `GET /operations/exploitation/55/calendrier-reel`
- `GET /plans/exploitation/55/operations-a-faire`
- `GET /stocks/exploitation/55`
- `GET /lots-recolte/exploitation/55`
- `GET /ventes/exploitation/55`
- `GET /dashboard/exploitation/55`
- `GET /dashboard/parcelle/166/repartition-couts`
- `GET /analyses/parcelle/166/cout-fixe-mo?annee=2026`

## Tests executes

Backend :

- `npm run typecheck` : OK.
- `npm run build` : OK.
- `npm test -- --runInBand` : OK, 16 tests passes.
- `npm run repair:operation-costs` : OK, 0 incoherence detectee.

Frontend :

- `flutter analyze` : OK.
- `flutter test` : OK, tous les tests passent.
- `flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002` : OK.

## Conclusion

L'etat actuel est coherent sur les controles critiques executes :

- Les operations realisees sont bien historisees.
- Les recoltes avec quantite alimentent le stock de production via `lot_recolte`.
- Les liens planification -> operation reelle sont coherents.
- Les stocks ne sont pas negatifs.
- Les couts d'operations sont agreges correctement.
- Le frontend compile, s'analyse sans erreur et les tests passent.

Points a surveiller plus tard :

- La table `vente` conserve encore des colonnes historiques liees a la parcelle, en plus de la nouvelle logique par lot/recolte. Cela ne casse pas l'application mais devra etre clarifie lors d'une migration propre.
- Certains gros ecrans Flutter restent volumineux et pourront etre decoupes pour ameliorer la maintenabilite, sans urgence fonctionnelle.

## Passe complementaire - 2026-06-01

Une seconde passe d'audit a ete effectuee apres demande de controle complet.

### Probleme supplementaire corrige

Une ancienne operation agricole utilisait encore `origine_operation = manuel`.

Impact :

- Cette operation etait une operation reelle historique.
- Le filtre d'historique/calendrier reel ne prenait en compte que `realisation`, `saisie_libre` et `issue_planification`.
- Elle pouvait donc ne pas apparaitre dans les operations realisees.

Correction :

- `operation.service.ts` considere maintenant `manuel` comme une origine reelle historique.
- Les endpoints `historique` et `calendrier-reel` incluent aussi ces anciennes operations.
- Verification API : `GET /operations/exploitation/7/historique` contient maintenant les operations 9 et 10.

### Donnees historiques ajustees

Les operations de recolte historiques `10` et `272`, deja reparees en stock de production, ont ete requalifiees via l'API en `origine_operation = realisation`, car elles alimentent maintenant des lots de recolte.

### Normalisation metier ajoutee

`Protection phytosanitaire` est maintenant normalisee comme `Traitement phytosanitaire`, afin d'eviter des categories equivalentes dans le backend.

### Controles finaux

- Stocks negatifs : 0.
- Lots de recolte negatifs : 0.
- Liens planification / operation reelle casses : 0.
- Operations executees encore visibles dans l'accueil : 0.
- Recoltes avec quantite sans stock : 0.
- Recoltes sans lot : 0.
- Ventes avec lot casse : 0.

Endpoints controles avec succes :

- `GET /operations/exploitation/7/historique`
- `GET /operations/exploitation/27/historique`
- `GET /operations/exploitation/55/historique`
- `GET /operations/exploitation/55/calendrier-reel`
- `GET /plans/exploitation/55/operations-a-faire`
- `GET /stocks/exploitation/55`
- `GET /lots-recolte/exploitation/7`
- `GET /lots-recolte/exploitation/27`
- `GET /dashboard/exploitation/55`
- `GET /dashboard/parcelle/166/repartition-couts`

Tests supplementaires :

- `npm run typecheck` : OK.
- `npm run build` : OK.
- `npm test -- --runInBand` : OK.
- `npm run repair:operation-costs` : OK, 0 incoherence.
- `flutter analyze` : OK.
- `flutter test` : OK.
- `flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002` : OK.
