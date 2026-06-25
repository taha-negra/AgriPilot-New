# Chapitre IV : Modelisation des donnees et methodes de calcul economique

Sources analysees : `agrisense-backend/database.sql`, `agrisense-backend/migrations/*.sql`, `agrisense-backend/src/app.module.ts`, les modules backend `operation`, `stock`, `main-oeuvre`, `equipement`, `recolte`, `lot-recolte`, `vente`, `analyse-economique`, `plan`, `parcelle`, `culture`, `parcelle-culture`, `common/costs.ts`, ainsi que les services frontend Flutter `operation_api.dart`, `intrants_stock_api.dart`, `main_oeuvre_api.dart`, `equipement_api.dart`, `recolte_api.dart`, `vente_api.dart`, `economic_analysis_api.dart` et `economic_margin_api.dart`.

Remarque methodologique : ce chapitre decrit uniquement les elements identifiables dans le code. Lorsqu'une table ou une fonctionnalite n'est pas materialisee dans le schema ou dans les services, elle est indiquee comme information non identifiable dans le code ou fonctionnalite partiellement implementee.

## A. Resume du modele de donnees

La nouvelle version d'AgriSense repose sur une base PostgreSQL operationnelle organisee autour de l'exploitation agricole. Le schema part de l'exploitant, de son exploitation et des parcelles, puis relie ces parcelles aux cultures, aux campagnes culturales, aux plans culturaux, aux operations realisees, aux ressources mobilisees, aux stocks, aux recoltes, aux lots de recolte, aux ventes et aux analyses economiques.

Le passage du prototype conceptuel vers une base operationnelle est visible dans trois familles de fichiers. Le fichier `agrisense-backend/database.sql` contient les definitions de tables principales, les cles primaires, les cles etrangeres, les index et certaines contraintes metier. Les migrations `agrisense-backend/migrations/*.sql` enrichissent progressivement le schema : refonte du stock d'intrants, planification, couts d'operations, main-d'oeuvre permanente, equipements, recoltes/lots/ventes, index, contraintes, imputation de main-d'oeuvre permanente et cloture de campagne. Enfin, les services NestJS dans `agrisense-backend/src/` assurent le traitement fonctionnel et economique des donnees.

### Passage du modele conceptuel a une base de donnees operationnelle

Dans la version operationnelle d'AgriSense, le modele conceptuel initial a ete transforme en une base relationnelle PostgreSQL capable de supporter des flux metier reels : saisie des parcelles, association des cultures, generation de plans culturaux, enregistrement des operations realisees, consommation d'intrants, mobilisation de main-d'oeuvre, utilisation de materiel, creation de recoltes, constitution de lots et enregistrement des ventes. Cette transformation a necessite plusieurs adaptations. D'abord, la parcelle n'est plus seulement une unite spatiale ; elle devient le pivot de liaison entre la culture, la campagne, les operations, les couts, les recoltes et les marges. Ensuite, les operations prevues et les operations realisees sont distinguees afin de comparer le planifie au realise. La base a egalement ete enrichie pour tracer les mouvements de stock, les couts detailles d'operation, les salaires permanents, les heures prevues et reelles de main-d'oeuvre, les couts d'utilisation du materiel et les ventes issues des lots de recolte. Ces enrichissements sont justifies par l'objectif agro-economique de l'application : calculer des couts directs, imputer des couts fixes, suivre les recettes et produire des marges par parcelle, culture ou campagne. Les preuves de cette evolution se trouvent principalement dans `database.sql`, dans les migrations `2026-05-13-stock-intrants.sql`, `2026-05-15-operation-realisees-couts-intrants.sql`, `2026-05-15-equipements-materiels.sql`, `2026-05-25-recolte-stock-vente-refonte.sql`, `2026-06-06-main-oeuvre-permanente-hybride.sql`, `2026-06-07-cloture-parcelle-culture.sql`, ainsi que dans `src/common/costs.ts` et `src/analyse-economique/analyse-economique.service.ts`.

## B. Liste des entites principales

