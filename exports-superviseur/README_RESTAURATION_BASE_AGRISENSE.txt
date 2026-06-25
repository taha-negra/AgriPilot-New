RESTAURATION DE LA BASE AGRISENSE
=================================

Fichier backup :
agrisense-current-20260611-114923.backup

Contenu :
- schema PostgreSQL complet ;
- donnees actuelles de la base AgriSense ;
- tables, contraintes, fonctions, triggers, index et extension PostGIS inclus dans le dump.

Prerequis sur le PC du superviseur :
- PostgreSQL installe ;
- PostGIS installe/active dans PostgreSQL ;
- pg_restore disponible dans le dossier bin de PostgreSQL.

Etapes conseillees :

1. Creer une base vide :

createdb -h localhost -U postgres AgriSense

2. Restaurer le backup :

pg_restore -h localhost -U postgres -d AgriSense --clean --if-exists --no-owner --no-privileges agrisense-current-20260611-114923.backup

Si pg_restore n'est pas reconnu, utiliser le chemin complet, par exemple :

"C:\Program Files\PostgreSQL\18\bin\pg_restore.exe" -h localhost -U postgres -d AgriSense --clean --if-exists --no-owner --no-privileges agrisense-current-20260611-114923.backup

3. Verifier que les tables sont presentes :

psql -h localhost -U postgres -d AgriSense -c "\dt"

Important :
- Le fichier .env du backend n'est pas inclus.
- Le superviseur doit adapter agrisense-backend/.env avec ses propres identifiants PostgreSQL.
- Si la base AgriSense existe deja chez lui, la commande avec --clean supprimera les objets existants avant restauration.
