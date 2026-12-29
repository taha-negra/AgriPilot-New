# Rapport complet AgriSense - Analyse, architecture, fonctionnalites et code

Date du rapport : 2026-05-20  
Projet analyse : `AgriSense`  
Racine projet : `C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

Ce document rassemble l'etat actuel de l'application, les fonctionnalites implementees, les formules metier, l'architecture technique, les fichiers importants et les points a continuer. Il integre les travaux realises dans les differentes phases, y compris les modifications faites par d'autres assistants de code, dans la mesure ou elles sont visibles dans le projet actuel.

---

## 1. Resume executif

AgriSense est une plateforme de gestion technico-economique d'exploitation agricole. Elle vise a relier dans un seul systeme :

- l'exploitation agricole ;
- les parcelles ;
- les cultures et varietes ;
- la planification culturale ;
- les operations agricoles reellement realisees ;
- les stocks et achats ;
- la main-d'oeuvre ;
- les equipements et materiels ;
- les couts de production ;
- les ventes ;
- les calendriers previsionnels et reels ;
- les informations meteo et, a terme, les donnees capteurs et analyses.

L'application est composee de deux grands blocs :

- Backend : NestJS, TypeORM, PostgreSQL, API REST, Swagger.
- Frontend : Flutter, architecture par ecrans, services API, widgets reutilisables.

Le produit a deja depasse le stade d'une simple maquette : plusieurs modules sont fonctionnels ou fortement avances. Il reste toutefois des points de consolidation importants, surtout autour de la simplification UX, de la robustesse des stocks lors de la modification d'operations, de la refactorisation des grands ecrans Flutter et de la clarification de certains flux d'inscription.

---

## 2. But general du projet

AgriSense doit aider un exploitant agricole a suivre et piloter une campagne agricole de maniere coherente :

```text
Exploitation
-> Parcelles
-> Culture et variete
-> Planification de la campagne
-> Stocks disponibles
-> Operations reellement realisees
-> Ressources consommees
   - intrants
   - carburant
   - main-d'oeuvre
   - equipements
-> Cout de production
-> Ventes
-> Marges et analyse economique
```

Le principe central est de ne pas melanger :

1. Le referentiel technique theorique : modeles scientifiques internes servant a proposer des itineraires.
2. Le calendrier de planification : ce que l'utilisateur prevoit de faire.
3. Le calendrier reel des operations : ce qui a vraiment ete fait sur le terrain.

La liaison entre planification et operations realisees existe comme action volontaire : l'utilisateur peut enregistrer une operation planifiee comme realisee, mais AgriSense ne transforme jamais automatiquement une tache prevue en operation reelle.

---

## 3. Stack technologique

### Backend

Dossier :

```text
agrisense-backend
```

Technologies principales :

- NestJS ;
- TypeORM ;
- PostgreSQL ;
- Swagger / OpenAPI ;
- class-validator ;
- class-transformer ;
- Jest ;
- Axios ;
- Joi pour validation d'environnement ;
- JWT ;
- Schedule NestJS pour traitements planifies si necessaire.

Scripts backend connus :

```bash
npm run typecheck
npm run build
npm test -- --runInBand
npm run repair:operation-costs
npm run repair:operation-costs:apply
```

Point d'entree :

```text
agrisense-backend/src/main.ts
```

Comportements importants :

- API demarree par defaut sur le port `3002`.
- Swagger disponible sur `/api-docs`.
- CORS active.
- Body JSON limite a `5mb`.
- Filtre global d'erreurs HTTP.
- ValidationPipe global actif, mais le durcissement `whitelist/transform` complet reste une recommandation future.

### Frontend

Dossier :

```text
agrisense_mobile_clean
```

Technologies principales :

- Flutter ;
- Provider ;
- HTTP ;
- SharedPreferences ;
- Flutter Secure Storage ;
- file_picker ;
- image_picker ;
- flutter_map ;
- geolocator ;
- latlong2.

Scripts frontend :

```bash
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

### Base de donnees

SGBD :

```text
PostgreSQL
```

Base locale observee :

```text
AgriSense
```

Configuration locale par defaut observee dans le projet :

```text
host: localhost
port: 5432
username: postgres
password: 01102003
database: AgriSense
```

Important : ces valeurs sont utiles pour un environnement local de developpement. Pour un environnement reel, elles doivent etre deplacees et securisees via variables d'environnement.

---

## 4. Architecture generale

### Vue logique

```mermaid
flowchart TD
    A["Utilisateur / Exploitant"] --> B["Frontend Flutter"]
    B --> C["API REST NestJS"]
    C --> D["PostgreSQL"]
    C --> E["Services metier"]
    E --> F["Planification"]
    E --> G["Operations realisees"]
    E --> H["Stocks"]
    E --> I["Main-d'oeuvre"]
    E --> J["Equipements"]
    E --> K["Gestion economique"]
    E --> L["Meteo / capteurs / analyses"]
```

### Separation backend / frontend

Le backend contient :

- les modules NestJS ;
- les DTO ;
- les services metier ;
- les controleurs REST ;
- les entites / requetes TypeORM ;
- les scripts de reparation ou seed ;
- les tests unitaires.

Le frontend contient :

- les ecrans Flutter ;
- les modeles client ;
- les services API ;
- les widgets partages ;
- le theme ;
- la navigation ;
- l'etat d'application.

### Risque architectural actuel

L'application fonctionne, mais certains ecrans Flutter sont tres volumineux :

- `planning_screen.dart` ;
- `agricultural_operation_entry_screen.dart` ;
- `home_screen.dart` ;
- `intrants_stock_screen.dart` ;
- `equipment_screen.dart`.

Ces fichiers concentrent beaucoup de logique UI, et parfois de logique metier. Ils devront etre decoupes progressivement en composants et controllers plus petits.

---

## 5. Arborescence principale

Racine projet :

```text
C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2
```

Elements importants :

```text
agrisense-backend/
agrisense_mobile_clean/
logs/
README.md
AUDIT_AGRISENSE_COMPLET.md
AMELIORATIONS_IMPLEMENTEES.md
RECOMMANDATIONS_FUTURES.md
RAPPORT_SESSION_2026-05-20.md
EXPORT_TRAVAUX_AGRISENSE_DEPUIS_DEBUT.md
start-agrisense.ps1
start-agrisense.bat
```

Nouveau document recommande pour continuation :

