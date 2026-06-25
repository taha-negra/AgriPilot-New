# Analyse PFE AgriSense avant frontend et liaison API

## Synthese du PFE

Le PFE decrit AgriSense comme une application mobile de gestion technico-economique agricole avec:

- creation de compte et authentification;
- configuration de l'exploitation et dessin des parcelles sur carte satellite;
- gestion technique par parcelle: planification, operations, intrants/stocks, capteurs IoT, main-d'oeuvre, equipements;
- gestion economique: couts, ventes, marges, comparaison entre parcelles;
- meteo en temps reel et previsions;
- chatbot intelligent AgriBot base sur les donnees de l'exploitation, avec logique RAG assistee;
- historique des conversations.

Le modele conceptuel du PFE identifie 25 concepts principaux: exploitant, exploitation, parcelle, culture, itineraire cultural, plan operatoire, demandes de ressources, intrants, stock, fournisseur, main-d'oeuvre, equipement, station meteo, capteur, mesure, operation agricole, production, vente, client, analyse economique et chatbot.

## Ce qui est deja couvert par le backend actuel

Le backend NestJS/PostgreSQL couvre deja le noyau metier:

- `exploitant`, `exploitation`, `parcelle`, `culture`, `itineraire_cultural`;
- `parcelle_culture`, `plan_operatoire`, `operation_agricole`;
- `main_oeuvre`, `operation_main_oeuvre`;
- `fournisseur`, `equipement_materiel`, `operation_equipement`;
- `stock`, `semence`, `fertilisant`, `produit_phytosanitaire`, `operation_intrant`;
- `production`, `client`, `vente`, `analyse_economique`;
- `meteo`, `capteur`, `mesure`, `chatbot`.

La logique des calculs a aussi ete renforcee:

- recalcul du cout operation depuis main-d'oeuvre, equipements et intrants;
- recalcul du cout de production depuis les operations;
- recalcul des analyses economiques depuis production et ventes;
- validation d'un seul intrant par ligne `operation_intrant`;
- controle de quantite disponible avant sortie de stock;
- recalcul automatique quand un prix ou un cout horaire change.

## Ecarts importants avec le PFE

### 1. Authentification absente

Le PFE prevoit creation de compte et connexion. Le backend actuel n'a volontairement pas d'authentification, car la contrainte initiale disait de ne pas l'ajouter pour l'instant.

Decision avant frontend:

- soit garder un mode prototype sans auth;
- soit ajouter une auth simple JWT avant frontend.

### 2. Demandes de ressources absentes

Le PFE mentionne:

- Demande Intrant;
- Demande Equipement & Materiel;
- Demande Main-d'oeuvre.

Le backend actuel gere l'affectation reelle des ressources aux operations, mais pas le cycle de demande avec statut.

Decision avant frontend:

- si l'ecran planification doit gerer des demandes, ajouter `demande_intrant`, `demande_equipement`, `demande_main_oeuvre`;
- sinon utiliser directement `operation_intrant`, `operation_equipement`, `operation_main_oeuvre`.

### 3. Historique des mouvements de stock insuffisant

Le PFE montre une interface "mouvements de stock" avec date, type, quantite, prix unitaire et fournisseur.

Le backend actuel met a jour les quantites, mais ne garde pas une table detaillee de mouvements.

A faire avant frontend:

- ajouter `stock_mouvement`;
- enregistrer automatiquement entree, sortie, restitution et correction;
- exposer `GET /stocks/:id/mouvements`.

### 4. Météo trop simple pour l'ecran PFE

Le backend importe la meteo actuelle via Open-Meteo.

Le PFE prevoit:

- meteo actuelle;
- previsions horaires;
- previsions jours suivants;
- temperature min/max;
- pression atmospherique.

A faire avant frontend:

- enrichir `/meteo/import/:idExploitation` ou ajouter `/meteo/forecast/:idExploitation`;
- stocker ou retourner directement les previsions utiles au dashboard.

### 5. IoT pret mais pas assez detaille

Le backend a `capteur` et `mesure`.

Le PFE prevoit:

- humidite sol;
- temperature sol;
- humidite air;
- pH sol;
- seuils par type de capteur;
- graphique par jour/periode;
- alertes si seuil depasse.

A faire avant frontend:

- ajouter `seuil_min`, `seuil_max`, `unite`, `statut` dans `capteur`, ou une table `seuil_capteur`;
- ajouter endpoints agreges: `GET /mesures/capteur/:idCapteur/series?from=&to=`;
- ajouter alertes par type de capteur.

