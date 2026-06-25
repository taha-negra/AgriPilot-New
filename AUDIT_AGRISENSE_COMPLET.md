# Audit complet AgriSense

Date de l'audit : 18 mai 2026  
Projet audite : `C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2`

## Resume executif

AgriSense est dans un etat fonctionnel solide pour un prototype avance : backend NestJS, frontend Flutter, API REST, PostgreSQL local et modules metier principaux sont presents et raccordes. Les validations techniques initiales etaient deja bonnes : typecheck, build, tests backend, analyse Flutter, tests Flutter et build web passaient avant cette passe d'audit.

Le point critique reel detecte dans la base locale concernait 4 operations agricoles historiques dont les couts agreges stockes dans `operation_agricole` etaient incoherents avec leurs lignes de ressources. Cette incoherence economique a ete corrigee par un script controle, en dry-run puis en application, sans modifier les snapshots de ressources, les stocks ni les mouvements.

Les autres risques majeurs sont surtout de maintenabilite : certains ecrans Flutter et services backend sont devenus tres volumineux, la logique de planification reste partiellement dupliquee entre frontend et backend, et l'application conserve une strategie de creation/evolution de schema au demarrage des services. Ces sujets ne cassent pas le prototype, mais devront etre traites avant une industrialisation.

## Etat global de l'application

Points forts :
- Les grands domaines metier sont couverts : exploitation, parcelles, cultures, planification, stocks, operations realisees, main-d'oeuvre, equipements, couts et tableaux de bord.
- La distinction entre calendrier previsionnel et calendrier reel existe dans le modele et dans les endpoints.
- La liaison planification -> operation realisee est volontaire : une operation planifiee n'est pas transformee automatiquement.
- Les operations realisees peuvent porter des intrants, de la main-d'oeuvre et des equipements, avec snapshots de couts.
- Les controles BD locaux apres correction ne montrent pas de stock negatif, pas de plan actif duplique, pas de lien planifie/reel casse.
- Les tests et builds passent apres la passe de correction.

Faiblesses :
- Plusieurs modules concentrent beaucoup de logique dans de tres gros fichiers : `planning_screen.dart` autour de 7938 lignes, `agricultural_operation_entry_screen.dart` autour de 6974 lignes, `operation.service.ts` autour de 2656 lignes.
- La logique agronomique de planification est encore partiellement presente a la fois dans le backend et dans l'ecran Flutter.
- La strategie de migrations runtime dans les services facilite le prototype, mais affaiblit la tracabilite du schema.
- Quelques modules historiques coexistent avec les nouveaux modules enrichis, notamment autour des anciens liens operation-intrant, operation-main-oeuvre et operation-equipement.

## Architecture generale

Le depot est organise autour de deux applications principales :
- `agrisense-backend` : API NestJS, TypeORM, PostgreSQL, Swagger, services metier.
- `agrisense_mobile_clean` : application Flutter, ecrans metier, services API et widgets reutilisables.

La separation backend/frontend est globalement claire. Les calculs critiques recents sont majoritairement cote backend, notamment les couts d'operation, les sorties de stock, la liaison avec la planification et les donnees de reference. Le frontend contient toutefois encore une part trop importante de logique de parcours et de regles de planification, ce qui rend les grands ecrans difficiles a maintenir.

## Audit backend

Constats positifs :
- Les endpoints principaux existent pour planification, operations, stocks, main-d'oeuvre, equipements et dashboard.
- Les endpoints de planification couvrent la generation, le plan actif par parcelle, les operations a faire, les stades, l'ajout d'operations et le contexte d'execution.
- Les endpoints d'operations couvrent l'enregistrement, le detail, les operations par parcelle, le calendrier reel, l'historique et le recalcul de cout.
- La creation d'une operation issue de la planification est raccordee a `POST /operations` au lieu de creer un workflow parallele.
- Le helper `src/common/costs.ts` centralise une partie importante des agregations economiques.

