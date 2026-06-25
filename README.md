# AgriSense

Plateforme de gestion d'exploitations agricoles développée comme PFE.
Application **Flutter** (web + mobile) connectée à un backend **NestJS** et une base **PostgreSQL** avec extension **PostGIS** pour la cartographie réelle des parcelles.

---

## Aperçu

| Composant | Rôle | Stack |
|---|---|---|
| `agrisense-backend/` | API REST métier (auth, parcelles, planification, opérations, stocks, météo, production, ventes, analyse économique) | NestJS 11, TypeScript, PostgreSQL 18 + PostGIS, JWT, Swagger |
| `agrisense_mobile_clean/` | Application client (web testé en priorité) | Flutter, flutter_map (OpenStreetMap + Esri satellite), Provider |
| `start-agrisense.ps1` | Orchestrateur local Windows (démarre DB + backend + web en une commande) | PowerShell |

**Domaine couvert** : exploitations, parcelles GPS, cultures + variétés, plans culturaux (génération d'itinéraires), opérations agricoles (planifiées et réalisées), stocks d'intrants, main d'œuvre (CNSS), équipements (calcul amortissement horaire), météo Open-Meteo, dashboard, ventes, analyse économique.

---

## Démarrage rapide (Windows)

### Prérequis

- **PostgreSQL 18** installé localement (Stack Builder PostGIS), accessible sur `localhost:5432`
- **Node.js 20+** (`node --version`)
- **Flutter SDK 3.x** (`flutter --version`)
- L'utilisateur PostgreSQL `postgres` avec mot de passe local (par défaut : `01102003`, modifiable via `.env`)
- Base de données `AgriSense` créée (`CREATE DATABASE "AgriSense";`)

### Installation

```powershell
# 1. Cloner le projet
cd C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2

# 2. Backend
cd agrisense-backend
npm install
Copy-Item .env.example .env   # puis adapter les valeurs si besoin

# 3. Appliquer toutes les migrations dans la bonne base
.\scripts\apply-migrations.ps1

# 4. (Optionnel) Charger les jeux de données démo
node scripts/refresh-test-db.js              # seed simple
node scripts/create-rich-demo-account.js     # compte demo.riche
node scripts/create-campaign-demo-account.js # compte campagne complète

# 5. Frontend
cd ..\agrisense_mobile_clean
flutter pub get
```

### Lancement en une seule commande

```powershell
cd C:\Users\tahan\Documents\Codex\2026-05-06\je-veux-reconstruire-compl-tement-un-2
.\start-agrisense.ps1 -BuildFrontend -OpenBrowser
```

Ce script :
- démarre PostgreSQL s'il est arrêté
- libère les ports `3002` et `5556`
- compile le backend (`npm run build`)
- compile le frontend web Flutter
- démarre le backend (`dist/main.js` sur `:3002`)
- démarre le serveur web Flutter (`tools/serve-web.mjs` sur `:5556`)
- ouvre le navigateur sur l'application

**URLs** :

| Service | URL |
|---|---|
| Application web | http://127.0.0.1:5556 |
| API backend | http://localhost:3002 |
| Documentation Swagger | http://localhost:3002/api-docs |

### Lancement manuel (mode dev)

```powershell
# Terminal 1 - backend en watch
cd agrisense-backend
npm run start:dev

# Terminal 2 - frontend en hot reload sur Chrome
cd agrisense_mobile_clean
flutter run -d chrome --web-port 5556 --dart-define=API_BASE_URL=http://localhost:3002
```

---

## Comptes de démonstration

Trois comptes pré-remplis sont fournis pour tester l'app à différents niveaux de complétude.

| Compte | Email | Mot de passe | Contenu |
|---|---|---|---|
| **Campagne complète** | `demo.campagne@agrisense.test` | `Demo1234!` | 4 parcelles dont 2 cycles complets (semis → récolte → vente → analyse économique), 1 mi-cycle, 1 début. 28 opérations réelles, 31 planifiées, 3 salariés CNSS, 3 équipements. **Recommandé pour la démo PFE.** |
| Riche (futur) | `demo.riche@agrisense.test` | `Demo1234!` | 4 parcelles avec planning sur les prochains mois (cycles à venir), 6 opérations réalisées. |
| Test simple | tout email du seed | `demo123` | 50 exploitations factices, 100 parcelles aléatoires (peu utile en démo). |

Pour régénérer un compte :
```powershell
cd agrisense-backend
node scripts/create-campaign-demo-account.js  # ou create-rich-demo-account.js
```

L'`id_exploitation` change à chaque exécution. Récupération via SQL :
```sql
SELECT id_exploitation FROM exploitation
WHERE id_exploitant = (SELECT id_exploitant FROM exploitant WHERE email='demo.campagne@agrisense.test');
```

---

## Tests automatisés

### Backend (Jest + supertest)

```powershell
cd agrisense-backend
npm test                # 16 tests unitaires (sql-columns, HttpExceptionFilter, DTOs)
npm run test:cov        # avec couverture
npm run test:e2e        # 4 tests e2e d'authentification (necessitent PostgreSQL)
```

### Frontend (Flutter)

```powershell
cd agrisense_mobile_clean
flutter test            # 13 tests widget (composants reutilisables)
```

### Vérifications statiques

```powershell
# Backend
cd agrisense-backend
npm run typecheck
npm run build

# Frontend
cd agrisense_mobile_clean
flutter analyze
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

---

## Architecture

Document détaillé : [`agrisense-backend/ARCHITECTURE.md`](./agrisense-backend/ARCHITECTURE.md).

Diagramme synthétique :

```
┌──────────────────────────┐         HTTP/JSON         ┌──────────────────────────┐
│   Flutter Web / Mobile   │ ───────────────────────►  │   Backend NestJS (3002)  │
│   agrisense_mobile_clean │                            │   JWT + ValidationPipe   │
│   Provider AuthState     │                            │   HttpExceptionFilter    │
└──────────────────────────┘                            └────────────┬─────────────┘
                                                                     │ SQL (pg)
                                                                     ▼
                                              ┌──────────────────────────────────┐
                                              │  PostgreSQL 18 + PostGIS         │
                                              │  Base "AgriSense", 35+ tables    │
                                              │  Polygones GPS en GEOGRAPHY      │
                                              └──────────────────────────────────┘
                                                                     ▲
                                                                     │ HTTPS
                                              ┌──────────────────────┴───────────┐
                                              │  Open-Meteo (météo gratuite)     │
                                              └──────────────────────────────────┘
```

---

## Modules métier

- **Auth** : register / login avec JWT signé HMAC-SHA256, durée 7 jours, stockage `flutter_secure_storage`
- **Exploitation & Parcelles** : carto réelle `flutter_map` + tuiles Esri satellite, dessin de polygones GPS, calcul de surface via PostGIS `ST_Area`
- **Cultures & Itinéraires** : référentiel + association parcelle ↔ culture ↔ itinéraire
- **Planification** : génération d'itinéraires techniques par culture (oignon, pomme de terre, tomate, courge), validation des dates de J0 dans les fenêtres agronomiques, suggestion automatique
- **Opérations agricoles** : calendrier des opérations planifiées et calendrier des réalisations (avec historique liste par parcelle)
- **Main d'œuvre** : 3 types (permanent CNSS, occasionnel, prestataire), coût horaire automatique ou personnalisé
- **Équipements** : référentiel matériel + équipements permanents avec amortissement et entretien horaire calculés
- **Stocks d'intrants** : fertilisants, phyto, semences, carburants, autres ; alertes seuils ; mouvements (achats / consommations) tracés
- **Météo** : import quotidien Open-Meteo (météo actuelle + prévisions horaires + journalières)
- **Production / Ventes / Analyse économique** : rendements, prix unitaires, chiffre d'affaires, charges, marges

---

## Décisions techniques notables

| Décision | Pourquoi |
|---|---|
| **PostGIS** activé en parallèle du JSONB | Calcul de surface géodésique exact, préparation requêtes spatiales |
| **flutter_map + OSM/Esri** (pas Google Maps) | Pas de clé API requise, tuiles gratuites |
| **PostgreSQL local** (pas Docker) | Contrainte projet — `POSTGRES_LOCAL_SANS_DOCKER.md` |
| **Open-Meteo** | API météo gratuite sans clé |
| **JWT 7 jours** | Equilibre sécurité / UX en démo |
| **Provider léger (auth seul)** | Évite la complexité de Riverpod/Bloc tout en démontrant la gestion d'état centralisée |
| **SQL brut + DataSource** (pas TypeORM entités) | Schéma déjà figé via migrations, moins de magie |

---

## État de durcissement (Tier 1 → 4)

- ✅ **Tier 1 — Validation et erreurs** : `class-validator` sur 5 DTOs critiques, `ValidationPipe` global, `HttpExceptionFilter` standardisé, 39 index DB.
- ✅ **Tier 2 — Qualité** : `@nestjs/config` + Joi, `Logger` dans 5 services, helpers SQL mutualisés, 12 sous-widgets Flutter extraits, JWT + Provider, `ARCHITECTURE.md`.
- ✅ **Tier 3 — PostGIS + DB** : extension PostGIS + colonne `geom`, 8 triggers `updated_at`, 5 contraintes `CHECK`, script `apply-migrations.ps1`.
- ✅ **Tier 4 — Tests + doc** : 16 tests unitaires Jest, 4 tests e2e, 13 tests widget Flutter, ce README, CI GitHub Actions.

Détail dans [`.claude/plans/zazzy-spinning-bonbon.md`](./.claude/plans/zazzy-spinning-bonbon.md).

---

## Documents complémentaires

- [`agrisense-backend/ARCHITECTURE.md`](./agrisense-backend/ARCHITECTURE.md) — architecture technique détaillée
- [`agrisense-backend/POSTGRES_LOCAL_SANS_DOCKER.md`](./agrisense-backend/POSTGRES_LOCAL_SANS_DOCKER.md) — installation PostgreSQL Windows
- [`agrisense-backend/TESTS_SWAGGER.md`](./agrisense-backend/TESTS_SWAGGER.md) — endpoints à tester manuellement via Swagger
- [`agrisense-backend/CALCULS_LOGIQUES.md`](./agrisense-backend/CALCULS_LOGIQUES.md) — règles métier de planification
- [`agrisense-backend/API_FRONTEND_SIMPLE.md`](./agrisense-backend/API_FRONTEND_SIMPLE.md) — liste simplifiée des endpoints utilisés par le frontend

---

## Auteur

PFE — étudiant agritech, Maroc.

Projet construit itérativement page par page avec assistance Codex puis durcissement Tier 1 → 4 (validation, qualité, PostGIS, tests + CI).
