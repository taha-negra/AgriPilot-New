# Rapport PFE - Conception et realisation de l'application AgriSense

Date de l'analyse : 05/06/2026  
Projet analyse : AgriSense  
Racine du projet : `C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

## A. Resume executif

AgriSense est une application de gestion technico-economique des exploitations agricoles. Elle vise a centraliser les informations essentielles d'une exploitation : parcelles, cultures, planification culturale, operations agricoles reellement realisees, stocks, recoltes, ventes, main-d'oeuvre, equipements et analyses economiques.

Le probleme auquel repond AgriSense est la fragmentation des donnees agricoles. Dans une exploitation, les informations sont souvent dispersees entre carnet papier, memoire de l'agriculteur, factures, observations terrain et fichiers separes. Cette dispersion rend difficile le suivi des couts reels, des intrants consommes, des taches prevues, de la main-d'oeuvre mobilisee, du stock restant et de la rentabilite par parcelle.

La solution proposee par AgriSense est une plateforme numerique composee :

- d'un backend REST NestJS connecte a PostgreSQL ;
- d'un frontend Flutter utilisable en interface mobile/web ;
- d'une API documentee avec Swagger ;
- de modules metier agricoles relies entre eux autour de la parcelle et de l'exploitation.

Les utilisateurs cibles sont principalement :

- l'exploitant agricole ;
- le gestionnaire d'exploitation ;
- le technicien agricole ;
- l'ingenieur agronome ou agro-economiste qui suit une exploitation.

La valeur ajoutee principale d'AgriSense est de transformer les enregistrements agricoles quotidiens en informations de gestion : cout par operation, cout par parcelle, repartition des charges, suivi du stock, valorisation des recoltes, ventes, marges futures et pilotage de campagne.

Etat actuel observe dans le code :

- les modules de base sont presents et fortement avances ;
- la planification et les operations realisees sont distinguees ;
- les operations peuvent consommer des intrants, du carburant, des equipements et de la main-d'oeuvre occasionnelle ;
- la main-d'oeuvre permanente est conservee separement comme cout fixe economique ;
- les recoltes alimentent des lots de stock de production ;
- les ventes sortent de ces lots de recolte ;
- les analyses economiques calculent des repartitions de couts et une imputation mensuelle ABC de la main-d'oeuvre permanente.

Plusieurs fonctionnalites sont toutefois encore partielles ou a finaliser : page Marges complete, assistant intelligent cote frontend, gouvernance des migrations, securite avancee, rapports PDF/exports, validation agronomique scientifique complete.

## B. Analyse technique

### Stack technologique

| Couche | Technologie | Fichiers de reference |
|---|---|---|
| Backend | NestJS 11, TypeScript | `agrisense-backend/package.json`, `agrisense-backend/src/app.module.ts` |
| Base de donnees | PostgreSQL, TypeORM DataSource | `agrisense-backend/src/app.module.ts` |
| API | REST + Swagger | `agrisense-backend/src/main.ts` |
| Frontend | Flutter, Dart | `agrisense_mobile_clean/pubspec.yaml`, `agrisense_mobile_clean/lib/main.dart` |
| Etat frontend | Provider | `agrisense_mobile_clean/lib/main.dart`, `agrisense_mobile_clean/lib/state/` |
| Stockage local | Flutter Secure Storage, Shared Preferences | `agrisense_mobile_clean/pubspec.yaml` |
| Cartographie | `flutter_map`, `latlong2`, `geolocator` | `agrisense_mobile_clean/pubspec.yaml` |
| Graphiques | `fl_chart` | `agrisense_mobile_clean/lib/screens/cost_distribution_screen.dart` |
| Meteo | Open-Meteo, alertes OpenWeather si cle presente | `agrisense-backend/src/meteo/meteo.service.ts` |

### Architecture backend

Le backend est organise en modules NestJS. Le module racine importe notamment :

- `ExploitantModule`
- `ExploitationModule`
- `ParcelleModule`
- `CultureModule`
- `ParcelleCultureModule`
- `PlanModule`
- `OperationModule`
- `StockModule`
- `MainOeuvreModule`
- `EquipementModule`
- `RecolteModule`
- `LotRecolteModule`
- `VenteModule`
- `AnalyseEconomiqueModule`
- `MeteoModule`
- `DashboardModule`
- `GeoModule`

Reference : `agrisense-backend/src/app.module.ts`.

Le backend utilise principalement `DataSource` et des requetes SQL/QueryBuilder TypeORM. Beaucoup de services contiennent une logique `ensureSchema()` ou equivalent pour enrichir les tables existantes au demarrage. Cela a l'avantage de faciliter l'evolution rapide du prototype, mais constitue une limite de maintenabilite par rapport a des migrations versionnees classiques.

La configuration globale est definie dans :

- `agrisense-backend/src/main.ts`
- `agrisense-backend/src/app.module.ts`

Points techniques observes :

- Swagger est expose via `/api-docs`.
- Le backend accepte les requetes JSON jusqu'a 5 MB.
- CORS est active.
- Un `ValidationPipe` global existe, mais la propriete `whitelist` n'est pas activee car certains DTO sont encore partiellement documentaires.
- Les erreurs HTTP sont centralisees par un filtre global.

### Architecture frontend

Le frontend Flutter est structure autour :

- d'ecrans dans `agrisense_mobile_clean/lib/screens/` ;
- de services API dans `agrisense_mobile_clean/lib/services/` ;
- de modeles dans `agrisense_mobile_clean/lib/models/` ;
- de widgets reutilisables dans `agrisense_mobile_clean/lib/widgets/` ;
- d'un theme dans `agrisense_mobile_clean/lib/theme/` ;
- d'un etat global Provider pour l'authentification et la navigation.

La navigation principale est geree par :

- `agrisense_mobile_clean/lib/navigation/main_navigation_screen.dart`
- `agrisense_mobile_clean/lib/widgets/app_bottom_nav.dart`

Les onglets principaux sont :

- Accueil ;
- Cultures ;
- Meteo ;
- Economie ;
- Assistant.

L'onglet Assistant est actuellement un placeholder cote frontend.

### Communication frontend-backend

Le frontend utilise des services HTTP Dart. L'URL backend est definie par :

`String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3002')`