```text
RAPPORT_COMPLET_AGRISENSE_ANALYSE_ET_CODE.md
```

---

## 6. Modules backend principaux

Dossiers backend observes :

```text
src/analyse-economique
src/capteur
src/chatbot
src/client
src/common
src/config
src/culture
src/dashboard
src/equipement
src/exploitant
src/exploitation
src/fertilisant
src/fournisseur
src/geo
src/itineraire
src/main-oeuvre
src/mesure
src/meteo
src/operation
src/operation-equipement
src/operation-intrant
src/operation-main-oeuvre
src/parcelle
src/parcelle-culture
src/plan
src/production
src/produit-phyto
src/semence
src/stock
src/vente
```

Role general des modules :

- `exploitant`, `exploitation` : compte utilisateur et ferme.
- `parcelle` : parcelles agricoles, surface, irrigation, localisation.
- `culture`, `parcelle-culture` : culture et variete rattachees a la parcelle.
- `plan`, `itineraire` : planification culturale, itineraires suggeres, operations planifiees, stades.
- `operation` : operations agricoles reellement realisees.
- `stock` : articles, intrants, carburants, mouvements de stock.
- `main-oeuvre` : salaries permanents.
- `equipement` et `operation-equipement` : materiels, equipements permanents, materiels loues, couts materiels.
- `vente` : ventes par parcelle.
- `analyse-economique` : analyses economiques et agragations futures.
- `meteo`, `capteur`, `mesure` : donnees meteo, capteurs et mesures.
- `dashboard`, `chatbot` : presentation et assistance.

---

## 7. Modules frontend principaux

Dossiers Flutter :

```text
lib/domain
lib/models
lib/navigation
lib/screens
lib/services
lib/state
lib/theme
lib/utils
lib/widgets
```

Services API importants :

```text
lib/services/auth_api.dart
lib/services/equipement_api.dart
lib/services/exploitation_api.dart
lib/services/home_api.dart
lib/services/intrants_stock_api.dart
lib/services/main_oeuvre_api.dart
lib/services/operation_api.dart
lib/services/parcelle_api.dart
lib/services/photo_picker.dart
lib/services/planning_api.dart
lib/services/vente_api.dart
```

Ecrans importants :

```text
lib/screens/home_screen.dart
lib/screens/planning_screen.dart
lib/screens/agricultural_operation_entry_screen.dart
lib/screens/equipment_screen.dart
lib/screens/main_oeuvre_screen.dart
lib/screens/intrants_stock_screen.dart
lib/screens/economic_management_screen.dart
lib/screens/sales_screen.dart
```

---

## 8. Schema de donnees principal

Tables principales repertoriees dans `database.sql` :

```text
exploitant
exploitation
parcelle
culture
itineraire_cultural
parcelle_culture
plan_operatoire
plan_cultural
operation_planifiee
stade_planifie
operation_agricole
main_oeuvre
operation_main_oeuvre
fournisseur
materiel_reference
equipement_materiel
operation_equipement
stock
fertilisant_reference
semence
fertilisant
produit_phytosanitaire
carburant_stock
autre_article_stock
operation_intrant
mouvement_stock_intrant
production
client
vente
analyse_economique
meteo
meteo_prevision
capteur
mesure
chatbot
```

### Principes de donnees

- Les ventes doivent garder des snapshots de culture, variete et produit vendu.
- Les operations doivent garder des snapshots de couts, intrants, carburants, main-d'oeuvre et equipements.
- Les mouvements de stock doivent tracer les sorties reelles.
- Les operations planifiees et les operations realisees restent dans des tables distinctes.
- Le lien entre planifie et reel est volontaire, pas automatique.

---

## 9. Fonctionnalites par module

## 9.1 Inscription, exploitation et onboarding

Objectif :

- creer un compte exploitant ;
- enregistrer les informations de l'exploitation ;
- creer les parcelles ;
- accompagner l'utilisateur et confirmer que l'inscription est complete.

Fonctionnalites attendues / deja travaillees :

- inscription multi-etapes ;
- navigation entre etapes ;
- possibilite de revenir modifier une etape ;
- message final du type : `Votre inscription est complete` ;
- ecrans de passage expliquant ce qui va etre fait ;
- gestion de parcelles multiples ;
- fleches de navigation entre parcelles ;
- demande supplementaire si plusieurs parcelles ont la meme culture : les traiter comme une seule unite ou comme des parcelles distinctes.

Point de vigilance :

- une erreur utilisateur a ete observee : cliquer sur une deuxieme parcelle pendant l'inscription pouvait amener trop vite a l'etape suivante et laisser la parcelle 1 vide.
- La phase apres creation de parcelles doit rester principalement en visualisation si les details sont prevus dans une phase ulterieure.

## 9.2 Parcelles, cultures et varietes

Donnees rattachees a une parcelle :

- nom ;
- superficie ;
- localisation ;
- systeme d'irrigation ;
- culture ;
- variete ;
- precedent cultural ;
- exploitation.

Principe :

La planification, les operations, les ventes et les couts doivent toujours se rattacher a une parcelle. L'utilisateur ne doit pas ressaisir culture, variete, surface ou irrigation lorsque ces donnees existent deja.

UX recente :

- sur la page d'accueil, les parcelles ne doivent pas toutes s'afficher en meme temps ;
- l'idee retenue est une carte parcelle unique avec navigation par fleches ;
- cela rend l'accueil moins charge.

## 9.3 Planification culturale

Objectif :

Permettre de creer un calendrier de planification actif par parcelle :

1. soit avec `Proposez-moi un itineraire` ;
2. soit avec `Creer mon propre itineraire`.

Cultures prototypes :

- oignon ;
- tomate ;
- pomme de terre ;
- courge, avec sous-types courgette et potiron/citrouille.

### J0 par culture

J0 est toujours une operation effectuee au champ :

```text
Oignon         -> date de repiquage au champ
Tomate         -> date de transplantation au champ
Pomme de terre -> date de plantation des tubercules au champ
Courge         -> date de semis direct au champ
```

Les operations de pepiniere ne doivent pas entrer dans le calendrier de planification.

### Controle de la date optimale de mise en place

Logique attendue et corrigee/controlee :