| Table | Role | Champs principaux | Cle primaire | Cles etrangeres | Relations | Module | Fichier source |
|---|---|---|---|---|---|---|---|
| `exploitant` | Identifie l'utilisateur agricole proprietaire ou gestionnaire. | `id_exploitant`, `nom`, `prenom`, `email`, `mot_de_passe`, `telephone`, `adresse` | `id_exploitant` | Aucune | Un exploitant possede une ou plusieurs exploitations ; il possede aussi clients, fournisseurs et interactions chatbot. | `exploitant` | `database.sql`, `src/exploitant/exploitant.service.ts` |
| `exploitation` | Decrit l'unite agricole geree dans l'application. | `id_exploitation`, `id_exploitant`, `nom_exploitation`, `superficie_exp`, `longitude`, `latitude`, `nombre_parcelle` | `id_exploitation` | `id_exploitant` -> `exploitant` | Une exploitation contient des parcelles, stocks, main-d'oeuvre, equipements, meteo, recoltes. | `exploitation` | `database.sql`, `src/exploitation/` |
| `parcelle` | Unite spatiale et economique centrale. | `id_parcelle`, `id_exploitation`, `nom_parcelle`, `superficie_parcelle`, `type_sol`, `methode_irrigation`, `coordonnees_polygone`, `geom` | `id_parcelle` | `id_exploitation` -> `exploitation` | Une parcelle recoit des cultures, plans, operations, recoltes, ventes, capteurs. | `parcelle` | `database.sql`, `migrations/2026-05-16-postgis-enable.sql`, `src/parcelle/parcelle.service.ts` |
| `culture` | Referentiel simple des cultures et varietes. | `id_culture`, `nom_culture`, `variete` | `id_culture` | Aucune | Une culture peut etre associee a plusieurs parcelles via `parcelle_culture`. | `culture` | `database.sql`, `src/culture/` |
| `parcelle_culture` | Association temporelle entre une parcelle, une culture et une campagne. | `id_parcelle_culture`, `id_parcelle`, `id_culture`, `id_itineraire`, `date_debut`, `date_fin`, `campagne`, `statut_campagne`, `date_cloture` | `id_parcelle_culture` | `id_parcelle` -> `parcelle`, `id_culture` -> `culture`, `id_itineraire` -> `itineraire_cultural` | Supporte la campagne culturale, la cloture et le recalcul des resultats. | `parcelle-culture` | `database.sql`, `migrations/2026-06-07-cloture-parcelle-culture.sql`, `src/parcelle-culture/` |
| `itineraire_cultural` | Referentiel d'itineraires culturaux. | `id_itineraire`, `nom_itineraire`, `description` | `id_itineraire` | Aucune | Peut etre rattache a `parcelle_culture`. | `itineraire` | `database.sql`, `src/itineraire/` |
| `plan_operatoire` | Ancienne structure de plan operationnel liee a une parcelle-culture. | `id_plan`, `id_parcelle_culture`, `date_demande`, `date_operation`, `etat` | `id_plan` | `id_parcelle_culture` -> `parcelle_culture` | Lie certaines operations realisees historiques. | `plan` | `database.sql` |
| `plan_cultural` | Plan cultural moderne d'une parcelle. | `id_plan`, `id_parcelle`, `id_parcelle_culture`, `culture`, `variete`, `date_j0_choisie`, `campagne`, `actif`, `type_plan`, `origine_plan` | `id_plan` | `id_parcelle` -> `parcelle`, `id_parcelle_culture` -> `parcelle_culture` | Un plan contient plusieurs operations planifiees et stades. | `plan` | `database.sql`, `migrations/2026-05-14-planification-refonte.sql`, `src/plan/` |
| `operation_planifiee` | Operation prevue dans le plan cultural. | `id_operation_planifiee`, `id_plan`, `categorie_operation`, `nom_operation`, `operation_code`, `date_cible_calculee`, `date_planifiee_utilisateur`, `statut_execution`, `heures_prevues_totales` | `id_operation_planifiee` | `id_plan` -> `plan_cultural` | Sert a la planification, au suivi prevu/realise et aux ratios d'effort. | `plan`, `analyse-economique` | `database.sql`, `migrations/2026-06-06-main-oeuvre-permanente-hybride.sql`, `src/plan/`, `src/analyse-economique/` |
| `stade_planifie` | Stade de developpement prevu dans un plan cultural. | `id_stade_planifie`, `id_plan`, `culture`, `nom_stade`, `date_debut_estimee`, `date_fin_estimee` | `id_stade_planifie` | `id_plan` -> `plan_cultural` | Complete la planification technique. | `plan` | `database.sql` |
| `operation_agricole` | Operation reellement enregistree ou issue d'une planification. | `id_operation`, `id_parcelle`, `id_operation_planifiee`, `categorie_operation`, `type_detaille`, `date_operation`, `duree_heures`, `surface_concernee`, `cout_intrants`, `cout_main_oeuvre_occasionnelle`, `cout_equipement`, `cout_carburant_mad`, `cout_total_operation` | `id_operation` | `id_parcelle` -> `parcelle`, `id_plan` -> `plan_operatoire` | Recoit intrants, main-d'oeuvre, equipements ; alimente couts et recoltes. | `operation` | `database.sql`, `src/operation/operation.service.ts`, `src/common/costs.ts` |
| `stock` | Stock global d'intrants ou articles de l'exploitation. | `id_stock`, `id_exploitation`, `type_stock_intrant`, `quantite_stock`, `seuil_alerte`, `unite`, `lot`, `date_expiration` | `id_stock` | `id_exploitation` -> `exploitation` | Porte les stocks de semences, fertilisants, phyto, carburant et autres articles. | `stock` | `database.sql`, `src/stock/stock.service.ts` |
| `mouvement_stock_intrant` | Historique des entrees et sorties d'intrants. | `id_mouvement`, `id_exploitation`, `id_stock`, `type_intrant`, `type_mouvement`, `quantite`, `prix_unitaire`, `reference_type`, `reference_id` | `id_mouvement` | Information non identifiable dans le schema courant introspecte pour les FK, mais references definies dans `database.sql`/migrations. | Trace les achats, utilisations d'operation et ajustements. | `stock`, `common` | `database.sql`, `migrations/2026-05-13-stock-intrants.sql`, `src/common/intrant-stock.ts` |
| `semence` | Detail d'un stock de semences ou plants. | `id_semence`, `id_stock`, `nom_semence`, `type_semence`, `prix_unitaire`, `variete`, `culture_associee`, `unite` | `id_semence` | `id_stock` -> `stock` | Peut etre consommee dans `operation_intrant`. | `semence`, `stock` | `database.sql`, `src/semence/`, `src/stock/` |
| `fertilisant` | Detail d'un stock d'engrais. | `id_fertilisant`, `id_stock`, `id_fertilisant_reference`, `nom_fertilisant`, `prix_unitaire`, `composition`, `unite` | `id_fertilisant` | `id_stock` -> `stock`, `id_fertilisant_reference` -> `fertilisant_reference` | Peut etre consomme dans `operation_intrant`. | `fertilisant`, `stock` | `database.sql`, `src/fertilisant/`, `src/stock/` |
| `fertilisant_reference` | Referentiel des fertilisants normalises. | `id_fertilisant_reference`, `nom_normalise`, `nom_affiche`, `composition_affichable`, `aliases`, `actif` | `id_fertilisant_reference` | Aucune | Alimente la saisie normalisee des achats. | `stock` | `database.sql`, `src/common/intrant-stock.ts` |
| `produit_phytosanitaire` | Detail d'un stock de produits phytosanitaires. | `id_produit_phyto`, `id_stock`, `nom_produit`, `type_produit`, `dose_conseillee`, `prix_unitaire`, `matiere_active`, `unite` | `id_produit_phyto` | `id_stock` -> `stock` | Peut etre consomme dans `operation_intrant`. | `produit-phyto`, `stock` | `database.sql`, `src/produit-phyto/`, `src/stock/` |
| `carburant_stock` | Stock specialise pour carburants. | `id_carburant`, `id_stock`, `type_carburant`, `prix_unitaire`, `unite`, `marque` | `id_carburant` | `id_stock` -> `stock` | Utilise par les operations d'equipement et parfois par `operation_intrant`. | `stock`, `operation` | `database.sql`, `src/stock/stock.service.ts`, `src/operation/operation.service.ts` |
| `autre_article_stock` | Articles stockes hors categories principales. | `id_article_autre`, `id_stock`, `nom_article`, `sous_type`, `prix_unitaire`, `unite`, `marque` | `id_article_autre` | `id_stock` -> `stock` | Peut etre consomme dans `operation_intrant`. | `stock` | `database.sql`, `src/stock/stock.service.ts` |
| `operation_intrant` | Association entre operation et intrant consomme. | `id_operation_intrant`, `id_operation`, `type_intrant`, `id_semence`, `id_fertilisant`, `id_produit_phyto`, `id_carburant`, `quantite_utilisee`, `cout_total` | `id_operation_intrant` | `id_operation` -> `operation_agricole`, `id_semence`, `id_fertilisant`, `id_produit_phyto` | Consomme le stock et contribue au cout direct de l'operation. | `operation-intrant`, `operation`, `common` | `database.sql`, `src/operation-intrant/`, `src/operation/operation.service.ts` |
| `main_oeuvre` | Main-d'oeuvre permanente ou occasionnelle reusable. | `cin`, `id_main_oeuvre`, `id_exploitation`, `type_main_oeuvre`, `nom`, `prenom`, `salaire_mensuel_mad`, `cotisations_sociales_mensuelles_mad`, `cout_horaire_retenu_mad_h` | `cin` | `id_exploitation` -> `exploitation` | Les occasionnels peuvent etre lies aux operations ; les permanents sont imputes comme cout fixe. | `main-oeuvre` | `database.sql`, `src/main-oeuvre/main-oeuvre.service.ts` |
| `operation_main_oeuvre` | Association entre operation et main-d'oeuvre occasionnelle. | `id_operation_main_oeuvre`, `id_operation`, `cin`, `type_intervenant_snapshot`, `mode_remuneration`, `tarif_snapshot`, `duree_heures_imputee`, `cout_total` | `id_operation_main_oeuvre` | `id_operation` -> `operation_agricole`, `cin` -> `main_oeuvre` | Contribue au cout direct si l'intervenant n'est pas permanent. | `operation-main-oeuvre`, `operation` | `database.sql`, `src/operation-main-oeuvre/`, `src/operation/operation.service.ts` |
| `referentiel_heures_main_oeuvre` | Reference d'heures par culture/operation. | `id`, `culture`, `operation`, `systeme_conduite`, `heures_standard_par_ha`, `heures_reference_par_ha`, `source`, `actif` | `id` | Aucune | Sert aux heures prevues et a l'imputation de main-d'oeuvre permanente. | `analyse-economique` | `src/analyse-economique/analyse-economique.service.ts`, `migrations/2026-06-06-main-oeuvre-permanente-hybride.sql` |
| `imputation_main_oeuvre_permanente` | Snapshots mensuels d'imputation de la main-d'oeuvre permanente. | `id`, `id_exploitation`, `id_parcelle`, `mois`, `annee`, `effort_prevu`, `effort_reel`, `ratio_utilise`, `cout_impute`, `statut_imputation`, `version_snapshot` | `id` | `id_exploitation` -> `exploitation`, `id_parcelle` -> `parcelle` | Sauvegarde les couts fixes imputes aux parcelles. | `analyse-economique` | `migrations/2026-06-06-main-oeuvre-permanente-hybride.sql`, `src/analyse-economique/analyse-economique.service.ts` |
| `materiel_reference` | Referentiel des materiels agricoles. | `id_materiel_reference`, `nom`, `famille`, `est_motorise`, `consomme_carburant_directement`, `duree_vie_defaut_ans`, `heures_annuelles_suggerees`, `consommation_reference_l_h` | `id_materiel_reference` | Aucune | Sert a creer des equipements et des lignes de materiel loue. | `equipement`, `operation` | `database.sql`, `src/equipement/equipement.service.ts` |
| `equipement_materiel` | Equipements permanents de l'exploitation. | `id_em`, `id_exploitation`, `id_materiel_reference`, `prix_achat_mad`, `cout_annuel_entretien_mad`, `amortissement_horaire_mad_h`, `entretien_horaire_mad_h`, `cout_horaire_hors_carburant_mad_h`, `consommation_moyenne_l_h` | `id_em` | `id_exploitation` -> `exploitation`, `id_fournisseur` -> `fournisseur`, `id_materiel_reference` -> `materiel_reference` | Utilise dans les operations via `operation_equipement`. | `equipement` | `database.sql`, `src/equipement/equipement.service.ts` |
| `operation_equipement` | Association operation-materiel. | `id_operation_equipement`, `id_operation`, `type_usage`, `id_equipement_permanent`, `id_materiel_reference`, `duree_utilisation_heures`, `cout_location_mad`, `cout_carburant_mad`, `cout_total_equipement_mad` | `id_operation_equipement` | `id_operation` -> `operation_agricole`, `id_em` -> `equipement_materiel` | Integre cout materiel permanent ou loue, carburant et chauffeur. | `operation`, `operation-equipement` | `database.sql`, `src/operation/operation.service.ts`, `src/operation-equipement/` |
| `fournisseur` | Fournisseurs de l'exploitant. | `id_fournisseur`, `id_exploitant`, `nom_fournisseur`, `type_fournisseur`, `contact`, `adresse` | `id_fournisseur` | `id_exploitant` -> `exploitant` | Lie certains equipements et achats. | `fournisseur` | `database.sql`, `src/fournisseur/` |
| `recolte` | Enregistrement d'une recolte par parcelle/culture. | `id_recolte`, `id_exploitation`, `id_parcelle`, `id_parcelle_culture`, `id_operation`, `quantite_recoltee`, `unite_recolte`, `date_recolte` | `id_recolte` | `id_exploitation`, `id_parcelle`, `id_parcelle_culture`, `id_operation` | Cree un lot de recolte et relie production a parcelle/culture. | `recolte` | `database.sql`, `migrations/2026-05-25-recolte-stock-vente-refonte.sql`, `src/recolte/recolte.service.ts` |
| `lot_recolte` | Stock de production issu d'une recolte. | `id_lot_recolte`, `id_recolte`, `id_parcelle`, `id_exploitation`, `numero_lot`, `quantite_initiale`, `quantite_restante`, `statut` | `id_lot_recolte` | `id_recolte` -> `recolte`, `id_parcelle` -> `parcelle`, `id_exploitation` -> `exploitation` | Une vente consomme un lot. | `lot-recolte`, `vente` | `database.sql`, `src/lot-recolte/lot-recolte.service.ts`, `src/recolte/recolte.service.ts` |
| `vente` | Vente de production agricole. | `id_vente`, `id_lot_recolte`, `id_recolte`, `id_parcelle`, `id_parcelle_culture`, `quantite_vendue`, `prix_unitaire`, `montant_total_recu_mad`, `prix_unitaire_calcule_mad` | `id_vente` | `id_lot_recolte`, `id_recolte`, `id_parcelle`, `id_parcelle_culture`, `id_client`, `id_produit` | Calcule les recettes et reduit le stock restant du lot. | `vente` | `database.sql`, `src/vente/vente.service.ts` |
| `client` | Client ou acheteur associe a l'exploitant. | `id_client`, `id_exploitant`, `nom_client`, `type_client`, `contact` | `id_client` | `id_exploitant` -> `exploitant` | Peut etre lie a une vente. | `client`, `vente` | `database.sql`, `src/client/` |
| `production` | Production historique liee a une parcelle-culture. | `id_produit`, `id_parcelle_culture`, `quantite_produite`, `cout_production`, `rendement_hectare` | `id_produit` | `id_parcelle_culture` -> `parcelle_culture` | Supporte l'ancien calcul `analyse_economique`; les ventes recentes sont plutot liees aux lots. | `production`, `analyse-economique` | `database.sql`, `src/production/`, `src/common/costs.ts` |
| `analyse_economique` | Table historique d'analyse par produit/vente. | `id_analyse_eco`, `id_produit`, `id_vente`, `chiffre_affaires`, `charges`, `marges` | `id_analyse_eco` | `id_produit` -> `production`, `id_vente` -> `vente` | Stocke certaines analyses classiques, tandis que les marges modernes sont calculees dynamiquement. | `analyse-economique` | `database.sql`, `src/analyse-economique/`, `src/common/costs.ts` |
| `meteo` | Donnees meteorologiques observees. | `id_meteo`, `id_exploitation`, `latitude`, `longitude`, `date_mesure`, `temperature`, `humidite`, `precipitation`, `payload` | `id_meteo` | `id_exploitation` -> `exploitation` | Alimente les modules meteo et dashboard. | `meteo` | `database.sql`, `migrations/2026-05-07-meteo-previsions.sql`, `src/meteo/` |
| `meteo_prevision` | Previsions meteorologiques. | `id_prevision`, `id_exploitation`, `date_prevision`, `temperature`, `probabilite_precipitation`, `rafales_vent`, `payload` | `id_prevision` | `id_exploitation` -> `exploitation` | Previsions et alertes meteo. | `meteo` | `migrations/2026-05-07-meteo-previsions.sql`, `src/meteo/` |
| `capteur` | Capteur IoT rattache a une parcelle. | `id_capteur`, `id_parcelle`, `type_capteur`, `localisation` | `id_capteur` | `id_parcelle` -> `parcelle` | Un capteur produit des mesures. | `capteur` | `database.sql`, `src/capteur/` |
| `mesure` | Mesure issue d'un capteur. | `id_mesure`, `id_capteur`, `date_mesure`, `valeur_mesure` | `id_mesure` | `id_capteur` -> `capteur` | Sert au suivi IoT. | `mesure` | `database.sql`, `src/mesure/` |
| `chatbot` | Historique des interactions chatbot. | `id_interaction`, `id_exploitant`, `date_interaction`, `question_utilisateur`, `reponse_chatbot`, `historique_interaction` | `id_interaction` | `id_exploitant` -> `exploitant` | Lie un exploitant a ses interactions. | `chatbot` | `database.sql`, `src/chatbot/` |
| `dashboard` | Tableau de bord. | Information non identifiable dans le code sous forme de table. | Information non identifiable dans le code. | Information non identifiable dans le code. | Fonctionnalite implementee comme service de requetes agregees, pas comme table. | `dashboard` | `src/dashboard/dashboard.service.ts`, `src/dashboard/dashboard.controller.ts` |