Reference : `agrisense_mobile_clean/lib/services/auth_api.dart`.

Les services API importants sont :

- `auth_api.dart`
- `exploitation_api.dart`
- `parcelle_api.dart`
- `planning_api.dart`
- `operation_api.dart`
- `intrants_stock_api.dart`
- `equipement_api.dart`
- `main_oeuvre_api.dart`
- `vente_api.dart`
- `recolte_api.dart`
- `economic_analysis_api.dart`
- `home_api.dart`

## C. Tableau des modules et fonctionnalites

| Module | Fonctionnalites principales observees | Fichiers principaux | Etat |
|---|---|---|---|
| Authentification / exploitant | Inscription, connexion, profil, mise a jour du compte | `src/exploitant/`, `auth_api.dart`, `login_screen.dart`, `register_screen.dart` | Avance |
| Exploitation | Creation et stockage des donnees de l'exploitation, localisation | `src/exploitation/`, `exploitation_form_screen.dart` | Avance |
| Parcelles | Creation, verification, affichage, rattachement exploitation, culture/variete | `src/parcelle/`, `src/parcelle-culture/`, `add_parcels_screen.dart`, `verify_parcels_screen.dart`, `parcel_details_screen.dart` | Avance |
| Accueil | Synthese exploitation, parcelles, operations a faire, meteo, navigation rapide | `home_screen.dart`, `home_api.dart` | Avance |
| Planification culturale | Itineraire suggere, calendrier manuel, operations planifiees, stades, execution volontaire vers operation reelle | `src/plan/`, `planning_screen.dart`, `planning_api.dart` | Avance, avec logique agronomique a valider sur le long terme |
| Operations realisees | Creation/modification/suppression, historique, calendrier reel, intrants, main-d'oeuvre occasionnelle, equipements, carburant, recolte | `src/operation/`, `agricultural_operation_entry_screen.dart`, `operation_api.dart` | Avance |
| Stocks / intrants | Achats, articles de stock, sorties, carburants, fertilisants, produits phyto, semences/plants, autres articles | `src/stock/`, `intrants_stock_screen.dart`, `intrants_stock_api.dart` | Avance |
| Main-d'oeuvre | Fiche main-d'oeuvre permanente, CNSS, cout horaire, categories et roles ; main-d'oeuvre occasionnelle saisie dans les operations | `src/main-oeuvre/`, `main_oeuvre_screen.dart`, `worker_detail_screen.dart` | Avance |
| Equipements | Referentiel materiel, equipements permanents, cout horaire, amortissement, entretien, carburant, materiel loue en operation | `src/equipement/`, `equipment_screen.dart`, `equipment_detail_screen.dart` | Avance |
| Recoltes / stock production | Creation recolte, generation lot recolte, stock initial/restant, vente depuis lot | `src/recolte/`, `src/lot-recolte/`, `harvest_screen.dart`, `harvest_stock_screen.dart`, `production_stock_screen.dart` | Avance |
| Ventes | Vente liee a un lot de recolte, calcul prix unitaire, mise a jour quantite restante | `src/vente/`, `sales_screen.dart`, `vente_api.dart` | Avance |
| Gestion economique | Hub economie, couts par parcelle, repartition des couts, repartition salaires, ventes ; marges placeholder | `economic_management_screen.dart`, `cost_details_screen.dart`, `cost_distribution_screen.dart`, `labor_economy_screen.dart`, `src/analyse-economique/` | Partiel pour Marges |
| Meteo | Import Open-Meteo, previsions horaires, alertes agronomiques, alertes OpenWeather si cle disponible | `src/meteo/`, `weather_screen.dart`, `home_api.dart` | Avance |
| Assistant / chatbot | Module backend present, onglet frontend placeholder | `src/chatbot/`, `main_navigation_screen.dart` | Partiel |
| Capteurs / mesures | Modules backend presents | `src/capteur/`, `src/mesure/` | Partiel / non central dans l'UI observee |

## D. Modele de donnees

### Vue d'ensemble conceptuelle

```mermaid
flowchart TD
  A["Exploitant"] --> B["Exploitation"]
  B --> C["Parcelles"]
  C --> D["Culture / Variete active"]
  C --> E["Plan culturel"]
  E --> F["Operations planifiees"]
  F --> G["Operation agricole reelle si execution volontaire"]
  C --> G
  G --> H["Intrants consommes"]
  G --> I["Main-d'oeuvre occasionnelle"]
  G --> J["Equipements / materiels"]
  G --> K["Carburant depuis stock"]
  H --> L["Mouvements de stock"]
  K --> L
  G --> M["Recolte"]
  M --> N["Lot de recolte / stock production"]
  N --> O["Vente"]
  G --> P["Couts operation"]
  O --> Q["Chiffre d'affaires"]
  P --> R["Analyse economique"]
  Q --> R
```

### Entites et tables principales