Points importants :
- Les services `operation.service.ts`, `plan.service.ts` et `stock.service.ts` sont tres longs. Ils melangent orchestration, migrations defensives, validations, calculs, requetes SQL et transformation de reponses.
- Les migrations runtime presentes dans certains services rendent le demarrage tolerant, mais compliquent l'audit du schema exact.
- Le module ancien `operation-equipement` existe encore a cote de la logique plus riche integree dans `operation.service.ts`. Il ne faut pas le supprimer sans analyse de dependances UI/API.
- Les controles de cout doivent continuer a s'appuyer sur les snapshots historiques, pas sur les valeurs courantes des fiches salarie/equipement/stock.

## Audit frontend

Constats positifs :
- Le parcours accueil -> planification -> enregistrer comme realisee -> operation reelle est present.
- La page Planification sait afficher les operations, les stades, les operations executees et le bouton d'execution selon le contexte.
- Le calendrier reel et l'historique des operations existent dans le module Operations agricoles.
- Les ecrans principaux gerent les chargements, erreurs et etats vides dans les parcours critiques.

Points importants :
- `planning_screen.dart` et `agricultural_operation_entry_screen.dart` sont trop volumineux pour rester lisibles longtemps.
- La logique de templates agronomiques et de messages de planification doit progressivement sortir du frontend.
- Les libelles agricoles ont ete ameliores dans plusieurs phases, mais un audit UX en conditions reelles avec agriculteurs reste necessaire.
- Certaines actions anciennes ou placeholders historiques doivent rester surveillees pour ne pas faire croire a une fonctionnalite finalisee.

## Audit base de donnees

Controle local apres correction :
- Stocks negatifs : 0.
- Plans actifs dupliques par parcelle : 0.
- Operations planifiees executees sans operation reelle : 0.
- Operations reelles issues de planification sans operation planifiee : 0.
- Operations executees encore visibles dans les taches d'accueil : 0.
- Parcelles sans culture associee : 0.
- Agregats de couts incoherents apres reparation : 0.

Anomalie corrigee :
- 4 operations historiques avaient `cout_operation` / `cout_total_operation` a 0 alors que les lignes de ressources donnaient un cout calcule.
- Operations concernees : 9, 10, 12 et 103.
- Correction appliquee uniquement sur les colonnes agregats de `operation_agricole`.

## Audit module par module

### Exploitation, parcelles, cultures

Le rattachement exploitation -> parcelles -> parcelle_culture -> culture est present. Les parcelles auditees ont bien une culture associee via `parcelle_culture`. La surface et la methode d'irrigation sont disponibles cote parcelle.

Risque principal : certaines informations metier sont dupliquees ou derivees dans plusieurs reponses pour simplifier le frontend. Il faut conserver cette duplication comme lecture ou snapshot seulement, jamais comme source concurrente.

### Planification

Le module distingue :
- un referentiel technique de suggestion ;
- un calendrier de planification utilisateur ;
- des stades informatifs separes des operations.

Les quatre cultures prototypes sont prises en charge dans la logique existante : oignon, tomate, pomme de terre et courge. Les operations de surveillance sont traitees comme operations, tandis que les stades restent informatifs.

Risques :
- La logique de dates et certains libelles restent partiellement dupliques dans le frontend.
- Les gros composants Flutter rendent les regressions UX plus probables.

### Liaison planification -> operations realisees

La liaison respecte le principe volontaire : l'utilisateur clique sur "Enregistrer comme realisee". L'operation reelle reste saisie dans le formulaire d'operations agricoles, avec donnees reelles modifiables pour date, duree, surface, intrants, main-d'oeuvre, equipements et remarques.

Les controles BD montrent que les liens existants sont coherents et que les operations executees ne restent pas visibles dans les operations a faire.

### Stocks et achats

Les stocks sont centralises autour de `stock.quantite_stock`, avec tables specialisees pour semences, fertilisants, phytosanitaires, carburants et autres articles. Les sorties liees aux operations sont tracees via les lignes intrants et mouvements.

Controle local : aucun stock negatif.  
Risque restant : les unites et conversions doivent etre verrouillees avant une utilisation terrain large, surtout si des conditionnements mixtes sont introduits.

### Operations agricoles realisees

Les categories attendues sont presentes ou couvertes : preparation du sol, semis/plantation, irrigation, fertilisation, traitement, entretien cultural, surveillance, recolte et autre operation.

Les couts agreges sont maintenant coherents avec les lignes ressources historiques auditees. Les operations multi-jours et le calendrier reel sont presents. L'historique doit rester une liste filtrable par parcelle, distincte de la vue calendrier.