## C. MCD simplifie

### C.1. Entites conceptuelles

Les entites conceptuelles principales peuvent etre regroupees ainsi :

- Domaine Exploitation : Exploitant, Exploitation, Parcelle, Culture, Parcelle-Culture.
- Domaine Gestion technique : Plan cultural, Operation planifiee, Operation realisee, Intrant, Stock, Mouvement de stock.
- Domaine Ressources : Main-d'oeuvre, Equipement, Materiel de reference, Carburant.
- Domaine Production et commercialisation : Recolte, Lot de recolte, Vente, Client.
- Domaine Analyse economique : Cout d'operation, Imputation de main-d'oeuvre permanente, Analyse economique, Marge, Dashboard.
- Domaine donnees complementaires : Meteo, Capteur, Mesure, Chatbot.

### C.2. Associations et cardinalites

| Association | Entite 1 | Cardinalite | Entite 2 | Cardinalite | Justification |
|---|---|---:|---|---:|---|
| Posseder | Exploitant | 1,1 | Exploitation | 0,N | Un exploitant peut gerer plusieurs exploitations ; chaque exploitation appartient a un exploitant. |
| Contenir | Exploitation | 1,1 | Parcelle | 0,N | L'exploitation est composee de parcelles. |
| Affecter une culture | Parcelle | 1,1 | Parcelle-Culture | 0,N | Une parcelle peut recevoir plusieurs cycles culturaux dans le temps. |
| Decrire la culture | Culture | 1,1 | Parcelle-Culture | 0,N | Une culture peut etre utilisee dans plusieurs parcelles-cultures. |
| Planifier | Parcelle-Culture | 0,1 | Plan cultural | 0,N | Un plan cultural peut etre rattache a une campagne ou une parcelle-culture. |
| Composer | Plan cultural | 1,1 | Operation planifiee | 0,N | Le plan contient les operations a realiser. |
| Realiser | Operation planifiee | 0,1 | Operation agricole | 0,1 | Une operation prevue peut etre executee une fois et referencee dans `id_operation_reelle`. |
| Recevoir operation | Parcelle | 1,1 | Operation agricole | 0,N | Les operations realisees sont rattachees a une parcelle. |
| Consommer intrant | Operation agricole | 1,1 | Operation intrant | 0,N | Une operation peut consommer plusieurs intrants. |
| Gerer stock | Exploitation | 1,1 | Stock | 0,N | Les intrants sont stockes par exploitation. |
| Tracer mouvement | Stock | 1,1 | Mouvement stock intrant | 0,N | Les entrees et sorties sont historisees. |
| Mobiliser main-d'oeuvre | Operation agricole | 1,1 | Operation main-d'oeuvre | 0,N | Les lignes de main-d'oeuvre occasionnelle contribuent au cout direct. |
| Employer | Exploitation | 1,1 | Main-d'oeuvre | 0,N | Les personnes sont rattachees a une exploitation. |
| Utiliser materiel | Operation agricole | 1,1 | Operation equipement | 0,N | Chaque operation peut utiliser plusieurs materiels. |
| Detenir materiel | Exploitation | 1,1 | Equipement materiel | 0,N | Les equipements permanents appartiennent a une exploitation. |
| Produire recolte | Parcelle | 1,1 | Recolte | 0,N | Une parcelle peut produire plusieurs recoltes. |
| Constituer lot | Recolte | 1,1 | Lot de recolte | 0,N | La creation de recolte genere un lot de stock de production. |
| Vendre lot | Lot de recolte | 1,1 | Vente | 0,N | Une vente doit sortir d'un lot de recolte. |
| Calculer marge | Parcelle | 1,1 | Marge | 0,N | Les marges sont calculees dynamiquement a partir des couts, ventes et imputations. |
| Imputer salaires | Exploitation | 1,1 | Imputation permanente | 0,N | Les salaires permanents sont repartis mensuellement entre les parcelles. |
| Mesurer | Parcelle | 1,1 | Capteur | 0,N | Les capteurs sont rattaches aux parcelles. |
| Produire mesure | Capteur | 1,1 | Mesure | 0,N | Un capteur produit plusieurs mesures. |

### C.3. Version textuelle du MCD

Un exploitant possede une ou plusieurs exploitations. Chaque exploitation contient des parcelles, des stocks, des equipements, de la main-d'oeuvre et peut disposer de donnees meteorologiques. Une parcelle recoit une ou plusieurs cultures dans le temps au moyen de l'entite `parcelle_culture`, qui represente la campagne culturale et son statut. Pour chaque campagne ou parcelle, un plan cultural peut etre defini. Ce plan contient des operations planifiees, pouvant ensuite etre executees sous forme d'operations agricoles realisees.

L'operation agricole constitue le point de consolidation des charges techniques. Elle peut consommer des intrants, mobiliser de la main-d'oeuvre occasionnelle, utiliser du materiel permanent ou loue et consommer du carburant. Les intrants et le carburant sont rattaches au stock de l'exploitation, et leurs mouvements sont historises. Les recoltes rattachees a une parcelle et a une campagne donnent naissance a des lots de recolte. Les ventes sont ensuite effectuees a partir de ces lots, ce qui permet de garantir que les recettes sont reliees a leur origine parcellaire.

La partie economique utilise cette chaine pour calculer les couts directs d'operation, les couts par parcelle, les recettes, les marges brutes et les marges completes. La main-d'oeuvre permanente n'est pas comptabilisee comme cout direct d'operation ; elle est traitee comme cout fixe mensuel et imputee aux parcelles selon des ratios d'effort fondes sur les heures prevues, les heures reelles et le statut de campagne.

### C.4. MCD simplifie en Mermaid

```mermaid
erDiagram
    EXPLOITANT ||--o{ EXPLOITATION : possede
    EXPLOITANT ||--o{ CLIENT : declare
    EXPLOITANT ||--o{ FOURNISSEUR : declare
    EXPLOITANT ||--o{ CHATBOT : interagit

    EXPLOITATION ||--o{ PARCELLE : contient
    EXPLOITATION ||--o{ STOCK : gere
    EXPLOITATION ||--o{ MAIN_OEUVRE : emploie
    EXPLOITATION ||--o{ EQUIPEMENT_MATERIEL : possede
    EXPLOITATION ||--o{ METEO : observe
    EXPLOITATION ||--o{ METEO_PREVISION : prevoit

    PARCELLE ||--o{ PARCELLE_CULTURE : porte
    CULTURE ||--o{ PARCELLE_CULTURE : caracterise
    PARCELLE_CULTURE ||--o{ PLAN_CULTURAL : structure
    PLAN_CULTURAL ||--o{ OPERATION_PLANIFIEE : contient
    OPERATION_PLANIFIEE ||--o| OPERATION_AGRICOLE : realise

    PARCELLE ||--o{ OPERATION_AGRICOLE : recoit
    OPERATION_AGRICOLE ||--o{ OPERATION_INTRANT : consomme
    OPERATION_AGRICOLE ||--o{ OPERATION_MAIN_OEUVRE : mobilise
    OPERATION_AGRICOLE ||--o{ OPERATION_EQUIPEMENT : utilise

    STOCK ||--o{ SEMENCE : detaille
    STOCK ||--o{ FERTILISANT : detaille
    STOCK ||--o{ PRODUIT_PHYTOSANITAIRE : detaille
    STOCK ||--o{ CARBURANT_STOCK : detaille
    STOCK ||--o{ MOUVEMENT_STOCK_INTRANT : trace

    EQUIPEMENT_MATERIEL ||--o{ OPERATION_EQUIPEMENT : affecte
    MATERIEL_REFERENCE ||--o{ EQUIPEMENT_MATERIEL : reference

    PARCELLE ||--o{ RECOLTE : produit
    RECOLTE ||--o{ LOT_RECOLTE : genere
    LOT_RECOLTE ||--o{ VENTE : alimente
    CLIENT ||--o{ VENTE : achete

    PARCELLE ||--o{ IMPUTATION_MAIN_OEUVRE_PERMANENTE : recoit
    PARCELLE ||--o{ CAPTEUR : equipe
    CAPTEUR ||--o{ MESURE : produit
```

## D. MLD simplifie

Le MLD suivant reprend les tables principales sous forme relationnelle simplifiee.

