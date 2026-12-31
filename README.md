# FilahaPilot

Application de gestion d'exploitation agricole, pour le Maroc. Elle réunit les parcelles
sur image satellite, le planning, les opérations, les stocks et la marge de chaque culture.

Travail collectif mené dans le cadre de projets de fin d'études au Département d'Économie
Rurale de l'ENA Meknès, sous l'encadrement du Pr. Hajib EL KASMI. L'application s'appuie sur
cinq projets : ceux d'Abdelghani AIT SAID (promotion 74), de Khaoula BOUKAICI, Nassima
EL HILALI et Dina LAHLALI (promotion 76), et de Mohamed Reda FARD (promotion 77). Taha Negra
(promotion 78) a finalisé le projet et développé l'application.

Le pays se règle dans `frontend/lib/models/country.dart` : la France y est prête, mais fermée à
l'inscription. Le projet a porté les noms AgriSense, AgriPilot puis ENA-AgriPilot :
certains dossiers et la base les gardent.

## Organisation du dépôt

| Dossier ou fichier | Contenu |
|---|---|
| `backend/` | Serveur : API REST NestJS 11, TypeScript, PostgreSQL |
| `frontend/` | Application Flutter (web en priorité, puis mobile) |
| `docs/` | Guides, rapports et archives du projet ([sommaire](./docs/README.md)) |
| `tools/` | Export de la base locale et import vers une base en ligne |
| `start-agrisense.ps1` | Démarre la base, le serveur et l'interface sous Windows |
| `Dockerfile` | Construit l'interface et le serveur pour la mise en ligne |
| `render.yaml` | Réglages d'un déploiement sur Render (serveur seul) |
| `.github/workflows/ci.yml` | Contrôles lancés par GitHub à chaque envoi |

## Fonctions

- **Parcelles** : contour tracé sur image satellite, surface calculée, sol, irrigation et historique des cultures.
- **Planning** : calendrier des travaux proposé selon la culture et la date de départ, pour cinq cultures.
- **Opérations** : travaux prévus et réalisés, avec le coût de la main d'œuvre, du matériel et des intrants.
- **Stocks** : achats, consommations et seuils d'alerte.
- **Main d'œuvre et matériel** : salariés permanents, occasionnels et prestataires ; amortissement et entretien par heure.
- **Récoltes, ventes et marges** : coût de production, marge par parcelle et bilan de campagne en PDF.
- **Météo** : prévisions Open-Meteo.
- **Capteurs** : page d'illustration, avec des valeurs d'exemple. Aucun capteur n'est relié.
- **Assistant** : réponses en français à partir des données de l'exploitation (OpenRouter).

---

## Démarrage rapide (Windows)

### Prérequis

- **PostgreSQL 18** avec PostGIS, accessible sur `localhost:5432`, ou une base en ligne (`DATABASE_URL`)
- **Node.js 22 ou plus**
- **Flutter 3.41** et **Git**, dont Flutter a besoin. Sans PATH, `tools/build-web.ps1` les cherche
  dans `%USERPROFILE%\flutter` et `%USERPROFILE%\Git`
- Une base `AgriSense` créée (`CREATE DATABASE "AgriSense";`)

### Installation

Depuis le dossier du dépôt :

```powershell
# Serveur
cd backend
npm install
Copy-Item .env.example .env   # puis remplir les valeurs
.\scripts\apply-migrations.ps1

# Interface
cd ..\frontend
flutter pub get
```

Le fichier `.env` contient les clés et les mots de passe. Il reste sur l'ordinateur et ne doit
jamais être envoyé sur GitHub.

### Lancement

```powershell
.\start-agrisense.ps1 -BuildFrontend -OpenBrowser
```

| Service | Adresse |
|---|---|
| Application | http://127.0.0.1:5556 |
| Serveur | http://localhost:3002 |
| Documentation de l'API | http://localhost:3002/api-docs |

Pour développer avec rechargement automatique, dans deux terminaux :

```powershell
cd backend
npm run start:dev
```

```powershell
cd frontend
flutter run -d chrome --web-port 5556 --dart-define=API_BASE_URL=http://localhost:3002
```

---

## Protection de l'API

Toutes les routes exigent une connexion, sauf l'accueil (`GET /`), l'inscription, la
connexion et la déconnexion. Chaque compte n'accède qu'à ses propres données : un
identifiant appartenant à un autre compte donne la même réponse 404 qu'un identifiant
inexistant.

**Se connecter**

- `POST /exploitants/login` et l'inscription renvoient un `access_token` valable 7 jours, à
  envoyer dans l'en-tête `Authorization: Bearer <access_token>`.
- Interface Flutter : `lib/services/api_client.dart` ajoute cet en-tête à tous les appels
  de l'API. Un nouveau service doit utiliser `ApiClient()` et non `http.Client()`.
- « Rester connecté » conserve le jeton sur l'appareil. Sinon, il reste en mémoire et un
  cookie de session `HttpOnly` permet de recharger la page jusqu'à la fermeture du
  navigateur (si l'interface et l'API partagent la même adresse).
