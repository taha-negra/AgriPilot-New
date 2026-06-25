# AgriSense - Fichier de continuation de conversation

Ce fichier resume le travail realise et le contexte actuel afin de continuer le projet AgriSense dans une autre discussion sans repartir de zero.

## Projet et environnement

Projet officiel utilise pendant cette conversation :

`C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

Stack :

- Backend : NestJS, TypeORM, PostgreSQL
- Frontend : Flutter
- API : REST avec Swagger
- Backend local : `http://localhost:3002`
- Frontend web local : `http://localhost:5556`

Important : un autre dossier a parfois ete le cwd de Codex, mais le vrai projet a modifier est celui indique ci-dessus.

## Modules concernes dans la conversation

Les sujets traites au fil de la conversation ont couvert :

- Planification culturale
- Operations agricoles realisees
- Liaison volontaire Planification -> Operation realisee
- Stocks et mouvements de stock
- Main-d'oeuvre permanente et occasionnelle
- Equipements et materiels agricoles
- Carburant
- Gestion economique
- Ventes / recoltes / stock de production
- Marges, couts, historique economique
- UI globale, accueil, meteo, navigation
- Inscription et parcours multi-etapes
- Compte demo / donnees de simulation
- Audit backend / frontend / base de donnees

## Decisions metier importantes

### Planification

- La planification reste distincte des operations realisees.
- Une operation planifiee ne devient realisee que si l'utilisateur clique volontairement sur `Realiser` / `Enregistrer comme realisee`.
- Les calendriers restent separes :
  - calendrier previsionnel ;
  - calendrier reel des operations realisees.
- Les stades de culture ne sont pas des operations.
- Les dates techniques des operations sont calculees relativement a J0.
- La date optimale de mise en place de la culture ne doit etre controlee qu'avant la generation du calendrier.

### Operations agricoles realisees

- Une operation agricole reelle represente ce qui a ete fait au champ.
- Les operations doivent creer des traces reelles dans l'historique et le calendrier reel.
- Les intrants, carburants et ressources consommees doivent venir du stock.
- Il ne doit pas exister de logique `hors stock` pour le carburant : le carburant utilise doit etre dans le stock.
- Si une operation est modifiee, les mouvements de stock doivent etre corriges de maniere coherente.
- La main-d'oeuvre occasionnelle est prise en compte directement dans le cout de l'operation.
- La main-d'oeuvre permanente ne doit pas etre imputee directement comme cout d'operation ; elle est traitee ensuite comme cout fixe impute par parcelle.

### Main-d'oeuvre

- La base de main-d'oeuvre concerne la main-d'oeuvre permanente.
- La main-d'oeuvre occasionnelle reste saisie au niveau des operations uniquement.
- Pour les permanents :
  - CNSS ;
  - salaire mensuel ;
  - cotisations sociales ;
  - cout horaire automatique ou personnalise ;
  - categorie / statut puis role dynamique.
- Une logique d'imputation ABC a ete demandee pour repartir les couts fixes mensuels de main-d'oeuvre permanente par parcelle selon les heures d'operations.

### Equipements

- Les equipements permanents viennent d'une base de materiels agricoles.
- Le referentiel machines a ete remplace par une base technico-economique indicative.
- La valeur residuelle retenue est 33% pour tous.
- Les reparations sont calculees comme pourcentage du prix d'achat.
- Les machines d'occasion doivent tenir compte de la duree utile restante et d'un cout de reparation potentiellement augmente.
- Dans les operations, l'utilisateur doit pouvoir choisir librement les equipements et intrants ; les recommandations peuvent apparaitre en haut, mais ne doivent pas bloquer le choix.

### Gestion economique

- La gestion economique est dans la barre de navigation, a la place de l'ancien onglet stock.
- Dans le hub `Gestion economique`, on ne choisit pas la parcelle tout de suite.
- Le choix de parcelle se fait apres l'entree dans `Couts`, `Ventes` ou `Marges`.
- Les ventes ne doivent plus etre strictement une relation directe parcelle -> vente.
- La logique correcte demandee :
  - parcelle -> recolte / entree dans le stock de production ;
  - stock de production -> vente.