```text
EXPLOITANT (
  id_exploitant PK,
  nom,
  prenom,
  email,
  mot_de_passe,
  telephone,
  adresse
)

EXPLOITATION (
  id_exploitation PK,
  id_exploitant FK -> EXPLOITANT.id_exploitant,
  nom_exploitation,
  superficie_exp,
  longitude,
  latitude,
  nombre_parcelle
)

PARCELLE (
  id_parcelle PK,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  nom_parcelle,
  superficie_parcelle,
  type_sol,
  methode_irrigation,
  coordonnees_polygone,
  geom
)

CULTURE (
  id_culture PK,
  nom_culture,
  variete
)

PARCELLE_CULTURE (
  id_parcelle_culture PK,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_culture FK -> CULTURE.id_culture,
  id_itineraire FK -> ITINERAIRE_CULTURAL.id_itineraire,
  date_debut,
  date_fin,
  campagne,
  statut_campagne,
  date_cloture,
  statut_donnees_cloture,
  resultats_a_recalculer
)

PLAN_CULTURAL (
  id_plan PK,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_parcelle_culture FK -> PARCELLE_CULTURE.id_parcelle_culture,
  culture,
  variete,
  date_j0_choisie,
  campagne,
  actif,
  type_plan,
  origine_plan
)

OPERATION_PLANIFIEE (
  id_operation_planifiee PK,
  id_plan FK -> PLAN_CULTURAL.id_plan,
  categorie_operation,
  nom_operation,
  operation_code,
  date_cible_calculee,
  date_planifiee_utilisateur,
  statut_execution,
  id_operation_reelle,
  heures_estimees_utilisateur_par_ha,
  heures_reference_par_ha,
  surface_concernee,
  heures_prevues_totales
)

OPERATION_AGRICOLE (
  id_operation PK,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_operation_planifiee,
  id_plan FK -> PLAN_OPERATOIRE.id_plan,
  categorie_operation,
  type_detaille,
  date_operation,
  duree_heures,
  surface_concernee,
  cout_intrants,
  cout_main_oeuvre_occasionnelle,
  cout_equipement,
  cout_carburant_mad,
  cout_autres,
  cout_total_operation,
  heures_reelles_main_oeuvre_permanente,
  heures_reelles_disponibles
)

STOCK (
  id_stock PK,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  type_stock_intrant,
  quantite_stock,
  seuil_alerte,
  unite,
  lot,
  date_expiration
)

MOUVEMENT_STOCK_INTRANT (
  id_mouvement PK,
  id_exploitation,
  id_stock,
  type_intrant,
  type_mouvement,
  quantite,
  prix_unitaire,
  source_module,
  reference_type,
  reference_id
)

OPERATION_INTRANT (
  id_operation_intrant PK,
  id_operation FK -> OPERATION_AGRICOLE.id_operation,
  type_intrant,
  id_semence FK -> SEMENCE.id_semence,
  id_fertilisant FK -> FERTILISANT.id_fertilisant,
  id_produit_phyto FK -> PRODUIT_PHYTOSANITAIRE.id_produit_phyto,
  id_carburant,
  id_article_autre,
  quantite_utilisee,
  cout_total
)

MAIN_OEUVRE (
  cin PK,
  id_main_oeuvre,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  type_main_oeuvre,
  nom,
  prenom,
  salaire_mensuel_mad,
  cotisations_sociales_mensuelles_mad,
  heures_mensuelles_reference,
  cout_horaire_retenu_mad_h,
  actif
)

OPERATION_MAIN_OEUVRE (
  id_operation_main_oeuvre PK,
  id_operation FK -> OPERATION_AGRICOLE.id_operation,
  cin FK -> MAIN_OEUVRE.cin,
  type_intervenant_snapshot,
  mode_remuneration,
  tarif_snapshot,
  duree_heures_imputee,
  nombre_jours_imputes,
  nombre_ouvriers,
  cout_total
)

EQUIPEMENT_MATERIEL (
  id_em PK,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  id_fournisseur FK -> FOURNISSEUR.id_fournisseur,
  id_materiel_reference FK -> MATERIEL_REFERENCE.id_materiel_reference,
  prix_achat_mad,
  cout_annuel_entretien_mad,
  duree_vie_retenue_ans,
  heures_annuelles_retenues,
  amortissement_horaire_mad_h,
  entretien_horaire_mad_h,
  cout_horaire_hors_carburant_mad_h,
  consommation_moyenne_l_h
)

OPERATION_EQUIPEMENT (
  id_operation_equipement PK,
  id_operation FK -> OPERATION_AGRICOLE.id_operation,
  id_em FK -> EQUIPEMENT_MATERIEL.id_em,
  type_usage,
  id_equipement_permanent,
  id_materiel_reference,
  duree_utilisation_heures,
  cout_hors_carburant,
  cout_location_mad,
  cout_carburant_mad,
  cout_total_equipement_mad
)

RECOLTE (
  id_recolte PK,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_parcelle_culture FK -> PARCELLE_CULTURE.id_parcelle_culture,
  id_operation FK -> OPERATION_AGRICOLE.id_operation,
  culture_snapshot,
  quantite_recoltee,
  unite_recolte,
  date_recolte
)

LOT_RECOLTE (
  id_lot_recolte PK,
  id_recolte FK -> RECOLTE.id_recolte,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  numero_lot,
  quantite_initiale,
  quantite_restante,
  unite,
  statut
)

VENTE (
  id_vente PK,
  id_lot_recolte FK -> LOT_RECOLTE.id_lot_recolte,
  id_recolte FK -> RECOLTE.id_recolte,
  id_parcelle FK -> PARCELLE.id_parcelle,
  id_parcelle_culture FK -> PARCELLE_CULTURE.id_parcelle_culture,
  id_client FK -> CLIENT.id_client,
  quantite_vendue,
  prix_unitaire,
  montant_total_recu_mad,
  prix_unitaire_calcule_mad
)

IMPUTATION_MAIN_OEUVRE_PERMANENTE (
  id PK,
  id_exploitation FK -> EXPLOITATION.id_exploitation,
  id_parcelle FK -> PARCELLE.id_parcelle,
  mois,
  annee,
  effort_prevu,
  effort_reel,
  effort_restant_prevu,
  ratio_utilise,
  cout_impute,
  statut_imputation,
  version_snapshot
)
```

### Tableau MLD synthetique

| Table | Cle primaire | Cles etrangeres | Relations principales | Utilite |
|---|---|---|---|---|
| `exploitant` | `id_exploitant` | - | 1,N avec `exploitation`, `client`, `fournisseur`, `chatbot` | Identite utilisateur. |
| `exploitation` | `id_exploitation` | `id_exploitant` | 1,N avec `parcelle`, `stock`, `main_oeuvre`, `equipement_materiel` | Unite de gestion agricole. |
| `parcelle` | `id_parcelle` | `id_exploitation` | 1,N avec `parcelle_culture`, `operation_agricole`, `recolte`, `vente` | Pivot technico-economique. |
| `culture` | `id_culture` | - | 1,N avec `parcelle_culture` | Referentiel culture/variete. |
| `parcelle_culture` | `id_parcelle_culture` | `id_parcelle`, `id_culture`, `id_itineraire` | 1,N avec `plan_cultural`, `production`, `recolte`, `vente` | Campagne culturale. |
| `plan_cultural` | `id_plan` | `id_parcelle`, `id_parcelle_culture` | 1,N avec `operation_planifiee` | Planification. |
| `operation_planifiee` | `id_operation_planifiee` | `id_plan` | 0,1 avec operation realisee via `id_operation_reelle` | Prevu et effort. |
| `operation_agricole` | `id_operation` | `id_parcelle`, `id_plan` | 1,N avec intrants, main-d'oeuvre, equipements | Coeur des charges directes. |
| `stock` | `id_stock` | `id_exploitation` | 1,N avec intrants et mouvements | Stock d'intrants. |
| `mouvement_stock_intrant` | `id_mouvement` | Colonnes de reference multiples | N,1 avec stock/intrants selon type | Traçabilite des entrees/sorties. |
| `operation_intrant` | `id_operation_intrant` | `id_operation`, intrant choisi | N,1 vers operation et article de stock | Consommation et cout intrant. |
| `main_oeuvre` | `cin` | `id_exploitation` | 1,N avec `operation_main_oeuvre` | Ressource humaine. |
| `operation_main_oeuvre` | `id_operation_main_oeuvre` | `id_operation`, `cin` | N,1 avec operation et intervenant | Cout occasionnel d'operation. |
| `equipement_materiel` | `id_em` | `id_exploitation`, `id_fournisseur`, `id_materiel_reference` | 1,N avec `operation_equipement` | Materiel permanent. |
| `operation_equipement` | `id_operation_equipement` | `id_operation`, `id_em` | N,1 avec operation | Cout materiel/carburant. |
| `recolte` | `id_recolte` | `id_exploitation`, `id_parcelle`, `id_parcelle_culture`, `id_operation` | 1,N avec `lot_recolte` | Enregistrement de production. |
| `lot_recolte` | `id_lot_recolte` | `id_recolte`, `id_parcelle`, `id_exploitation` | 1,N avec `vente` | Stock de production vendable. |
| `vente` | `id_vente` | `id_lot_recolte`, `id_recolte`, `id_parcelle`, `id_parcelle_culture`, `id_client`, `id_produit` | N,1 vers lot/parcelle/client | Recettes. |
| `analyse_economique` | `id_analyse_eco` | `id_produit`, `id_vente` | N,1 vers production/vente | Analyse historique. |
| `imputation_main_oeuvre_permanente` | `id` | `id_exploitation`, `id_parcelle` | N,1 vers exploitation/parcelle | Snapshots de couts fixes. |

## E. Relations et cardinalites

Le modele relationnel combine des relations 1,N classiques et des tables d'association. Les relations structurantes sont :

- `exploitant` 1,N `exploitation` : l'exploitation est rattachee a un exploitant.
- `exploitation` 1,N `parcelle` : chaque parcelle appartient a une exploitation.
- `parcelle` 1,N `parcelle_culture` et `culture` 1,N `parcelle_culture` : `parcelle_culture` est une table d'association temporelle entre parcelle et culture.
- `plan_cultural` 1,N `operation_planifiee` : un plan contient plusieurs interventions prevues.
- `parcelle` 1,N `operation_agricole` : les operations realisees sont imputees a une parcelle.
- `operation_agricole` 1,N `operation_intrant`, `operation_main_oeuvre`, `operation_equipement` : ces tables decomposent les charges d'une operation.
- `stock` 1,N `semence`, `fertilisant`, `produit_phytosanitaire`, `carburant_stock`, `autre_article_stock` : le stock porte plusieurs types d'articles specialises.
- `recolte` 1,N `lot_recolte` selon le schema, mais dans la logique actuelle de `RecolteService`, une creation de recolte genere un lot principal. Cette relation peut donc etre consideree comme 1,1 fonctionnelle dans le flux standard, mais 1,N possible au niveau relationnel.
- `lot_recolte` 1,N `vente` : plusieurs ventes peuvent sortir d'un meme lot jusqu'a epuisement.
- `exploitation` 1,N `imputation_main_oeuvre_permanente` et `parcelle` 1,N `imputation_main_oeuvre_permanente` : les couts fixes de main-d'oeuvre sont repartis mensuellement.

Les tables d'association les plus importantes pour les calculs economiques sont `operation_intrant`, `operation_main_oeuvre`, `operation_equipement` et `imputation_main_oeuvre_permanente`. Elles permettent d'eviter une table operation trop chargee tout en conservant une synthese des couts dans `operation_agricole`.

## F. Chaine fonctionnelle des donnees

| Etape | Donnees saisies | Tables concernees | Traitement realise | Module backend | Interface frontend |
|---|---|---|---|---|---|
| 1. Exploitant | Nom, prenom, email, mot de passe, telephone | `exploitant` | Creation/authentification, hash du mot de passe. | `src/exploitant/` | `auth_api.dart`, `login_screen.dart`, `register_screen.dart` |
| 2. Exploitation | Nom, superficie, localisation | `exploitation` | Creation de l'unite de gestion. | `src/exploitation/` | `exploitation_api.dart`, `exploitation_form_screen.dart` |
| 3. Parcelles | Nom, surface, sol, irrigation, polygone | `parcelle` | Enregistrement spatial et rattachement a l'exploitation. | `src/parcelle/` | `parcelle_api.dart`, `add_parcels_screen.dart`, `home_screen.dart` |
| 4. Cultures/campagne | Culture, variete, dates, precedent, campagne, statut | `culture`, `parcelle_culture` | Association parcelle-culture et cloture/reouverture de campagne. | `src/culture/`, `src/parcelle-culture/` | `parcelle_api.dart`, `parcel_details_screen.dart` |
| 5. Planification | Date J0, operations prevues, fenetres, heures prevues | `plan_cultural`, `operation_planifiee`, `stade_planifie` | Generation/personnalisation du plan cultural. | `src/plan/` | `planning_api.dart`, `planning_screen.dart` |
| 6. Operations realisees | Date, duree, surface, details techniques, intrants, main-d'oeuvre, equipements | `operation_agricole`, `operation_intrant`, `operation_main_oeuvre`, `operation_equipement` | Validation, creation, synchronisation lignes, recalcul des couts. | `src/operation/`, `src/common/costs.ts` | `operation_api.dart`, `agricultural_operation_entry_screen.dart` |
| 7. Couts directs | Intrants, carburant, materiel, main-d'oeuvre occasionnelle, autres | Champs couts dans `operation_agricole` + tables de lignes | Somme des couts directs et mise a jour de `cout_total_operation`. | `src/common/costs.ts`, `src/operation/` | `economic_management_screen.dart`, `cost_details_screen.dart` |
| 8. Stocks | Achat, quantite, prix total, lot, seuil, expiration | `stock`, tables intrants, `mouvement_stock_intrant` | Creation ou mise a jour stock, prix unitaire, mouvements. | `src/stock/`, `src/common/intrant-stock.ts` | `intrants_stock_api.dart`, `intrants_stock_screen.dart`, `stock_hub_screen.dart` |
| 9. Recoltes | Parcelle, quantite, unite, date, qualite | `recolte`, `lot_recolte` | Creation d'une recolte et d'un lot avec quantite restante. | `src/recolte/` | `recolte_api.dart`, `harvest_screen.dart`, `harvest_stock_screen.dart` |
| 10. Lots | Numero, quantite initiale/restante, statut | `lot_recolte` | Suivi du stock de production. | `src/lot-recolte/` | `recolte_api.dart`, `harvest_stock_screen.dart` |
| 11. Ventes | Lot, date, quantite, montant total, acheteur | `vente`, `lot_recolte` | Verification stock lot, calcul prix unitaire, reduction du lot. | `src/vente/` | `vente_api.dart`, `sales_screen.dart` |
| 12. Analyse economique | Filtres annee/mois/parcelle/culture, statut campagne | `operation_agricole`, `vente`, `lot_recolte`, `recolte`, `imputation_main_oeuvre_permanente` | Calcul recettes, couts directs, couts fixes imputes, marges. | `src/analyse-economique/` | `economic_margin_api.dart`, `margins_screen.dart`, `margin_details_screen.dart` |
| 13. Dashboard | Identifiant exploitation/parcelle | Requetes agregees sur plusieurs tables | Synthese KPI, operations, stocks, ventes, capteurs. | `src/dashboard/` | `dashboard_service.dart`, `dashboard_screen.dart` |