Les entites sont implementees par modules et souvent enrichies par SQL dans les services. Les tables suivantes structurent le coeur metier :

#### Exploitation et parcelles

- `exploitant`
- `exploitation`
- `parcelle`
- `culture`
- `parcelle_culture`

Fichiers :

- `agrisense-backend/src/exploitant/`
- `agrisense-backend/src/exploitation/`
- `agrisense-backend/src/parcelle/`
- `agrisense-backend/src/culture/`
- `agrisense-backend/src/parcelle-culture/`

#### Planification

- `plan_cultural`
- `operation_planifiee`
- `stade_planifie`

Fonctions centrales :

- generation d'itineraire suggere ;
- creation d'itineraire manuel ;
- modification des dates planifiees ;
- statut temporel ;
- statut d'execution ;
- lien volontaire vers operation reelle.

Fichiers :

- `agrisense-backend/src/plan/plan.service.ts`
- `agrisense-backend/src/plan/plan.controller.ts`
- `agrisense-backend/src/plan/technical-itinerary.templates.ts`
- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/services/planning_api.dart`

#### Operations realisees

- `operation_agricole`
- `operation_intrant`
- `operation_main_oeuvre`
- `operation_equipement`
- `mouvement_stock_intrant` ou mouvements equivalents selon categorie

Champs economiques importants dans `operation_agricole` :

- `cout_main_oeuvre`
- `cout_main_oeuvre_permanente`
- `cout_main_oeuvre_occasionnelle`
- `cout_equipement`
- `cout_intrants`
- `cout_carburant_mad`
- `cout_autres`
- `cout_operation`
- `cout_total_operation`

Fichiers :

- `agrisense-backend/src/operation/operation.service.ts`
- `agrisense-backend/src/operation/dto/create-operation.dto.ts`
- `agrisense-backend/src/common/costs.ts`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/services/operation_api.dart`

#### Stocks et intrants

Le stock est organise par familles :

- semences/plants ;
- fertilisants ;
- produits phytosanitaires ;
- carburants ;
- autres articles.

Fichiers :

- `agrisense-backend/src/stock/stock.service.ts`
- `agrisense-backend/src/stock/stock.controller.ts`
- `agrisense-backend/src/common/intrant-stock.ts`
- `agrisense_mobile_clean/lib/screens/intrants_stock_screen.dart`
- `agrisense_mobile_clean/lib/services/intrants_stock_api.dart`

#### Main-d'oeuvre

La table `main_oeuvre` sert a stocker les salaries permanents et leurs caracteristiques :

- identite ;
- categorie metier ;
- role/poste ;
- CNSS ;
- salaire mensuel ;
- cotisations sociales mensuelles ;
- mode de calcul du cout horaire ;
- cout horaire retenu.

La main-d'oeuvre occasionnelle n'est pas creee comme salarie permanent. Elle est saisie au niveau des operations agricoles sous forme globale : heures, montant paye, nombre de personnes, remarque.

Fichiers :

- `agrisense-backend/src/main-oeuvre/main-oeuvre.service.ts`
- `agrisense-backend/src/main-oeuvre/dto/create-main-oeuvre.dto.ts`
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`
- `agrisense_mobile_clean/lib/screens/worker_detail_screen.dart`

#### Equipements

Deux niveaux sont distingues :

- `materiel_reference` : referentiel normalise de types de materiels ;
- `equipement_materiel` : equipements permanents possedes par l'exploitation ;
- `operation_equipement` : snapshot d'utilisation d'un equipement ou materiel loue dans une operation.

Fichiers :

- `agrisense-backend/src/equipement/equipement.service.ts`
- `agrisense-backend/src/equipement/dto/create-equipement.dto.ts`
- `agrisense_mobile_clean/lib/screens/equipment_screen.dart`
- `agrisense_mobile_clean/lib/screens/equipment_detail_screen.dart`

#### Recoltes, lots et ventes

La logique actuelle separe correctement :

1. la recolte realisee sur une parcelle ;
2. le lot de recolte en stock de production ;
3. la vente realisee a partir de ce lot.

Tables principales :

- `recolte`
- `lot_recolte`
- `vente`

Fichiers :

- `agrisense-backend/src/recolte/recolte.service.ts`
- `agrisense-backend/src/lot-recolte/`
- `agrisense-backend/src/vente/vente.service.ts`
- `agrisense_mobile_clean/lib/screens/harvest_screen.dart`
- `agrisense_mobile_clean/lib/screens/harvest_stock_screen.dart`
- `agrisense_mobile_clean/lib/screens/sales_screen.dart`

## E. Formules economiques et metier

Cette section regroupe les formules observees ou directement deduites du code.

### 1. Cout d'un intrant consomme

Reference : `agrisense-backend/src/common/costs.ts`, `agrisense-backend/src/operation/operation.service.ts`.

```text
cout_intrant = quantite_utilisee x prix_unitaire_pondere_snapshot
```

La valeur est stockee en snapshot dans les lignes d'operation afin d'eviter qu'une evolution future du stock ne modifie l'historique.

### 2. Dose reelle par hectare

```text
dose_par_ha = quantite_utilisee / surface_concernee
```

Cette formule concerne chaque intrant individuellement. Elle permet d'exprimer, par exemple, des kg/ha, L/ha, plants/ha ou unites/ha.

### 3. Controle de stock

Lorsqu'une operation consomme un intrant ou du carburant, le service verifie que la quantite demandee ne depasse pas le stock disponible. En cas de stock insuffisant, l'enregistrement est bloque.

La modification d'une operation doit aussi adapter les mouvements de stock : les anciennes sorties sont annulees ou compensees, puis les nouvelles lignes sont enregistrees.

References :

- `agrisense-backend/src/operation/operation.service.ts`
- `agrisense-backend/src/common/intrant-stock.ts`

### 4. Main-d'oeuvre occasionnelle

La main-d'oeuvre occasionnelle est calculee au niveau de l'operation. Selon le mode de remuneration, le cout peut etre :

```text
cout = montant_total_paye
```

ou :

```text
cout = nombre_ouvriers x duree x tarif
```

ou encore :

```text
cout = quantite_facturee x tarif
```

Le code interdit l'imputation directe de la main-d'oeuvre permanente comme cout operationnel direct.

Reference :

- `agrisense-backend/src/operation/operation.service.ts`

### 5. Main-d'oeuvre permanente : cout horaire de fiche salarie

Dans la fiche main-d'oeuvre permanente :

```text
cout_mensuel_total = salaire_mensuel + cotisations_sociales_mensuelles
cout_horaire_calcule = cout_mensuel_total / 208
```

Si l'utilisateur choisit un cout horaire personnalise, le cout retenu devient :

```text
cout_horaire_retenu = cout_horaire_personnalise
```

Reference :

- `agrisense-backend/src/main-oeuvre/dto/create-main-oeuvre.dto.ts`
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`