1. Avant l'enregistrement du calendrier, AgriSense verifie si J0 est dans une fenetre optimale de mise en place.
2. Si J0 est dans la fenetre, message positif.
3. Si J0 est hors fenetre, avertissement non bloquant et proposition d'une date optimale plus proche.
4. L'utilisateur peut toujours continuer avec sa date.
5. Apres creation, si J0 etait hors fenetre, un avertissement global apparait en haut du calendrier.
6. Cet avertissement global ne doit pas etre repete sur chaque operation.

Message recommande :

```text
Attention : la date de mise en place choisie pour cette culture est en dehors de la periode generalement recommandee. Le calendrier ci-dessous a tout de meme ete genere a partir de votre date choisie.
```

### Fenetres techniques des operations

Les operations sont calculees uniquement par rapport a J0 :

```text
J-35 a J-15
J-25 a J-7
J0
J+10 a J+20
J+25 a J+45
```

Exemple :

```text
J0 = 10 mai
Fertilisation recommande entre J+25 et J+45
Fenetre calendaire = 4 juin au 24 juin
```

Important :

Les statuts des operations ne doivent pas etre calcules a partir de la fenetre optimale generale de plantation. Ils doivent etre calcules a partir des fenetres techniques derivees de J0.

### Statuts des operations planifiees

Statuts temporels :

```text
A venir
Peut etre realisee
Recommandee aujourd'hui
A realiser rapidement
Hors periode recommandee
A verifier avant J0
```

Statut d'execution :

```text
Non executee
Executee
```

La distinction entre statut temporel et execution est essentielle. Une operation peut etre hors fenetre sans etre executee, et une operation executee ne doit plus apparaitre comme tache a faire.

### Operations avant J0

Les operations de preparation avant J0 doivent toujours apparaitre :

- preparation du sol ;
- fumure de fond ;
- confection des poquets ;
- preparation des lignes ;
- preparation des billons.

Si leur date est deja passee :

```text
Cette operation est normalement realisee avant la mise en place au champ.
Si elle a deja ete faite, vous pouvez la considerer comme verifiee.
Sinon, verifiez si elle doit encore etre realisee.
```

Statut :

```text
A verifier avant J0
```

### Actions sur operations planifiees

Actions demandees :

- Modifier ;
- Realiser ;
- Annuler.

Ces actions doivent apparaitre :

- dans la page Planification ;
- dans la fiche detail ;
- dans le bloc `Operations a faire` de l'accueil.

### Message de retard

Message attendu dans le calendrier :

```text
X tache(s) planifiee(s) ont depasse leur date prevue
```

Il doit apparaitre uniquement si au moins une operation planifiee est en retard, et lister les taches concernees :

```text
Preparation du sol
Irrigation
Fertilisation
```

### Vue liste vs vue calendrier

L'utilisateur doit pouvoir :

- consulter et modifier toutes les operations a venir dans une vue liste, meme si elles ne sont pas dans leur fenetre optimale ;
- ouvrir ensuite le calendrier complet via un bouton du type `Vue calendrier`.

## 9.4 Liaison planification -> operations realisees

Principe :

```text
Operation planifiee
-> l'utilisateur clique volontairement sur Realiser / Enregistrer comme realisee
-> formulaire d'operation reelle existant
-> saisie des donnees reelles
-> operation agricole creee
-> operation planifiee marquee executee
-> operation reelle visible dans le calendrier reel
```

Regles :

- ne jamais transformer automatiquement une operation planifiee en operation reelle ;
- ne jamais fusionner calendrier planifie et calendrier reel ;
- ne pas executer deux fois une meme operation planifiee ;
- si l'enregistrement reel echoue, la planification ne doit pas etre marquee executee.

Donnees pre-remplies :

- parcelle ;
- culture ;
- variete ;
- categorie generale ;
- nom/type de l'operation ;
- date planifiee comme contexte.

Donnees reelles a saisir :

- date reelle ;
- duree ;
- surface concernee ;
- intrants ;
- carburant ;
- main-d'oeuvre ;
- equipements ;
- couts ;
- remarques.

## 9.5 Operations agricoles realisees

Objectif :

Enregistrer ce qui a ete reellement fait au champ.

Categories :

```text
Preparation du sol
Semis & plantation
Irrigation
Fertilisation
Traitement phytosanitaire
Entretien cultural
Surveillance / suivi cultural
Recolte
Autre operation
```

Champs communs :

- date reelle de debut ;
- multi-jours oui/non ;
- date de fin ou nombre de jours selon implementation ;
- duree totale en heures ;
- surface concernee ;
- remarque.

Sous-modules dans l'operation :

- intrants consommes ;
- main-d'oeuvre ;
- equipements et materiels ;
- recapitulatif economique.

### Calendrier reel

Le calendrier de realisation doit rester une vraie vue calendrier.

### Historique

L'historique doit etre une liste, pas un calendrier. Il doit etre filtrable notamment par parcelle.

### Main-d'oeuvre dans operations

Regle utilisateur recente :

Dans les operations, il faut prendre en compte uniquement la main-d'oeuvre occasionnelle. La main-d'oeuvre permanente sera consideree plus tard comme un cout fixe affecte a la fin de la campagne selon les heures de travail par parcelle.

Point a verifier / continuer :

- l'ancien modele permettait de rattacher de la main-d'oeuvre permanente aux operations ;
- il faut confirmer que l'UI et le backend respectent maintenant la nouvelle regle, ou corriger si ce n'est pas encore totalement fait.

## 9.6 Stocks et mouvements

Objectif :

Gerer les intrants et carburants disponibles et tracer les sorties lors des operations.

Categories :

- fertilisants ;
- produits phytosanitaires ;
- semences/plants ;
- carburants ;
- autres articles.

Regles importantes :

- tout intrant consomme doit provenir du stock ;
- le carburant utilise doit etre enregistre dans le stock ;
- la logique `hors stock` pour carburant ne doit plus etre utilisee si la nouvelle regle utilisateur est appliquee ;
- interdiction de stock negatif ;
- snapshot du prix unitaire pondere au moment de la sortie.

Point critique a continuer :

Si une operation est modifiee apres enregistrement, les mouvements de stock doivent etre ajustes correctement.

Exemple :

```text
Operation initiale : 100 kg utilises
Modification : 150 kg utilises
Delta stock a sortir : 50 kg supplementaires
```

Ou inversement :

```text
Operation initiale : 150 kg utilises
Modification : 100 kg utilises
Delta stock a reintegrer ou mouvement correctif : 50 kg
```

Ce point est tres important pour la justesse economique.

## 9.7 Main-d'oeuvre permanente

Objectif :