### Chaine fonctionnelle des donnees dans AgriSense

La chaine fonctionnelle d'AgriSense part de l'identification de l'exploitant et de son exploitation, puis descend vers l'unite de base de gestion : la parcelle. Chaque parcelle peut etre associee a une culture et a une campagne, ce qui permet de construire un plan cultural et de prevoir des operations techniques. Lorsqu'une operation est realisee, l'application enregistre les ressources consommees : intrants issus du stock, main-d'oeuvre occasionnelle, materiel et carburant. Ces informations alimentent les couts directs par operation et par parcelle. En aval, les recoltes sont enregistrees et transforment la production en lots de stock. Les ventes sortent de ces lots et generent les recettes. Enfin, le module d'analyse economique consolide les couts directs, les couts fixes imputes de main-d'oeuvre permanente et les recettes pour calculer les marges. Cette circulation assure une coherence entre les donnees techniques de terrain et les indicateurs economiques necessaires au pilotage de l'exploitation agricole.

## G. Methodes de calcul economique

| Indicateur | Formule utilisee | Donnees necessaires | Tables/champs | Fichier/service | Statut | Interpretation economique |
|---|---|---|---|---|---|---|
| Cout des intrants | `quantite_utilisee x prix_unitaire` ou `cout_total` si deja stocke. Le carburant dans `operation_intrant` est isole comme carburant. | Quantite utilisee, prix unitaire du stock ou cout total. | `operation_intrant.quantite_utilisee`, `semence.prix_unitaire`, `fertilisant.prix_unitaire`, `produit_phytosanitaire.prix_unitaire`, `autre_article_stock.prix_unitaire`, `operation_intrant.cout_total` | `src/common/costs.ts`, `src/operation-intrant/operation-intrant.service.ts` | Implemente | Mesure le cout des consommations physiques d'intrants par operation. |
| Prix unitaire d'achat intrant | Si prix total saisi : `prix_total_paye / quantite`; sinon `prix_unitaire` et `prix_total = prix_unitaire x quantite`. | Quantite achetee, prix total ou prix unitaire. | `stock`, tables intrants, `mouvement_stock_intrant.prix_unitaire` | `src/stock/stock.service.ts` | Implemente | Valorise les stocks achetes et les sorties d'intrants. |
| Prix unitaire pondere | `total_montant / total_entrees`, avec repli sur le prix de la table intrant. | Historique des mouvements d'entree. | `mouvement_stock_intrant.quantite`, `mouvement_stock_intrant.prix_unitaire` | `src/stock/stock.service.ts` | Implemente | Donne un cout moyen d'entree pour l'affichage du stock. |
| Main-d'oeuvre occasionnelle horaire | `tarif x duree_heures`. | Tarif, duree. | `operation_main_oeuvre.tarif_snapshot`, `duree_heures_imputee`, `cout_total` | `src/operation/operation.service.ts`, `src/operation-main-oeuvre/` | Implemente | Valorise une intervention ponctuelle payee a l'heure. |
| Main-d'oeuvre occasionnelle journaliere | `tarif x nombre_jours`. | Tarif, nombre de jours. | `operation_main_oeuvre.tarif_snapshot`, `nombre_jours_imputes` | `src/operation/operation.service.ts` | Implemente | Valorise les prestations payees a la journee. |
| Equipe heure | `nombre_ouvriers x tarif x duree_heures`. | Nombre d'ouvriers, tarif, duree. | `operation_main_oeuvre.nombre_ouvriers`, `tarif_snapshot`, `duree_heures_imputee` | `src/operation/operation.service.ts` | Implemente | Calcule le cout d'une equipe occasionnelle. |
| Equipe jour | `nombre_ouvriers x tarif x nombre_jours`. | Nombre d'ouvriers, tarif, jours. | `operation_main_oeuvre.nombre_ouvriers`, `tarif_snapshot`, `nombre_jours_imputes` | `src/operation/operation.service.ts` | Implemente | Calcule le cout d'une equipe payee par jour. |
| Main-d'oeuvre a l'hectare | `tarif x surface_concernee`. | Tarif, surface. | `operation_agricole.surface_concernee`, `operation_main_oeuvre.tarif_snapshot` | `src/operation/operation.service.ts` | Implemente | Adapte la facturation a la surface travaillee. |
| Main-d'oeuvre a la tonne | `tarif x quantite_recoltee_en_tonnes`, uniquement pour recolte. | Tarif, quantite recoltee, unite. | `operation_agricole.details_techniques`, `operation_main_oeuvre` | `src/operation/operation.service.ts` | Implemente | Valorise les chantiers de recolte factures au rendement. |
| Cout horaire permanent fiche salarie | `((salaire_mensuel_mad + cotisations_sociales_mensuelles_mad) / 208)` avec possibilite de cout personnalise/retenu. | Salaire, cotisations, heures de reference. | `main_oeuvre.salaire_mensuel_mad`, `cotisations_sociales_mensuelles_mad`, `cout_horaire_retenu_mad_h` | `src/main-oeuvre/main-oeuvre.service.ts` | Implemente | Sert a caracteriser le salarie, mais pas a l'ajouter au cout direct d'operation. |
| Masse salariale mensuelle permanente | Somme proratee des salaires mensuels et cotisations des permanents actifs. | Salaires, cotisations, date debut, jours actifs. | `main_oeuvre.salaire_mensuel_mad`, `salaire_mensuel`, `cotisations_sociales_mensuelles_mad`, `date_debut`, `date_entree` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Calcule le cout fixe mensuel a repartir. |
| Effort prevu | `surface x heures_par_ha`; heures utilisateur prioritaires, sinon referentiel. | Surface, heures estimees ou reference. | `operation_planifiee.heures_estimees_utilisateur_par_ha`, `heures_reference_par_ha`, `referentiel_heures_main_oeuvre`, `surface_concernee` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Mesure le poids previsionnel d'une parcelle dans la charge de travail. |
| Effort reel | Somme des `heures_reelles_main_oeuvre_permanente` quand `heures_reelles_disponibles = true`. | Heures reelles d'operations. | `operation_agricole.heures_reelles_main_oeuvre_permanente`, `heures_reelles_disponibles` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Mesure l'effort effectivement consacre aux parcelles. |
| Ratio d'imputation | `effortUtiliseParcelle / effortTotalUtilise`. Pour campagne cloturee, l'effort utilise repose sur les heures reelles. Pour campagne en cours, il combine reel deja saisi et restant prevu. | Effort prevu, reel, restant, statut campagne. | `operation_planifiee`, `operation_agricole`, `parcelle_culture.statut_campagne` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Repartit les salaires permanents selon l'effort relatif. |
| Cout fixe impute | `masse_salariale_mensuelle x ratio_utilise`. | Masse salariale, ratio. | `imputation_main_oeuvre_permanente`, `main_oeuvre`, `parcelle` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Affecte une part du cout fixe aux parcelles. |
| Cout horaire materiel permanent | `amortissement_horaire + entretien_horaire`; amortissement annuel = `(prix_achat - valeur_residuelle) / duree_vie` si age <= duree de vie. | Prix achat, valeur residuelle, duree de vie, heures annuelles, entretien. | `equipement_materiel.prix_achat_mad`, `valeur_residuelle_estimee_mad`, `duree_vie_retenue_ans`, `heures_annuelles_retenues`, `cout_annuel_entretien_mad` | `src/equipement/equipement.service.ts` | Implemente | Valorise le cout d'usage hors carburant du materiel possede. |
| Cout materiel permanent dans operation | `(amortissement_horaire + entretien_horaire) x duree_utilisation_heures + cout_carburant`. | Duree, amortissement horaire, entretien horaire, carburant. | `operation_equipement`, `equipement_materiel` | `src/operation/operation.service.ts` | Implemente | Affecte a l'operation le cout d'usage du materiel. |
| Cout materiel loue | `tarif_unitaire_mad x quantite_facturee + carburant eventuel`. Le cout chauffeur est calcule separement et insere comme main-d'oeuvre si non inclus. | Tarif, mode facturation, quantite, carburant, chauffeur. | `operation_equipement.type_usage='loue'`, `cout_location_mad`, `cout_chauffeur_mad` | `src/operation/operation.service.ts` | Implemente | Integre prestations externes ou locations. |
| Cout carburant reel | `quantite_carburant_l x prix_litre_stock`. | Quantite reelle, prix stock. | `operation_equipement.quantite_carburant_l`, `carburant_stock.prix_unitaire`, `stock.quantite_stock` | `src/operation/operation.service.ts`, `src/common/intrant-stock.ts` | Implemente | Valorise la consommation reelle et decremente le stock. |
| Cout carburant estime | `(duree_utilisation_heures x consommation_l_h) x prix_litre_stock`. | Duree, consommation moyenne, prix stock. | `operation_equipement.consommation_l_h_utilisee`, `equipement_materiel.consommation_moyenne_l_h`, `carburant_stock.prix_unitaire` | `src/operation/operation.service.ts` | Implemente | Estime le carburant quand la quantite reelle n'est pas saisie. |
| Cout total operation | `intrants + carburant + equipement + main_oeuvre_occasionnelle + autres`; repli sur `cout_total_operation` ou `cout_operation` si details absents. | Synthese des couts d'operation. | `operation_agricole.cout_intrants`, `cout_carburant_mad`, `cout_equipement`, `cout_main_oeuvre_occasionnelle`, `cout_autres` | `src/common/costs.ts`, `src/analyse-economique/analyse-economique.service.ts` | Implemente | Mesure la charge directe de l'operation. |
| Cout par parcelle | Somme des couts directs des operations de la parcelle. | Operations de la parcelle sur periode. | `operation_agricole.id_parcelle`, champs couts | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Donne les charges directes par parcelle. |
| Recettes | `montant_total_recu_mad` si renseigne, sinon `quantite_vendue x prix_unitaire`. | Quantite, prix ou montant total. | `vente.montant_total_recu_mad`, `quantite_vendue`, `prix_unitaire` | `src/vente/vente.service.ts`, `src/analyse-economique/analyse-economique.service.ts` | Implemente | Mesure les produits de vente. |
| Prix unitaire vente | `montant_total_recu_mad / quantite_vendue`. | Montant total, quantite. | `vente.prix_unitaire_calcule_mad` | `src/vente/vente.service.ts` | Implemente | Normalise la valeur de vente unitaire. |
| Marge brute | `recettes - coutsDirects`. | Recettes, couts directs. | Agregation `vente` + `operation_agricole` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Resultat avant couts fixes. |
| Marge complete | `recettes - coutsDirects - coutsFixesImputes`. | Recettes, couts directs, couts fixes imputes. | `vente`, `operation_agricole`, `imputation_main_oeuvre_permanente` ou calcul dynamique | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Resultat incluant les salaires permanents imputes. |
| Marges par hectare | `marge / surface`. | Marge, surface. | `parcelle.superficie_parcelle` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Compare la performance entre parcelles. |
| Marges cumulees | Recettes cumulees - couts directs cumules - couts fixes cumules. | Series mensuelles de ventes/couts/imputations. | `vente`, `operation_agricole`, `imputation` | `src/analyse-economique/analyse-economique.service.ts` | Implemente | Suit l'evolution economique dans le temps. |
| Solde economique provisoire | Recettes cumulees - depenses cumulees. | Recettes et couts cumules. | Pas une table dediee ; equivalent fonctionnel dans `margesCumulees`. | `src/analyse-economique/analyse-economique.service.ts` | Fonctionnalite partiellement implementee | Le solde est disponible sous forme de marge cumulee, mais le terme "solde economique provisoire" n'apparait pas comme indicateur autonome. |

