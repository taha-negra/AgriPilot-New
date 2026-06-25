# Calculs AgriSense - logique corrigee

## Contradictions trouvees

1. Le cout d'une operation etait calcule correctement, mais le cout de production pouvait rester ancien.
   Exemple: modifier une main-d'oeuvre changeait `operation_agricole.cout_operation`, mais pas toujours `production.cout_production`.

2. L'analyse economique utilisait `production.cout_production` sans forcer son recalcul.
   Donc `marges = chiffre_affaires - charges` pouvait etre faux si les charges etaient anciennes.

3. Les ventes modifiaient le chiffre d'affaires, mais ne mettaient pas automatiquement a jour l'analyse economique.

4. `operation_intrant` pouvait recevoir plusieurs intrants en meme temps.
   Exemple: `id_semence` et `id_fertilisant` non null. Le stock bougeait sur un intrant, mais le cout pouvait devenir ambigu.

5. Le changement de prix unitaire d'une semence, d'un fertilisant ou d'un produit phyto ne recalculait pas automatiquement les operations deja liees.

6. Le changement de cout horaire d'une main-d'oeuvre ou de cout d'utilisation d'un equipement ne recalculait pas automatiquement les operations deja liees.

## Nouvelle chaine logique

La chaine correcte est maintenant:

```text
main_oeuvre + equipement + intrants
-> cout_operation
-> cout_production
-> chiffre_affaires, charges, marge
```

## Formules utilisees

### Cout main-d'oeuvre

```text
SUM(nombre_heures * cout_horaire_main_oeuvre)
```

### Cout equipement

```text
SUM(duree_utilisation * cout_utilisation_equipement)
```

### Cout intrants

```text
SUM(quantite_utilisee * prix_unitaire_intrant)
```

Un `operation_intrant` doit maintenant pointer vers un seul type:

- semence
- fertilisant
- produit_phyto

### Cout operation

```text
cout_operation = cout_main_oeuvre + cout_equipement + cout_intrants
```

### Cout production

```text
cout_production = SUM(cout_operation des operations liees aux plans de la parcelle_culture)
```

Avant de calculer `cout_production`, les couts des operations concernees sont recalcules depuis les lignes detaillees.

### Rendement hectare

```text
rendement_hectare = quantite_produite / superficie_parcelle
```

### Chiffre d'affaires

```text
chiffre_affaires = SUM(quantite_vendue * prix_unitaire)
```

### Analyse economique

```text
charges = cout_production
marges = chiffre_affaires - charges
```

## Routes a tester dans Swagger

1. Recalculer une operation:

```http
GET /operations/1/calculate-cost
```

2. Verifier que la production se met a jour:

```http
GET /productions/parcelle-culture/1/calculate-cost
```

3. Verifier le rendement:

```http
GET /productions/1/calculate-rendement
```

4. Verifier le chiffre d'affaires:

```http
GET /ventes/1/chiffre-affaires
```

5. Verifier l'analyse economique:

```http
GET /analyses-economiques/production/1/calculate
```

## Tests de modification

### Modifier des heures de main-d'oeuvre

```http
PUT /operation-main-oeuvre/1/CIN000002
```

```json
{
  "nombre_heures": 20
}
```

Resultat attendu:

- cout operation change
- cout production change
- analyse economique change si une production existe

### Modifier le cout horaire d'une main-d'oeuvre

```http
PUT /main-oeuvre/CIN000002
```

```json
{
  "cout": 80
}
```

Resultat attendu:

- toutes les operations liees a cette main-d'oeuvre sont recalculees
- les productions et analyses liees sont recalculees

### Modifier un prix de fertilisant

```http
PUT /fertilisants/1
```

```json
{
  "prix_unitaire": 20
}
```

Resultat attendu:

- toutes les operations utilisant ce fertilisant sont recalculees
- les productions et analyses liees sont recalculees

### Modifier une vente

```http
PUT /ventes/1
```

```json
{
  "quantite_vendue": 10000,
  "prix_unitaire": 5
}
```

Resultat attendu:

- chiffre d'affaires change
- analyse economique de la production change

### Tester la validation intrant

Cette requete doit etre refusee, car elle contient deux intrants:

```http
POST /operation-intrant
```

```json
{
  "id_operation": 1,
  "type_intrant": "fertilisant",
  "id_semence": 1,
  "id_fertilisant": 1,
  "id_produit_phyto": null,
  "quantite_utilisee": 10
}
```

Version correcte:

```json
{
  "id_operation": 1,
  "type_intrant": "fertilisant",
  "id_semence": null,
  "id_fertilisant": 1,
  "id_produit_phyto": null,
  "quantite_utilisee": 10
}
```