### 6. Imputation mensuelle ABC de la main-d'oeuvre permanente

AgriSense contient une logique d'imputation mensuelle progressive des salaires permanents par parcelle selon la methode Activity-Based Costing.

Pour un mois M :

```text
MS = somme(salaire_mensuel + cotisations_sociales) des permanents actifs
Hp = heures d'operations de la parcelle cible pendant le mois
Ht = heures de toutes les operations de l'exploitation pendant le mois

cout_impute_mensuel = MS x (Hp / Ht)
```

Si `Ht = 0`, le cout impute vaut 0.

La somme progressive est :

```text
cout_impute_cumule = somme des couts imputes mensuels depuis janvier
```

Reference :

- `agrisense-backend/src/analyse-economique/analyse-economique.service.ts`
- methode `calculerCoutFixeMainOeuvreMensuel`
- endpoint `GET /analyses/parcelle/:idParcelle/cout-fixe-mo?annee=YYYY`

### 7. Repartition des salaires par categorie

Pour chaque categorie de main-d'oeuvre permanente :

```text
cout_mensuel_categorie = somme(salaires_mensuels + cotisations)
part_pourcentage = cout_mensuel_categorie / masse_salariale_mensuelle x 100
```

Reference :

- `agrisense-backend/src/analyse-economique/analyse-economique.service.ts`
- `agrisense_mobile_clean/lib/screens/labor_economy_screen.dart`

### 8. Equipement permanent : cout horaire hors carburant

Pour un equipement permanent :

```text
valeur_residuelle = prix_achat x taux_valeur_residuelle
amortissement_annuel = (prix_achat - valeur_residuelle) / duree_vie_retenue
amortissement_horaire = amortissement_annuel / heures_annuelles_retenues
entretien_horaire = cout_annuel_entretien / heures_annuelles_retenues
cout_horaire_hors_carburant = amortissement_horaire + entretien_horaire
```

Reference :

- `agrisense-backend/src/equipement/equipement.service.ts`
- `agrisense_mobile_clean/lib/screens/equipment_screen.dart`

### 9. Equipement dans une operation

Pour un equipement permanent :

```text
cout_hors_carburant_operation = cout_horaire_hors_carburant x duree_utilisation
cout_total_equipement = cout_hors_carburant_operation + cout_carburant
```

Le carburant est separe du cout equipement pour permettre une lecture economique claire et des graphiques par categorie.

### 10. Materiel loue ou prestation mecanisee

Selon le mode de facturation :

```text
forfait : cout_location = montant_forfaitaire
heure   : cout_location = tarif_horaire x heures_facturees
jour    : cout_location = tarif_jour x jours_factures
hectare : cout_location = tarif_ha x surface_facturee
```

Le carburant est ajoute uniquement s'il n'est pas inclus et s'il est consomme depuis le stock. L'operateur peut etre inclus dans le prix ou ajoute comme cout de main-d'oeuvre si non inclus.

### 11. Carburant

Si la quantite reelle est connue :

```text
cout_carburant = quantite_carburant_l x prix_unitaire_stock_snapshot
```

Si la quantite est estimee :

```text
quantite_carburant_estimee = consommation_l_h x duree_utilisation
cout_carburant = quantite_carburant_estimee x prix_unitaire_stock_snapshot
```

Dans la logique actuelle, le carburant utilise dans une operation doit provenir du stock de l'exploitation.

### 12. Cout total d'une operation

Reference : `agrisense-backend/src/common/costs.ts`.

```text
cout_total_operation =
  cout_main_oeuvre_occasionnelle
  + cout_equipement_hors_carburant
  + cout_intrants
  + cout_carburant
  + cout_autres
```

La main-d'oeuvre permanente peut exister en snapshot historique, mais elle n'est pas imputee comme cout direct d'operation. Elle est analysee comme cout fixe mensuel.

### 13. Recolte et stock de production

Une operation de recolte peut creer :

- une ligne `recolte` ;
- un lot `lot_recolte` ;
- une quantite initiale ;
- une quantite restante.

Reference :

- `agrisense-backend/src/recolte/recolte.service.ts`

### 14. Prix unitaire de vente

La vente est calculee a partir d'un lot de recolte :

```text
prix_unitaire_calcule = montant_total_recu / quantite_vendue
```