## H. Focus main-d'oeuvre permanente

### Explication technique

La main-d'oeuvre permanente est volontairement separee des couts directs d'operation. Le code empeche l'enregistrement d'un permanent comme ligne de cout direct dans `operation_main_oeuvre`. Les messages d'erreur indiquent que la main-d'oeuvre permanente "n'est pas imputee dans les operations" et qu'elle sera traitee comme cout fixe de campagne. Cette logique evite un double comptage : si le salaire mensuel d'un permanent etait ajoute a chaque operation puis de nouveau integre comme masse salariale mensuelle, les charges de main-d'oeuvre seraient surestimees.

Le traitement economique repose sur une methode hybride. Les operations planifiees fournissent des heures prevues par hectare, soit saisies par l'utilisateur, soit issues du referentiel `referentiel_heures_main_oeuvre`. L'effort prevu est calcule par `surface x heures_par_ha`. Les operations realisees fournissent les heures reelles de main-d'oeuvre permanente par le champ `heures_reelles_main_oeuvre_permanente`, utilise seulement si `heures_reelles_disponibles` vaut vrai.

Pour une campagne cloturee, le ratio d'imputation repose sur les heures reelles. Si les heures reelles manquent, le statut devient `DONNEES_REELLES_INCOMPLETES` ou `IMPUTATION_FINALE_PARTIELLE`. Pour une campagne en cours, le service combine l'effort reel deja saisi et l'effort restant prevu. Le cout impute a une parcelle est obtenu par `masse_salariale_mensuelle x ratio_utilise`. Les snapshots mensuels sont sauvegardes dans `imputation_main_oeuvre_permanente` lors du recalcul d'imputation.

### Champs et tables utilises

| Element | Table/champ | Role | Fichier |
|---|---|---|---|
| Type de main-d'oeuvre | `main_oeuvre.type_main_oeuvre` | Distingue permanent et occasionnel. | `src/main-oeuvre/main-oeuvre.service.ts` |
| Salaire mensuel | `main_oeuvre.salaire_mensuel_mad`, `salaire_mensuel` | Base de la masse salariale. | `src/analyse-economique/analyse-economique.service.ts` |
| Cotisations | `main_oeuvre.cotisations_sociales_mensuelles_mad` | Ajoutees au salaire pour obtenir le cout mensuel. | `src/main-oeuvre/`, `src/analyse-economique/` |
| Heures mensuelles | `main_oeuvre.heures_mensuelles_reference` | Sert a la fiche salarie ; le calcul courant utilise aussi une base 208 h pour cout horaire. | `src/main-oeuvre/main-oeuvre.service.ts` |
| Heures prevues | `operation_planifiee.heures_estimees_utilisateur_par_ha`, `heures_reference_par_ha`, `heures_prevues_totales` | Effort prevu par parcelle. | `src/analyse-economique/analyse-economique.service.ts` |
| Referentiel heures | `referentiel_heures_main_oeuvre` | Repli lorsque l'utilisateur n'a pas saisi d'heures. | `src/analyse-economique/analyse-economique.service.ts` |
| Heures reelles | `operation_agricole.heures_reelles_main_oeuvre_permanente`, `heures_reelles_disponibles` | Base du ratio final. | `src/operation/operation.service.ts`, `operation_api.dart` |
| Statut campagne | `parcelle_culture.statut_campagne`, `date_cloture` | Distingue imputation provisoire/finale. | `src/parcelle-culture/`, `src/analyse-economique/` |
| Snapshots | `imputation_main_oeuvre_permanente` | Sauvegarde mensuelle des couts imputes. | `migrations/2026-06-06-main-oeuvre-permanente-hybride.sql`, `src/analyse-economique/` |

### Traitement de la main-d'oeuvre permanente

Dans AgriSense, la main-d'oeuvre permanente est consideree comme une charge fixe de l'exploitation et non comme une charge directe d'une operation agricole. Ce choix de modelisation correspond a la realite economique d'un salarie permanent : son salaire est generalement supporte par l'exploitation chaque mois, independamment du nombre exact d'operations realisees. L'application evite donc de l'ajouter directement au cout de chaque operation. Elle enregistre plutot les heures reelles ou estimees de mobilisation afin de calculer un ratio d'effort par parcelle. Ce ratio permet ensuite de repartir la masse salariale mensuelle entre les parcelles selon leur contribution au travail total. La methode distingue les situations provisoires, fondees sur un melange de donnees realisees et prevues, des situations finales, fondees sur les heures reelles apres cloture de campagne. Cette approche donne une lecture plus juste des marges completes, car elle integre les salaires permanents sans les compter deux fois.

## I. Focus materiel agricole et carburant

### Tables et champs utilises

| Table | Champs importants | Role |
|---|---|---|
| `materiel_reference` | `nom`, `famille`, `est_motorise`, `consomme_carburant_directement`, `duree_vie_defaut_ans`, `heures_annuelles_suggerees`, `taux_valeur_residuelle_defaut`, `consommation_reference_l_h` | Referentiel des types de materiels. |
| `equipement_materiel` | `prix_achat_mad`, `cout_annuel_entretien_mad`, `duree_vie_retenue_ans`, `heures_annuelles_retenues`, `amortissement_annuel_mad`, `amortissement_horaire_mad_h`, `entretien_horaire_mad_h`, `cout_horaire_hors_carburant_mad_h`, `consommation_moyenne_l_h` | Equipement permanent de l'exploitation. |
| `operation_equipement` | `type_usage`, `duree_utilisation_heures`, `cout_hors_carburant`, `cout_location_mad`, `quantite_carburant_l`, `cout_carburant_mad`, `cout_total_equipement_mad`, `niveau_precision_cout` | Ligne de materiel dans une operation. |
| `carburant_stock` | `type_carburant`, `prix_unitaire`, `id_stock` | Source de valorisation du carburant. |
| `mouvement_stock_intrant` | `type_mouvement`, `quantite`, `prix_unitaire`, `reference_type`, `reference_id` | Sorties de carburant liees aux operations. |

### Formules presentes

- Valeur residuelle estimee : `prix_achat_mad x taux_valeur_residuelle_applique`.
- Amortissement annuel : `(prix_achat_mad - valeur_residuelle_estimee_mad) / duree_vie_retenue_ans`, avec amortissement nul lorsque l'age depasse la duree de vie.
- Amortissement horaire : `amortissement_annuel_mad / heures_annuelles_retenues`.
- Entretien horaire : `cout_annuel_entretien_mad / heures_annuelles_retenues`.
- Cout horaire hors carburant : `amortissement_horaire_mad_h + entretien_horaire_mad_h`.
- Cout materiel permanent dans une operation : `cout_horaire_hors_carburant x duree_utilisation_heures + cout_carburant_mad`.
- Cout materiel loue : `tarif_unitaire_mad x quantite_facturee + cout_carburant_mad`. Le cout chauffeur non inclus est calcule separement et insere comme ligne de main-d'oeuvre.
- Carburant reel : `quantite_carburant_l x prix_litre_stock`.
- Carburant estime : `duree_utilisation_heures x consommation_l_h_utilisee x prix_litre_stock`.

### Calcul du cout d'utilisation du materiel agricole

Le module materiel d'AgriSense repose sur une distinction entre le materiel permanent de l'exploitation et le materiel loue. Pour le materiel permanent, le cout d'utilisation est fonde sur une logique d'amortissement et d'entretien. Le prix d'achat, la valeur residuelle, la duree de vie retenue et les heures annuelles d'utilisation permettent d'obtenir un amortissement horaire. L'entretien annuel est egalement converti en cout horaire. Lorsqu'un equipement permanent est utilise dans une operation, le cout hors carburant est calcule en multipliant la somme de l'amortissement horaire et de l'entretien horaire par la duree d'utilisation. Si le materiel consomme du carburant, le cout du carburant est ajoute selon une quantite reelle ou estimee. Pour le materiel loue, le systeme utilise une facturation par forfait, heure, jour ou hectare, puis ajoute le carburant lorsque celui-ci n'est pas inclus. Cette modelisation permet d'integrer les charges mecanisees dans les couts directs des operations tout en distinguant les couts de possession, de location et d'energie.

## J. Focus recoltes, lots et ventes

### Chaine fonctionnelle

1. L'utilisateur enregistre une recolte a partir d'une parcelle, ou une operation de type recolte peut synchroniser une recolte.
2. Le service verifie que la parcelle existe et qu'une culture active lui est associee.
3. La table `recolte` est alimentee avec la quantite recoltee, l'unite, la date et des snapshots de culture/variete.
4. Un numero de lot est genere a partir du nom de culture et de l'annee.
5. Un enregistrement `lot_recolte` est cree avec `quantite_initiale = quantite_recoltee` et `quantite_restante = quantite_recoltee`.
6. Une vente doit obligatoirement etre creee depuis un lot de recolte.
7. La vente verifie que la quantite vendue est positive et qu'elle ne depasse pas `quantite_restante`.
8. Le montant total recu est obligatoire ; le prix unitaire est calcule par `montant_total_recu_mad / quantite_vendue`.
9. Le lot est mis a jour : `quantite_restante` diminue, et le statut devient `disponible`, `partiellement_vendu` ou `epuise`.
10. Les recettes sont reliees a la parcelle par `id_parcelle`, `id_parcelle_culture`, `id_recolte` et `id_lot_recolte`.

