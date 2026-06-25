# Recommandations futures AgriSense

Date : 18 mai 2026

## Priorite 1 - Fiabilite production

### Remplacer progressivement les migrations runtime

Constat : plusieurs services creent ou enrichissent le schema au demarrage. C'est pratique pour le prototype, mais risqué en production.

Recommandation :
- introduire des migrations TypeORM versionnees ;
- garder les guards runtime uniquement comme protection transitoire ;
- documenter chaque changement de schema.

Benefice :
- schema auditable ;
- deploiements plus previsibles ;
- rollback et revue plus simples.

### Renforcer les tests transactionnels

Ajouter des tests d'integration couvrant :
- operation avec intrants et sortie de stock ;
- operation avec carburant venant du stock ;
- operation avec main-d'oeuvre permanente et occasionnelle ;
- operation avec plusieurs equipements ;
- operation issue de la planification ;
- echec stock insuffisant sans marquer la planification comme executee.

Benefice :
- protection contre les incoherences economiques et stocks ;
- confiance accrue avant demo ou soutenance.

### Ajouter un check regulier des agregats economiques

Le script `repair-operation-cost-aggregates.js` peut etre utilise en dry-run dans une commande CI ou une verification manuelle.

Recommandation :
- executer `npm run repair:operation-costs` regulierement ;
- ne jamais appliquer automatiquement en production sans validation.

## Priorite 2 - Maintenabilite frontend

### Decouper les gros ecrans Flutter

Fichiers prioritaires :
- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/screens/intrants_stock_screen.dart`

Approche recommandee :
- extraire les cartes operations ;
- extraire les widgets calendrier ;
- extraire les formulaires ressources ;
- extraire la logique de formatage date/cout/statut ;
- garder les ecrans comme orchestration, pas comme stockage de toute la logique.

Benefice :
- corrections plus rapides ;
- moins de regressions UI ;
- lisibilite nettement meilleure.

### Centraliser les appels API et modeles

Verifier que chaque endpoint backend a un modele frontend clair et que les champs obsoletes ne sont plus consommes.

Benefice :
- moins d'erreurs silencieuses ;
- meilleure compatibilite quand les DTO evoluent.

## Priorite 3 - Maintenabilite backend

### Extraire des services domaine

Services candidats :
- calcul des couts ;
- gestion des stocks et mouvements ;
- liaison planification -> operation reelle ;
- calculs equipements et carburant ;
- templates agronomiques.

Benefice :
- services NestJS moins volumineux ;
- tests unitaires plus cibles ;
- logique metier plus claire.

### Clarifier les anciens modules operation-ressources

Les modules `operation-intrant`, `operation-main-oeuvre` et `operation-equipement` coexistent avec une logique operation plus complete.

Recommandation :
- inventorier les appels frontend restants ;
- conserver seulement les endpoints encore utiles ;
- documenter les endpoints historiques ;
- supprimer uniquement apres verification de non-utilisation.

## Priorite 4 - Produit et UX

### Tester le parcours demo complet avec utilisateurs

Parcours a observer :
- creation parcelle/culture ;
- generation planification ;
- modification d'une operation planifiee ;
- execution depuis la planification ;
- operation libre ;
- ajout intrants, main-d'oeuvre, equipements ;
- lecture du calendrier reel ;
- lecture de l'historique par parcelle ;
- interpretation des couts.

Objectif :
- identifier les zones trop longues ou trop techniques ;
- ajuster les textes d'aide ;
- reduire la charge cognitive.

### Simplifier progressivement le formulaire Operation agricole

L'ecran est fonctionnel mais dense. Recommandation :
- utiliser une progression par blocs ;
- afficher seulement les sections necessaires selon la categorie ;
- garder un recapitulatif final tres lisible ;
- ajouter des messages agricoles courts, pas seulement techniques.

## Priorite 5 - Validation agronomique

### Faire valider les templates techniques

Les modeles pour oignon, tomate, pomme de terre et courge doivent etre relus par un expert agricole local.

Points a valider :
- fenetres optimales ;
- offsets J0 ;
- instructions courtes ;
- signes a verifier ;
- operations de surveillance ;
- logique zone littorale/interieure pour tomate ;
- sous-types courge.

Benefice :
- credibilite agronomique ;
- reduction du risque de conseil trop rigide ou inexact.

## Non recommande immediatement

Ne pas lancer maintenant :
- une refonte complete de l'architecture ;
- un changement massif des schemas de tables ;
- une nouvelle logique agronomique non validee ;
- un tableau de bord economique complexe supplementaire ;
- une suppression rapide des anciens endpoints sans analyse d'usage.

Ces sujets sont pertinents, mais demandent une decision produit ou une passe technique dediee.