La quantite vendue est retiree du lot de recolte. Une vente directe par parcelle est refusee : il faut d'abord enregistrer la recolte dans le stock de production.

Reference :

- `agrisense-backend/src/vente/vente.service.ts`

### 15. Chiffre d'affaires et marge

Le backend calcule les analyses economiques a partir des ventes et couts de production :

```text
chiffre_affaires = somme(quantite_vendue x prix_unitaire)
charges = cout_production
marge = chiffre_affaires - charges
marge_par_hectare = marge / superficie
```

References :

- `agrisense-backend/src/common/costs.ts`
- `agrisense-backend/src/analyse-economique/analyse-economique.service.ts`

## F. Description des interfaces

### 1. Ecran de demarrage et authentification

Fichiers :

- `agrisense_mobile_clean/lib/screens/startup_screen.dart`
- `agrisense_mobile_clean/lib/screens/login_screen.dart`
- `agrisense_mobile_clean/lib/screens/register_screen.dart`

Fonctions :

- lancement de l'application ;
- connexion par identifiant/mot de passe ;
- creation de compte exploitant ;
- redirection vers les etapes d'inscription et de creation d'exploitation.

### 2. Creation de l'exploitation et des parcelles

Fichiers :

- `agrisense_mobile_clean/lib/screens/exploitation_form_screen.dart`
- `agrisense_mobile_clean/lib/screens/add_parcels_screen.dart`
- `agrisense_mobile_clean/lib/screens/verify_parcels_screen.dart`

Fonctions :

- saisie des informations de l'exploitation ;
- ajout des parcelles ;
- visualisation/verifications des parcelles ;
- rattachement a une culture/variete selon l'etat de l'application.

### 3. Accueil

Fichier :

- `agrisense_mobile_clean/lib/screens/home_screen.dart`

Fonctions :

- resume de l'exploitation ;
- carte parcelle navigable ;
- operations a faire ;
- informations meteo ;
- acces rapides aux modules.

### 4. Gestion technique

Fichier :

- `agrisense_mobile_clean/lib/screens/technical_management_screen.dart`

Fonctions :

- entree vers planification ;
- operations agricoles ;
- stock ;
- main-d'oeuvre ;
- equipements ;
- autres fonctionnalites techniques selon l'etat de l'UI.

### 5. Planification

Fichiers :

- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/services/planning_api.dart`

Fonctions :

- choix de parcelle ;
- generation d'itineraire suggere ;
- creation d'itineraire manuel ;
- consultation des taches ;
- calendrier complet ;
- modification des dates ;
- annulation/retrait ;
- execution volontaire vers le formulaire d'operation reelle.

Distinction importante :

- la planification represente le prevu ;
- les operations realisees representent le reel ;
- le passage du prevu au reel se fait uniquement par action utilisateur.

### 6. Operations agricoles realisees

Fichiers :

- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/services/operation_api.dart`
- `agrisense-backend/src/operation/operation.service.ts`

Fonctions :

- choix de la parcelle ;
- categorie d'operation ;
- date reelle ;
- duree ;
- surface concernee ;
- intrants consommes depuis stock ;
- main-d'oeuvre occasionnelle ;
- equipements permanents ou materiels loues ;
- carburant depuis stock ;
- recapitulatif et cout total ;
- calendrier reel ;
- historique.

### 7. Stocks

Fichiers :

- `agrisense_mobile_clean/lib/screens/intrants_stock_screen.dart`
- `agrisense_mobile_clean/lib/services/intrants_stock_api.dart`
- `agrisense-backend/src/stock/stock.service.ts`

Fonctions :

- ajouter des achats ;
- suivre les stocks ;
- separer les categories ;
- tracer les mouvements ;
- alimenter les operations en intrants/carburants.

### 8. Main-d'oeuvre

Fichiers :

- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`
- `agrisense_mobile_clean/lib/screens/worker_detail_screen.dart`
- `agrisense-backend/src/main-oeuvre/main-oeuvre.service.ts`

Fonctions :

- fiche salarie permanent ;
- categorie metier et role ;
- CNSS ;
- salaire et cotisations ;
- cout horaire calcule ou personnalise ;
- photo/profil selon l'etat des services fichier.

### 9. Equipements

Fichiers :

- `agrisense_mobile_clean/lib/screens/equipment_screen.dart`
- `agrisense_mobile_clean/lib/screens/equipment_detail_screen.dart`
- `agrisense-backend/src/equipement/equipement.service.ts`

Fonctions :

- referentiel des materiels ;
- categorisation des machines ;
- ajout d'un equipement permanent ;
- calcul cout horaire ;
- gestion machines neuves et d'occasion ;
- prise en compte reparation/entretien ;
- carburant et couts en operation.

### 10. Gestion economique

Fichiers :

- `agrisense_mobile_clean/lib/screens/economic_management_screen.dart`
- `agrisense_mobile_clean/lib/screens/cost_details_screen.dart`
- `agrisense_mobile_clean/lib/screens/cost_distribution_screen.dart`
- `agrisense_mobile_clean/lib/screens/sales_screen.dart`
- `agrisense_mobile_clean/lib/screens/labor_economy_screen.dart`
- `agrisense-backend/src/analyse-economique/`
- `agrisense-backend/src/vente/`

Fonctions :

- hub Economie ;
- couts par parcelle ;
- repartition des couts par charge ;
- repartition des couts par operation ;
- repartition des salaires permanents ;
- ventes a partir de lots de recolte.

Etat :

- la page Marges est encore partielle/placeholder cote frontend ;
- les donnees necessaires aux marges existent en partie cote backend.

### 11. Meteo

Fichiers :

- `agrisense-backend/src/meteo/meteo.service.ts`
- `agrisense_mobile_clean/lib/screens/weather_screen.dart`
- `agrisense_mobile_clean/lib/widgets/weather/`

Fonctions :

- import des donnees courantes depuis Open-Meteo ;
- previsions horaires ;
- regroupement journalier ;
- alertes agronomiques ;
- integration OpenWeather pour les alertes si une cle API est configuree.

## G. Captures d'ecran recommandees pour le rapport

Pour un rapport PFE complet, il est recommande de produire les captures suivantes :

1. Ecran de demarrage / connexion.
2. Formulaire d'inscription.
3. Creation de l'exploitation.
4. Creation ou verification des parcelles.
5. Page d'accueil avec resume exploitation.
6. Navigation par parcelle.
7. Page Planification.
8. Liste des operations planifiees.
9. Vue calendrier de planification.
10. Formulaire d'operation reelle depuis une operation planifiee.
11. Formulaire d'operation libre.
12. Section intrants consommes.
13. Section equipements et carburant.
14. Calendrier reel des operations realisees.
15. Historique des operations.
16. Stock intrants.
17. Stock de recolte / lots.
18. Page Ventes.
19. Page Couts par parcelle.
20. Graphique de repartition des couts.
21. Graphique de repartition des salaires permanents.
22. Page Equipements.
23. Fiche Main-d'oeuvre permanente.
24. Page Meteo.
25. Profil utilisateur.

## H. Limites actuelles

### 1. Migrations et schema

Le backend utilise plusieurs methodes `ensureSchema()` qui modifient les tables au demarrage. Cette approche est pratique pour un prototype, mais moins robuste qu'un systeme de migrations versionnees.

Risque :

- difficultes de deploiement multi-environnements ;
- suivi incomplet des evolutions de schema ;
- migrations moins auditables.

### 2. Securite et droits

L'authentification existe, mais l'analyse du code montre surtout une logique exploitant. Les roles avances, permissions fines, politiques d'acces par ressource et audit de securite ne sont pas encore au niveau d'une application de production.

### 3. Assistant intelligent

Le module backend `chatbot` existe, mais l'onglet Assistant dans le frontend est encore un placeholder.

### 4. Marges et rapports

Les donnees necessaires aux marges existent partiellement, mais la page Marges n'est pas encore finalisee cote frontend. Les exports PDF/Excel ou rapports mensuels complets restent a developper.

### 5. Validation agronomique

Les itineraires techniques existent sous forme de templates. Pour une exploitation reelle, il faudra les faire valider par des experts agronomes selon region, saison, variete, sol, irrigation et pratiques locales.

### 6. Offline et synchronisation

Le code observe repose sur API REST. Une exploitation agricole peut travailler dans des zones a faible connectivite ; un mode offline/synchronisation serait une evolution importante.

### 7. Qualite UX sur grands formulaires

Certains ecrans sont tres volumineux, notamment :

- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`

Ils fonctionnent, mais gagneraient a etre decoupes en widgets et etapes plus maintenables.

### 8. Historique economique avance

Les snapshots principaux existent pour les intrants, equipements, carburants et couts. Toutefois, une politique plus formelle d'audit comptable, verrouillage apres cloture, export et correction controlee serait necessaire pour un usage professionnel.

## I. Perspectives d'evolution

### Priorite 1 - Stabilisation production

- Remplacer les alterations runtime par des migrations TypeORM versionnees.
- Ajouter des tests backend sur les operations complexes : stock, carburant, modification, annulation, recolte, vente.
- Renforcer les controles d'acces par exploitation et utilisateur.
- Finaliser la page Marges.
- Finaliser l'assistant frontend ou masquer l'onglet tant qu'il n'est pas fonctionnel.

### Priorite 2 - Rapports economiques

- Rapport mensuel de ferme.
- Rapport par parcelle.
- Compte de campagne.
- Marge brute et marge nette.
- Evolution des couts dans le temps.
- Export PDF/Excel.

### Priorite 3 - Agronomie avancee

- Validation scientifique des itineraires techniques.
- Parametrage regional.
- Integration sol/eau/meteo.
- Alertes agronomiques contextualisees.
- Recommandations adaptees a la culture, variete, stade et historique.

### Priorite 4 - Experience terrain

- Mode hors ligne.
- Synchronisation differree.
- Saisie vocale ou rapide.
- Scan de factures et tickets.
- Photo associee aux operations, travailleurs, materiels et parcelles.

### Priorite 5 - Analyse intelligente

- Assistant decisionnel.
- Prediction de couts.
- Detection anomalies stock/cout.
- Comparaison de performances entre parcelles.
- Recommandations technico-economiques.

## J. Redaction academique proposee

### Introduction generale

L'agriculture moderne fait face a des contraintes croissantes : augmentation des couts des intrants, rarete de l'eau, volatilite des prix de vente, besoin de tracabilite et necessite d'ameliorer la rentabilite des exploitations. Dans ce contexte, les agriculteurs ont besoin d'outils numeriques capables de centraliser les donnees techniques et economiques afin d'appuyer leurs decisions.

AgriSense s'inscrit dans cette logique. L'application propose une solution de gestion technico-economique permettant de suivre les parcelles, les cultures, les operations realisees, les stocks, la main-d'oeuvre, les equipements, les recoltes et les ventes. L'objectif n'est pas seulement d'enregistrer des informations, mais de transformer ces donnees en indicateurs exploitables : couts par operation, couts par parcelle, repartition des charges, suivi des ventes et bases de calcul des marges.