### Tables concernees

| Table | Role |
|---|---|
| `recolte` | Enregistre la production recoltee par parcelle et campagne. |
| `lot_recolte` | Suit le stock de production disponible a la vente. |
| `vente` | Enregistre les sorties de lots et les recettes. |
| `parcelle` | Origine spatiale de la production. |
| `parcelle_culture` | Origine culturale/campagne de la production. |
| `culture` | Nom et variete associes a la recolte. |

### Fichiers backend et frontend

| Niveau | Fichiers |
|---|---|
| Backend recoltes | `src/recolte/recolte.service.ts`, `src/recolte/recolte.controller.ts` |
| Backend lots | `src/lot-recolte/lot-recolte.service.ts`, `src/lot-recolte/lot-recolte.controller.ts` |
| Backend ventes | `src/vente/vente.service.ts`, `src/vente/vente.controller.ts` |
| Frontend recoltes/lots | `agrisense_mobile_clean/lib/services/recolte_api.dart`, `harvest_screen.dart`, `harvest_stock_screen.dart` |
| Frontend ventes | `agrisense_mobile_clean/lib/services/vente_api.dart`, `sales_screen.dart` |

### Regles de validation

- Une recolte ne peut pas etre creee si la parcelle n'a pas de culture active.
- Une recolte deja vendue via son lot ne peut plus modifier retroactivement le stock de recolte.
- Une vente directe par parcelle est refusee : elle doit sortir d'un lot.
- La quantite vendue doit etre superieure a 0.
- Le montant total recu est obligatoire et non negatif.
- La quantite vendue ne peut pas depasser la quantite restante du lot.

### Liaison entre recoltes, lots de production et ventes

La liaison entre recoltes, lots et ventes garantit la tracabilite economique de la production. Une recolte enregistree sur une parcelle cree automatiquement un lot de production, qui represente le stock commercialisable issu de cette parcelle. La vente n'est pas saisie directement comme une recette isolee ; elle doit sortir d'un lot existant. Cette contrainte permet de suivre la quantite restante, de detecter les ventes superieures au stock disponible et de relier chaque recette a sa parcelle et a sa culture d'origine. Le modele donne ainsi une coherence entre la production physique et le resultat economique, car les marges par parcelle utilisent des ventes dont l'origine agricole est identifiable.

## K. Validations du modele de donnees

| Validation | Module | Condition | Message | Fichier | Importance |
|---|---|---|---|---|---|
| Stock intrant insuffisant | Operation intrant | `quantite_stock < quantite_utilisee` | `Stock ... insuffisant. Disponible: ..., demande: ...` | `src/operation-intrant/operation-intrant.service.ts` | Evite de consommer plus que le stock disponible. |
| Stock general insuffisant | Mouvement stock | Sortie stock qui rendrait `quantite_stock` negative | `Stock insuffisant. Disponible: ..., demande: ...` | `src/common/intrant-stock.ts` | Garantit la coherence des mouvements. |
| Stock carburant insuffisant | Operation equipement | Carburant stock disponible < quantite demandee | `Stock de carburant insuffisant...` | `src/operation/operation.service.ts` | Evite une consommation energetique impossible. |
| Quantite intrant negative ou nulle | Operation intrant | `quantite_utilisee <= 0` | `quantite_utilisee doit etre un nombre strictement positif.` | `src/operation-intrant/operation-intrant.service.ts` | Garantit une consommation physiquement valide. |
| Intrant sans stock | Operation intrant | Intrant non rattache a `stock` | `Intrant ... non lie a un stock.` | `src/operation-intrant/operation-intrant.service.ts` | Impose la tracabilite des consommations. |
| Operation sans exploitation identifiable | Operation intrant | Operation sans parcelle/exploitation | `Impossible de trouver l'exploitation de cette operation.` | `src/operation-intrant/operation-intrant.service.ts` | Evite de croiser des stocks d'une autre exploitation. |
| Operation sans date | Operation | `date_operation` vide pour operation realisee | `La date reelle est obligatoire.` | `src/operation/operation.service.ts` | Permet les filtres calendaires et economiques. |
| Duree operation invalide | Operation | `duree_heures <= 0` | `La duree totale doit etre superieure a 0 heure.` | `src/operation/operation.service.ts` | Necessaire pour couts main-d'oeuvre/materiel. |
| Surface operation invalide | Operation | `surface_concernee <= 0` | `La surface concernee doit etre superieure a 0.` | `src/operation/operation.service.ts` | Necessaire aux couts par hectare. |
| Categorie operation absente | Operation | `categorie_operation` vide | `La categorie d'operation est obligatoire.` | `src/operation/operation.service.ts` | Structure le detail technique et la planification. |
| Recolte sans parcelle/culture active | Recolte | Parcelle inexistante ou sans culture | `Parcelle introuvable.` ou `Aucune culture active n'est associee...` | `src/recolte/recolte.service.ts` | Relie la production a son origine. |
| Recolte deja vendue | Recolte | Vente associee au lot de recolte | `Impossible de modifier le stock de recolte : des ventes y sont associees.` | `src/recolte/recolte.service.ts` | Evite de modifier un stock deja commercialise. |
| Quantite recoltee invalide | Operation/Recolte | `quantite_recoltee <= 0` | `La quantite recoltee doit etre superieure a 0.` | `src/operation/operation.service.ts`, `src/recolte/recolte.service.ts` | Garantit une production positive. |
| Vente sans lot | Vente | Pas de `id_lot_recolte` | `Lot de recolte obligatoire...` | `src/vente/vente.service.ts` | Impose la vente depuis le stock de production. |
| Vente directe par parcelle | Vente | `id_parcelle` sans lot | `Une vente doit sortir d'un lot de recolte en stock...` | `src/vente/vente.service.ts` | Evite des recettes non tracables. |
| Quantite vendue invalide | Vente | `quantite_vendue <= 0` | `La quantite vendue doit etre superieure a 0.` | `src/vente/vente.service.ts` | Garantit une vente positive. |
| Vente superieure au stock disponible | Vente | `quantite_vendue > quantite_restante` | `Stock insuffisant dans le lot...` | `src/vente/vente.service.ts` | Evite les ventes au-dela du stock. |
| Montant de vente absent ou negatif | Vente | Montant absent ou < 0 | `Le montant total recu est obligatoire.` ; `Le montant total recu ne peut pas etre negatif.` | `src/vente/vente.service.ts` | Necessaire au calcul des recettes. |
| Permanent dans cout direct operation | Operation main-d'oeuvre | Type intervenant permanent | `La main-d'oeuvre permanente n'est pas imputee dans les operations...` | `src/operation-main-oeuvre/operation-main-oeuvre.service.ts`, `src/operation/operation.service.ts` | Evite le double comptage. |
| Donnees economiques fixes absentes | Analyse economique | Heures prevues/surface/effort manquants | Statut `COUT_FIXE_NON_DISPONIBLE` | `src/analyse-economique/analyse-economique.service.ts` | Signale une marge complete non calculable. |
| Surface parcelle non positive | Base de donnees | `superficie_parcelle <= 0` | Contrainte CHECK, message SQL non personnalise | `database.sql`, `migrations/2026-05-16-check-constraints.sql` | Coherence agronomique et calcul par hectare. |

## L. Elements a mettre en annexe

| Element | Pourquoi le mettre en annexe | Fichier/source |
|---|---|---|
| MCD detaille complet | Trop dense pour le corps du chapitre ; inclurait toutes les tables techniques et referentiels. | `database.sql`, introspection PostgreSQL |
| MLD complet | Le corps du rapport doit rester lisible ; le MLD complet peut lister toutes les colonnes. | `database.sql`, `migrations/*.sql` |
| Schema SQL complet | Document volumineux de reference technique. | `agrisense-backend/database.sql` |
| Liste complete des tables | Utile pour audit ou maintenance, moins pour l'explication academique. | `database.sql`, `information_schema` |
| Liste complete des endpoints API | Pertinente en annexe d'architecture REST. | `src/*/*.controller.ts`, Swagger `/api-docs` |
| Details des migrations | Important pour la tracabilite technique de l'evolution du schema. | `agrisense-backend/migrations/*.sql` |
| Diagrammes Mermaid detailles | Un diagramme complet surchargerait le chapitre. | Diagrammes a generer depuis le MLD complet |
| Scenarios de test | Appuient la validation, mais ne doivent pas alourdir le corps du chapitre. | `agrisense-backend/test/`, `agrisense_mobile_clean/test/` |
| Fichiers backend importants | Reference de maintenance. | `src/app.module.ts`, `src/common/costs.ts`, `src/analyse-economique/`, `src/operation/`, `src/stock/`, `src/vente/`, `src/recolte/` |
| Fichiers frontend importants | Reference d'implementation des formulaires et appels API. | `operation_api.dart`, `intrants_stock_api.dart`, `main_oeuvre_api.dart`, `equipement_api.dart`, `recolte_api.dart`, `vente_api.dart`, `economic_margin_api.dart` |
| Table `audit_log` | Migration presente mais table absente de la base locale inspectee ; a verifier avant inclusion dans le corps. | `migrations/2026-05-25-audit-log.sql` |
| Dashboard | Module fonctionnel sans table relationnelle dediee identifiable. | `src/dashboard/dashboard.service.ts` |

## M. Redaction academique complete du chapitre IV

### Introduction

La modelisation des donnees constitue une etape centrale dans la conception d'une application de gestion technico-economique agricole. Dans le cas d'AgriSense, l'objectif n'est pas seulement de stocker des informations descriptives sur une exploitation, mais de relier les donnees techniques du terrain aux indicateurs economiques necessaires au pilotage agricole. La base de donnees doit donc representer l'exploitation, les parcelles, les cultures, les operations agricoles, les ressources mobilisees, les stocks, les recoltes, les ventes et les methodes de calcul de couts et de marges.

Ce chapitre presente le modele de donnees de la nouvelle version d'AgriSense et les principales methodes de calcul economique integrees dans l'application. L'analyse s'appuie sur les fichiers reellement presents dans le projet, notamment le schema SQL, les migrations PostgreSQL, les services backend NestJS et les services API utilises par le frontend Flutter.

### IV.1. Passage du modele conceptuel vers une base de donnees operationnelle

La conception initiale d'AgriSense peut etre interpretee comme un modele conceptuel centre sur quelques objets metier : exploitant, exploitation, parcelle, culture, operation, stock, recolte et vente. La version operationnelle enrichit fortement cette structure afin de supporter les exigences d'une gestion agricole reelle. La parcelle devient l'unite de consolidation : elle porte les cultures successives, recoit les plans culturaux, accueille les operations realisees et permet d'attribuer les couts et les recettes.