### Main-d'oeuvre

La main-d'oeuvre permanente est enregistree comme ressource durable, avec cout horaire retenu. La main-d'oeuvre occasionnelle reste portee au niveau operation, sous forme d'heures globales, montant total et nombre de personnes facultatif. Cette distinction est saine.

Point de vigilance : conserver le snapshot de cout horaire dans chaque operation pour eviter les recalculs retroactifs apres changement de salaire ou cotisations.

### Equipements et materiels

Le module couvre le referentiel materiel, les equipements permanents, l'utilisation dans les operations, les prestations louees, plusieurs equipements par operation, carburant stock/hors stock et niveaux de precision du calcul.

Risque principal : la complexite UX. Les couts d'equipement sont utiles, mais le formulaire doit rester progressif pour ne pas bloquer l'agriculteur.

## Audit economique

Les formules principales sont coherentes :
- Intrants : quantite utilisee x prix snapshot.
- Dose/ha : quantite utilisee / surface concernee.
- Main-d'oeuvre permanente : heures imputees x cout horaire snapshot.
- Main-d'oeuvre occasionnelle : montant total paye, avec cout moyen indicatif.
- Equipements : cout hors carburant + carburant si integre.
- Operation : main-d'oeuvre + intrants + equipements.

Probleme corrige : les agregats stockes de 4 operations historiques ne correspondaient pas aux lignes ressources.

## Audit agronomique

La structure metier respecte les principes attendus :
- operations champ separees des stades ;
- surveillances traitees comme operations ;
- suggestions adaptees aux quatre cultures prototypes ;
- dates optimales non bloquantes ;
- possibilite d'adapter le calendrier utilisateur.

Recommandation : faire valider les fenetres agronomiques et instructions par un conseiller agricole avant toute generalisation.

## Audit UX et langage agricole

Le langage est globalement oriente utilisateur agricole : dates planifiees, operations a faire, calendrier reel, historique, couts et ressources. Les messages techniques importants existent, notamment autour du stock insuffisant, des dates hors fenetre et des couts calcules.

Risque : la densite des formulaires Operations et Equipements peut devenir lourde. Une experience terrain devra privilegier l'affichage progressif et des recapitulatif tres lisibles.

## Audit robustesse et securite

Les validations backend existent sur les parcours recents, mais la robustesse depend encore de plusieurs requetes SQL manuelles. Les creations complexes doivent rester transactionnelles : operation, lignes ressources, mouvements de stock, lien planification.

La passe BD confirme qu'aucun lien planifie/reel casse n'est present localement apres correction.

## Validation finale executee

Commandes executees apres correction :
- `npm run typecheck` : reussi.
- `npm run build` : reussi.
- `npm test -- --runInBand` : reussi, 16 tests passes.
- `flutter analyze` : reussi.
- `flutter test` : reussi, 26 tests passes.
- `flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002` : reussi.

Smoke UI avec le compte demo riche :
- connexion reussie ;
- accueil charge ;
- planification chargee ;
- calendrier des realisations affiche en vue calendrier par parcelle ;
- historique affiche en liste par parcelle ;
- stocks, main-d'oeuvre et equipements charges sans erreur console.

## Classification des problemes

### Critique

- Agregats economiques historiques incoherents sur 4 operations. Corrige pendant cette passe.

### Important

- Fichiers Flutter et services backend trop volumineux.
- Logique de planification partiellement dupliquee entre backend et frontend.
- Migrations runtime dans les services, utiles au prototype mais fragiles pour production.
- Coexistence de modules historiques et enrichis autour des ressources d'operation.

### Amelioration utile

- Ajouter davantage de tests API d'integration pour les transactions operation + stock + planification.
- Extraire des widgets Flutter dedies pour calendrier, cartes operation, formulaires ressources.
- Uniformiser les messages d'erreur numeriques et stock insuffisant.
- Ajouter une commande CI qui lance le script de verification des agregats en dry-run.

### Recommandation future

- Mettre en place des migrations TypeORM versionnees.
- Centraliser completement les templates agronomiques cote backend.
- Ajouter une couche domaine pour les calculs economiques.
- Realiser un test UX terrain avec un compte demo riche et plusieurs exploitations.