### 6. Cartographie et superficie automatique incompletes

Le backend stocke `coordonnees_polygone` en JSONB.

Le PFE prevoit dessin sur carte satellite, verification visuelle et calcul automatique de superficie.

A faire avant frontend:

- soit calculer la superficie cote frontend puis l'envoyer;
- soit ajouter PostGIS pour calculer correctement les surfaces;
- ajouter endpoint `PUT /parcelles/:id/polygone`.

### 7. Couts fixes incomplets

Le PFE distingue:

- couts variables: intrants, main-d'oeuvre temporaire, carburant, mecanisation;
- couts fixes: amortissement, location terrain, salaires fixes, assurances, taxes.

Le backend actuel calcule surtout les couts variables operationnels. Les couts fixes ne sont pas modelises.

A faire avant frontend economique:

- ajouter une table `charge_fixe`;
- repartir les couts fixes par superficie;
- distinguer marge brute et marge nette.

### 8. Equipements: amortissement, carburant et entretien non modelises

Le PFE donne une formule plus complete:

```text
CEM = A/H + CC + CE
```

Avec:

- amortissement annuel;
- heures d'utilisation annuelle;
- cout carburant horaire;
- cout entretien horaire.

Le backend actuel utilise directement `cout_utilisation`.

Decision avant frontend:

- garder `cout_utilisation` comme cout horaire simplifie;
- ou enrichir la table equipement avec les champs de calcul detaille.

### 9. Chatbot pas encore connecte a un LLM/RAG

Le backend a:

- historique chatbot;
- contexte parcelle;
- contexte economique.

Mais il ne genere pas encore de reponse intelligente.

A faire avant frontend chatbot:

- ajouter endpoint `POST /chatbot/ask`;
- construire un prompt avec les donnees anonymisees;
- connecter OpenAI ou un moteur local;
- enregistrer question/reponse;
- preparer une base documentaire RAG si besoin.

### 10. Endpoints dashboard manquants

Le PFE contient beaucoup d'ecrans graphiques. Le frontend aura besoin d'endpoints de synthese, pas seulement CRUD.

A faire avant frontend:

- `GET /dashboard/exploitation/:id`;
- `GET /parcelles/:id/resume-technique`;
- `GET /parcelles/:id/couts-detail`;
- `GET /parcelles/:id/repartition-couts`;
- `GET /parcelles/:id/ventes`;
- `GET /parcelles/:id/marges`;
- `GET /exploitations/:id/comparaison-parcelles`;
- `GET /stocks/exploitation/:id/summary`;
- `GET /chatbot/context/full/:idParcelle`.

## Priorite avant de commencer le frontend

### Priorite 1 - indispensable

1. Stabiliser le schema SQL final.
2. Ajouter les endpoints de synthese pour les ecrans frontend.
3. Ajouter l'historique des mouvements de stock.
4. Finaliser meteo forecast.
5. Ajouter les seuils IoT propres.
6. Verifier tous les calculs avec seed data.

### Priorite 2 - fortement conseille

1. Ajouter les demandes de ressources si l'ecran planification les utilise.
2. Ajouter les charges fixes et marge brute/nette.
3. Ajouter `unite_mesure` dans production, vente et intrants.
4. Ajouter endpoints pour graphiques economiques.
5. Nettoyer les textes d'erreur et retours API pour qu'ils soient coherents.

### Priorite 3 - peut venir apres une premiere liaison frontend

1. Authentification JWT.
2. Chatbot LLM reel.
3. RAG documentaire.
4. PostGIS et calcul spatial backend.
5. Mode offline/synchronisation.
6. NDVI.

## Recommandation de sequence

Avant le frontend complet, il vaut mieux faire une phase `backend-ready-for-frontend`:

1. Ajouter les tables et endpoints manquants critiques.
2. Creer un fichier `API_FRONTEND_CONTRACT.md` avec tous les endpoints que le frontend utilisera.
3. Tester les routes avec le jeu de donnees.
4. Lancer Swagger et verifier les bodies et retours.
5. Ensuite seulement commencer les ecrans frontend avec une liaison propre.

## Verdict

Le backend actuel est une bonne base technique et couvre la majorite du MCD. Mais pour passer au frontend sans blocage, il faut ajouter les routes de synthese, l'historique stock, les seuils IoT, la meteo forecast et clarifier si on ajoute maintenant les demandes de ressources et les charges fixes.
