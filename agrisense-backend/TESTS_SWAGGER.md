# Tests Swagger

URL Swagger: http://localhost:3002/api-docs

## 1. POST /exploitants
```json
{
  "nom": "El Amrani",
  "prenom": "Taha",
  "email": "taha.elamrani@example.com",
  "telephone": "+212612345678",
  "adresse": "Douar Ait Melloul, Souss-Massa"
}
```

## 2. POST /exploitations
```json
{
  "id_exploitant": 1,
  "nom_exploitation": "Ferme AgriSense Souss",
  "superficie_exp": 24.5,
  "longitude": -9.5981,
  "latitude": 30.4278,
  "nombre_parcelle": 3
}
```

## 3. POST /parcelles
```json
{
  "id_exploitation": 1,
  "nom_parcelle": "Parcelle Nord",
  "superficie_parcelle": 6.75,
  "type_sol": "limono-argileux",
  "methode_irrigation": "goutte-a-goutte",
  "coordonnees_polygone": {
    "type": "Polygon",
    "coordinates": [[[-9.598, 30.428], [-9.597, 30.428], [-9.597, 30.429], [-9.598, 30.429], [-9.598, 30.428]]]
  }
}
```

## 4. POST /cultures
```json
{
  "nom_culture": "Tomate",
  "variete": "Roma VF"
}
```

## 5. POST /itineraires
```json
{
  "nom_itineraire": "Tomate plein champ - cycle standard",
  "duree_totale": 120
}
```

## 6. POST /parcelle-cultures
```json
{
  "id_parcelle": 1,
  "id_culture": 1,
  "id_itineraire": 1,
  "date_debut": "2026-03-01",
  "date_fin": "2026-07-15"
}
```

## 7. POST /plans
```json
{
  "id_parcelle_culture": 1,
  "date_demande": "2026-03-03",
  "date_operation": "2026-03-05",
  "etat": "planifie"
}
```

## 8. POST /operations
```json
{
  "id_plan": 1,
  "id_parcelle": 1,
  "type_operation": "Fertilisation de fond",
  "date_operation": "2026-03-05",
  "duree_operation": 4,
  "cout_operation": 0
}
```

## 9. POST /main-oeuvre
```json
{
  "cin": "AB123456",
  "nom_mo": "Youssef Ait Ali",
  "type_mo": "journalier",
  "poste": "ouvrier agricole",
  "cout": 35
}
```

## 10. POST /operation-main-oeuvre
```json
{
  "id_operation": 1,
  "cin": "AB123456",
  "nombre_heures": 5
}
```

## 11. POST /equipements
```json
{
  "id_fournisseur": null,
  "type_em": "tracteur",
  "date_acquisition": "2025-10-01",
  "duree_utilisation": 900,
  "cout_utilisation": 120,
  "etat": "operationnel"
}
```

## 12. POST /operation-equipement
```json
{
  "id_operation": 1,
  "id_em": 1,
  "duree_utilisation": 3
}
```

## 13. POST /stocks
```json
{
  "id_exploitation": 1,
  "type_stock_intrant": "fertilisants",
  "quantite_stock": 1000,
  "mouvement_stock": "entree initiale",
  "seuil_alerte": 100
}
```

## 14. POST /fertilisants
```json
{
  "id_stock": 1,
  "nom_fertilisant": "NPK 15-15-15",
  "type_fertilisant": "granule",
  "quantite": 500,
  "prix_unitaire": 6.5
}
```

## 15. POST /semences
```json
{
  "id_stock": 1,
  "nom_semence": "Semence tomate Roma VF",
  "type_semence": "maraichere",
  "quantite": 80,
  "prix_unitaire": 15
}
```

## 16. POST /produits-phyto
```json
{
  "id_stock": 1,
  "nom_produit": "BioFongicide Cuivre",
  "type_produit": "fongicide",
  "dose_conseillee": 2.5,
  "quantite": 60,
  "prix_unitaire": 48
}
```

## 17. POST /operation-intrant
```json
{
  "id_operation": 1,
  "type_intrant": "fertilisant",
  "id_semence": null,
  "id_fertilisant": 1,
  "id_produit_phyto": null,
  "quantite_utilisee": 12
}
```

## 18. GET /operations/1/calculate-cost
Aucun body JSON.

## 19. POST /productions
```json
{
  "id_parcelle_culture": 1,
  "quantite_produite": 18000,
  "cout_production": 0,
  "rendement_hectare": 0
}
```

## 20. GET /productions/1/calculate-rendement
Aucun body JSON.

## 21. GET /productions/parcelle-culture/1/calculate-cost
Aucun body JSON.

## 22. POST /clients
```json
{
  "nom_client": "Coopérative Atlas Primeurs",
  "type_client": "cooperative",
  "contact": "+212661111111"
}
```

## 23. POST /ventes
```json
{
  "id_produit": 1,
  "id_client": 1,
  "date_vente": "2026-07-20",
  "quantite_vendue": 8000,
  "prix_unitaire": 4.2
}
```

## 24. GET /ventes/1/chiffre-affaires
Aucun body JSON.

## 25. GET /analyses-economiques/production/1/calculate
Aucun body JSON.

## 26. GET /stocks/alertes
Aucun body JSON.

## 27. GET /meteo/import/1
Aucun body JSON.

## 28. POST /capteurs
```json
{
  "id_parcelle": 1,
  "type_capteur": "humidite_sol",
  "localisation": "Secteur Nord, ligne goutte-a-goutte 3"
}
```

## 29. POST /mesures
```json
{
  "id_capteur": 1,
  "date_mesure": "2026-05-06T10:15:00Z",
  "valeur_mesure": 42.5
}
```

## 30. GET /mesures/capteur/1/latest
Aucun body JSON.

## 31. GET /mesures/capteur/1/moyenne
Aucun body JSON.

## 32. POST /chatbot
```json
{
  "id_exploitant": 1,
  "date_interaction": "2026-05-06T10:00:00Z",
  "question_utilisateur": "Quel est le coût total de ma parcelle nord ?",
  "reponse_chatbot": "Le coût total actuel est calculé à partir des opérations enregistrées.",
  "historique_interaction": "Utilisateur: question sur les coûts; Bot: réponse synthétique."
}
```

## 33. GET /chatbot/context/parcelle/1
Aucun body JSON.
