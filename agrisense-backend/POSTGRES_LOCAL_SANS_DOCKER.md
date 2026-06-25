# PostgreSQL local sans Docker

Le backend est configure pour une base PostgreSQL locale :

```text
DB_HOST=localhost
DB_PORT=5432
DB_USERNAME=postgres
DB_PASSWORD=01102003
DB_DATABASE=AgriSense
```

## Creation avec pgAdmin

1. Ouvrir pgAdmin.
2. Creer une base de donnees nommee `AgriSense`.
3. Ouvrir Query Tool sur la base `AgriSense`.
4. Executer le contenu de `database.sql`, mais ignorer les deux premieres lignes :

```sql
CREATE DATABASE "AgriSense";
\connect "AgriSense"
```

Ces deux lignes sont seulement utiles avec `psql`.

## Creation avec psql si disponible

Depuis le dossier backend :

```powershell
psql -U postgres -f database.sql
```

Puis importer les donnees de test :

```powershell
psql -U postgres -d AgriSense -f seed-data.sql
```

## Lancer le backend

```powershell
npm run start:dev
```

Swagger :

```text
http://localhost:3002/api-docs
```

## Tester la meteo

Importer la meteo Open-Meteo pour l'exploitation 1 :

```text
GET http://localhost:3002/meteo/import/1
```

Lire la derniere meteo :

```text
GET http://localhost:3002/meteo/exploitation/1/latest
```

Lire les previsions horaires :

```text
GET http://localhost:3002/meteo/exploitation/1/previsions
```
