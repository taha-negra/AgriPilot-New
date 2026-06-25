# AgriSense — Architecture technique

Document de référence pour comprendre la structure du projet AgriSense, ses choix technologiques et l'organisation du code. Destiné à la fois aux développeurs qui reprennent le projet et au rapport de PFE.

---

## 1. Vue d'ensemble

AgriSense est une plateforme de gestion d'exploitations agricoles composée de trois éléments principaux :

| Composant | Rôle | Technologie |
|---|---|---|
| **Backend API** | Exposer les données et la logique métier en REST | NestJS 11 + TypeScript |
| **Application Flutter** | Interface utilisateur web et mobile | Flutter (Dart) |
| **Base de données** | Persistance des données métier | PostgreSQL 18 (local) |

Une API externe gratuite (Open-Meteo) est appelée par le backend pour récupérer la météo en temps réel et les prévisions.

```
┌────────────────────┐         HTTP/JSON         ┌──────────────────────┐
│  Flutter (Web/Mobile) │ ───────────────────────►  │  Backend NestJS      │
│  agrisense_mobile_clean │                            │  agrisense-backend   │
└────────────────────┘                            └──────────┬───────────┘
                                                             │ SQL
                                                             ▼
                                          ┌──────────────────────────────┐
                                          │   PostgreSQL local           │
                                          │   base "AgriSense", 35+ tables│
                                          └──────────────────────────────┘
                                                             ▲
                                                             │ HTTPS
                                          ┌──────────────────┴───────────┐
                                          │   Open-Meteo (météo gratuite)│
                                          └──────────────────────────────┘
```

---

## 2. Choix technologiques

### Backend : NestJS

| Critère | Choix retenu | Pourquoi |
|---|---|---|
| Framework | NestJS 11 | Architecture modulaire claire, support TypeScript natif, intégration Swagger |
| Langage | TypeScript 5.7 | Typage fort, refactoring sûr |
| Base de données | PostgreSQL local (sans Docker) | Maîtrise complète, pas de dépendance externe en démo |
| Accès DB | SQL brut via `pg` + `typeorm DataSource` | Souplesse maximale, schéma figé géré par migrations |
| Validation | `class-validator` + `ValidationPipe` | Validation déclarative des DTOs |
| Configuration | `@nestjs/config` + Joi | Variables d'environnement typées et validées |
| Documentation API | Swagger (OpenAPI 3) | Page interactive `/api-docs` |
| Tâches planifiées | `@nestjs/schedule` | Cron interne pour rafraîchir la météo |

### Frontend : Flutter

| Critère | Choix retenu | Pourquoi |
|---|---|---|
| Framework | Flutter | UI unifiée Web + Mobile à partir d'une seule codebase |
| Langage | Dart | Compilation native, hot reload |
| Cartographie | `flutter_map` 8.3 + OpenStreetMap/Esri | Tuiles satellite réelles sans clé API |
| Géolocalisation | `geolocator` 14 | Accès GPS natif Android/iOS/Web |
| HTTP | `http` 1.6 | Léger et stable, suffisant pour appels REST |
| State management | `setState` (local) — refactor `Provider` en cours | Simplicité pour un PFE, faible courbe d'apprentissage |

### Base de données : PostgreSQL

