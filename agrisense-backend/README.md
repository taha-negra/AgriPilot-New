# AgriSense Backend

Backend complet NestJS + PostgreSQL utilisant TypeORM uniquement pour la connexion `DataSource` et des requêtes SQL directes.

## Commandes demandées

```bash
nest new agrisense-backend
cd agrisense-backend
npm install @nestjs/typeorm typeorm pg @nestjs/swagger swagger-ui-express @nestjs/schedule axios
```

## Commandes pour ce projet généré

```bash
cd agrisense-backend
npm install
npm run start:dev
```

Swagger est disponible sur:

```text
http://localhost:3002/api-docs
```

## Base de données

Connexion configurée dans `src/app.module.ts`:

- Base: `AgriSense`
- User: `postgres`
- Password: `01102003`
- Host: `localhost`
- Port: `5432`

Exécuter `database.sql` dans PostgreSQL. Si la base existe déjà, créer ou sélectionner `AgriSense`, puis exécuter les `CREATE TABLE IF NOT EXISTS`.

## Tests Swagger

Les bodies JSON sont dans `TESTS_SWAGGER.md`.

## Jeu de donnees de test

Le fichier `seed-data.sql` vide les tables puis insere un jeu de donnees complet:

- 50 exploitants
- 50 exploitations
- 100 parcelles
- 100 parcelle-cultures
- 100 plans
- 300 operations agricoles
- main-d'oeuvre, equipements, stocks, intrants, productions, ventes, analyses, meteo, capteurs, mesures et chatbot

Commande PowerShell:

```powershell
$env:PGPASSWORD="01102003"
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -U postgres -d AgriSense -v ON_ERROR_STOP=1 -f seed-data.sql
```

Puis relancer ou garder le backend ouvert:

```powershell
npm run start:dev
```