Gerer les salaries permanents de l'exploitation comme ressources stables, avec cout horaire retenu pour calculs futurs.

Champs :

- nom ;
- prenom ;
- fonction ;
- fonction autre ;
- date de debut ;
- actif/inactif ;
- remarque ;
- declare CNSS oui/non ;
- numero CNSS facultatif ;
- date affiliation CNSS facultative ;
- salaire mensuel MAD ;
- cotisations sociales mensuelles MAD ;
- mode de calcul du cout horaire :
  - automatique ;
  - personnalise ;
- cout horaire calcule ;
- cout horaire personnalise ;
- cout horaire retenu.

Formule :

```text
cout_mensuel_total = salaire_mensuel + cotisations_sociales_mensuelles
cout_horaire_calcule = cout_mensuel_total / 208
```

Si mode personnalise :

```text
cout_horaire_retenu = cout_horaire_personnalise
```

Si mode automatique :

```text
cout_horaire_retenu = cout_horaire_calcule
```

Important :

Selon la derniere orientation utilisateur, ce cout ne doit pas forcement etre impute directement operation par operation. Il sera plutot affecte comme cout fixe de campagne, detaille plus tard.

## 9.8 Main-d'oeuvre occasionnelle

Principe :

La main-d'oeuvre occasionnelle n'est pas enregistree comme salarie permanent.

Dans une operation, on saisit :

- heures totales travaillees ;
- montant total paye ;
- nombre de personnes facultatif ;
- remarque facultative.

Formule :

```text
cout_moyen_horaire = montant_total_paye / heures_totales_travaillees
```

Libelle UX recommande :

```text
Cout moyen indicatif : X MAD/heure
```

Si l'on veut aussi afficher par personne :

```text
cout_moyen_par_personne = montant_total_paye / nombre_personnes
```

avec libelle clair :

```text
Cout moyen indicatif : X MAD/personne
```

Ne pas confondre les deux.

## 9.9 Equipements et materiels

Objectif :

Gerer :

1. le referentiel normalise des materiels agricoles ;
2. les equipements permanents possedes par l'exploitation ;
3. les equipements/materiels utilises dans les operations agricoles.

### Referentiel materiels

Le referentiel a ete enrichi avec une base technico-economique normalisee.

Familles :

- traction ;
- travail du sol ;
- semis ;
- fertilisation et amendements ;
- protection des cultures ;
- recolte ;
- fenaison ;
- manutention et logistique ;
- divers.

Il existe aussi une option :

```text
Autre materiel agricole
```

Cette option permet a l'utilisateur d'ajouter un materiel non present dans la liste standard.

### Champs indicatifs du referentiel

Chaque reference peut contenir :

- nom standardise ;
- famille ;
- type ;
- motorise oui/non ;
- carburant direct oui/non ;
- puissance indicative ;
- consommation indicative ;
- heures annuelles indicatives ;
- duree de vie indicative ;
- taux amortissement indicatif ;
- taux reparation indicatif ;
- categories operations compatibles ;
- actif ;
- ordre affichage.

Regles utilisateur :

- les valeurs sont indicatives ;
- les categories sont organisees selon la famille ;
- la valeur residuelle est consideree a 33% pour tous les materiels ;
- l'unite d'utilisation annuelle doit etre ramenee en heures pour tous ;
- le taux de reparation est utilise dans le calcul d'entretien/reparation.

### Formules equipement permanent

Valeur residuelle :

```text
valeur_residuelle = prix_achat * taux_valeur_residuelle
```

Avec la regle actuelle :

```text
taux_valeur_residuelle = 0.33
```

Amortissement annuel :

```text
amortissement_annuel = (prix_achat - valeur_residuelle) / duree_vie_retenue
```

Amortissement horaire :

```text
amortissement_horaire = amortissement_annuel / heures_annuelles_retenues
```

Entretien annuel propose a partir du taux de reparation :

```text
entretien_annuel = prix_achat * taux_reparation / 100
```

Entretien horaire :

```text
entretien_horaire = entretien_annuel / heures_annuelles_retenues
```

Cout horaire hors carburant :

```text
cout_horaire_hors_carburant = amortissement_horaire + entretien_horaire
```

### Machines d'occasion

Regle ajoutee :

Pour une machine d'occasion, l'amortissement se calcule a partir du prix reel paye, moins la valeur prevue de reprise/recuperation, divise par la duree utile prevue dans l'exploitation.

Les reparations doivent etre majorees selon l'age ou le nombre d'heures deja effectuees. Il faut aussi pouvoir ajouter un cout initial de remise en etat.

Champs ajoutes / prevus :

- heures d'utilisation avant achat ;
- majoration reparation occasion en pourcentage ;
- cout de remise en etat initiale.

Formule d'entretien annuel pour occasion :

```text
entretien_annuel_occasion =
  entretien_annuel_base * (1 + majoration_reparation_occasion_pct / 100)
  + cout_remise_etat_initiale_mad
```

Simulation recente validee :

```text
Prix achat : 100000 MAD
Valeur residuelle : 33000 MAD
Majoration reparation : 50%
Cout remise en etat : 10000 MAD
Entretien annuel : 13465 MAD
Cout horaire : environ 72.8 MAD/h
```

### Carburant

Ancienne logique :

- carburant depuis stock ;
- ou carburant hors stock.

Nouvelle regle utilisateur :

```text
Tout carburant utilise doit etre dans le stock.
```

Donc la logique a viser :

- choisir un carburant disponible en stock ;
- verifier stock suffisant ;
- creer mouvement de sortie ;
- snapshot du prix ;
- bloquer si stock insuffisant.

### Plusieurs equipements par operation

Une operation peut mobiliser plusieurs equipements :

```text
Labour       -> tracteur + charrue
Traitement   -> tracteur + pulverisateur
Recolte      -> tracteur + remorque
Preparation  -> tracteur + rotavator
```

Chaque equipement doit avoir :

- sa duree ;
- son cout ;
- son carburant si applicable ;
- son snapshot.

Le cout total equipement de l'operation est la somme des couts unitaires.

## 9.10 Gestion economique

Objectif :

Creer un espace economique coherent, rattache aux parcelles mais ouvert a de futurs rapports globaux de ferme.

Page principale :

```text
Gestion economique
```

Cartes / choix :

- Couts ;
- Ventes ;
- Marges ;
- futur rapport mensuel de la ferme.

Regle UX importante :