### Problematique

Dans de nombreuses exploitations agricoles, les donnees de campagne sont saisies de maniere incomplete ou dispersee. Les operations agricoles sont parfois notees sans couts associes, les sorties de stock ne sont pas toujours reliees aux operations, les couts de main-d'oeuvre permanente sont difficiles a affecter aux parcelles, et les ventes peuvent etre dissociees de la production d'origine.

La problematique centrale est donc la suivante :

Comment concevoir une application permettant de relier les donnees techniques de terrain aux donnees economiques afin d'obtenir une vision fiable de la performance d'une exploitation agricole ?

### Objectifs du projet

Le projet AgriSense poursuit les objectifs suivants :

1. Numeriser la gestion des exploitations et parcelles.
2. Planifier les interventions agricoles.
3. Enregistrer les operations reellement realisees.
4. Tracer les consommations d'intrants et de carburants.
5. Calculer automatiquement les couts operationnels.
6. Gérer la main-d'oeuvre permanente et occasionnelle selon des logiques distinctes.
7. Integrer les equipements agricoles dans les couts.
8. Transformer les recoltes en lots de stock de production.
9. Enregistrer les ventes depuis ces lots.
10. Construire une base fiable pour les analyses economiques.

### Conception fonctionnelle

La conception fonctionnelle repose sur un principe central : la parcelle est le pivot de l'application. Une exploitation contient plusieurs parcelles ; chaque parcelle est rattachee a une culture et une variete ; les operations planifiees et realisees sont reliees a ces parcelles ; les couts et les performances peuvent ensuite etre analyses par parcelle.

AgriSense distingue trois calendriers conceptuels :

- le referentiel technique theorique, utilise pour generer des suggestions ;
- le calendrier de planification de l'utilisateur ;
- le calendrier reel des operations realisees.

Cette distinction evite de confondre ce qui est prevu avec ce qui a reellement ete fait.

### Conception technique

Le backend est developpe avec NestJS et expose une API REST. Les modules sont organises par domaine metier : exploitation, parcelle, planification, operation, stock, main-d'oeuvre, equipement, recolte, vente et analyse economique.

Le frontend est developpe avec Flutter. Il utilise une navigation principale par onglets et des services API dedies pour communiquer avec le backend. Le choix de Flutter permet de viser une interface mobile et web a partir d'une meme base de code.

La base de donnees PostgreSQL stocke les donnees metier et les historiques. Les couts importants sont sauvegardes en snapshots afin de garantir que les operations passees ne soient pas recalculees de maniere retroactive lorsque les prix, salaires ou fiches equipements changent.

### Realisation

La realisation a ete progressive. Les premiers modules concernent l'inscription, la creation de l'exploitation et des parcelles. Le module planification permet ensuite de generer ou creer un calendrier cultural. Le module operations agricoles permet d'enregistrer les interventions reelles avec les ressources consommees.

Les stocks sont relies aux operations : lorsqu'un intrant ou un carburant est utilise, une sortie de stock est creee. La logique de recolte transforme une operation de recolte en lot de production. Les ventes sont ensuite realisees a partir de ces lots, ce qui conserve le lien avec la culture et la parcelle source.

La gestion economique consolide ces donnees. Elle affiche les couts par parcelle, les repartitions de charges et la repartition des salaires permanents. Une methode d'imputation ABC permet d'affecter progressivement le cout fixe de la main-d'oeuvre permanente selon les heures reellement travaillees sur chaque parcelle.

### Resultats obtenus

L'application obtenue permet de suivre une campagne agricole de maniere structuree :

- creation d'une exploitation ;
- creation de parcelles ;
- rattachement des cultures ;
- planification d'operations ;
- realisation d'operations ;
- consommation de stock ;
- suivi de la main-d'oeuvre ;
- utilisation d'equipements ;
- creation de lots de recolte ;
- enregistrement de ventes ;
- analyse des couts.

Ces resultats constituent une base solide pour un outil de pilotage technico-economique agricole.

### Discussion

La force du projet reside dans l'integration des modules. Une operation agricole n'est pas seulement une ligne d'historique : elle peut consommer des intrants, generer des mouvements de stock, mobiliser de la main-d'oeuvre, utiliser des equipements et produire des couts. Cette approche relie le terrain a l'economie de l'exploitation.

La principale limite actuelle concerne la stabilisation industrielle du projet. Certaines evolutions de schema sont encore gerees dans les services, les grands ecrans Flutter restent volumineux, et certaines pages comme les marges ou l'assistant doivent etre finalisees.

### Conclusion

AgriSense demontre la faisabilite d'une plateforme integree de gestion technico-economique agricole. Le projet combine planification, suivi operationnel, gestion des ressources, stock, recolte, vente et analyse economique. Il offre une base pertinente pour aider l'agriculteur a mieux comprendre ses couts, organiser ses operations et preparer des decisions de gestion plus fiables.

Les prochaines evolutions devront porter sur la robustesse technique, les rapports economiques, la validation agronomique, l'experience terrain et l'intelligence decisionnelle.

## Annexe 1 - Principaux endpoints observes

### Operations

- `POST /operations`
- `GET /operations/:id`
- `PUT /operations/:id`
- `DELETE /operations/:id`
- `GET /operations/parcelle/:idParcelle`
- `GET /operations/exploitation/:idExploitation/calendrier-reel`
- `GET /operations/exploitation/:idExploitation/historique`

Reference : `agrisense-backend/src/operation/operation.controller.ts`