- Schéma normalisé : 35+ tables couvrant exploitant, exploitation, parcelle, culture, plans, opérations, stocks, main d'œuvre, équipements, météo, capteurs IoT, ventes
- Clés étrangères avec `ON DELETE CASCADE` / `ON DELETE SET NULL` pour préserver la cohérence
- Polygones GPS des parcelles stockés en JSONB (pas de PostGIS pour l'instant)
- 12 migrations versionnées dans `migrations/` + schéma de référence `database.sql`
- 39 index ajoutés en Tier 1 (clé étrangères et colonnes filtrées) pour préserver les performances

---

## 3. Organisation des fichiers

### Backend (`agrisense-backend/`)

```
agrisense-backend/
├─ src/
│  ├─ main.ts                       # Point d'entree, ValidationPipe + filter global
│  ├─ app.module.ts                 # Module racine (ConfigModule + TypeOrmModule async)
│  ├─ config/
│  │  └─ env.validation.ts          # Schema Joi des variables d'env
│  ├─ common/
│  │  ├─ filters/
│  │  │  └─ http-exception.filter.ts  # Format JSON unifie pour toutes les erreurs
│  │  └─ utils/
│  │     └─ sql-columns.ts          # Helpers INSERT/UPDATE mutualises
│  ├─ exploitant/                   # Auth: register, login, profil
│  ├─ exploitation/                 # CRUD exploitations
│  ├─ parcelle/                     # CRUD parcelles + polygones GPS
│  ├─ culture/, itineraire/, parcelle-culture/   # Lien parcelle-culture-itineraire
│  ├─ plan/                         # Generation d'itineraires + plan cultural
│  ├─ operation/                    # Operations realisees + planifiees
│  ├─ operation-main-oeuvre/, operation-equipement/, operation-intrant/
│  ├─ main-oeuvre/, equipement/, fournisseur/    # Ressources humaines/materielles
│  ├─ stock/, semence/, fertilisant/, produit-phyto/   # Stocks d'intrants
│  ├─ meteo/                        # Integration Open-Meteo + previsions
│  ├─ capteur/, mesure/             # IoT (extension future)
│  ├─ chatbot/                      # Contexte conversationnel
│  ├─ dashboard/                    # Vues agregees
│  └─ geo/                          # Recherche de lieux
├─ migrations/                       # 13 migrations SQL chronologiques
├─ scripts/                          # refresh-test-db.js, create-rich-demo-account.js
├─ database.sql                      # Schema complet (creation from scratch)
├─ seed-data.sql                     # Donnees de test
└─ .env.example                      # Modele de configuration
```

**Convention** : chaque module métier suit le pattern NestJS (`X.module.ts`, `X.controller.ts`, `X.service.ts`, `dto/`).

### Frontend Flutter (`agrisense_mobile_clean/`)

```
agrisense_mobile_clean/
├─ lib/
│  ├─ main.dart                     # Point d'entree, theme Material 3
│  ├─ models/
│  │  ├─ app_user.dart              # Utilisateur courant
│  │  ├─ farm_parcel.dart           # Parcelle + polygone
│  │  ├─ location_choice.dart
│  │  └─ planning_operation_advisory.dart
│  ├─ services/                     # Clients HTTP du backend
│  │  ├─ auth_api.dart, exploitation_api.dart, parcelle_api.dart
│  │  ├─ planning_api.dart, operation_api.dart, equipement_api.dart
│  │  ├─ intrants_stock_api.dart, main_oeuvre_api.dart
│  │  ├─ place_search_api.dart, home_api.dart
│  │  └─ ...
│  ├─ screens/                      # Ecrans complets
│  │  ├─ startup_screen.dart, login_screen.dart, register_screen.dart
│  │  ├─ exploitation_form_screen.dart, add_parcels_screen.dart
│  │  ├─ home_screen.dart, weather_screen.dart, planning_screen.dart
│  │  ├─ intrants_stock_screen.dart, agricultural_operation_entry_screen.dart
│  │  ├─ profile_screen.dart, technical_management_screen.dart
│  │  └─ ...
│  ├─ widgets/                      # Sous-widgets reutilisables
│  │  ├─ app_bottom_nav.dart, app_top_bar.dart, agrisense_logo.dart
│  │  ├─ auth_text_field.dart, auth_header.dart
│  │  ├─ agri_map_controls.dart, satellite_map_layers.dart, place_search_bar.dart
│  │  ├─ home/                      # Composants extraits du Home (Tier 2)
│  │  │  ├─ empty_parcels_card.dart, home_error.dart, map_info_line.dart
│  │  ├─ weather/                   # Composants extraits de la Meteo (Tier 2)
│  │  │  ├─ weather_error.dart, empty_weather_text.dart
│  │  │  ├─ weather_group_title.dart, weather_format.dart
│  │  ├─ planning/                  # Composants extraits du Planning (Tier 2)
│  │  │  ├─ planning_summary_line.dart, saved_calendar_loading_card.dart
│  │  └─ stock/                     # Composants extraits du Stock (Tier 2)
│  │     ├─ stock_loader.dart, stock_error.dart, empty_movements_state.dart
│  ├─ navigation/                   # Routes / scaffolding
│  ├─ theme/                        # AppColors et theme Material 3
│  └─ domain/                       # Modeles metier
├─ test/                            # Tests Flutter
└─ pubspec.yaml                     # Dependances
```

**Convention** : `screens/` = vue complète, `widgets/` = brique réutilisable, `services/` = couche HTTP, `models/` = structures de données, `theme/` = constantes visuelles.

---

## 4. Flux de données typique

Exemple : *un utilisateur consulte la météo de son exploitation*.

1. **Login** — Flutter envoie `POST /exploitants/login` → backend renvoie le profil utilisateur (et bientôt un JWT, voir Tier 2.9).
2. **Chargement Home** — Flutter appelle `GET /exploitations/exploitant/:id` puis `GET /parcelles/exploitation/:id`.
3. **Consultation météo** — Flutter appelle `GET /meteo/exploitation/:id/latest` et `GET /meteo/exploitation/:id/previsions`.
4. **Côté backend** — `MeteoService` interroge la table `meteo` et `meteo_prevision`. Si les données sont périmées, un cron quotidien rappelle Open-Meteo et insère les nouvelles lignes.
5. **Validation** — chaque payload entrant passe par le `ValidationPipe` global ; toute erreur HTTP est transformée par le `HttpExceptionFilter` en JSON normalisé `{statusCode, message, error, path, timestamp}`.

---

## 5. Conventions techniques

### Backend

- **Validation déclarative** : tous les DTOs critiques sont annotés `@IsEmail`, `@IsNotEmpty`, `@IsNumber`, `@Min`, etc. Le `ValidationPipe` global appliqué dans `main.ts` les fait respecter automatiquement.
- **Format d'erreur unique** : le `HttpExceptionFilter` global garantit que toute erreur (validation, 404, 500…) sort sous forme JSON `{statusCode, message, error, path, timestamp}`.
- **Logger structuré** : chaque service principal instancie `new Logger(ServiceName.name)` et trace les opérations critiques (création, login échoué, etc.).
- **Configuration centralisée** : `@nestjs/config` + Joi valide les variables d'env au démarrage. Toute variable manquante ou invalide fait échouer le boot.
- **SQL helpers mutualisés** : `buildInsertFragments` et `buildUpdateFragments` (`src/common/utils/sql-columns.ts`) factorisent la génération des INSERT/UPDATE par liste de colonnes.

### Frontend

- **Material 3** : palette `AppColors` centralisée, `ThemeData` configuré dans `main.dart`.
- **Découpage en sous-widgets** : depuis le Tier 2, les écrans principaux extraient leurs widgets réutilisables dans `lib/widgets/<feature>/`.
- **Services HTTP isolés** : chaque domaine (auth, parcelle, planning, etc.) a son propre service avec exceptions custom (`AuthApiException`, etc.).
- **Configuration API via dart-define** : `String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:3002')`. Permet de changer l'URL au build sans modifier le code.

---

## 6. Commandes utiles

### Démarrage local

```powershell
# Tout demarrer en une commande (PowerShell)
.\start-agrisense.ps1

# Ou manuellement :
cd agrisense-backend
npm install
npm run start:dev          # Backend en watch sur http://localhost:3002

cd ..\agrisense_mobile_clean
flutter pub get
flutter run -d chrome --web-port 5556 `
  --dart-define=API_BASE_URL=http://localhost:3002
```

### Vérifications qualité

```powershell
# Backend
cd agrisense-backend
npm run typecheck          # Verification TypeScript
npm run build              # Compilation production
npm run format             # Prettier sur src/

# Frontend
cd agrisense_mobile_clean
flutter analyze            # Linter
flutter test               # Tests unitaires
flutter build web --release --dart-define=API_BASE_URL=http://localhost:3002
```

### Base de données

```powershell
# Reinitialiser la base de demo
cd agrisense-backend
node scripts/refresh-test-db.js
node scripts/create-rich-demo-account.js

# Appliquer une migration
$env:PGPASSWORD='01102003'
& 'C:\Program Files\PostgreSQL\18\bin\psql.exe' -h localhost -U postgres -d AgriSense -f migrations/2026-05-16-add-indexes.sql
```

### Compte de démonstration

| Champ | Valeur |
|---|---|
| Email | `demo.riche@agrisense.test` |
| Mot de passe | `Demo1234!` |
| Exploitation | "Ferme Demo Complete AgriSense" (`id_exploitation=13`) |
| Contenu | 4 parcelles, 35 opérations planifiées, 6 réalisées, 3 salariés CNSS, 4 équipements, 8 stocks |

---

## 7. Endpoints REST principaux

> Documentation complète et interactive disponible sur `http://localhost:3002/api-docs`.

| Domaine | Endpoint clé | Méthode |
|---|---|---|
| Auth | `/exploitants/login` | POST |
| Profil | `/exploitants/:id` | GET / PUT |
| Exploitation | `/exploitations/exploitant/:id` | GET |
| Parcelles | `/parcelles/exploitation/:id` | GET |
| Plans | `/plans/parcelle/:id/actif` | GET |
| Plans | `/plans/generer` | POST |
| Opérations | `/operations/exploitation/:id/calendrier-reel` | GET |
| Opérations | `/operations/exploitation/:id/historique` | GET |
| Stocks | `/stocks/intrants/exploitation/:id` | GET |
| Stocks | `/stocks/intrants/achat` | POST |
| Main d'œuvre | `/main-oeuvre/exploitation/:id` | GET |
| Équipements | `/equipements/exploitation/:id` | GET |
| Météo | `/meteo/exploitation/:id/latest` | GET |
| Météo | `/meteo/exploitation/:id/previsions` | GET |
| Dashboard | `/dashboard/exploitation/:id` | GET |

---

## 8. Sécurité — état et limites

- ✅ **Validation entrée** : `class-validator` + `ValidationPipe` sur DTOs critiques.
- ✅ **Mot de passe** : haché avec `scrypt` (`scryptSync` Node) + sel aléatoire (`randomBytes`).
- ✅ **Erreurs propres** : `HttpExceptionFilter` empêche la fuite de stack traces.
- 🟡 **Authentification** : Mini-JWT en cours d'intégration (Tier 2.9) — login renvoie un token, intercepteur Flutter ajoutera `Bearer` aux requêtes.
- 🔴 **CORS** : ouvert (`app.enableCors()`) — acceptable en démo locale, à restreindre en production.
- 🔴 **Swagger** : public — acceptable en démo, à protéger en production.
- 🔴 **Mot de passe DB par défaut** : `01102003` toléré en dev local, à externaliser via `.env` en production.

---

## 9. Axes d'amélioration identifiés

- Migration progressive vers TypeORM entités (au lieu de SQL brut) pour le typage end-to-end
- Décoration `class-validator` des 45 DTOs restants
- État Flutter centralisé avec `Provider` ou `Riverpod` (Tier 2.10 entamé)
- Activation de PostGIS pour la précision géométrique des parcelles (Tier 3)
- Suite de tests automatisés Jest + Flutter (Tier 4)
- CI/CD GitHub Actions léger (Tier 4)
- Refonte des gros écrans Flutter (`planning_screen.dart` 7900 lignes) en machines à états ou Bloc