Le passage a PostgreSQL introduit plusieurs adaptations. La relation entre parcelle et culture est materialisee par `parcelle_culture`, ce qui permet de gerer les campagnes, les dates de debut et de fin, ainsi que la cloture des resultats. La planification est separee des realisations : `operation_planifiee` represente le prevu, tandis que `operation_agricole` represente le realise. Les ressources mobilisees sont normalisees dans des tables de detail : `operation_intrant`, `operation_main_oeuvre` et `operation_equipement`. Les stocks sont enrichis par des tables specialisees pour les semences, fertilisants, produits phytosanitaires, carburants et autres articles, ainsi que par un historique de mouvements.

Cette evolution est necessaire pour produire des indicateurs economiques fiables. Sans distinction entre operation prevue et realisee, il serait difficile de comparer les charges attendues et reelles. Sans historique des mouvements de stock, la consommation d'intrants ne serait pas traçable. Sans lot de recolte, les ventes ne pourraient pas etre reliees a leur origine parcellaire. Enfin, sans une logique specifique de main-d'oeuvre permanente, le risque de double comptage des salaires serait important.

### IV.2. Modele Conceptuel des Donnees de la nouvelle version d'AgriSense

#### IV.2.1. Presentation generale du MCD

Le MCD simplifie d'AgriSense s'organise autour de cinq domaines. Le premier domaine decrit la structure de l'exploitation : l'exploitant, l'exploitation, les parcelles et les cultures. Le deuxieme domaine couvre la gestion technique : plans culturaux, operations planifiees, operations realisees et consommations d'intrants. Le troisieme domaine concerne les ressources : main-d'oeuvre, equipements et carburant. Le quatrieme domaine relie la production et la commercialisation : recoltes, lots et ventes. Le cinquieme domaine couvre l'analyse economique : couts directs, couts fixes imputes et marges.

#### IV.2.2. Entites principales

Les entites les plus structurantes sont `Exploitation`, `Parcelle`, `Parcelle-Culture`, `Plan Cultural`, `Operation Planifiee`, `Operation Agricole`, `Stock`, `Main-d'oeuvre`, `Equipement`, `Recolte`, `Lot de Recolte`, `Vente` et `Imputation de Main-d'oeuvre Permanente`. Chacune correspond a un objet de gestion agricole. La parcelle occupe une place centrale, car elle relie l'espace agricole, la culture, les interventions techniques, la production et les resultats economiques.

#### IV.2.3. Associations et cardinalites

Un exploitant possede une ou plusieurs exploitations. Une exploitation contient plusieurs parcelles. Une parcelle peut recevoir plusieurs cultures dans le temps par l'association `parcelle_culture`. Un plan cultural est rattache a une parcelle ou une campagne et contient plusieurs operations planifiees. Une operation planifiee peut etre realisee et reliee a une operation agricole. Une operation agricole peut consommer plusieurs intrants, utiliser plusieurs equipements et mobiliser plusieurs lignes de main-d'oeuvre occasionnelle. Une recolte est rattachee a une parcelle et produit un ou plusieurs lots. Une vente est rattachee a un lot de recolte, ce qui garantit la tracabilite du produit vendu.

#### IV.2.4. Justification du MCD

Le MCD retenu repond a une logique de gestion technico-economique. Les entites techniques decrivent les actions agricoles, tandis que les entites economiques decrivent les charges et les produits. La separation entre stock d'intrants, operation, recolte et vente permet de suivre le cycle complet : achat, utilisation, production, commercialisation et analyse. La separation entre main-d'oeuvre occasionnelle et permanente est egalement justifiee : l'occasionnelle est directement rattachee a l'operation, tandis que la permanente est imputee aux parcelles selon un ratio d'effort.

### IV.3. Modele Logique des Donnees de la nouvelle version d'AgriSense

#### IV.3.1. Passage du MCD au MLD

Le passage du MCD au MLD se traduit par la creation de tables relationnelles et de cles etrangeres. Les associations 1,N sont representees par une cle etrangere placee du cote de l'entite dependante. Les associations plus complexes sont materialisees par des tables d'association, comme `parcelle_culture`, `operation_intrant`, `operation_main_oeuvre`, `operation_equipement` et `imputation_main_oeuvre_permanente`.

#### IV.3.2. Tables principales

Les tables principales de l'application sont `exploitant`, `exploitation`, `parcelle`, `culture`, `parcelle_culture`, `plan_cultural`, `operation_planifiee`, `operation_agricole`, `stock`, `mouvement_stock_intrant`, `main_oeuvre`, `equipement_materiel`, `recolte`, `lot_recolte`, `vente`, `analyse_economique` et `imputation_main_oeuvre_permanente`. Les tables specialisees `semence`, `fertilisant`, `produit_phytosanitaire`, `carburant_stock` et `autre_article_stock` detaillent les differents types d'articles de stock.

#### IV.3.3. Cles primaires et cles etrangeres

La plupart des tables utilisent une cle primaire numerique auto-incrementee, par exemple `id_exploitation`, `id_parcelle`, `id_operation`, `id_recolte` ou `id_vente`. Une exception importante est `main_oeuvre`, dont la cle primaire principale est `cin`, tout en possedant egalement un identifiant technique `id_main_oeuvre`. Les cles etrangeres assurent la coherence entre les domaines : `parcelle.id_exploitation`, `parcelle_culture.id_parcelle`, `operation_agricole.id_parcelle`, `recolte.id_parcelle`, `vente.id_lot_recolte` et `imputation_main_oeuvre_permanente.id_parcelle`.

#### IV.3.4. Relations entre les tables

Les relations sont construites pour conserver la tracabilite. Par exemple, une vente conserve `id_lot_recolte`, `id_recolte`, `id_parcelle` et `id_parcelle_culture`, ce qui permet de retrouver l'origine du produit vendu. Une operation agricole conserve ses couts agreges dans `operation_agricole`, mais les details restent disponibles dans les tables de lignes. Cette double structure facilite a la fois le calcul rapide des marges et l'audit detaille des charges.

### IV.4. Chaine fonctionnelle des donnees

La chaine fonctionnelle suit le cycle agricole complet. L'exploitant cree son exploitation et ses parcelles. Il associe ensuite les parcelles a des cultures et a des campagnes. A partir de ces informations, un plan cultural peut etre etabli. Les operations realisees sont ensuite saisies avec leurs details : duree, surface, intrants, materiel, carburant et main-d'oeuvre. Les consommations d'intrants diminuent les stocks. Les recoltes alimentent des lots de production. Les ventes sortent de ces lots et generent les recettes. Le module economique consolide enfin les couts directs, les couts fixes imputes et les recettes afin de produire les marges.

Cette chaine permet de transformer une saisie terrain en indicateurs de gestion. Une operation de fertilisation, par exemple, consomme un fertilisant du stock, cree un mouvement de sortie, alimente le cout direct de la parcelle et contribue ensuite au calcul de la marge. Une recolte cree un lot, et chaque vente diminue ce lot tout en alimentant les recettes. Le modele assure ainsi la continuite entre les flux physiques et les flux economiques.

### IV.5. Methodes de calcul economique

#### IV.5.1. Calcul du cout des intrants

Le cout des intrants est calcule a partir de la quantite utilisee et du prix unitaire de l'article de stock. Pour les semences, fertilisants, produits phytosanitaires et autres articles, la formule generale est : cout intrant = quantite utilisee x prix unitaire. Lorsque le champ `cout_total` est renseigne, il peut etre utilise directement. Chaque consommation est associee a un mouvement de stock qui diminue la quantite disponible.

#### IV.5.2. Calcul du cout de la main-d'oeuvre occasionnelle

La main-d'oeuvre occasionnelle est traitee comme une charge directe d'operation. Le code supporte plusieurs modes de remuneration : horaire, journalier, forfaitaire, equipe par heure, equipe par jour, hectare et tonne pour les operations de recolte. Le cout est donc calcule selon le mode choisi, par exemple `tarif x duree`, `nombre_ouvriers x tarif x duree` ou `tarif x surface`. Ces lignes alimentent `cout_main_oeuvre_occasionnelle`.

#### IV.5.3. Imputation de la main-d'oeuvre permanente

La main-d'oeuvre permanente n'est pas ajoutee au cout direct des operations. Elle est consideree comme un cout fixe mensuel. La masse salariale mensuelle est calculee a partir des salaires et cotisations des permanents actifs. Elle est ensuite repartie entre les parcelles selon un ratio d'effort. Ce ratio utilise les heures prevues, les heures reelles et le statut de la campagne. Les campagnes en cours peuvent produire une imputation provisoire, tandis que les campagnes cloturees produisent une imputation finale ou finale partielle si les heures reelles sont incompletes.

#### IV.5.4. Calcul du cout du materiel agricole

Pour le materiel permanent, le cout horaire hors carburant est la somme de l'amortissement horaire et de l'entretien horaire. L'amortissement est calcule a partir du prix d'achat, de la valeur residuelle et de la duree de vie. Le cout d'utilisation dans une operation est ensuite obtenu en multipliant ce cout horaire par la duree d'utilisation. Pour le materiel loue, le cout depend du mode de facturation et du tarif saisi.

#### IV.5.5. Calcul du cout du carburant

Le carburant peut etre calcule a partir d'une quantite reelle ou d'une estimation. Dans le mode reel, le cout est egal a `quantite x prix unitaire du carburant en stock`. Dans le mode estime, la quantite est calculee par `duree d'utilisation x consommation moyenne`. Le carburant doit provenir du stock de l'exploitation dans la logique actuelle du service d'operation, ce qui permet de decremente le stock et d'eviter une consommation non tracee.

#### IV.5.6. Calcul du cout total d'une operation

Le cout total d'une operation est la somme des composantes directes : intrants, carburant, equipements, main-d'oeuvre occasionnelle et autres charges. La formule implementee dans `common/costs.ts` exclut volontairement la main-d'oeuvre permanente du cout direct. Cette synthese est stockee dans `operation_agricole.cout_total_operation` et sert ensuite aux analyses par parcelle.

#### IV.5.7. Calcul des recettes, marges et solde provisoire

Les recettes sont calculees a partir du montant total recu lorsqu'il est disponible ; sinon elles sont calculees par `quantite vendue x prix unitaire`. La marge brute est egale aux recettes moins les couts directs. La marge complete soustrait en plus les couts fixes imputes de main-d'oeuvre permanente. Les marges peuvent etre calculees par parcelle, par culture, par campagne, par mois ou de maniere cumulee. Le solde economique provisoire est fonctionnellement represente par les marges cumulees, mais l'indicateur n'apparait pas comme table ou champ autonome.

### Conclusion

Le modele de donnees d'AgriSense traduit une approche integree de la gestion agricole. Il relie les informations spatiales, techniques, humaines, materielles, productives et commerciales afin de produire des indicateurs economiques utiles a la decision. La base PostgreSQL ne se limite pas a l'enregistrement des donnees ; elle organise les relations necessaires au calcul des couts, des recettes et des marges. La distinction entre charges directes et couts fixes imputes constitue l'un des apports majeurs du modele, car elle permet d'obtenir une vision plus realiste de la rentabilite par parcelle et par campagne. Certaines fonctionnalites restent partiellement implementees, notamment la notion de dashboard sous forme de table ou l'indicateur autonome de solde economique provisoire, mais le socle de donnees et de calcul economique est deja suffisamment structure pour appuyer une gestion technico-economique agricole avancee.