### Planification

- `POST /plans/proposer-itineraire`
- `POST /plans/creer-itineraire-manuel`
- `GET /plans/parcelle/:idParcelle/actif`
- `GET /plans/exploitation/:id/operations-a-faire`
- `PATCH /plans/operations/:id/dates`
- `PATCH /plans/operations/:id/retirer`
- `GET /plans/operations/:id/contexte-execution`

Reference : `agrisense-backend/src/plan/plan.controller.ts`

### Stocks

- `GET /stocks/exploitation/:idExploitation`
- `GET /stocks/exploitation/:idExploitation/fertilisants`
- `GET /stocks/exploitation/:idExploitation/produits-phyto`
- `GET /stocks/exploitation/:idExploitation/semences-plants`
- `GET /stocks/exploitation/:idExploitation/carburants`
- `POST /stocks/intrants/achat`

Reference : `agrisense-backend/src/stock/stock.controller.ts`

### Equipements

- `GET /equipements/referentiel`
- `GET /equipements/exploitation/:idExploitation`
- `POST /equipements`
- `PATCH /equipements/:id`

Reference : `agrisense-backend/src/equipement/equipement.controller.ts`

### Ventes

- `POST /ventes`
- `GET /ventes`
- `GET /ventes/:id`
- `GET /ventes/lot-recolte/:idLotRecolte`
- `GET /ventes/exploitation/:idExploitation`

Reference : `agrisense-backend/src/vente/vente.controller.ts`

### Analyses economiques

- `GET /analyses/parcelle/:idParcelle/cout-fixe-mo?annee=YYYY`
- `GET /analyses/exploitation/:idExploitation/main-oeuvre/repartition-salaires`
- `GET /analyses/exploitation/:idExploitation/comparaison-parcelles`

Reference : `agrisense-backend/src/analyse-economique/analyse-economique.controller.ts`

### Meteo

- `POST /meteo/import/:idExploitation`
- `GET /meteo/exploitation/:idExploitation/latest`
- `GET /meteo/exploitation/:idExploitation/previsions`
- `GET /meteo/exploitation/:idExploitation/alertes`

Reference : `agrisense-backend/src/meteo/meteo.controller.ts`

## Annexe 2 - Fichiers les plus importants pour continuer le projet

### Backend

- `agrisense-backend/src/app.module.ts`
- `agrisense-backend/src/main.ts`
- `agrisense-backend/src/operation/operation.service.ts`
- `agrisense-backend/src/operation/dto/create-operation.dto.ts`
- `agrisense-backend/src/common/costs.ts`
- `agrisense-backend/src/common/intrant-stock.ts`
- `agrisense-backend/src/plan/plan.service.ts`
- `agrisense-backend/src/plan/technical-itinerary.templates.ts`
- `agrisense-backend/src/stock/stock.service.ts`
- `agrisense-backend/src/equipement/equipement.service.ts`
- `agrisense-backend/src/main-oeuvre/main-oeuvre.service.ts`
- `agrisense-backend/src/recolte/recolte.service.ts`
- `agrisense-backend/src/vente/vente.service.ts`
- `agrisense-backend/src/analyse-economique/analyse-economique.service.ts`
- `agrisense-backend/src/meteo/meteo.service.ts`

### Frontend

- `agrisense_mobile_clean/lib/main.dart`
- `agrisense_mobile_clean/lib/navigation/main_navigation_screen.dart`
- `agrisense_mobile_clean/lib/widgets/app_bottom_nav.dart`
- `agrisense_mobile_clean/lib/screens/home_screen.dart`
- `agrisense_mobile_clean/lib/screens/technical_management_screen.dart`
- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/screens/intrants_stock_screen.dart`
- `agrisense_mobile_clean/lib/screens/equipment_screen.dart`
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`
- `agrisense_mobile_clean/lib/screens/economic_management_screen.dart`
- `agrisense_mobile_clean/lib/screens/cost_details_screen.dart`
- `agrisense_mobile_clean/lib/screens/cost_distribution_screen.dart`
- `agrisense_mobile_clean/lib/screens/sales_screen.dart`
- `agrisense_mobile_clean/lib/screens/labor_economy_screen.dart`
- `agrisense_mobile_clean/lib/screens/weather_screen.dart`

## Annexe 3 - Etat global de maturite

| Domaine | Maturite estimee | Commentaire |
|---|---:|---|
| Parcelles / exploitation | Elevee | Fonctionnellement bien pose |
| Planification | Elevee | Base riche, logique agronomique a valider scientifiquement |
| Operations realisees | Elevee | Tres complet, mais grand formulaire a stabiliser par tests |
| Stocks | Elevee | Lie aux operations, mouvements et controles presents |
| Main-d'oeuvre | Elevee | Separation permanent/occasionnel coherente |
| Equipements | Elevee | Calculs avances, referentiel riche |
| Recoltes / ventes | Elevee | Vente depuis stock de recolte coherente |
| Gestion economique | Moyenne a elevee | Couts avances, marges a finaliser cote UI |
| Meteo | Moyenne a elevee | Open-Meteo + alertes, depend de la qualite des donnees/localisation |
| Assistant | Faible a moyenne | Backend present, frontend placeholder |
| Industrialisation | Moyenne | Necessite migrations, tests automatises, securite avancee |

Conclusion de maturite : AgriSense est un prototype avance et coherent, proche d'une application demonstrable de fin d'etudes. Pour passer vers un produit robuste, il faut prioriser les migrations, les tests automatises, la securite, les rapports economiques et la finition des modules partiels.