Sur la page principale Gestion economique, on ne choisit pas encore la parcelle. Le choix de parcelle se fait apres l'entree dans :

- ventes ;
- couts ;
- marges.

Raison :

La page Gestion economique doit aussi pouvoir accueillir plus tard un rapport mensuel global de la ferme, non limite a une parcelle.

### Ventes

Objectif :

Enregistrer les ventes liees a une parcelle.

Donnees :

- parcelle ;
- culture snapshot ;
- variete snapshot ;
- produit vendu snapshot ;
- date vente ;
- quantite vendue ;
- unite ;
- montant total recu ;
- prix unitaire calcule ;
- acheteur ;
- canal de vente ;
- remarque.

Principe :

Le produit vendu n'est pas libre. Il est deduit de la culture de la parcelle.

Exemples :

```text
Parcelle tomate -> produit vendu = Tomate
Parcelle oignon -> produit vendu = Oignon
Parcelle pomme de terre -> produit vendu = Pomme de terre
Parcelle courge -> produit vendu = Courge ou sous-type
```

Formule :

```text
prix_unitaire_vente = montant_total_recu / quantite_vendue
```

Affichage :

```text
Prix moyen de vente : 4,50 MAD/kg
```

Si unite `autre` :

```text
prix_unitaire_vente = montant_total_recu / quantite_vendue
unite = libelle saisi par l'utilisateur
```

Exemple :

```text
40 plateaux
800 MAD
20 MAD/plateau
```

## 9.11 Accueil

Fonctions attendues :

- resume de l'exploitation ;
- meteo ;
- operations a faire ;
- parcelles principales ;
- raccourcis vers modules.

Bloc `Operations a faire` :

- afficher les operations planifiees non executees ;
- ne pas afficher les operations executees ;
- actions directes :
  - Realiser ;
  - Modifier ;
  - Annuler ;
- les actions doivent reprendre la logique de la page Planification.

Bloc parcelles :

- ne pas afficher toutes les parcelles en meme temps ;
- navigation par fleches ;
- une carte parcelle a la fois avec ses informations.

Meteo :

- des ameliorations UI ont ete demandees pour rendre les icones plus vivantes ;
- a harmoniser avec le theme agricole sans casser les fonctionnalites.

## 9.12 Photos et medias

Probleme signale :

- echec de selection / ajout de photo pour main-d'oeuvre.

Dependances disponibles :

```text
file_picker
image_picker
```

Service concerne :

```text
agrisense_mobile_clean/lib/services/photo_picker.dart
```

Objectif UX :

- pouvoir uploader depuis PC ;
- pouvoir uploader depuis telephone ;
- fonctionnement web/mobile ;
- affichage d'erreurs claires.

Point a continuer :

Verifier l'implementation concrete du picker selon plateforme :

- Flutter web ;
- Android ;
- iOS ;
- desktop.

## 9.13 Meteo, capteurs et dashboard

Modules existants :

- `meteo` ;
- `meteo_prevision` ;
- `capteur` ;
- `mesure` ;
- `dashboard`.

But :

- afficher la meteo ;
- connecter ou simuler des mesures ;
- fournir a terme des indicateurs agronomiques.

Point actuel :

La meteo est presente mais son UI doit rester coherent avec le theme agricole. Les animations ou icones vivantes peuvent etre ameliorees sans modifier les donnees metier.

---

## 10. Formules metier principales

## 10.1 Dose par hectare

Pour chaque intrant :

```text
dose_par_ha = quantite_utilisee / surface_concernee
```

Exemples :

```text
120 kg DAP sur 1.5 ha = 80 kg/ha
3 L produit phyto sur 2 ha = 1.5 L/ha
15000 plants sur 0.75 ha = 20000 plants/ha
```

## 10.2 Cout intrant

```text
cout_intrant = quantite_utilisee * prix_unitaire_pondere_snapshot
```

Snapshot obligatoire :

- quantite ;
- unite ;
- prix unitaire au moment de l'utilisation ;
- cout total ;
- dose/ha.

## 10.3 Prix unitaire pondere du stock

Formule standard recommandee :

```text
nouveau_pmp =
  (quantite_stock_avant * pmp_avant + quantite_achat * prix_achat)
  / (quantite_stock_avant + quantite_achat)
```

Les sorties doivent utiliser le PMP snapshot au moment du mouvement.

## 10.4 Main-d'oeuvre occasionnelle

```text
cout_main_oeuvre_occasionnelle = montant_total_paye
cout_moyen_horaire = montant_total_paye / heures_totales_travaillees
```

## 10.5 Main-d'oeuvre permanente

```text
cout_mensuel_total = salaire_mensuel + cotisations_sociales_mensuelles
cout_horaire_calcule = cout_mensuel_total / 208
```

Selon la nouvelle orientation, ce cout est a utiliser plus tard comme cout fixe de campagne, pas forcement comme ligne directe dans chaque operation.

## 10.6 Equipement permanent

```text
valeur_residuelle = prix_achat * 0.33
amortissement_annuel = (prix_achat - valeur_residuelle) / duree_vie
amortissement_horaire = amortissement_annuel / heures_annuelles
entretien_annuel = prix_achat * taux_reparation / 100
entretien_horaire = entretien_annuel / heures_annuelles
cout_horaire_hors_carburant = amortissement_horaire + entretien_horaire
cout_operation_equipement = cout_horaire_hors_carburant * duree_utilisation
```

## 10.7 Equipement d'occasion

```text
entretien_annuel_occasion =
  entretien_annuel_base * (1 + majoration_reparation_pct / 100)
  + cout_remise_etat_initiale
```

## 10.8 Carburant

Nouvelle logique souhaitee :

```text
carburant_utilise doit provenir du stock
cout_carburant = quantite_litres * prix_unitaire_pondere_stock_snapshot
```

Si estimation automatique :

```text
quantite_carburant_estimee = consommation_l_h * duree_utilisation_heures
```

Mais meme estimee, la quantite doit etre sortie du stock si elle est integree au cout.

## 10.9 Cout total operation

Formule generale :

```text
cout_total_operation =
  cout_intrants_total
  + cout_main_oeuvre_occasionnelle
  + cout_equipements_total
  + autres_couts_eventuels
```

Attention :

Selon la derniere regle utilisateur, la main-d'oeuvre permanente ne doit pas etre incluse directement dans le cout operationnel courant si elle est traitee comme cout fixe de campagne.