- Chaque entree de stock de recolte doit mentionner la parcelle source.
- Les ventes doivent utiliser le stock de production.

## Dernier travail realise : interface Marge

La derniere fonctionnalite implementee concerne l'interface `Marge` dans la gestion economique.

Objectif :

- garder l'ecran Marge existant ;
- ajouter deux actions pour chaque parcelle :
  - `Details` ;
  - `Historique` ;
- ne pas creer de nouveau module principal.

### Endpoints backend ajoutes

Dans `agrisense-backend/src/analyse-economique/analyse-economique.controller.ts` :

- `GET /gestion-economique/parcelles/:idParcelle/marge-details`
- `GET /gestion-economique/parcelles/:idParcelle/historique`

Ces routes sont portees par `GestionEconomiqueParcellesController`.

### Service backend enrichi

Dans `agrisense-backend/src/analyse-economique/analyse-economique.service.ts` :

- ajout de la recuperation du contexte parcelle ;
- ajout du detail des ventes liees a la parcelle ;
- ajout du detail des couts d'operations de la parcelle ;
- ajout du calcul detaille de marge ;
- ajout de l'historique economique annuel.

Le detail de marge retourne :

- parcelle ;
- culture ;
- variete ;
- surface ;
- recettes totales ;
- charges directes ;
- couts fixes imputes si disponibles ;
- marge brute ;
- marge complete ;
- ventes ;
- couts d'operations ;
- synthese des charges.

L'historique retourne par annee :

- recettes ;
- charges directes ;
- couts fixes imputes ;
- charges totales ;
- marge brute ;
- marge complete ;
- statut `PROVISOIRE` ou `FINAL`.

### Module backend modifie

Dans `agrisense-backend/src/analyse-economique/analyse-economique.module.ts` :

- ajout de `GestionEconomiqueParcellesController` dans la liste des controllers.

### Frontend Flutter modifie

Fichiers concernes :

- `agrisense_mobile_clean/lib/services/economic_margin_api.dart`
- `agrisense_mobile_clean/lib/screens/margins_screen.dart`
- `agrisense_mobile_clean/lib/screens/margin_details_screen.dart`
- `agrisense_mobile_clean/lib/screens/margin_year_history_screen.dart`

Ajouts :

- modele Flutter `EconomicMarginDetails`
- modele Flutter `EconomicMarginYearHistory`
- appel API `marginDetails`
- appel API `parcelHistory`
- ecran `MarginDetailsScreen`
- ecran `MarginYearHistoryScreen`

Dans `margins_screen.dart` :

- ajout des boutons `Details` et `Historique` ;
- correction recente : `Historique` ne doit pas apparaitre comme onglet actif.
- Les deux actions ont maintenant un poids visuel similaire.
- Seul le switch `Tableau / Graphique` doit avoir une couleur d'etat actif.
- La vue graphique ne duplique plus les boutons `Details` / `Historique`.

## Derniere correction UI demandee

Probleme signale :

`Historique` semblait etre l'onglet selectionne par defaut a cause de sa couleur verte.

Correction appliquee :

- `Historique` n'est plus un bouton plein vert.
- `Details` et `Historique` sont tous les deux des actions secondaires.
- La page Marge est plus claire :
  - selection de vue : `Tableau / Graphique` ;
  - actions : `Details / Historique`.

Fichier modifie :

`agrisense_mobile_clean/lib/screens/margins_screen.dart`

## Validations executees recemment

Commandes executees avec succes apres les modifications Marge :

```bash
npm run typecheck
npm run build
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

Resultats :

- Backend typecheck : OK
- Backend build : OK
- Flutter analyze : OK
- Flutter tests : OK
- Flutter web release build : OK

Smoke tests API effectues :

```http
GET http://localhost:3002/gestion-economique/parcelles/176/marge-details?annee=2026
GET http://localhost:3002/gestion-economique/parcelles/176/historique
```

Les deux endpoints ont repondu correctement avec des donnees reelles.

Exemple de parcelle testee :

- id parcelle : `176`
- nom : `Parcelle Est - Pomme de terre`
- recettes : `241920`
- couts fixes imputes disponibles : oui
- statut : `PROVISOIRE`

## Serveurs locaux

Backend relance sur :

`http://localhost:3002`

