# Export global des travaux AgriSense depuis le debut

Date d'export : 20 mai 2026  
Projet : AgriSense  
Workspace principal : `C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

Ce document resume les travaux realises, integres, corriges ou audites sur AgriSense depuis le debut de la collaboration. Il est redige pour pouvoir etre transmis directement a un autre chatbot, a un encadrant ou a une personne qui reprend le projet.

---

## 1. Contexte general du projet

AgriSense est une application de gestion technico-economique d'exploitation agricole.

Stack technique :

- Backend : NestJS, TypeORM, PostgreSQL.
- Frontend : Flutter.
- API : REST, documentee avec Swagger.
- Base locale : PostgreSQL `AgriSense`.
- Modules principaux :
  - inscription et exploitation ;
  - parcelles ;
  - cultures et varietes ;
  - planification culturale ;
  - operations agricoles realisees ;
  - stocks et achats ;
  - main-d'oeuvre ;
  - equipements et materiels ;
  - gestion economique ;
  - meteo ;
  - tableaux de bord et accueil.

Principe global retenu :

```text
Exploitation
-> Parcelles
-> Culture et variete sur parcelle
-> Planification
-> Stocks disponibles
-> Operations realisees
-> Intrants + main-d'oeuvre + equipements
-> Calculs de couts
-> Historique, calendriers, ventes, marges futures
```

---

## 2. Regles structurantes conservees

### 2.1 Distinction entre previsionnel et realise

AgriSense distingue clairement :

1. Le referentiel technique theorique :
   - modeles scientifiques internes ;
   - non visible comme calendrier autonome.

2. Le calendrier de planification :
   - ce qui est prevu ;
   - operations planifiees, modifiables avant execution ;
   - stades de culture separes des operations.

3. Le calendrier reel des operations :
   - ce qui a ete vraiment fait ;
   - alimente par les operations agricoles realisees ;
   - distinct du calendrier de planification.

### 2.2 Passage volontaire de la planification vers le realise

La liaison planification -> operation realisee a ete concue comme volontaire :

```text
Operation planifiee
-> bouton "Realiser" / "Enregistrer comme realisee"
-> formulaire d'operation agricole existant
-> saisie des donnees reelles
-> creation operation reelle
-> operation planifiee marquee executee
```

Regles retenues :

- jamais de transformation automatique ;
- jamais de realisation creee seulement parce qu'une date est depassee ;
- le formulaire reel reste celui du module operations ;
- stocks, couts, main-d'oeuvre et equipements restent calcules par le module operations.

---

## 3. Audit global realise

Un audit critique complet a ete demande et produit autour de :

- architecture globale ;
- backend NestJS ;
- frontend Flutter ;
- base de donnees ;
- coherence metier ;
- UX/UI ;
- calculs economiques ;
- stocks ;
- planification ;
- operations realisees ;
- main-d'oeuvre ;
- equipements.

Fichiers de rapport crees ou maintenus :

- `AUDIT_AGRISENSE_COMPLET.md`
- `AMELIORATIONS_IMPLEMENTEES.md`
- `RECOMMANDATIONS_FUTURES.md`
- `RAPPORT_SESSION_2026-05-20.md`
- `EXPORT_TRAVAUX_AGRISENSE_DEPUIS_DEBUT.md`

Constats importants :

- Les gros ecrans Flutter restent volumineux, notamment :
  - `planning_screen.dart`
  - `agricultural_operation_entry_screen.dart`
  - `equipment_screen.dart`
- Certains choix de migration/schema sont encore tres dynamiques cote backend.
- Les modules sont fonctionnels mais doivent rester surveilles pour eviter la duplication de logique.

---

## 4. Planification culturale

### 4.1 Cultures prises en charge

Le module Planification a ete enrichi autour des cultures prototypes :

- oignon ;
- tomate ;
- pomme de terre ;
- courge ;
- courgette ;
- potiron / citrouille.

### 4.2 Logique J0

J0 correspond a une operation au champ :

- oignon : repiquage au champ ;
- tomate : transplantation au champ ;
- pomme de terre : plantation des tubercules ;
- courge : semis direct.

Les operations de pepiniere ne sont pas integrees au calendrier de planification.

### 4.3 Distinction corrigee entre date optimale et operations

Une demande specifique a ete traitee :

1. La date optimale de mise en place de la culture est verifiee uniquement avant la creation du calendrier.
2. Si J0 est hors periode optimale :
   - avertissement non bloquant ;
   - proposition d'une date plus favorable ;
   - possibilite de continuer avec la date choisie.
3. Apres creation du calendrier :
   - affichage d'un avertissement global en haut du calendrier ;
   - pas de repetition de cet avertissement sur chaque operation.
4. Les operations sont calculees uniquement par rapport a J0 :
   - J-35 a J-15 ;
   - J0 ;
   - J+10 a J+20 ;
   - etc.
5. Les statuts des operations sont bases sur les fenetres techniques calculees depuis J0, pas sur la fenetre optimale generale de plantation.

### 4.4 Creation de calendrier

Deux modes ont ete definis :

- "Proposez-moi un itineraire" :
  - generation automatique depuis le referentiel AgriSense ;
  - calendrier cree pour la parcelle ;
  - modifiable ensuite par l'utilisateur.

- "Creer mon propre itineraire" :
  - calendrier vide ;
  - ajout manuel d'operations ;
  - propositions d'operations adaptees a la culture.

Principe retenu :

- une parcelle doit avoir un calendrier actif coherent ;
- pas de pages separees inutiles entre planning manuel et itineraire suggere ;
- les deux modes aboutissent a un calendrier de planification utilisateur.

### 4.5 Operations planifiees

Fonctionnalites travaillees :

- modification des dates d'une operation planifiee ;
- modification appliquee directement sans devoir sortir/revenir ;
- avertissement si date hors fenetre technique ;
- retrait/annulation d'operation ;
- ajout d'operation compatible avec la culture ;
- option "Autre operation personnalisee" ;
- conservation des dates recommandees initiales ;
- separation entre date recommandee et date planifiee utilisateur.

### 4.6 Stades de culture

Les stades sont separes des operations :

- reprise ;
- croissance vegetative ;
- bulbaison ;
- floraison ;
- nouaison ;
- tuberisation ;
- grossissement ;
- maturation ;
- entree en recolte.

Regle :

- un stade n'est jamais une operation ;
- il n'est pas modifiable dans cette phase.

### 4.7 Retard des operations

Un affichage a ete demande et travaille :

```text
X tache(s) planifiee(s) ont depasse leur date prevue
```

Objectif :

- afficher ce message seulement si des operations sont en retard ;
- lister les operations concernees ;
- permettre des actions rapides :
  - Modifier ;
  - Realiser ;
  - Annuler.

### 4.8 Accueil et operations a faire

La section "Operations a faire" de l'accueil a ete enrichie :

- affichage des operations planifiees pertinentes ;
- boutons d'action rapides :
  - Realiser ;
  - Modifier ;
  - Annuler ;
- disparition des operations deja executees ;
- integration avec la logique de la page Planification.

---

## 5. Operations agricoles realisees

### 5.1 Objectif du module

Le module Operations agricoles realisees permet d'enregistrer ce qui a vraiment ete fait au champ.

Categories prevues :

- preparation du sol ;
- semis & plantation ;
- irrigation ;
- fertilisation ;
- traitement phytosanitaire ;
- entretien cultural ;
- surveillance / suivi cultural ;
- recolte ;
- autre operation.

### 5.2 Formulaire d'operation

Champs communs :

- parcelle ;
- culture et variete affichees depuis la parcelle ;
- date reelle ;
- operation sur plusieurs jours ;
- duree ;
- surface concernee ;
- remarque.

Champs specifiques selon categorie :

- travail du sol ;
- implantation ;
- irrigation ;
- fertilisation ;
- traitement ;
- entretien ;
- surveillance ;
- recolte.

### 5.3 Ressources et couts

Le module operations a ete concu autour de :

- intrants consommes ;
- main-d'oeuvre occasionnelle ;
- equipements et materiels ;
- carburant ;
- couts totaux ;
- couts par hectare.

Important :

- les doses par hectare sont calculees a partir des quantites reellement utilisees ;
- les snapshots economiques doivent etre conserves ;
- les mouvements de stock doivent correspondre aux quantites reellement consommees.

### 5.4 Calendrier reel et historique

Demandes UX traitees :

- le calendrier des realisations doit rester une vraie vue calendrier ;
- l'historique doit etre une liste, pas un calendrier ;
- historique filtrable/lisible par parcelle ;
- calendrier reel distinct du calendrier de planification.

---

## 6. Stocks et mouvements

Travaux et regles importantes :

- verification des stocks negatifs ;
- verification des mouvements de stock ;
- correction d'agregats economiques historiques ;
- creation d'un script de reparation controlee :

```text
agrisense-backend/scripts/repair-operation-cost-aggregates.js
```

Le script :

- fonctionne en dry-run par defaut ;
- corrige avec `--apply` ;
- ne modifie pas les snapshots ;
- corrige uniquement les agregats derives dans `operation_agricole`.

Operations historiques corrigees dans la base locale :

- operation 9 ;
- operation 10 ;
- operation 12 ;
- operation 103.

Regle metier demandee ensuite :

- tout ce qui est utilise doit exister dans le stock ;
- le carburant doit aussi venir du stock ;
- pas de carburant "hors stock" dans la logique cible ;
- lors de la modification d'une operation, les mouvements de stock doivent etre recalcules en delta coherent.

Statut :

- la regle est documentee comme exigence forte ;
- elle doit rester un point de controle critique dans les tests futurs si toutes les branches de modification ne sont pas encore couvertes.

---

## 7. Main-d'oeuvre

### 7.1 Main-d'oeuvre permanente

La fiche de main-d'oeuvre permanente a ete enrichie avec :

- nom ;
- prenom ;
- fonction ;
- statut actif/inactif ;
- remarque ;
- CNSS ;
- numero CNSS facultatif ;
- date d'affiliation facultative ;
- salaire mensuel ;
- cotisations sociales mensuelles ;
- mode de calcul du cout horaire :
  - automatique ;
  - personnalise.

Formule :

```text
cout_horaire_calcule =
(salaire_mensuel + cotisations_sociales_mensuelles) / 208
```

Le cout horaire retenu doit etre disponible pour les operations futures.

### 7.2 Main-d'oeuvre occasionnelle

Regle metier retenue :

- pas de base dediee pour les ouvriers occasionnels ;
- saisie au niveau de l'operation seulement :
  - heures totales ;
  - montant total paye ;
  - nombre de personnes facultatif ;
  - cout moyen indicatif.

Clarification demandee :

- preciser s'il s'agit de MAD/heure ou MAD/personne.

### 7.3 Evolution metier recente

Nouvelle demande metier :

- dans les operations, ne prendre en compte que la main-d'oeuvre occasionnelle ;
- la main-d'oeuvre permanente sera traitee comme cout fixe de campagne selon les heures travaillees par parcelle ;
- ce point est a integrer dans la suite de la gestion economique/campagne.

---

## 8. Equipements et materiels

### 8.1 Referentiel normalise

Un referentiel technico-economique de materiels agricoles a ete integre.

Il contient notamment :

- traction ;
- travail du sol ;
- semis ;
- fertilisation & amendements ;
- protection des cultures ;
- recolte ;
- fenaison ;
- manutention & logistique ;
- divers.

Nombre actuel de references exposees par API :

```text
47
```

### 8.2 Donnees stockees par reference

Chaque reference contient :

- nom ;
- famille ;
- type de materiel ;
- puissance indicative ;
- motorise ou non ;
- consommation directe de carburant ou non ;
- type d'energie ;
- duree de vie ;
- heures annuelles ;
- taux de valeur residuelle ;
- consommation indicative ;
- taux d'amortissement ;
- taux de reparation ;
- categories d'operations compatibles.

Regles confirmees par l'utilisateur :

- valeur residuelle : 33 % pour tous ;
- utilisation annuelle convertie en heures pour tous ;
- reparations calculees comme pourcentage du prix d'achat ;
- consommations des materiels traines/passifs indicatives seulement ;
- categories deduites selon la famille.

### 8.3 Formulaire equipement permanent

Le formulaire permet :

- choix du type de materiel ;
- nom interne ;
- marque ;
- modele ;
- etat a l'acquisition ;
- annee acquisition ;
- annee fabrication ;
- prix d'achat ;
- entretien annuel ;
- duree de vie retenue ;
- heures/an ;
- taux valeur residuelle ;
- type carburant si motorise ;
- puissance ;
- consommation moyenne.

### 8.4 Correction de bug d'affichage

Bug detecte :

```text
10000 x 0.33 = 3300
mais l'UI affichait 33
```

Cause :

- le formatage supprimait tous les zeros finaux, meme les zeros significatifs.

Correction :

- `300` reste `300` ;
- `3300` reste `3300` ;
- `0.33` reste `0.33`.

### 8.5 Option "Autre materiel"

Ajout :

- reference `Autre materiel agricole` ;
- champ `Type de materiel personnalise` affiche seulement si cette option est choisie.

### 8.6 Selection categorisee des materiels

La liste plate a ete remplacee par un selecteur organise :

- recherche ;
- filtres par famille ;
- groupes de materiels ;
- icones ;
- type ;
- puissance ;
- consommation indicative.

Objectif :

- rendre le choix plus facile pour l'utilisateur.

### 8.7 Machines d'occasion

Nouvelle logique ajoutee pour les machines d'occasion :

Champs ajoutes :

- heures deja effectuees avant achat ;
- majoration reparations occasion en % ;
- cout de remise en etat initiale.

Principe :

```text
amortissement =
(prix reel paye - valeur de reprise estimee) / duree utile retenue
```

Les reparations :

- sont majorees selon l'age ;
- les heures deja effectuees ;
- l'etat actuel ;
- le cout de remise en etat est integre la premiere annee apres l'achat.

Simulation API effectuee :

- prix achat : 100000 MAD ;
- valeur residuelle : 33000 MAD ;
- majoration reparations : 50 % ;
- remise en etat : 10000 MAD ;
- entretien annuel calcule : 13465 MAD ;
- cout horaire hors carburant : 72.8 MAD/h.

### 8.8 Equipements dans les operations

Principe integre dans la conception :

- une operation peut utiliser plusieurs equipements permanents ;
- plusieurs materiels loues/prestations ;
- un melange des deux ;
- chaque equipement a son propre cout ;
- les couts sont additionnes.

Regle recente a respecter :

- carburant utilise = carburant en stock ;
- pas de carburant hors stock dans la logique cible.

---

## 9. Gestion economique

### 9.1 Page principale

Creation/organisation du module :

```text
Gestion economique
-> Couts
-> Ventes
-> Marges
```

Decision UX :

- l'onglet de la barre du bas prevu pour `Stock` doit servir a `Gestion economique` ;
- le choix de parcelle ne se fait pas au hub principal ;
- le choix de parcelle se fait apres entree dans :
  - Couts ;
  - Ventes ;
  - Marges.

Raison :

- une future page de rapport mensuel de ferme ne sera pas rattachee a une parcelle unique.

### 9.2 Page Ventes

Fonctionnalites :

- ventes rattachees a une parcelle ;
- produit vendu deduit de la culture de la parcelle ;
- produit non modifiable ;
- quantite vendue ;
- unite ;
- montant total recu ;
- prix unitaire calcule automatiquement ;
- acheteur ;
- canal de vente ;
- remarque ;
- historique des ventes par parcelle ;
- resume montant total / nombre de ventes.

Formule :

```text
prix_unitaire_vente =
montant_total_recu / quantite_vendue
```

Table/backend :

- entite/service/routes `vente` ;
- snapshots culture/variete/produit pour eviter la modification historique.

---

## 10. Accueil et UX

### 10.1 Parcelles sur l'accueil

Probleme :

- afficher toutes les parcelles chargeait trop la page.

Evolution demandee :

- afficher une parcelle a la fois ;
- navigation par fleches ;
- conserver les informations de la parcelle active ;
- eviter une page trop dense.

### 10.2 Navigation par fleches

Demande :

- ajouter des fleches la ou l'utilisateur doit naviguer entre plusieurs elements ;
- exemple : selection horizontale de parcelles.

Objectif :

- rendre clair qu'on passe d'une parcelle a une autre ;
- eviter les changements brusques ou invisibles.

### 10.3 Inscription

Travaux/demandes autour de l'inscription :

- inscription complete obligatoire ;
- si inscription incomplete, l'utilisateur doit la finaliser apres connexion ;
- navigation possible entre les etapes ;
- modification possible des infos deja saisies ;
- message final de confirmation :

```text
Votre inscription est complete
```

Demandes UX supplementaires :

- ajouter des ecrans de passage entre etapes ;
- expliquer ce qui doit etre fait ;
- expliquer les fonctionnalites de l'application apres inscription ;
- signaler clairement quand on passe d'une parcelle a une autre ;
- si plusieurs parcelles ont la meme culture, demander si elles doivent etre traitees ensemble ou separement.

Decision recente :

- apres creation de parcelles pendant l'inscription, l'etape suivante doit etre surtout une visualisation ;
- les details fins des parcelles doivent etre ajoutes dans une phase suivante pour eviter de sauver des parcelles vides par erreur.

---

## 11. Meteo et UI

Travaux/demandes :

- rendre les icones meteo plus vivantes ;
- adapter couleurs et theme agricole ;
- plusieurs propositions UI ont ete comparees ;
- certaines modifications UI trop fortes ont ensuite ete supprimees/recadrees ;
- l'objectif final est une UI agricole, claire, verte, lisible, sans casser les fonctions.

Regle UX retenue :

- ne pas changer le fonctionnement de l'app uniquement pour le style ;
- garder une presentation claire et coherente.

---

## 12. Photos et fichiers

Problemes remontes :

- impossible d'ajouter des photos de main-d'oeuvre ;
- echec de selection de photo ;
- besoin d'uploader depuis PC ou telephone ;
- fonctionnement reel meme si developpement fait sur PC.

Statut dans cet export :

- la demande est documentee comme point fonctionnel important ;
- il faut verifier que le flux final couvre :
  - selection fichier web ;
  - stockage ou encodage ;
  - affichage apres sauvegarde ;
  - compatibilite mobile/web.

---

## 13. Backend et serveur local

Probleme rencontre :

```text
Impossible de contacter le serveur. Verifiez que le backend est demarre.
```

Actions :

- diagnostic du backend sur `localhost:3002` ;
- correction d'un bug de seed SQL du referentiel materiel ;
- redemarrage du backend ;
- verification :

```text
GET http://localhost:3002/equipements/referentiel
-> 200 OK
```

Backend actuellement verifie :

- port : `3002` ;
- references equipements exposees : `47`.

---

## 14. Compte demo et experience utilisateur

Des demandes ont ete faites pour :

- creer un compte demo ;
- enrichir la base avec parcelles, planification, operations, main-d'oeuvre, equipements, stocks ;
- tester l'experience utilisateur ;
- faire un parcours de smoke test :
  - connexion ;
  - accueil ;
  - planification ;
  - operations ;
  - calendrier reel ;
  - historique ;
  - stocks ;
  - main-d'oeuvre ;
  - equipements ;
  - gestion economique.

Des donnees de demo existent dans la base locale, notamment des exploitations de test.

---

## 15. Fichiers principaux touches

### Backend

Principaux fichiers :

- `agrisense-backend/src/plan/plan.service.ts`
- `agrisense-backend/src/plan/plan.controller.ts`
- `agrisense-backend/src/plan/technical-itinerary.templates.ts`
- `agrisense-backend/src/operation/operation.service.ts`
- `agrisense-backend/src/operation/operation.controller.ts`
- `agrisense-backend/src/stock/stock.service.ts`
- `agrisense-backend/src/main-oeuvre/main-oeuvre.service.ts`
- `agrisense-backend/src/equipement/equipement.service.ts`
- `agrisense-backend/src/equipement/dto/create-equipement.dto.ts`
- `agrisense-backend/src/equipement/dto/update-equipement.dto.ts`
- `agrisense-backend/src/vente/vente.service.ts`
- `agrisense-backend/src/vente/vente.controller.ts`
- `agrisense-backend/database.sql`
- `agrisense-backend/migrations/*`
- `agrisense-backend/scripts/repair-operation-cost-aggregates.js`

### Frontend Flutter

Principaux fichiers :

- `agrisense_mobile_clean/lib/screens/planning_screen.dart`
- `agrisense_mobile_clean/lib/screens/home_screen.dart`
- `agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart`
- `agrisense_mobile_clean/lib/screens/equipment_screen.dart`
- `agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart`
- `agrisense_mobile_clean/lib/screens/economic_management_screen.dart`
- `agrisense_mobile_clean/lib/screens/ventes_screen.dart`
- `agrisense_mobile_clean/lib/services/planning_api.dart`
- `agrisense_mobile_clean/lib/services/operation_api.dart`
- `agrisense_mobile_clean/lib/services/equipement_api.dart`
- `agrisense_mobile_clean/lib/services/vente_api.dart`
- `agrisense_mobile_clean/lib/widgets/*`
- `agrisense_mobile_clean/lib/theme/app_colors.dart`
- `agrisense_mobile_clean/lib/utils/material_visual.dart`

---

## 16. Colonnes/tables importantes ajoutees ou enrichies

### Planification

- `plan_cultural`
- `operation_planifiee`
- `stade_planifie`

Champs importants :

- origine du plan ;
- J0 ;
- date optimale suggeree ;
- situation culture ;
- zone agronomique ;
- sous-type courge ;
- statut execution ;
- lien operation reelle.

### Operations

- `operation_agricole`
- `operation_intrant`
- `operation_main_oeuvre_*`
- `operation_equipement`
- mouvements stock.

### Equipements

- `materiel_reference`
- `equipement_materiel`
- `operation_equipement`

Colonnes recentes pour occasion :

- `heures_utilisation_avant_achat`
- `majoration_reparation_occasion_pct`
- `cout_remise_etat_initiale_mad`

### Gestion economique

- `vente_parcelle` ou module `vente` equivalent selon l'architecture actuelle.

---

## 17. Endpoints importants

### Planification

- `POST /plans/proposer-itineraire`
- `POST /plans/creer-itineraire-manuel`
- `GET /plans/:id`
- `GET /plans/:id/operations`
- `GET /plans/:id/stades`
- `GET /plans/exploitation/:id/operations-a-faire`
- `GET /plans/:id/options-operations-ajout`
- `PATCH /plans/operations/:id/dates`
- `POST /plans/:id/operations`
- `GET /plans/operations/:id/contexte-execution`

### Operations

- `POST /operations`
- `GET /operations/:id`
- `GET /operations/parcelle/:idParcelle`
- `GET /operations/exploitation/:idExploitation/calendrier-reel`
- `GET /operations/exploitation/:idExploitation/historique`

### Equipements

- `GET /equipements/referentiel`
- `GET /equipements/referentiel/:id`
- `GET /equipements/referentiel/compatibles/:categorieOperation`
- `POST /equipements`
- `GET /equipements/exploitation/:idExploitation`
- `GET /equipements/:id`
- `PATCH /equipements/:id`
- `PATCH /equipements/:id/statut`

### Ventes

- `POST /ventes`
- `GET /ventes/parcelle/:idParcelle`
- `GET /ventes/:id`
- `GET /ventes/parcelle/:idParcelle/resume`

---

## 18. Validations et tests executes

Commandes executees a plusieurs reprises :

### Backend

```bash
npm run typecheck
npm run build
npm test -- --runInBand
```

Resultats recents :

- TypeScript : OK.
- Build NestJS : OK.
- Jest : OK, 3 suites, 16 tests.

Note :

- certains logs 400/429/500 pendant Jest sont attendus car ils testent le filtre HTTP.

### Frontend

```bash
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

Resultats recents :

- Flutter analyze : OK.
- Flutter test : OK, 29 tests.
- Flutter build web release : OK.

### Smoke tests API

Tests effectues :

- backend accessible sur `localhost:3002` ;
- referentiel equipement expose ;
- creation temporaire d'equipement ;
- modification temporaire d'equipement ;
- simulation machine occasion ;
- nettoyage des lignes temporaires de test.

---

## 19. Points fragiles ou a traiter ensuite

### 19.1 Stock et modification d'operations

Point critique a securiser :

- quand une operation est modifiee, les mouvements de stock doivent etre recalcules proprement.

Exemple :

```text
Avant : 100 kg utilises
Apres modification : 150 kg utilises
=> mouvement net supplementaire : 50 kg
```

Il faut eviter :

- double sortie ;
- stock negatif ;
- mouvement orphelin ;
- incoherence entre operation et stock.

### 19.2 Carburant

Regle cible demandee :

- le carburant doit venir du stock ;
- pas de carburant hors stock ;
- toute utilisation de carburant doit generer une sortie stock.

### 19.3 Main-d'oeuvre permanente

Evolution metier :

- ne plus imputer la main-d'oeuvre permanente directement comme cout d'operation ;
- la traiter comme cout fixe de campagne par parcelle selon heures travaillees.

### 19.4 Upload photos

Verifier/terminer :

- upload web PC ;
- upload mobile ;
- persistance ;
- affichage ;
- compatibilite apres redemarrage.

### 19.5 Refactor frontend

Fichiers a decouper plus tard :

- `planning_screen.dart`
- `agricultural_operation_entry_screen.dart`
- `equipment_screen.dart`

Objectif :

- meilleure maintenabilite ;
- widgets separes ;
- services UI plus courts.

### 19.6 Gestion economique future

A developper :

- couts par parcelle ;
- couts fixes de campagne ;
- marges ;
- rapport mensuel de ferme ;
- comparaison parcelles/cultures.

---

## 20. Conclusion sur le niveau actuel

AgriSense est passe d'une application avec plusieurs modules separes a une plateforme beaucoup plus coherente :

- parcelles reliees aux cultures ;
- planification previsionnelle plus structuree ;
- operations realisees distinctes ;
- stocks et couts plus audites ;
- equipements avec referentiel technico-economique ;
- gestion economique avec ventes ;
- UX plus guidee ;
- tests backend/frontend qui passent.

Le projet reste un prototype avance, mais il commence a avoir une logique metier solide. Les prochains efforts doivent surtout porter sur :

- robustesse stock <-> operations ;
- simplification des gros ecrans ;
- finalisation des flux d'inscription ;
- couts fixes de campagne ;
- upload de photos ;
- rapports economiques.

