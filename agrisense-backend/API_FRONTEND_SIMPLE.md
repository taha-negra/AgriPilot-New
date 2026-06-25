# API simple pour commencer le frontend AgriSense

Objectif: avoir une version qui fonctionne maintenant, sans authentification et sans API IoT externe.

Swagger:

```text
http://localhost:3002/api-docs
```

## Pages principales conseillees

### 1. Accueil exploitation

Route:

```http
GET /dashboard/exploitation/1
```

Utilisation frontend:

- carte resume exploitation;
- nombre de parcelles;
- cout total;
- chiffre d'affaires;
- marge;
- derniere meteo;
- alertes stock;
- liste des parcelles avec resume.

### 2. Comparaison des parcelles

Route:

```http
GET /dashboard/exploitation/1/comparaison-parcelles
```

Utilisation frontend:

- graphique de comparaison;
- classement des parcelles par marge;
- rendement par hectare;
- marge par hectare.

### 3. Detail parcelle

Route:

```http
GET /dashboard/parcelle/1
```

Utilisation frontend:

- informations parcelle;
- cultures;
- operations recentes;
- indicateurs economiques;
- meteo recente.

### 4. Tableau des couts par operation

Route:

```http
GET /dashboard/parcelle/1/couts-detail
```

Utilisation frontend:

- tableau detaille:
  - date operation;
  - type operation;
  - cout main-d'oeuvre;
  - cout equipement;
  - cout intrants;
  - cout total.

### 5. Graphique repartition des couts

Route:

```http
GET /dashboard/parcelle/1/repartition-couts
```

Utilisation frontend:

- graphique par poste:
  - main_oeuvre;
  - equipement;
  - intrants.
- graphique par type d'operation.

### 6. Ventes d'une parcelle

Route:

```http
GET /dashboard/parcelle/1/ventes
```

Utilisation frontend:

- historique des ventes;
- client;
- quantite vendue;
- prix unitaire;
- montant total.

### 7. Marges d'une parcelle

Route:

```http
GET /dashboard/parcelle/1/marges
```

Utilisation frontend:

- charges;
- chiffre d'affaires;
- marge nette;
- rendement;
- marge par hectare.

Note: pour l'instant, les charges fixes ne sont pas modelisees. On utilise donc `cout_production` comme charges totales operationnelles.

### 8. Stocks exploitation

Route:

```http
GET /dashboard/stocks/exploitation/1
```

Utilisation frontend:

- stock par categorie;
- intrants disponibles;
- alertes stock.

### 9. IoT parcelle version actuelle

Route:

```http
GET /dashboard/parcelle/1/iot
```

Utilisation frontend:

- liste des capteurs;
- derniere mesure;
- moyenne;
- alertes avec seuil simple `30`.

Important: pour l'instant les mesures viennent du seed ou de saisies manuelles via:

```http
POST /mesures
```

Quand tu auras les APIs des capteurs, elles pourront simplement envoyer leurs valeurs vers `POST /mesures`.

## Routes CRUD utiles pour les formulaires

### Exploitation et parcelles

```http
GET /exploitations
POST /exploitations
GET /parcelles
POST /parcelles
PUT /parcelles/:id
```

### Operations

```http
GET /operations/parcelle/:idParcelle
POST /operations
PUT /operations/:id
GET /operations/:id/calculate-cost
```

### Ressources d'une operation

```http
POST /operation-main-oeuvre
POST /operation-equipement
POST /operation-intrant
GET /operation-main-oeuvre/operation/:idOperation
GET /operation-equipement/operation/:idOperation
GET /operation-intrant/operation/:idOperation
```

### Production, ventes, analyse

```http
POST /productions
GET /productions/parcelle-culture/:idParcelleCulture/calculate-cost
GET /productions/:id/calculate-rendement
POST /ventes
GET /analyses-economiques/production/:idProduit/calculate
```

## Ce qu'on ne fait pas maintenant

- Pas d'authentification.
- Pas d'API IoT externe tant que tu ne les as pas.
- Pas de MongoDB.
- Pas de PostGIS obligatoire.
- Pas de chatbot IA reel pour l'instant.

## Version fonctionnelle minimale

Pour commencer le frontend, tu peux faire ces ecrans:

1. Accueil exploitation avec `GET /dashboard/exploitation/1`.
2. Liste/detail des parcelles avec `GET /dashboard/parcelle/:id`.
3. Couts avec `GET /dashboard/parcelle/:id/couts-detail`.
4. Graphiques couts avec `GET /dashboard/parcelle/:id/repartition-couts`.
5. Stocks avec `GET /dashboard/stocks/exploitation/1`.
6. Ventes et marges avec `GET /dashboard/parcelle/:id/ventes` et `GET /dashboard/parcelle/:id/marges`.
7. IoT simple avec `GET /dashboard/parcelle/:id/iot`.