Frontend web existant detecte sur :

`http://localhost:5556`

Le frontend a ete reconstruit avec :

```bash
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

Si la page ne montre pas les dernieres modifications, rafraichir le navigateur ou relancer le serveur web qui sert `build/web`.

## Points sensibles a surveiller ensuite

### Historique operations depuis planification

Des problemes avaient ete signales :

- operation realisee depuis planification affiche un message de succes mais n'apparait pas dans l'historique ;
- operation planifiee consideree comme realisee alors que l'operation reelle n'a pas ete tracee ;
- erreurs SQL autour de colonnes comme `id_exploitation`.

Il faut continuer a verifier :

- transaction complete lors de la creation d'une operation reelle ;
- creation effective en base ;
- affichage dans historique ;
- affichage dans calendrier reel ;
- mise a jour de l'operation planifiee uniquement si l'operation reelle est bien creee.

### Stocks

Regle forte :

- tout intrant consomme doit venir du stock ;
- tout carburant consomme doit venir du stock ;
- aucune consommation hors stock ;
- modification d'operation = correction coherente des mouvements de stock.

Verifier particulierement :

- sorties de stock ;
- recalcul en cas de modification ;
- pas de stock negatif ;
- snapshots prix / quantites.

### Recolte et ventes

Regle demandee :

- la recolte doit entrer dans le stock de production ;
- chaque entree de stock doit mentionner la parcelle source ;
- la vente doit sortir du stock de production ;
- ne pas garder une logique vente directement par parcelle si elle contredit cette architecture.

### Cout fixe de main-d'oeuvre permanente

Un service d'analyse economique a ete demande pour :

`GET /analyses/parcelle/:idParcelle/cout-fixe-mo?annee=YYYY`

Formule :

```text
cout_impute_mois = masse_salariale_mensuelle * (heures_parcelle / heures_totales_exploitation)
```

Si `heures_totales_exploitation = 0`, cout impute = 0.

Verifier que cette logique alimente bien les couts fixes imputes utilises dans les marges.

### UI

Principes retenus :

- theme vert/blanc agricole ;
- ne pas surcharger l'accueil ;
- naviguer parcelle par parcelle avec fleches quand il y a plusieurs parcelles ;
- ajouter des retours en haut des pages profondes ;
- profil visible en haut des pages importantes ;
- les boutons d'action ne doivent pas ressembler a des onglets actifs.

## Rapports markdown deja demandes / potentiellement presents

Des rapports markdown avaient ete demandes ou crees pendant l'audit :

- `AUDIT_AGRISENSE_COMPLET.md`
- `AMELIORATIONS_IMPLEMENTEES.md`
- `RECOMMANDATIONS_FUTURES.md`
- rapports de continuation / export de travail

Verifier leur existence dans la racine du projet si besoin.

## Resume rapide pour le prochain assistant

Tu reprends AgriSense dans le dossier :

`C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

Dernier etat valide :

- backend build OK ;
- Flutter analyze OK ;
- Flutter tests OK ;
- Flutter web build OK ;
- endpoints Marge `marge-details` et `historique` fonctionnels ;
- interface Marge corrigee pour eviter que `Historique` ressemble a l'onglet actif.

Priorites probables ensuite :

1. Tester visuellement la nouvelle page Marge sur un compte demo.
2. Continuer la correction de l'enregistrement d'operations realisees depuis la planification si des traces manquent dans l'historique.
3. Verifier la coherence stock -> operation -> recolte -> vente.
4. Continuer la gestion economique avec l'analyse toutes parcelles et l'historique mixte ventes + operations.
5. S'assurer que les couts sont separes proprement :
   - intrants ;
   - carburant ;
   - equipements ;
   - main-d'oeuvre occasionnelle ;
   - main-d'oeuvre permanente imputee ;
   - autres.

