# Guide d'installation et de test - AgriSense

Ce document explique comment installer et lancer le projet AgriSense sur le PC du superviseur, avec la base de donnees actuelle fournie sous forme de backup PostgreSQL.

## 1. Contenu a recevoir

Le dossier envoye doit contenir au minimum :

```text
AgriSense_PFE/
  agrisense-backend/
  agrisense_mobile_clean/
  agrisense-base-actuelle-superviseur-20260611.zip
  INSTALLATION_SUPERVISEUR_AGRISENSE.md
```

Les dossiers suivants ne sont pas necessaires dans l'envoi :

```text
node_modules/
dist/
build/
.dart_tool/
.git/
logs/
*.log
.env
```

Le fichier `.env` n'est volontairement pas envoye car il contient les identifiants locaux de la base de donnees. Le superviseur doit creer son propre fichier `.env`.

## 2. Prerequis a installer

Avant de lancer le projet, installer :

- Node.js ;
- PostgreSQL ;
- PostGIS ;
- Flutter SDK ;
- un terminal PowerShell.

Verifier les installations avec :

```powershell
node --version
npm --version
flutter --version
```

Pour PostgreSQL, si `psql`, `createdb` ou `pg_restore` ne sont pas reconnus, utiliser leur chemin complet, par exemple :

```powershell
"C:\Program Files\PostgreSQL\18\bin\pg_restore.exe" --version
```

## 3. Restaurer la base de donnees actuelle

### 3.1. Extraire le backup

Extraire le fichier :

```text
agrisense-base-actuelle-superviseur-20260611.zip
```

Il contient :

```text
agrisense-current-20260611-114923.backup
README_RESTAURATION_BASE_AGRISENSE.txt
```

### 3.2. Creer la base PostgreSQL

Dans PowerShell :

```powershell
createdb -h localhost -U postgres AgriSense
```

Si la base existe deja, cette commande peut afficher une erreur. Dans ce cas, passer directement a la restauration avec `--clean --if-exists`.

### 3.3. Restaurer le backup

Depuis le dossier ou se trouve le fichier `.backup` :

```powershell
pg_restore -h localhost -U postgres -d AgriSense --clean --if-exists --no-owner --no-privileges agrisense-current-20260611-114923.backup
```

Si `pg_restore` n'est pas reconnu :

```powershell
"C:\Program Files\PostgreSQL\18\bin\pg_restore.exe" -h localhost -U postgres -d AgriSense --clean --if-exists --no-owner --no-privileges agrisense-current-20260611-114923.backup
```

### 3.4. Verifier la restauration

```powershell
psql -h localhost -U postgres -d AgriSense -c "\dt"
```

La commande doit afficher les tables du projet, par exemple :

```text
exploitant
exploitation
parcelle
parcelle_culture
operation_agricole
main_oeuvre
stock
recolte
lot_recolte
vente
chatbot
meteo
```

## 4. Configurer le backend

Aller dans le dossier backend :

```powershell
cd agrisense-backend
```

Creer un fichier `.env` a partir de `.env.example`.

Exemple de contenu :

```env
PORT=3002
DB_HOST=localhost
DB_PORT=5432
DB_USERNAME=postgres
DB_PASSWORD=mot_de_passe_postgres_du_superviseur
DB_DATABASE=AgriSense
```

Important :

- `DB_PASSWORD` doit correspondre au mot de passe PostgreSQL du PC du superviseur ;
- `DB_DATABASE` doit etre identique au nom de la base restauree : `AgriSense` ;
- le backend demarre par defaut sur le port `3002`.

## 5. Installer et lancer le backend

Depuis le dossier :

```powershell
cd agrisense-backend
```

Installer les dependances :

```powershell
npm install
```

Compiler le backend :

```powershell
npm run build
```

Lancer le backend :

```powershell
node dist/main.js
```

Si tout fonctionne, le terminal doit afficher un message proche de :

```text
AgriSense API running on http://localhost:3002/api-docs
```

Tester dans le navigateur :

```text
http://localhost:3002/api-docs
```

## 6. Installer et lancer l'application Flutter Web

Ouvrir un deuxieme terminal PowerShell.

Aller dans le dossier de l'application :

```powershell
cd agrisense_mobile_clean
```

Installer les dependances Flutter :

```powershell
flutter pub get
```

Construire la version web :

```powershell
flutter build web --release
```

Lancer le serveur web local :

```powershell
node tools/serve-web.mjs
```

Ouvrir ensuite :

```text
http://localhost:5556
```

Si le serveur est configure en HTTPS, ouvrir :

```text
https://localhost:5556
```

## 7. Ordre de lancement a respecter

Il faut lancer les elements dans cet ordre :

1. PostgreSQL doit etre actif ;
2. la base `AgriSense` doit etre restauree ;
3. le backend doit etre lance sur le port `3002` ;
4. l'application web doit etre lancee sur le port `5556` ;
5. ouvrir l'application dans le navigateur.

## 8. Test rapide apres installation

Verifier :

- l'ouverture de l'application ;
- la connexion avec un compte existant dans la base restauree ;
- l'affichage des exploitations ;
- l'affichage des parcelles ;
- l'acces aux modules : planification, operations, stocks, ventes, main-d'oeuvre, bilan economique, chatbot ;
- la communication avec le backend.

Si l'application s'ouvre mais que les donnees ne chargent pas, le probleme vient generalement du backend ou du fichier `.env`.

## 9. Problemes frequents

### 9.1. `pg_restore` n'est pas reconnu

Utiliser le chemin complet :

```powershell
"C:\Program Files\PostgreSQL\18\bin\pg_restore.exe"
```

Adapter `18` selon la version installee.

### 9.2. Erreur de mot de passe PostgreSQL

Verifier le mot de passe dans :

```text
agrisense-backend/.env
```

La valeur de `DB_PASSWORD` doit etre celle du PostgreSQL local du superviseur.

### 9.3. Le backend ne demarre pas

Verifier :

- que PostgreSQL est lance ;
- que la base `AgriSense` existe ;
- que `.env` existe ;
- que `npm install` a ete execute ;
- que le port `3002` n'est pas deja occupe.

### 9.4. L'application s'ouvre mais ne charge pas les donnees

Verifier que le backend est bien lance :

```text
http://localhost:3002/api-docs
```

Verifier aussi que le serveur web proxy est lance avec :

```powershell
node tools/serve-web.mjs
```

### 9.5. Port deja utilise

Si le port `3002` ou `5556` est deja utilise, fermer l'ancien processus ou changer le port dans la configuration.

## 10. Commandes resumees

### Backend

```powershell
cd agrisense-backend
npm install
npm run build
node dist/main.js
```

### Frontend Flutter Web

```powershell
cd agrisense_mobile_clean
flutter pub get
flutter build web --release
node tools/serve-web.mjs
```

### Restauration base

```powershell
createdb -h localhost -U postgres AgriSense
pg_restore -h localhost -U postgres -d AgriSense --clean --if-exists --no-owner --no-privileges agrisense-current-20260611-114923.backup
```

## 11. Remarque importante

`localhost` designe toujours le PC sur lequel l'application est lancee.

Donc, sur le PC du superviseur :

- `localhost:3002` correspond au backend lance sur son PC ;
- `localhost:5556` correspond a l'application web lancee sur son PC ;
- la base PostgreSQL doit aussi etre presente sur son PC.

Le projet ne fonctionnera pas uniquement en copiant les fichiers si PostgreSQL, la base restauree, le backend et le serveur web ne sont pas lances.
