# Deploiement cloud AgriPilot

> Pour mettre l'application en ligne, suivre [METTRE_EN_LIGNE_RAILWAY.md](./METTRE_EN_LIGNE_RAILWAY.md).
> Ce guide-ci reste utile pour copier la base locale vers une base en ligne (parties 4 et 5).

Ce guide prepare AgriPilot pour fonctionner avec:

- backend NestJS dans le cloud;
- base PostgreSQL dans le cloud;
- conservation de la base locale comme secours;
- frontend Flutter Web capable d'appeler le backend cloud.

## 1. Architecture recommandee

```text
Telephone / navigateur / Flutter Web
        |
        | HTTPS
        v
Backend NestJS cloud
        |
        | DATABASE_URL securisee
        v
PostgreSQL cloud
```

Le frontend ne doit jamais se connecter directement a PostgreSQL. Toutes les donnees passent par le backend.

## 2. Fallback local conserve

Le backend utilise maintenant deux modes:

1. Si `DATABASE_URL` est renseignee, il utilise la base cloud.
2. Si `DATABASE_URL` est vide, il utilise la base locale:

```env
DB_HOST=localhost
DB_PORT=5432
DB_USERNAME=postgres
DB_PASSWORD=01102003
DB_DATABASE=AgriSense
```

Donc ton lancement local actuel continue de fonctionner.

## 3. Variables backend cloud

Dans la plateforme cloud, definir au minimum:

```env
NODE_ENV=production
PORT=3002
DATABASE_URL=postgresql://USER:PASSWORD@HOST:5432/DATABASE?sslmode=require
DB_SSL=true
DB_SSL_REJECT_UNAUTHORIZED=false
CORS_ORIGIN=https://ton-frontend.example.com
JWT_SECRET=un_secret_long_de_plus_de_32_caracteres
JWT_EXPIRATION=7d
SENSOR_API_ENCRYPTION_KEY=une_cle_longue_pour_chiffrer_les_sources_capteurs
PDG_API_KEY=cle_visiogreen
OPENROUTER_API_KEY=cle_openrouter
```

Un modele complet existe dans:

```text
backend/.env.cloud.example
```

## 4. Exporter la base locale

Depuis la racine du projet:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\export-local-db.ps1
```

Le fichier `.dump` sera cree dans:

```text
exports-superviseur/
```

La base locale n'est pas modifiee.

## 5. Importer dans PostgreSQL cloud

Utiliser la connection string directe de la base cloud. Pour Neon/Supabase, eviter si possible le pooler pour l'import initial.

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\import-db-to-cloud.ps1 `
  -DumpPath ".\exports-superviseur\agripilot-local-db-YYYYMMDD-HHMMSS.dump" `
  -DatabaseUrl "postgresql://USER:PASSWORD@HOST:5432/DATABASE?sslmode=require" `
  -Clean
```

L'option `-Clean` supprime les objets existants avant restauration. Ne l'utiliser que sur une base cloud preparee pour recevoir l'import.

## 6. Deployer le backend

Le backend contient un `Dockerfile`:

```text
backend/Dockerfile
```

Sur Render, Railway, Fly.io ou autre:

1. choisir `backend` comme dossier du service;
2. construire avec Docker;
3. exposer le port `3002` ou utiliser la variable `PORT` fournie par la plateforme;
4. ajouter les variables d'environnement cloud;
5. tester:

```text
https://ton-backend-cloud.example.com/api-docs
https://ton-backend-cloud.example.com/pdg-sensors/sensors
```

## 7. Builder Flutter Web pour le backend cloud

Quand le backend cloud est disponible:

```powershell
cd frontend
flutter build web --release --dart-define=API_BASE_URL=https://ton-backend-cloud.example.com
```

Sans `API_BASE_URL`, Flutter utilise l'hote courant, ce qui reste pratique en local avec `https://localhost:5556`.

L'API exige une connexion. L'interface envoie elle-meme le jeton, y compris vers un autre domaine : ajouter l'adresse de l'interface a `CORS_ORIGIN` cote serveur. Voir "Protection de l'API" dans `README.md`.

## 8. Strategie de secours

Si le backend cloud ne fonctionne pas:

1. laisser `DATABASE_URL` vide dans le `.env` local;
2. lancer:

```powershell
.\start-agrisense.ps1 -BuildBackend -BuildFrontend
```

L'application repart avec PostgreSQL local.

Si seule la base cloud pose probleme:

1. retirer temporairement `DATABASE_URL`;
2. remettre les variables `DB_HOST`, `DB_PORT`, `DB_USERNAME`, `DB_PASSWORD`, `DB_DATABASE`;
3. relancer le backend.

## 9. Points de securite

- Ne jamais envoyer `backend/.env`.
- Ne jamais mettre `PDG_API_KEY`, `OPENROUTER_API_KEY`, `JWT_SECRET` ou `DATABASE_URL` dans GitHub public.
- Utiliser `DB_SSL=true` avec les bases cloud.
- Garder une copie exportee de la base locale avant tout import cloud.