## 10.10 Cout par hectare

```text
cout_par_ha = cout_total / surface_concernee
```

## 10.11 Prix unitaire de vente

```text
prix_unitaire_vente = montant_total_recu / quantite_vendue
```

## 10.12 Marge future

La page Marges n'est pas complete, mais le principe futur est :

```text
marge_parcelle = total_ventes_parcelle - total_couts_parcelle
```

ou :

```text
marge_par_ha = marge_parcelle / surface_parcelle
```

---

## 11. API REST - carte fonctionnelle

Endpoints importants attendus/observes par module.

### Planification

```text
POST /plans/proposer-itineraire
POST /plans/creer-itineraire-manuel
GET  /plans/:id
GET  /plans/:id/operations
GET  /plans/:id/stades
GET  /plans/exploitation/:id/operations-a-faire
GET  /plans/:id/options-operations-ajout
PATCH /plans/operations/:id/dates
POST /plans/:id/operations
GET  /plans/:id/operations/:operationId
GET  /plans/operations/:id/contexte-execution
```

### Operations agricoles

```text
POST /operations
GET  /operations/:id
GET  /operations/parcelle/:idParcelle
GET  /operations/exploitation/:idExploitation/calendrier-reel
GET  /operations/exploitation/:idExploitation/historique
```

### Equipements

```text
GET   /equipements/referentiel
GET   /equipements/referentiel/:id
GET   /equipements/referentiel/compatibles/:categorieOperation
POST  /equipements
GET   /equipements/exploitation/:idExploitation
GET   /equipements/:id
PATCH /equipements/:id
PATCH /equipements/:id/statut
```

### Ventes

```text
POST /ventes
GET  /ventes/parcelle/:idParcelle
GET  /ventes/:id
GET  /ventes/parcelle/:idParcelle/resume
```

### Stocks

Routes exactes a confirmer dans le code, mais le module doit couvrir :

```text
articles de stock
achats
mouvements
stocks par categorie
stocks carburant
```

---

## 12. Code map important

## 12.1 Backend

Point d'entree :

```text
agrisense-backend/src/main.ts
```

Extrait conceptuel :

```ts
const app = await NestFactory.create(AppModule);
app.enableCors();
app.useGlobalPipes(new ValidationPipe());
app.useGlobalFilters(new HttpExceptionFilter());
SwaggerModule.setup('api-docs', app, document);
await app.listen(process.env.PORT ?? 3002);
```

Configuration :

```text
agrisense-backend/src/config
```

Filtre d'erreur :

```text
agrisense-backend/src/common/filters/http-exception.filter.ts
```

Planification :

```text
agrisense-backend/src/plan
agrisense-backend/src/itineraire
```

Operations :

```text
agrisense-backend/src/operation
agrisense-backend/src/operation-intrant
agrisense-backend/src/operation-main-oeuvre
agrisense-backend/src/operation-equipement
```

Stocks :

```text
agrisense-backend/src/stock
```

Equipements :

```text
agrisense-backend/src/equipement/equipement.service.ts
agrisense-backend/src/equipement/dto/create-equipement.dto.ts
agrisense-backend/src/equipement/dto/update-equipement.dto.ts
```

Main-d'oeuvre :

```text
agrisense-backend/src/main-oeuvre
```

Ventes :

```text
agrisense-backend/src/vente
```

Script de reparation economique :

```text
agrisense-backend/scripts/repair-operation-cost-aggregates.js
```

Migration occasion equipements :

```text
agrisense-backend/migrations/2026-05-20-equipements-occasion.sql
```

Schema :

```text
agrisense-backend/database.sql
```

## 12.2 Frontend

Navigation :

```text
agrisense_mobile_clean/lib/navigation
```

Theme :

```text
agrisense_mobile_clean/lib/theme
```

Accueil :

```text
agrisense_mobile_clean/lib/screens/home_screen.dart
agrisense_mobile_clean/lib/services/home_api.dart
```

Planification :

```text
agrisense_mobile_clean/lib/screens/planning_screen.dart
agrisense_mobile_clean/lib/services/planning_api.dart
```

Operations agricoles :

```text
agrisense_mobile_clean/lib/screens/agricultural_operation_entry_screen.dart
agrisense_mobile_clean/lib/services/operation_api.dart
```

Stocks :

```text
agrisense_mobile_clean/lib/screens/intrants_stock_screen.dart
agrisense_mobile_clean/lib/services/intrants_stock_api.dart
```

Main-d'oeuvre :

```text
agrisense_mobile_clean/lib/screens/main_oeuvre_screen.dart
agrisense_mobile_clean/lib/services/main_oeuvre_api.dart
```

Equipements :

```text
agrisense_mobile_clean/lib/screens/equipment_screen.dart
agrisense_mobile_clean/lib/services/equipement_api.dart
```

Gestion economique :

```text
agrisense_mobile_clean/lib/screens/economic_management_screen.dart
agrisense_mobile_clean/lib/screens/sales_screen.dart
agrisense_mobile_clean/lib/services/vente_api.dart
```

Photos :

```text
agrisense_mobile_clean/lib/services/photo_picker.dart
```

---

## 13. Travaux deja realises et integres

Cette section rassemble les grands travaux visibles dans l'application, qu'ils aient ete faits par Codex, Claude Code, Kimi Code ou un autre assistant.

### Audit general

Documents existants :

```text
AUDIT_AGRISENSE_COMPLET.md
AMELIORATIONS_IMPLEMENTEES.md
RECOMMANDATIONS_FUTURES.md
RAPPORT_SESSION_2026-05-20.md
EXPORT_TRAVAUX_AGRISENSE_DEPUIS_DEBUT.md
```

### Reparation des agregats de couts

Script :

```text
agrisense-backend/scripts/repair-operation-cost-aggregates.js
```

Fonction :

- dry-run par defaut ;
- option `--apply` ;
- corrige seulement les agregats stockes dans `operation_agricole` ;
- ne modifie pas les snapshots d'intrants, main-d'oeuvre, equipements ou stock.

Operations historiques concernees lors de l'audit :

```text
9, 10, 12, 103
```

Etat apres reparation :

- pas de stock negatif observe ;
- pas de plan actif duplique observe ;
- pas de lien planifie/reel casse observe ;
- agregats de couts remis en coherence avec les lignes ressources.

### Planification

Travaux :