- Une session refusée répond 401 avec l'en-tête `WWW-Authenticate: Bearer` : l'interface
  revient alors à l'écran de connexion.

**Ajouter une route**

Une route sans règle d'accès est refusée (403), et le test `access-rules.spec.ts` échoue.
Les règles se posent avec les décorateurs de `src/common/auth/access.decorators.ts` :

| Décorateur | Usage |
|---|---|
| `@OwnedParams({ id: "parcelle" })` | Ce que désigne un paramètre du chemin |
| `@RequireOwned("body", "id_parcelle")` | Champ obligatoire qui désigne le propriétaire |
| `@OwnedList("parcelle", "id_parcelle")` | Liste filtrée sur le compte connecté |
| `@SharedData()` | Données communes à tous les comptes connectés |
| `@AdminOnly()` | Refusé à tous : l'application n'a pas de rôle administrateur |
| `@Public()` | Accessible sans connexion |
| `@AllowedInDemo()` | Action permise à un compte de démonstration (`READ_ONLY_ACCOUNTS`) |
| `@Limited({ ... })` | Nombre d'appels permis : connexion, inscription, assistant |

Changer `JWT_SECRET` dans `.env` déconnecte tous les utilisateurs.

---

## Comptes de démonstration

Les fermes, les personnes et les ventes sont fictives. Le serveur doit être lancé.

| Script (`backend/scripts/`) | Contenu | Mot de passe |
|---|---|---|
| `create-demo-account.js` | Deux saisons, 6 parcelles : certaines clôturées avec leur bilan, d'autres en cours. **Pour faire découvrir l'application.** | `DEMO_PASSWORD` dans `.env` |
| `create-linkedin-demo-account.js` | Une saison, 6 parcelles. Pour des captures ou une vidéo. | `DEMO_LINKEDIN_PASSWORD` dans `.env` |

```powershell
cd backend
node scripts/create-demo-account.js --simulation  # vérifie les données, n'écrit rien
node scripts/create-demo-account.js               # crée le compte
node scripts/create-demo-account.js --refaire     # supprime ce compte et le recrée
```

Les dates sont calées sur le jour de création : relancer avec `--refaire` juste avant une
démonstration. Les autres scripts `create-*-demo-account.js` et `seed-*.js` datent des
premières versions et servent aux essais sur une base locale.

---

## Tests

```powershell
# Serveur
cd backend
npm run typecheck
npm test                # tests unitaires, dont les règles d'accès de chaque route
npm run test:e2e        # crée puis supprime un compte dans la base de .env
npm run test:a-a-z      # toute l'application, sur une base vide et temporaire

# Interface
cd ..\frontend
flutter analyze
flutter test
powershell -ExecutionPolicy Bypass -File tools\build-web.ps1   # recompile build\web
```

`test:a-a-z` démarre une base et un serveur temporaires, puis fait parcourir l'application par
ses vrais services, de l'inscription à la suppression du compte. La vraie base n'est jamais
jointe.

`build-web.ps1` compile dans une copie temporaire, car OneDrive peut bloquer
`flutter build web` dans le dossier du projet.

---

## Architecture

```
┌──────────────────────────┐        HTTP/JSON        ┌──────────────────────────┐
│   Application Flutter    │ ──────────────────────► │  Serveur NestJS (3002)   │
│   frontend               │                         │  backend                 │
└──────────────────────────┘                         └────────────┬─────────────┘
                                                                  │
                         ┌──────────────────────┬─────────────────┴──────┐
                         ▼                      ▼                        ▼
              ┌────────────────────┐  ┌──────────────────┐  ┌────────────────────────┐
              │ PostgreSQL         │  │ Open-Meteo       │  │ OpenRouter             │
              │ local ou en ligne  │  │ météo            │  │ facultatifs            │
              └────────────────────┘  └──────────────────┘  └────────────────────────┘
```

| Choix | Raison |
|---|---|
| SQL écrit à la main, sans entités TypeORM | Schéma fixé par les migrations, requêtes lisibles |
| flutter_map avec les images Esri | Pas de clé d'API pour la carte |
| Open-Meteo | Météo gratuite, sans clé |
| Provider | Gestion d'état légère, suffisante ici |

Pour aller plus loin :

- [Architecture technique](./backend/ARCHITECTURE.md)
- [Règles de calcul de la planification](./backend/CALCULS_LOGIQUES.md)
- [Routes utilisées par l'interface](./backend/API_FRONTEND_SIMPLE.md)
- [Installer PostgreSQL sans Docker](./backend/POSTGRES_LOCAL_SANS_DOCKER.md)
- [Mettre l'application en ligne avec Railway](./docs/guides/METTRE_EN_LIGNE_RAILWAY.md)
- [Copier la base locale vers une base en ligne](./docs/guides/DEPLOIEMENT_CLOUD.md)