- itineraires suggeres ;
- calendrier manuel ;
- logique J0 ;
- correction distinction date optimale J0 vs fenetres techniques operationnelles ;
- operations modifiables sur dates ;
- operations ajoutees ;
- operations annulees/retirees ;
- stades separes ;
- raccourcis accueil ;
- messages de retard ;
- distinction vue liste et vue calendrier.

### Operations realisees

Travaux :

- categories agricoles ;
- champs communs ;
- intrants et doses ;
- main-d'oeuvre ;
- equipements ;
- calendrier reel ;
- historique liste ;
- liaison volontaire avec planification.

### Main-d'oeuvre

Travaux :

- fiche salarie permanent ;
- CNSS ;
- salaire ;
- cotisations ;
- cout horaire automatique/personnalise.

### Equipements

Travaux :

- referentiel normalise ;
- categorisation des materiels ;
- option autre materiel ;
- dynamique formulaire ;
- correction valeur de revente ;
- materiels d'occasion ;
- calculs cout horaire ;
- simulation d'ajout et modification de prix ;
- verification backend `GET /equipements/referentiel`.

### Gestion economique

Travaux :

- page Gestion economique ;
- positionnement dans navigation en remplacement de Stock ;
- choix de parcelle apres entree dans Ventes/Couts/Marges ;
- page Ventes ;
- calcul prix unitaire ;
- historique ventes par parcelle ;
- preparation future couts et marges.

### UI / UX

Travaux et demandes :

- nouvelle orientation visuelle agricole ;
- suppression de certaines modifications UI jugees non souhaitees ;
- conservation du fonctionnement ;
- fleches de navigation dans les listes horizontales ;
- parcelles en accueil une par une ;
- onboarding explicatif ;
- message final inscription complete.

---

## 14. Tests et etat de validation

Derniers resultats connus :

```text
npm run typecheck
Resultat : OK

npm run build
Resultat : OK

npm test -- --runInBand
Resultat : OK
Suites : 3
Tests : 16
Notes : logs attendus 400/429/500 venant des tests de filtre HTTP

flutter analyze
Resultat : OK

flutter test
Resultat : OK
Tests : 29

flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
Resultat : OK
```

Ces resultats indiquent que le projet etait compilable et testable apres les dernieres corrections connues.

---

## 15. Points critiques a surveiller

### 15.1 Stock et modification d'operations

Le point le plus important a securiser :

```text
Modification d'une operation deja enregistree
-> ajuster correctement les mouvements de stock
-> ne pas doubler les sorties
-> ne pas laisser de stock faux
```

Il faut une logique de delta ou de mouvement correctif auditable.

### 15.2 Carburant uniquement depuis stock

La nouvelle regle utilisateur est claire :

```text
Tout carburant utilise doit etre en stock.
```

Il faut supprimer ou desactiver les flux `hors stock` pour carburant dans les operations si ce n'est pas deja fait partout.

### 15.3 Main-d'oeuvre permanente comme cout fixe

La derniere orientation demande :

```text
Operations agricoles -> seulement main-d'oeuvre occasionnelle
Main-d'oeuvre permanente -> cout fixe de campagne affecte plus tard par parcelle
```

Il faut verifier que l'UI, le DTO et le backend ne continuent pas a imputer automatiquement les permanents dans le cout operationnel si ce n'est plus souhaite.

### 15.4 Gros ecrans Flutter

Les fichiers les plus longs risquent de ralentir la maintenance :

```text
planning_screen.dart
agricultural_operation_entry_screen.dart
home_screen.dart
intrants_stock_screen.dart
equipment_screen.dart
```

Refactorisation future recommandee :

- extraire widgets ;
- extraire controllers/form state ;
- extraire formatteurs ;
- extraire helpers de calcul ;
- laisser les calculs metier critiques cote backend.

### 15.5 Upload photos

Le probleme de selection photo doit etre reteste sur :

- navigateur web PC ;
- Android ;
- iOS si cible ;
- chemin d'erreur.

### 15.6 Inscription multi-etapes

Points a verifier :

- retour en arriere sans effondrement des donnees ;
- sauvegarde partielle ;
- navigation entre parcelles ;
- message clair quand on passe d'une parcelle a l'autre ;
- absence de parcelle vide enregistree par erreur.

---

## 16. Recommandations pour continuer le travail

## Priorite 1 - Donnees et economie

1. Finaliser la logique stock lors de modification d'operation.
2. Forcer carburant depuis stock uniquement.
3. Clarifier la sortie de la main-d'oeuvre permanente des operations.
4. Ajouter tests backend sur ces trois points.

## Priorite 2 - UX centrale

1. Parcelles en accueil une par une avec fleches.
2. Inscription multi-etapes robuste.
3. Navigation claire entre parcelles.
4. Historique operations en liste par parcelle.
5. Calendrier reel en vraie vue calendrier.

## Priorite 3 - Refactorisation

1. Decouper `planning_screen.dart`.
2. Decouper `agricultural_operation_entry_screen.dart`.
3. Centraliser formatteurs montant/date/unites.
4. Centraliser mapping categorie planification -> operation reelle.

## Priorite 4 - Gestion economique

1. Finaliser Couts par parcelle.
2. Finaliser Marges par parcelle.
3. Ajouter rapport mensuel ferme.
4. Connecter couts operations + ventes.

## Priorite 5 - Agronomie

1. Revoir les modeles techniques des cultures avec un agronome.
2. Ajuster fenetres J0 selon zone.
3. Enrichir les stades.
4. Ajouter recommandations par irrigation/localisation.

---

## 17. Commandes utiles

Depuis la racine backend :

```powershell
cd C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2\agrisense-backend
npm install
npm run typecheck
npm run build
npm test -- --runInBand
npm run start:dev
```

Depuis la racine frontend :

```powershell
cd C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2\agrisense_mobile_clean
flutter pub get
flutter analyze
flutter test
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

Demarrage rapide via scripts racine :

```powershell
cd C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2
.\start-agrisense.ps1
```

Swagger :

```text
http://localhost:3002/api-docs
```

Backend :

```text
http://localhost:3002
```

---

## 18. Exemples de code / pseudo-code metier

### 18.1 Calcul prix unitaire de vente

```ts
function calculateUnitSalePrice(quantity: number, totalAmount: number): number {
  if (quantity <= 0) {
    throw new Error('La quantite vendue doit etre superieure a 0.');
  }
  if (totalAmount < 0) {
    throw new Error('Le montant total recu ne peut pas etre negatif.');
  }
  return totalAmount / quantity;
}
```

### 18.2 Dose par hectare

```ts
function calculateDosePerHa(quantityUsed: number, surfaceHa: number): number {
  if (quantityUsed <= 0) {
    throw new Error('La quantite utilisee doit etre superieure a 0.');
  }
  if (surfaceHa <= 0) {
    throw new Error('La surface concernee doit etre superieure a 0.');
  }
  return quantityUsed / surfaceHa;
}
```

### 18.3 Cout intrant

```ts
function calculateInputCost(quantityUsed: number, weightedUnitPrice: number): number {
  if (quantityUsed <= 0) {
    throw new Error('La quantite utilisee doit etre superieure a 0.');
  }
  if (weightedUnitPrice < 0) {
    throw new Error('Le prix unitaire ne peut pas etre negatif.');
  }
  return quantityUsed * weightedUnitPrice;
}
```

### 18.4 Cout horaire permanent

```ts
function calculatePermanentHourlyCost(
  monthlySalaryMad: number,
  monthlySocialContributionsMad: number,
): number {
  if (monthlySalaryMad < 0 || monthlySocialContributionsMad < 0) {
    throw new Error('Les montants ne peuvent pas etre negatifs.');
  }
  return (monthlySalaryMad + monthlySocialContributionsMad) / 208;
}
```

### 18.5 Equipement permanent

```ts
function calculateEquipmentHourlyCost(params: {
  purchasePriceMad: number;
  residualRate: number;
  usefulLifeYears: number;
  annualHours: number;
  repairRatePct: number;
}): number {
  const residualValue = params.purchasePriceMad * params.residualRate;
  const annualDepreciation =
    (params.purchasePriceMad - residualValue) / params.usefulLifeYears;
  const hourlyDepreciation = annualDepreciation / params.annualHours;
  const annualRepair = params.purchasePriceMad * params.repairRatePct / 100;
  const hourlyRepair = annualRepair / params.annualHours;
  return hourlyDepreciation + hourlyRepair;
}
```

### 18.6 Equipement d'occasion

```ts
function calculateUsedEquipmentAnnualRepair(params: {
  baseAnnualRepairMad: number;
  repairIncreasePct: number;
  initialReconditioningCostMad: number;
}): number {
  return (
    params.baseAnnualRepairMad * (1 + params.repairIncreasePct / 100)
    + params.initialReconditioningCostMad
  );
}
```

### 18.7 Ajustement stock lors d'une modification d'operation

Pseudo-code recommande :

```ts
function updateOperationInputUsage(oldQuantity: number, newQuantity: number) {
  const delta = newQuantity - oldQuantity;

  if (delta > 0) {
    // nouvelle consommation supplementaire
    ensureStockAvailable(delta);
    createStockMovement({
      type: 'sortie_operation_correction',
      quantity: delta,
    });
  }

  if (delta < 0) {
    // correction de consommation a la baisse
    createStockMovement({
      type: 'retour_operation_correction',
      quantity: Math.abs(delta),
    });
  }

  // recalculer uniquement les agregats de l'operation,
  // sans modifier les snapshots historiques qui ne sont pas concernes.
}
```

### 18.8 Retard des operations planifiees

```ts
function getLatePlannedOperations(operations: PlannedOperation[], today: Date) {
  return operations.filter((operation) => {
    return (
      operation.executionStatus !== 'executee'
      && operation.active
      && operation.plannedDate < today
    );
  });
}
```

---

## 19. Qualite actuelle de l'application

### Points forts

- Couverture fonctionnelle large.
- Bonne separation conceptuelle entre planification et operations realisees.
- Backend NestJS coherent et testable.
- Flutter compile et passe l'analyse.
- Presence de Swagger.
- Calculs economiques importants deja identifies.
- Effort de snapshots pour l'historique.
- Modules metier connectes : parcelles, stocks, operations, equipements, ventes.

### Faiblesses

- Certains ecrans Flutter sont trop longs.
- Certaines logiques metier restent partiellement presentes cote frontend.
- La modification d'operation avec ajustement de stock doit etre securisee.
- L'UX d'inscription et de navigation parcelle reste a stabiliser.
- L'upload photo doit etre reteste et corrige.
- Les couts fixes de campagne ne sont pas encore modelises.
- Couts et marges economiques ne sont pas encore totalement finalises.

### Niveau de maturite

AgriSense est a un niveau prototype avance / MVP fonctionnel evolutif.

Ce n'est plus une maquette simple, mais ce n'est pas encore un produit stabilise pour utilisation terrain sans controle. Les fondations sont presentes, les modules principaux existent, mais les flux critiques stock/cout/modification doivent etre verrouilles avant usage reel.

---

## 20. Plan de continuation conseille

### Etape 1

Stabiliser le backend sur :

- modification d'operation ;
- mouvements de stock ;
- carburant depuis stock ;
- agregats de couts ;
- tests unitaires.

### Etape 2

Finaliser l'UX :

- inscription ;
- parcelles avec fleches ;
- accueil moins charge ;
- operations a faire ;
- calendrier reel vs historique.

### Etape 3

Refactoriser progressivement :

- planification ;
- formulaire operations ;
- equipements ;
- stock.

### Etape 4

Completer economie :

- couts par parcelle ;
- ventes ;
- marges ;
- rapport mensuel ferme.

### Etape 5

Durcir production :

- variables d'environnement ;
- migrations propres ;
- gestion des erreurs ;
- authentification/autorisation ;
- sauvegardes ;
- tests e2e ;
- documentation API stable.

---

## 21. Conclusion

AgriSense est une application ambitieuse et coherente dans son intention : construire une vision technico-economique complete de l'exploitation agricole, depuis la parcelle jusqu'a la marge. Le projet a deja integre beaucoup de modules structurants : planification, operations realisees, stocks, equipements, main-d'oeuvre et ventes.

La priorite n'est plus d'ajouter rapidement des fonctionnalites isolees, mais de renforcer la fiabilite du systeme :

- les stocks doivent toujours etre justes ;
- les couts doivent etre traçables ;
- les operations doivent rester distinctes du planning ;
- les modifications doivent produire des corrections auditees ;
- l'UX doit guider l'utilisateur sans le perdre.

Avec ces consolidations, AgriSense peut devenir une base solide pour un rapport de PFE, une demonstration fonctionnelle et une poursuite de developpement structuree.
