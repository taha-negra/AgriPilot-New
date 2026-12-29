# Dossier unique du schema AgriSense pour rapport

Ce fichier regroupe les sources SQL necessaires pour comprendre le modele de donnees reel du projet AgriSense.
Il est concu pour etre donne a un chatbot ou utilise comme base de travail pour la redaction du rapport PFE.

## Mode de lecture

- database.sql est le socle principal du schema.
- Les fichiers migrations/*.sql completent ou corrigent ce socle dans l'ordre chronologique.
- Le schema final doit donc etre interprete comme : database.sql + toutes les migrations ci-dessous.
- Certaines regles de calcul ne sont pas seulement SQL : elles sont implementees dans les services backend NestJS, notamment src/common/costs.ts, src/operation/operation.service.ts, src/analyse-economique/analyse-economique.service.ts, src/recolte/recolte.service.ts et src/vente/vente.service.ts.

## Points importants pour le rapport

- Ne pas affirmer que database.sql contient tout le modele : il ne contient pas certaines evolutions recentes.
- lot_recolte provient de la migration de refonte recolte/stock/vente et est aussi reporte dans database.sql.
- Les ventes contiennent maintenant les charges de vente, les couts unitaires par poste, le cout de revient unitaire et les marges unitaires.
- referentiel_heures_main_oeuvre et imputation_main_oeuvre_permanente proviennent de la migration main-d'oeuvre permanente hybride.
- audit_log existe comme migration separee.
- Le dashboard est implemente comme service d'agregation et non comme table relationnelle dediee identifiable.
- La main-d'oeuvre permanente est traitee comme cout fixe impute, pas comme cout direct d'operation.

## Ordre des sources SQL

1. agrisense-backend/database.sql
2. agrisense-backend/migrations/2026-05-07-meteo-previsions.sql
3. agrisense-backend/migrations/2026-05-12-precedent-cultural.sql
4. agrisense-backend/migrations/2026-05-13-main-oeuvre-phase2.sql
5. agrisense-backend/migrations/2026-05-13-operation-phase1.sql
6. agrisense-backend/migrations/2026-05-13-stock-intrants.sql
7. agrisense-backend/migrations/2026-05-14-planification-refonte.sql
8. agrisense-backend/migrations/2026-05-14-planning-operation-code.sql
9. agrisense-backend/migrations/2026-05-14-stock-refonte-intrants.sql
10. agrisense-backend/migrations/2026-05-15-equipements-materiels.sql
11. agrisense-backend/migrations/2026-05-15-main-oeuvre-permanente-cnss.sql
12. agrisense-backend/migrations/2026-05-15-operation-realisees-couts-intrants.sql
13. agrisense-backend/migrations/2026-05-15-planification-personnalisation.sql
14. agrisense-backend/migrations/2026-05-16-add-indexes.sql
15. agrisense-backend/migrations/2026-05-16-check-constraints.sql
16. agrisense-backend/migrations/2026-05-16-postgis-enable.sql
17. agrisense-backend/migrations/2026-05-16-updated-at-triggers.sql
18. agrisense-backend/migrations/2026-05-17-main-oeuvre-photo.sql
19. agrisense-backend/migrations/2026-05-17-materiel-reference-recalibrage.sql
20. agrisense-backend/migrations/2026-05-19-materiel-reference-normalisee.sql
21. agrisense-backend/migrations/2026-05-19-same-culture-treatment.sql
22. agrisense-backend/migrations/2026-05-20-equipements-occasion.sql
23. agrisense-backend/migrations/2026-05-21-main-oeuvre-categorie.sql
24. agrisense-backend/migrations/2026-05-25-audit-log.sql
25. agrisense-backend/migrations/2026-05-25-check-constraints-business.sql
26. agrisense-backend/migrations/2026-05-25-foreign-keys.sql
27. agrisense-backend/migrations/2026-05-25-indexes-filter.sql
28. agrisense-backend/migrations/2026-05-25-recolte-stock-vente-refonte.sql
29. agrisense-backend/migrations/2026-05-31-charges-vente.sql
30. agrisense-backend/migrations/2026-05-31-stock-non-negative.sql
31. agrisense-backend/migrations/2026-06-06-main-oeuvre-permanente-hybride.sql
32. agrisense-backend/migrations/2026-06-07-cloture-parcelle-culture.sql
33. agrisense-backend/migrations/2026-06-07-vente-couts-unitaires.sql

## 1. Socle initial : database.sql

-- BEGIN SOURCE: agrisense-backend/database.sql
-- =============================================================================
-- AgriSense - Schema PostgreSQL de reference
-- =============================================================================
--
-- Ce fichier reflete l'etat COMPLET du schema apres application de toutes les
-- migrations du dossier `migrations/`. Il est decoupe en deux sections :
--
--   1. Section "BASE"
--      Definitions de tables originelles (CREATE TABLE IF NOT EXISTS).
--      Compatible avec une installation depuis zero : psql -f database.sql.
--
--   2. Section "POST-BASE - migrations consolidees"
--      Tout ce que les migrations du dossier migrations/ ajoutent par-dessus :
--        - Extension PostGIS + colonne geom + trigger de synchronisation
--        - Index sur cles etrangeres et colonnes filtrees
--        - Contraintes CHECK metier (coordonnees GPS, superficie, dates)
--        - Triggers automatiques set_updated_at()
--        - Colonnes ajoutees apres la creation initiale (photo_url, occasion...)
--
-- Workflow recommande pour une installation fraiche :
--   $env:PGPASSWORD = '01102003'
--   psql -h localhost -U postgres -d AgriSense -f database.sql
--   .\scripts\apply-migrations.ps1   # idempotent : peut etre relance
--
-- Le script apply-migrations.ps1 reapplique chaque migration individuellement
-- (utile pour le suivi commit par commit), mais ce fichier suffit pour obtenir
-- la meme structure finale en une seule passe.
-- =============================================================================

-- =============================================================================
-- SECTION 1 - BASE : tables originelles
-- =============================================================================

CREATE TABLE IF NOT EXISTS exploitant (
  id_exploitant SERIAL PRIMARY KEY,
  nom VARCHAR(100) NOT NULL,
  prenom VARCHAR(100) NOT NULL,
  email VARCHAR(150) UNIQUE NOT NULL,
  mot_de_passe VARCHAR(255) NOT NULL,
  telephone VARCHAR(30),
  adresse TEXT
);

CREATE TABLE IF NOT EXISTS exploitation (
  id_exploitation SERIAL PRIMARY KEY,
  id_exploitant INT NOT NULL REFERENCES exploitant(id_exploitant) ON DELETE CASCADE,
  nom_exploitation VARCHAR(150) NOT NULL,
  superficie_exp NUMERIC(10,2),
  longitude NUMERIC(10,6),
  latitude NUMERIC(10,6),
  nombre_parcelle INT
);

CREATE TABLE IF NOT EXISTS parcelle (
  id_parcelle SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  nom_parcelle VARCHAR(150) NOT NULL,
  superficie_parcelle NUMERIC(10,2),
  type_sol VARCHAR(100),
  methode_irrigation VARCHAR(100),
  coordonnees_polygone JSONB
);

CREATE TABLE IF NOT EXISTS culture (
  id_culture SERIAL PRIMARY KEY,
  nom_culture VARCHAR(150) NOT NULL,
  variete VARCHAR(150)
);

CREATE TABLE IF NOT EXISTS itineraire_cultural (
  id_itineraire SERIAL PRIMARY KEY,
  nom_itineraire VARCHAR(150) NOT NULL,
  duree_totale INT
);

CREATE TABLE IF NOT EXISTS parcelle_culture (
  id_parcelle_culture SERIAL PRIMARY KEY,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_culture INT NOT NULL REFERENCES culture(id_culture) ON DELETE CASCADE,
  id_itineraire INT REFERENCES itineraire_cultural(id_itineraire) ON DELETE SET NULL,
  date_debut DATE,
  date_fin DATE,
  precedent_cultural VARCHAR(120),
  mode_traitement_meme_culture VARCHAR(40),
  groupe_traitement_meme_culture VARCHAR(120),
  campagne VARCHAR(120),
  statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
  date_cloture TIMESTAMP,
  cloturee_par VARCHAR(120),
  commentaire_cloture TEXT,
  statut_donnees_cloture VARCHAR(80),
  resultats_a_recalculer BOOLEAN DEFAULT FALSE,
  date_reouverture TIMESTAMP,
  commentaire_reouverture TEXT
);

CREATE TABLE IF NOT EXISTS plan_operatoire (
  id_plan SERIAL PRIMARY KEY,
  id_parcelle_culture INT NOT NULL REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE CASCADE,
  date_demande DATE,
  date_operation DATE,
  etat VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS plan_cultural (
  id_plan SERIAL PRIMARY KEY,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
  culture VARCHAR(150) NOT NULL,
  variete VARCHAR(150),
  type_plan VARCHAR(40) DEFAULT 'itineraire_suggere',
  origine_plan VARCHAR(40) DEFAULT 'genere_par_suggestion',
  date_j0_choisie DATE,
  date_optimale_suggeree DATE,
  j0_dans_fenetre_optimale BOOLEAN,
  situation_culture VARCHAR(40),
  zone_agronomique_estimee VARCHAR(80),
  sous_type_courge VARCHAR(80),
  campagne VARCHAR(120),
  message_validation TEXT,
  note_localisation TEXT,
  actif BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS operation_planifiee (
  id_operation_planifiee SERIAL PRIMARY KEY,
  id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
  culture VARCHAR(150) NOT NULL,
  variete VARCHAR(150),
  categorie_operation VARCHAR(100) NOT NULL,
  nom_operation VARCHAR(180) NOT NULL,
  operation_code VARCHAR(150) NOT NULL,
  source_operation VARCHAR(40) DEFAULT 'suggeree_modele',
  type_declenchement VARCHAR(40),
  stade_associe VARCHAR(160),
  offset_jours_debut INT,
  offset_jours_cible INT,
  offset_jours_fin INT,
  date_debut_calculee DATE NOT NULL,
  date_cible_calculee DATE NOT NULL,
  date_fin_calculee DATE NOT NULL,
  date_cible_suggeree DATE,
  fenetre_recommandee_debut DATE,
  fenetre_recommandee_fin DATE,
  date_planifiee_utilisateur DATE,
  fenetre_planifiee_debut DATE,
  fenetre_planifiee_fin DATE,
  est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  statut_temporel_dynamique VARCHAR(80),
  objectif TEXT,
  instruction_courte TEXT,
  instruction_detaillee TEXT,
  signes_a_verifier JSONB,
  avertissement_eventuel TEXT,
  note_utilisateur TEXT,
  importance VARCHAR(40),
  multi_jours_possible BOOLEAN DEFAULT FALSE,
  actif_dans_plan BOOLEAN DEFAULT TRUE,
  visible_accueil BOOLEAN DEFAULT TRUE,
  ordre_affichage INT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS stade_planifie (
  id_stade_planifie SERIAL PRIMARY KEY,
  id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
  culture VARCHAR(150) NOT NULL,
  nom_stade VARCHAR(180) NOT NULL,
  date_debut_estimee DATE NOT NULL,
  date_fin_estimee DATE NOT NULL,
  description_simple TEXT,
  ordre_affichage INT DEFAULT 0,
  importance_informative VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS operation_agricole (
  id_operation SERIAL PRIMARY KEY,
  id_plan INT REFERENCES plan_operatoire(id_plan) ON DELETE SET NULL,
  id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  type_operation VARCHAR(100),
  operation_code VARCHAR(120),
  date_operation DATE,
  date_fin_reelle DATE,
  duree_operation INT,
  origine_operation VARCHAR(40) DEFAULT 'planification',
  categorie_operation VARCHAR(80),
  type_detaille VARCHAR(120),
  duree_heures NUMERIC(8,2),
  multi_jours BOOLEAN DEFAULT FALSE,
  nombre_jours INT,
  surface_concernee NUMERIC(12,3),
  remarques TEXT,
  details_techniques JSONB,
  cout_main_oeuvre NUMERIC(12,2) DEFAULT 0,
  cout_main_oeuvre_permanente NUMERIC(12,2) DEFAULT 0,
  cout_main_oeuvre_occasionnelle NUMERIC(12,2) DEFAULT 0,
  cout_equipement NUMERIC(12,2) DEFAULT 0,
  cout_intrants NUMERIC(12,2) DEFAULT 0,
  cout_autres NUMERIC(12,2) DEFAULT 0,
  cout_total_operation NUMERIC(14,2) DEFAULT 0,
  cout_operation NUMERIC(10,2) DEFAULT 0
);

CREATE TABLE IF NOT EXISTS main_oeuvre (
  cin VARCHAR(30) PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  nom_mo VARCHAR(150),
  type_mo VARCHAR(100),
  poste VARCHAR(100),
  cout NUMERIC(10,2),
  id_main_oeuvre SERIAL UNIQUE,
  type_main_oeuvre VARCHAR(40) DEFAULT 'permanent',
  categorie_main_oeuvre VARCHAR(80),
  nom VARCHAR(120),
  prenom VARCHAR(120),
  telephone VARCHAR(40),
  fonction VARCHAR(160),
  fonction_autre VARCHAR(160),
  poste_ou_role VARCHAR(160),
  date_debut DATE,
  date_entree DATE,
  salaire_mensuel NUMERIC(12,2),
  salaire_mensuel_mad NUMERIC(12,2),
  cotisations_sociales_mensuelles_mad NUMERIC(12,2) DEFAULT 0,
  heures_mensuelles_reference NUMERIC(8,2),
  cout_horaire_direct NUMERIC(12,2),
  cout_horaire_calcule NUMERIC(12,2),
  mode_calcul_cout_horaire VARCHAR(40) DEFAULT 'automatique',
  cout_horaire_calcule_mad_h NUMERIC(12,2),
  cout_horaire_personnalise_mad_h NUMERIC(12,2),
  cout_horaire_retenu_mad_h NUMERIC(12,2),
  declare_cnss BOOLEAN,
  numero_cnss VARCHAR(80),
  date_affiliation_cnss DATE,
  mode_remuneration_defaut VARCHAR(60),
  tarif_defaut NUMERIC(12,2),
  tache_habituelle VARCHAR(160),
  actif BOOLEAN DEFAULT TRUE,
  remarque TEXT,
  photo_url TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS operation_main_oeuvre (
  id_operation_main_oeuvre SERIAL PRIMARY KEY,
  id_operation INT NOT NULL REFERENCES operation_agricole(id_operation) ON DELETE CASCADE,
  cin VARCHAR(30) REFERENCES main_oeuvre(cin) ON DELETE SET NULL,
  id_main_oeuvre INT,
  type_intervenant_snapshot VARCHAR(40),
  nom_snapshot VARCHAR(180),
  tache VARCHAR(120),
  mode_remuneration VARCHAR(60),
  tarif_snapshot NUMERIC(12,2),
  duree_heures_imputee NUMERIC(8,2),
  nombre_jours_imputes NUMERIC(8,2),
  nombre_ouvriers NUMERIC(8,2),
  quantite_facturee NUMERIC(12,3),
  cout_total NUMERIC(12,2) DEFAULT 0,
  remarque TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS fournisseur (
  id_fournisseur SERIAL PRIMARY KEY,
  id_exploitant INT NOT NULL REFERENCES exploitant(id_exploitant) ON DELETE CASCADE,
  nom_fournisseur VARCHAR(150),
  type_fournisseur VARCHAR(100),
  contact VARCHAR(100),
  adresse TEXT
);

CREATE TABLE IF NOT EXISTS materiel_reference (
  id_materiel_reference SERIAL PRIMARY KEY,
  nom VARCHAR(180) UNIQUE NOT NULL,
  famille VARCHAR(120) NOT NULL,
  type_materiel VARCHAR(60),
  puissance_reference_ch VARCHAR(80),
  est_motorise BOOLEAN DEFAULT FALSE,
  consomme_carburant_directement BOOLEAN DEFAULT FALSE,
  type_energie_possible VARCHAR(40),
  duree_vie_defaut_ans NUMERIC(8,2) DEFAULT 10,
  heures_annuelles_suggerees NUMERIC(10,2) DEFAULT 150,
  taux_valeur_residuelle_defaut NUMERIC(8,4) DEFAULT 0.1,
  consommation_reference_l_h NUMERIC(10,3),
  consommation_reference_libelle VARCHAR(120),
  taux_amortissement_reference_pct NUMERIC(8,2),
  taux_reparation_reference_pct NUMERIC(8,2),
  categories_operations_compatibles TEXT,
  actif BOOLEAN DEFAULT TRUE,
  ordre_affichage INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS equipement_materiel (
  id_em SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_fournisseur INT REFERENCES fournisseur(id_fournisseur) ON DELETE SET NULL,
  id_materiel_reference INT REFERENCES materiel_reference(id_materiel_reference),
  nom_interne VARCHAR(180),
  marque VARCHAR(100),
  modele VARCHAR(100),
  etat_acquisition VARCHAR(40),
  annee_acquisition INT,
  annee_fabrication INT,
  heures_utilisation_avant_achat NUMERIC(12,2),
  majoration_reparation_occasion_pct NUMERIC(8,2),
  cout_remise_etat_initiale_mad NUMERIC(14,2) DEFAULT 0,
  etat_actuel VARCHAR(40),
  actif BOOLEAN DEFAULT TRUE,
  type_em VARCHAR(100),
  date_acquisition DATE,
  cout_utilisation NUMERIC(10,2),
  etat VARCHAR(100),
  prix_achat_mad NUMERIC(14,2) DEFAULT 0,
  cout_annuel_entretien_mad NUMERIC(14,2) DEFAULT 0,
  duree_vie_retenue_ans NUMERIC(8,2),
  heures_annuelles_retenues NUMERIC(10,2),
  taux_valeur_residuelle_applique NUMERIC(8,4),
  valeur_residuelle_estimee_mad NUMERIC(14,2),
  type_carburant VARCHAR(40),
  puissance_ch NUMERIC(10,2),
  consommation_moyenne_l_h NUMERIC(10,3),
  amortissement_annuel_mad NUMERIC(14,2),
  amortissement_horaire_mad_h NUMERIC(14,4),
  entretien_horaire_mad_h NUMERIC(14,4),
  cout_horaire_hors_carburant_mad_h NUMERIC(14,4),
  remarque TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS operation_equipement (
  id_operation_equipement SERIAL PRIMARY KEY,
  id_operation INT NOT NULL REFERENCES operation_agricole(id_operation) ON DELETE CASCADE,
  id_em INT REFERENCES equipement_materiel(id_em) ON DELETE SET NULL,
  type_usage VARCHAR(20) DEFAULT 'permanent',
  id_equipement_permanent INT,
  id_materiel_reference INT,
  nom_materiel_snapshot VARCHAR(180),
  duree_utilisation_heures NUMERIC(10,2),
  amortissement_horaire_snapshot NUMERIC(14,4),
  entretien_horaire_snapshot NUMERIC(14,4),
  cout_hors_carburant NUMERIC(14,2),
  mode_facturation VARCHAR(30),
  tarif_unitaire_mad NUMERIC(14,2),
  quantite_facturee NUMERIC(14,3),
  cout_location_mad NUMERIC(14,2),
  operateur_inclus BOOLEAN,
  carburant_inclus_location BOOLEAN,
  quantite_carburant_mode VARCHAR(30),
  quantite_carburant_l NUMERIC(14,3),
  consommation_l_h_utilisee NUMERIC(10,3),
  origine_carburant VARCHAR(30),
  categorie_origine_hors_stock VARCHAR(40),
  mode_valorisation_hors_stock VARCHAR(30),
  prix_litre_hors_stock_mad NUMERIC(14,3),
  cout_total_carburant_hors_stock_mad NUMERIC(14,2),
  id_article_stock_carburant INT,
  prix_pondere_stock_snapshot_mad_l NUMERIC(14,3),
  cout_carburant_mad NUMERIC(14,2),
  cout_total_equipement_mad NUMERIC(14,2),
  cout_equipement_par_ha_mad NUMERIC(14,2),
  niveau_precision_cout VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS stock (
  id_stock SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  type_stock_intrant VARCHAR(100),
  quantite_stock NUMERIC(10,2),
  mouvement_stock VARCHAR(100),
  seuil_alerte NUMERIC(10,2),
  unite VARCHAR(20),
  lot VARCHAR(80),
  date_expiration DATE,
  conditionnement VARCHAR(120)
);

CREATE TABLE IF NOT EXISTS fertilisant_reference (
  id_fertilisant_reference SERIAL PRIMARY KEY,
  nom_normalise VARCHAR(160) UNIQUE NOT NULL,
  nom_affiche VARCHAR(160) NOT NULL,
  groupe_affichage VARCHAR(120) NOT NULL,
  ordre_affichage INTEGER DEFAULT 0,
  n_pct NUMERIC(8,3),
  p2o5_pct NUMERIC(8,3),
  k2o_pct NUMERIC(8,3),
  s_pct NUMERIC(8,3),
  so3_pct NUMERIC(8,3),
  b2o3_pct NUMERIC(8,3),
  zn_pct NUMERIC(8,3),
  composition_affichable TEXT,
  aliases TEXT,
  actif BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS semence (
  id_semence SERIAL PRIMARY KEY,
  id_stock INT REFERENCES stock(id_stock) ON DELETE SET NULL,
  nom_semence VARCHAR(150),
  type_semence VARCHAR(100),
  prix_unitaire NUMERIC(10,2),
  variete VARCHAR(120),
  culture_associee VARCHAR(120),
  unite VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS fertilisant (
  id_fertilisant SERIAL PRIMARY KEY,
  id_stock INT REFERENCES stock(id_stock) ON DELETE SET NULL,
  id_fertilisant_reference INT REFERENCES fertilisant_reference(id_fertilisant_reference) ON DELETE SET NULL,
  nom_fertilisant VARCHAR(150),
  type_fertilisant VARCHAR(100),
  prix_unitaire NUMERIC(10,2),
  composition VARCHAR(160),
  marque VARCHAR(120),
  unite VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS produit_phytosanitaire (
  id_produit_phyto SERIAL PRIMARY KEY,
  id_stock INT REFERENCES stock(id_stock) ON DELETE SET NULL,
  nom_produit VARCHAR(150),
  type_produit VARCHAR(100),
  dose_conseillee NUMERIC(10,2),
  prix_unitaire NUMERIC(10,2),
  matiere_active VARCHAR(160),
  marque VARCHAR(120),
  unite VARCHAR(20),
  forme_produit VARCHAR(60)
);

CREATE TABLE IF NOT EXISTS carburant_stock (
  id_carburant SERIAL PRIMARY KEY,
  id_stock INT REFERENCES stock(id_stock) ON DELETE SET NULL,
  type_carburant VARCHAR(60) NOT NULL,
  prix_unitaire NUMERIC(10,3),
  unite VARCHAR(20) DEFAULT 'L',
  marque VARCHAR(120)
);

CREATE TABLE IF NOT EXISTS autre_article_stock (
  id_article_autre SERIAL PRIMARY KEY,
  id_stock INT REFERENCES stock(id_stock) ON DELETE SET NULL,
  nom_article VARCHAR(160) NOT NULL,
  sous_type VARCHAR(100),
  prix_unitaire NUMERIC(10,3),
  unite VARCHAR(20),
  marque VARCHAR(120)
);

CREATE TABLE IF NOT EXISTS operation_intrant (
  id_operation_intrant SERIAL PRIMARY KEY,
  id_operation INT NOT NULL REFERENCES operation_agricole(id_operation) ON DELETE CASCADE,
  type_intrant VARCHAR(50) NOT NULL,
  id_semence INT REFERENCES semence(id_semence) ON DELETE SET NULL,
  id_fertilisant INT REFERENCES fertilisant(id_fertilisant) ON DELETE SET NULL,
  id_produit_phyto INT REFERENCES produit_phytosanitaire(id_produit_phyto) ON DELETE SET NULL,
  id_carburant INT REFERENCES carburant_stock(id_carburant) ON DELETE SET NULL,
  id_article_autre INT REFERENCES autre_article_stock(id_article_autre) ON DELETE SET NULL,
  quantite_utilisee NUMERIC(10,2),
  nom_intrant_snapshot VARCHAR(180),
  unite VARCHAR(20),
  prix_unitaire_pondere_snapshot NUMERIC(14,3),
  cout_total NUMERIC(14,2) DEFAULT 0,
  dose_par_ha_calculee NUMERIC(14,3),
  unite_dose VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS mouvement_stock_intrant (
  id_mouvement SERIAL PRIMARY KEY,
  id_exploitation INTEGER NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
  type_intrant VARCHAR(40) NOT NULL,
  id_semence INTEGER REFERENCES semence(id_semence) ON DELETE SET NULL,
  id_fertilisant INTEGER REFERENCES fertilisant(id_fertilisant) ON DELETE SET NULL,
  id_produit_phyto INTEGER REFERENCES produit_phytosanitaire(id_produit_phyto) ON DELETE SET NULL,
  id_carburant INTEGER REFERENCES carburant_stock(id_carburant) ON DELETE SET NULL,
  id_article_autre INTEGER REFERENCES autre_article_stock(id_article_autre) ON DELETE SET NULL,
  nom_intrant VARCHAR(160) NOT NULL,
  type_mouvement VARCHAR(40) NOT NULL,
  date_mouvement DATE NOT NULL,
  quantite NUMERIC(14,3) NOT NULL,
  unite VARCHAR(20),
  prix_unitaire NUMERIC(14,3),
  fournisseur VARCHAR(160),
  source_module VARCHAR(60),
  reference_type VARCHAR(60),
  reference_id INTEGER,
  note TEXT,
  lot VARCHAR(80),
  date_expiration DATE,
  conditionnement VARCHAR(120),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_lookup
  ON mouvement_stock_intrant (id_exploitation, type_intrant, id_stock);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_reference
  ON mouvement_stock_intrant (reference_type, reference_id);

CREATE TABLE IF NOT EXISTS recolte (
  id_recolte SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
  id_operation INT REFERENCES operation_agricole(id_operation) ON DELETE SET NULL,
  culture_snapshot VARCHAR(150) NOT NULL,
  variete_snapshot VARCHAR(150),
  quantite_recoltee NUMERIC(12,3) NOT NULL,
  unite_recolte VARCHAR(40) NOT NULL,
  mode_recolte VARCHAR(40),
  qualite VARCHAR(40),
  date_recolte DATE NOT NULL DEFAULT CURRENT_DATE,
  remarque TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_recolte_quantite_positive CHECK (quantite_recoltee > 0)
);

CREATE TABLE IF NOT EXISTS lot_recolte (
  id_lot_recolte SERIAL PRIMARY KEY,
  id_recolte INT NOT NULL REFERENCES recolte(id_recolte) ON DELETE CASCADE,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  numero_lot VARCHAR(30) NOT NULL UNIQUE,
  culture_snapshot VARCHAR(150) NOT NULL,
  variete_snapshot VARCHAR(150),
  quantite_initiale NUMERIC(12,3) NOT NULL,
  quantite_restante NUMERIC(12,3) NOT NULL,
  unite VARCHAR(40) NOT NULL,
  qualite VARCHAR(40),
  statut VARCHAR(20) DEFAULT 'disponible',
  emplacement_stockage VARCHAR(150),
  remarque TEXT,
  date_recolte DATE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_lot_recolte_quantite_positive CHECK (quantite_initiale > 0),
  CONSTRAINT chk_lot_recolte_restante_positive CHECK (quantite_restante >= 0),
  CONSTRAINT chk_lot_recolte_restante_inf_ou_egale_initiale CHECK (quantite_restante <= quantite_initiale)
);

CREATE TABLE IF NOT EXISTS production (
  id_produit SERIAL PRIMARY KEY,
  id_parcelle_culture INT NOT NULL REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE CASCADE,
  quantite_produite NUMERIC(10,2),
  cout_production NUMERIC(10,2),
  rendement_hectare NUMERIC(10,2)
);

CREATE TABLE IF NOT EXISTS client (
  id_client SERIAL PRIMARY KEY,
  id_exploitant INT NOT NULL REFERENCES exploitant(id_exploitant) ON DELETE CASCADE,
  nom_client VARCHAR(150),
  type_client VARCHAR(100),
  contact VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS vente (
  id_vente SERIAL PRIMARY KEY,
  id_produit INT REFERENCES production(id_produit) ON DELETE CASCADE,
  id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
  id_lot_recolte INT REFERENCES lot_recolte(id_lot_recolte) ON DELETE SET NULL,
  id_recolte INT REFERENCES recolte(id_recolte) ON DELETE SET NULL,
  id_client INT REFERENCES client(id_client) ON DELETE SET NULL,
  culture_snapshot VARCHAR(150),
  variete_snapshot VARCHAR(150),
  produit_vendu_snapshot VARCHAR(150),
  date_vente DATE,
  quantite_vendue NUMERIC(10,2),
  unite_quantite VARCHAR(40),
  unite_autre_libelle VARCHAR(80),
  montant_total_recu_mad NUMERIC(14,2),
  prix_unitaire_calcule_mad NUMERIC(14,4),
  prix_unitaire NUMERIC(10,2),
  cout_transport NUMERIC(14,2) DEFAULT 0,
  cout_emballage NUMERIC(14,2) DEFAULT 0,
  cout_commission NUMERIC(14,2) DEFAULT 0,
  cout_manutention NUMERIC(14,2) DEFAULT 0,
  autres_charges_vente NUMERIC(14,2) DEFAULT 0,
  total_charges_vente NUMERIC(14,2) DEFAULT 0,
  cout_transport_unitaire_mad NUMERIC(14,4),
  cout_emballage_unitaire_mad NUMERIC(14,4),
  cout_commission_unitaire_mad NUMERIC(14,4),
  cout_manutention_unitaire_mad NUMERIC(14,4),
  autres_charges_vente_unitaire_mad NUMERIC(14,4),
  total_charges_vente_unitaire_mad NUMERIC(14,4),
  cout_revient_unitaire_mad NUMERIC(14,4),
  cout_total_unitaire_mad NUMERIC(14,4),
  marge_brute_unitaire_mad NUMERIC(14,4),
  marge_nette_unitaire_mad NUMERIC(14,4),
  montant_net_recu_mad NUMERIC(14,2),
  acheteur VARCHAR(180),
  canal_vente VARCHAR(80),
  canal_vente_autre VARCHAR(120),
  remarque TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS analyse_economique (
  id_analyse_eco SERIAL PRIMARY KEY,
  id_produit INT REFERENCES production(id_produit) ON DELETE SET NULL,
  id_vente INT REFERENCES vente(id_vente) ON DELETE SET NULL,
  chiffre_affaires NUMERIC(10,2),
  charges NUMERIC(10,2),
  charges_vente NUMERIC(14,2) DEFAULT 0,
  marges NUMERIC(10,2)
);

CREATE TABLE IF NOT EXISTS meteo (
  id_meteo SERIAL PRIMARY KEY,
  id_exploitation INT REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  latitude NUMERIC(10,6),
  longitude NUMERIC(10,6),
  date_mesure TIMESTAMP,
  temperature NUMERIC(10,2),
  humidite NUMERIC(10,2),
  precipitation NUMERIC(10,2),
  pluie NUMERIC(10,2),
  vitesse_vent NUMERIC(10,2),
  direction_vent NUMERIC(10,2),
  code_meteo INT,
  source VARCHAR(100),
  payload JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS meteo_prevision (
  id_prevision SERIAL PRIMARY KEY,
  id_exploitation INT REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  latitude NUMERIC(10,6),
  longitude NUMERIC(10,6),
  date_prevision TIMESTAMP NOT NULL,
  temperature NUMERIC(10,2),
  humidite NUMERIC(10,2),
  probabilite_precipitation NUMERIC(10,2),
  precipitation NUMERIC(10,2),
  pluie NUMERIC(10,2),
  vitesse_vent NUMERIC(10,2),
  rafales_vent NUMERIC(10,2),
  code_meteo INT,
  source VARCHAR(100),
  payload JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (id_exploitation, date_prevision)
);

CREATE TABLE IF NOT EXISTS capteur (
  id_capteur SERIAL PRIMARY KEY,
  id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  type_capteur VARCHAR(100),
  localisation TEXT
);

CREATE TABLE IF NOT EXISTS mesure (
  id_mesure SERIAL PRIMARY KEY,
  id_capteur INT NOT NULL REFERENCES capteur(id_capteur) ON DELETE CASCADE,
  date_mesure TIMESTAMP,
  valeur_mesure NUMERIC(10,2)
);

CREATE TABLE IF NOT EXISTS chatbot (
  id_interaction SERIAL PRIMARY KEY,
  id_exploitant INT NOT NULL REFERENCES exploitant(id_exploitant) ON DELETE CASCADE,
  date_interaction TIMESTAMP,
  question_utilisateur TEXT,
  reponse_chatbot TEXT,
  historique_interaction TEXT
);

-- =============================================================================
-- SECTION 2 - POST-BASE : migrations consolidees
-- =============================================================================
-- Tout ce qui suit est idempotent (IF NOT EXISTS / DROP IF EXISTS) et peut
-- etre rejoue sans risque.

-- -----------------------------------------------------------------------------
-- 2.1  Colonnes ajoutees apres la creation initiale des tables
--      (extraites de 2026-05-17, 2026-05-19, 2026-05-20)
-- -----------------------------------------------------------------------------

ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS photo_url TEXT;
COMMENT ON COLUMN main_oeuvre.photo_url IS
  'URL ou data URL base64 de la photo de l''ouvrier. Optionnel.';

ALTER TABLE parcelle_culture
  ADD COLUMN IF NOT EXISTS mode_traitement_meme_culture VARCHAR(40),
  ADD COLUMN IF NOT EXISTS groupe_traitement_meme_culture VARCHAR(120);

ALTER TABLE materiel_reference
  ADD COLUMN IF NOT EXISTS type_materiel VARCHAR(60),
  ADD COLUMN IF NOT EXISTS puissance_reference_ch VARCHAR(80),
  ADD COLUMN IF NOT EXISTS consommation_reference_libelle VARCHAR(120),
  ADD COLUMN IF NOT EXISTS taux_amortissement_reference_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS taux_reparation_reference_pct NUMERIC(8,2);

ALTER TABLE equipement_materiel
  ADD COLUMN IF NOT EXISTS heures_utilisation_avant_achat NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS majoration_reparation_occasion_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS cout_remise_etat_initiale_mad NUMERIC(14,2) DEFAULT 0;

-- -----------------------------------------------------------------------------
-- 2.2  Extension PostGIS et colonne geographique sur parcelle
--      (extrait de 2026-05-16-postgis-enable.sql)
-- -----------------------------------------------------------------------------

CREATE EXTENSION IF NOT EXISTS postgis;

ALTER TABLE parcelle
  ADD COLUMN IF NOT EXISTS geom GEOGRAPHY(POLYGON, 4326);

CREATE INDEX IF NOT EXISTS idx_parcelle_geom ON parcelle USING GIST (geom);

CREATE OR REPLACE FUNCTION parcelle_sync_geom()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.coordonnees_polygone IS NULL THEN
    NEW.geom := NULL;
    RETURN NEW;
  END IF;
  BEGIN
    NEW.geom := ST_SetSRID(
      ST_GeomFromGeoJSON(NEW.coordonnees_polygone::text),
      4326
    )::geography;
  EXCEPTION WHEN OTHERS THEN
    NEW.geom := NULL;
  END;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_parcelle_sync_geom ON parcelle;
CREATE TRIGGER trg_parcelle_sync_geom
  BEFORE INSERT OR UPDATE OF coordonnees_polygone ON parcelle
  FOR EACH ROW EXECUTE FUNCTION parcelle_sync_geom();

-- -----------------------------------------------------------------------------
-- 2.3  Index sur les cles etrangeres et colonnes filtrees
--      (extrait de 2026-05-16-add-indexes.sql)
-- -----------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_exploitation_exploitant ON exploitation(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_parcelle_exploitation ON parcelle(id_exploitation);

CREATE INDEX IF NOT EXISTS idx_parcelle_culture_parcelle ON parcelle_culture(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_culture ON parcelle_culture(id_culture);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_itineraire ON parcelle_culture(id_itineraire);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_statut_campagne ON parcelle_culture(statut_campagne);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_cloture ON parcelle_culture(id_parcelle, statut_campagne, date_cloture);

CREATE INDEX IF NOT EXISTS idx_plan_operatoire_parcelle_culture ON plan_operatoire(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle ON plan_cultural(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle_culture ON plan_cultural(id_parcelle_culture);

CREATE INDEX IF NOT EXISTS idx_operation_planifiee_plan ON operation_planifiee(id_plan);
CREATE INDEX IF NOT EXISTS idx_stade_planifie_plan ON stade_planifie(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_plan ON operation_agricole(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_parcelle ON operation_agricole(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_date ON operation_agricole(date_operation);

CREATE INDEX IF NOT EXISTS idx_main_oeuvre_exploitation ON main_oeuvre(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_operation ON operation_main_oeuvre(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_cin ON operation_main_oeuvre(cin);
CREATE INDEX IF NOT EXISTS idx_fournisseur_exploitant ON fournisseur(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_exploitation ON equipement_materiel(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_fournisseur ON equipement_materiel(id_fournisseur);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_reference ON equipement_materiel(id_materiel_reference);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_operation ON operation_equipement(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_em ON operation_equipement(id_em);

CREATE INDEX IF NOT EXISTS idx_stock_exploitation ON stock(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_semence_stock ON semence(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_stock ON fertilisant(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_reference ON fertilisant(id_fertilisant_reference);
CREATE INDEX IF NOT EXISTS idx_produit_phyto_stock ON produit_phytosanitaire(id_stock);
CREATE INDEX IF NOT EXISTS idx_carburant_stock_ref ON carburant_stock(id_stock);
CREATE INDEX IF NOT EXISTS idx_autre_article_stock_ref ON autre_article_stock(id_stock);

CREATE INDEX IF NOT EXISTS idx_operation_intrant_operation ON operation_intrant(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_semence ON operation_intrant(id_semence);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_fertilisant ON operation_intrant(id_fertilisant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_phyto ON operation_intrant(id_produit_phyto);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_carburant ON operation_intrant(id_carburant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_autre ON operation_intrant(id_article_autre);

CREATE INDEX IF NOT EXISTS idx_recolte_parcelle ON recolte(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_recolte_exploitation ON recolte(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_recolte_date ON recolte(date_recolte);
CREATE INDEX IF NOT EXISTS idx_lot_recolte_parcelle ON lot_recolte(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_lot_recolte_statut ON lot_recolte(statut);
CREATE INDEX IF NOT EXISTS idx_lot_recolte_exploitation ON lot_recolte(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_production_parcelle_culture ON production(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_client_exploitant ON client(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_vente_produit ON vente(id_produit);
CREATE INDEX IF NOT EXISTS idx_vente_client ON vente(id_client);
CREATE INDEX IF NOT EXISTS idx_vente_parcelle ON vente(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_vente_parcelle_culture ON vente(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_vente_lot_recolte ON vente(id_lot_recolte);
CREATE INDEX IF NOT EXISTS idx_vente_recolte ON vente(id_recolte);
CREATE INDEX IF NOT EXISTS idx_vente_charges ON vente(id_lot_recolte, total_charges_vente);
CREATE INDEX IF NOT EXISTS idx_vente_couts_unitaires ON vente(id_lot_recolte, cout_revient_unitaire_mad, marge_nette_unitaire_mad);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_produit ON analyse_economique(id_produit);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_vente ON analyse_economique(id_vente);

CREATE INDEX IF NOT EXISTS idx_meteo_exploitation ON meteo(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_meteo_created_at ON meteo(created_at);
CREATE INDEX IF NOT EXISTS idx_capteur_parcelle ON capteur(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_mesure_capteur ON mesure(id_capteur);
CREATE INDEX IF NOT EXISTS idx_chatbot_exploitant ON chatbot(id_exploitant);

-- -----------------------------------------------------------------------------
-- 2.4  Contraintes CHECK metier
--      (extrait de 2026-05-16-check-constraints.sql)
-- -----------------------------------------------------------------------------

ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_lat;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_lat
  CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90));

ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_long;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_long
  CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180));

ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_surface_positive;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_surface_positive
  CHECK (superficie_exp IS NULL OR superficie_exp > 0);

ALTER TABLE parcelle
  DROP CONSTRAINT IF EXISTS chk_parcelle_surface_positive;
ALTER TABLE parcelle
  ADD CONSTRAINT chk_parcelle_surface_positive
  CHECK (superficie_parcelle IS NULL OR superficie_parcelle > 0);

ALTER TABLE operation_planifiee
  DROP CONSTRAINT IF EXISTS chk_op_planifiee_dates;
ALTER TABLE operation_planifiee
  ADD CONSTRAINT chk_op_planifiee_dates
  CHECK (
    date_debut_calculee IS NULL
    OR date_fin_calculee IS NULL
    OR date_debut_calculee <= date_fin_calculee
  );

-- -----------------------------------------------------------------------------
-- 2.5  Triggers automatiques updated_at
--      (extrait de 2026-05-16-updated-at-triggers.sql)
-- -----------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at := CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DO $$
DECLARE
  target_tables text[] := ARRAY[
    'equipement_materiel',
    'fertilisant_reference',
    'main_oeuvre',
    'materiel_reference',
    'operation_equipement',
    'operation_planifiee',
    'plan_cultural',
    'stade_planifie'
  ];
  t text;
BEGIN
  FOREACH t IN ARRAY target_tables LOOP
    -- Verifie que la table possede bien une colonne updated_at avant d'attacher
    -- le trigger : evite d'echouer si une table a evolue.
    IF EXISTS (
      SELECT 1 FROM information_schema.columns
      WHERE table_name = t AND column_name = 'updated_at'
    ) THEN
      EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I;', t, t);
      EXECUTE format(
        'CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at();',
        t, t
      );
    END IF;
  END LOOP;
END $$;

-- END SOURCE: agrisense-backend/database.sql

## 2. Migration : 2026-05-07-meteo-previsions.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-07-meteo-previsions.sql
ALTER TABLE meteo
  ADD COLUMN IF NOT EXISTS pluie NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS direction_vent NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS code_meteo INT,
  ADD COLUMN IF NOT EXISTS payload JSONB;

CREATE TABLE IF NOT EXISTS meteo_prevision (
  id_prevision SERIAL PRIMARY KEY,
  id_exploitation INT REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  latitude NUMERIC(10,6),
  longitude NUMERIC(10,6),
  date_prevision TIMESTAMP NOT NULL,
  temperature NUMERIC(10,2),
  humidite NUMERIC(10,2),
  probabilite_precipitation NUMERIC(10,2),
  precipitation NUMERIC(10,2),
  pluie NUMERIC(10,2),
  vitesse_vent NUMERIC(10,2),
  rafales_vent NUMERIC(10,2),
  code_meteo INT,
  source VARCHAR(100),
  payload JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (id_exploitation, date_prevision)
);

-- END SOURCE: agrisense-backend/migrations/2026-05-07-meteo-previsions.sql

## 3. Migration : 2026-05-12-precedent-cultural.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-12-precedent-cultural.sql
ALTER TABLE parcelle_culture
ADD COLUMN IF NOT EXISTS precedent_cultural VARCHAR(120);

-- END SOURCE: agrisense-backend/migrations/2026-05-12-precedent-cultural.sql

## 4. Migration : 2026-05-13-main-oeuvre-phase2.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-13-main-oeuvre-phase2.sql
ALTER TABLE main_oeuvre
ADD COLUMN IF NOT EXISTS id_main_oeuvre SERIAL,
ADD COLUMN IF NOT EXISTS type_main_oeuvre VARCHAR(40) DEFAULT 'permanent',
ADD COLUMN IF NOT EXISTS nom VARCHAR(120),
ADD COLUMN IF NOT EXISTS prenom VARCHAR(120),
ADD COLUMN IF NOT EXISTS telephone VARCHAR(40),
ADD COLUMN IF NOT EXISTS poste_ou_role VARCHAR(160),
ADD COLUMN IF NOT EXISTS date_entree DATE,
ADD COLUMN IF NOT EXISTS salaire_mensuel NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS heures_mensuelles_reference NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS cout_horaire_direct NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS cout_horaire_calcule NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS mode_remuneration_defaut VARCHAR(60),
ADD COLUMN IF NOT EXISTS tarif_defaut NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS tache_habituelle VARCHAR(160),
ADD COLUMN IF NOT EXISTS actif BOOLEAN DEFAULT TRUE,
ADD COLUMN IF NOT EXISTS remarque TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

UPDATE main_oeuvre
SET
  type_main_oeuvre = COALESCE(type_main_oeuvre, 'permanent'),
  nom = COALESCE(nom, nom_mo),
  poste_ou_role = COALESCE(poste_ou_role, poste),
  cout_horaire_direct = COALESCE(cout_horaire_direct, cout),
  mode_remuneration_defaut = COALESCE(mode_remuneration_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN 'horaire' ELSE type_mo END),
  tarif_defaut = COALESCE(tarif_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN NULL ELSE cout END),
  tache_habituelle = COALESCE(tache_habituelle, poste),
  actif = COALESCE(actif, TRUE)
WHERE nom IS NULL
   OR poste_ou_role IS NULL
   OR mode_remuneration_defaut IS NULL
   OR tarif_defaut IS NULL
   OR tache_habituelle IS NULL
   OR cout_horaire_direct IS NULL
   OR actif IS NULL;

ALTER TABLE operation_agricole
ADD COLUMN IF NOT EXISTS cout_main_oeuvre NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_equipement NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_intrants NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_autres NUMERIC(12,2) DEFAULT 0;

ALTER TABLE operation_main_oeuvre
ADD COLUMN IF NOT EXISTS id_operation_main_oeuvre SERIAL,
ADD COLUMN IF NOT EXISTS id_main_oeuvre INTEGER,
ADD COLUMN IF NOT EXISTS type_intervenant_snapshot VARCHAR(40),
ADD COLUMN IF NOT EXISTS nom_snapshot VARCHAR(180),
ADD COLUMN IF NOT EXISTS tache VARCHAR(120),
ADD COLUMN IF NOT EXISTS mode_remuneration VARCHAR(60),
ADD COLUMN IF NOT EXISTS tarif_snapshot NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS duree_heures_imputee NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS nombre_jours_imputes NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS nombre_ouvriers NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS quantite_facturee NUMERIC(12,3),
ADD COLUMN IF NOT EXISTS cout_total NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS remarque TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'operation_main_oeuvre_pkey'
  ) THEN
    ALTER TABLE operation_main_oeuvre DROP CONSTRAINT operation_main_oeuvre_pkey;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'operation_main_oeuvre_id_pk'
  ) THEN
    ALTER TABLE operation_main_oeuvre
    ADD CONSTRAINT operation_main_oeuvre_id_pk PRIMARY KEY (id_operation_main_oeuvre);
  END IF;
END $$;

ALTER TABLE operation_main_oeuvre
ALTER COLUMN cin DROP NOT NULL;

-- Le LEFT JOIN main_oeuvre sur omo.cin n'est pas autorise dans un UPDATE...FROM
-- standard Postgres (le target table ne peut pas etre reference dans le FROM).
-- On extrait d'abord les donnees via un sous-select avant de mettre a jour.
UPDATE operation_main_oeuvre omo
SET
  type_intervenant_snapshot = COALESCE(omo.type_intervenant_snapshot, src.mo_type, 'permanent'),
  id_main_oeuvre = COALESCE(omo.id_main_oeuvre, src.mo_id),
  nom_snapshot = COALESCE(omo.nom_snapshot, src.mo_nom),
  tache = COALESCE(omo.tache, src.mo_poste, 'Main-d''oeuvre'),
  mode_remuneration = COALESCE(omo.mode_remuneration, 'horaire'),
  tarif_snapshot = COALESCE(omo.tarif_snapshot, src.mo_cout, 0),
  duree_heures_imputee = COALESCE(omo.duree_heures_imputee, src.oa_duree_heures, src.oa_duree_operation, 0),
  nombre_jours_imputes = COALESCE(omo.nombre_jours_imputes, src.oa_nombre_jours, 1),
  nombre_ouvriers = COALESCE(omo.nombre_ouvriers, 1),
  cout_total = COALESCE(
    omo.cout_total,
    COALESCE(src.oa_duree_heures, src.oa_duree_operation, 0) * COALESCE(src.mo_cout, 0)
  )
FROM (
  SELECT
    omo2.id_operation_main_oeuvre,
    oa.duree_heures AS oa_duree_heures,
    oa.duree_operation AS oa_duree_operation,
    oa.nombre_jours AS oa_nombre_jours,
    mo.type_main_oeuvre AS mo_type,
    mo.id_main_oeuvre AS mo_id,
    mo.nom_mo AS mo_nom,
    mo.poste AS mo_poste,
    mo.cout AS mo_cout
  FROM operation_main_oeuvre omo2
  JOIN operation_agricole oa ON oa.id_operation = omo2.id_operation
  LEFT JOIN main_oeuvre mo ON mo.cin = omo2.cin
) AS src
WHERE src.id_operation_main_oeuvre = omo.id_operation_main_oeuvre;

-- END SOURCE: agrisense-backend/migrations/2026-05-13-main-oeuvre-phase2.sql

## 5. Migration : 2026-05-13-operation-phase1.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-13-operation-phase1.sql
ALTER TABLE operation_agricole
ADD COLUMN IF NOT EXISTS origine_operation VARCHAR(40) DEFAULT 'planification',
ADD COLUMN IF NOT EXISTS categorie_operation VARCHAR(80),
ADD COLUMN IF NOT EXISTS type_detaille VARCHAR(120),
ADD COLUMN IF NOT EXISTS duree_heures NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS multi_jours BOOLEAN DEFAULT FALSE,
ADD COLUMN IF NOT EXISTS nombre_jours INT,
ADD COLUMN IF NOT EXISTS surface_concernee NUMERIC(12,3),
ADD COLUMN IF NOT EXISTS remarques TEXT,
ADD COLUMN IF NOT EXISTS details_techniques JSONB;


-- END SOURCE: agrisense-backend/migrations/2026-05-13-operation-phase1.sql

## 6. Migration : 2026-05-13-stock-intrants.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-13-stock-intrants.sql
ALTER TABLE stock
ADD COLUMN IF NOT EXISTS unite VARCHAR(20),
ADD COLUMN IF NOT EXISTS lot VARCHAR(80),
ADD COLUMN IF NOT EXISTS date_expiration DATE;

ALTER TABLE semence
ADD COLUMN IF NOT EXISTS variete VARCHAR(120),
ADD COLUMN IF NOT EXISTS culture_associee VARCHAR(120),
ADD COLUMN IF NOT EXISTS unite VARCHAR(20);

ALTER TABLE fertilisant
ADD COLUMN IF NOT EXISTS composition VARCHAR(160),
ADD COLUMN IF NOT EXISTS marque VARCHAR(120),
ADD COLUMN IF NOT EXISTS unite VARCHAR(20);

ALTER TABLE produit_phytosanitaire
ADD COLUMN IF NOT EXISTS matiere_active VARCHAR(160),
ADD COLUMN IF NOT EXISTS marque VARCHAR(120),
ADD COLUMN IF NOT EXISTS unite VARCHAR(20);

CREATE TABLE IF NOT EXISTS mouvement_stock_intrant (
  id_mouvement SERIAL PRIMARY KEY,
  id_exploitation INTEGER NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
  type_intrant VARCHAR(40) NOT NULL,
  id_semence INTEGER REFERENCES semence(id_semence) ON DELETE SET NULL,
  id_fertilisant INTEGER REFERENCES fertilisant(id_fertilisant) ON DELETE SET NULL,
  id_produit_phyto INTEGER REFERENCES produit_phytosanitaire(id_produit_phyto) ON DELETE SET NULL,
  nom_intrant VARCHAR(160) NOT NULL,
  type_mouvement VARCHAR(40) NOT NULL,
  date_mouvement DATE NOT NULL,
  quantite NUMERIC(14,3) NOT NULL,
  unite VARCHAR(20),
  prix_unitaire NUMERIC(14,3),
  fournisseur VARCHAR(160),
  source_module VARCHAR(60),
  reference_type VARCHAR(60),
  reference_id INTEGER,
  note TEXT,
  lot VARCHAR(80),
  date_expiration DATE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_lookup
  ON mouvement_stock_intrant (id_exploitation, type_intrant, id_stock);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_reference
  ON mouvement_stock_intrant (reference_type, reference_id);

-- END SOURCE: agrisense-backend/migrations/2026-05-13-stock-intrants.sql

## 7. Migration : 2026-05-14-planification-refonte.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-14-planification-refonte.sql
CREATE TABLE IF NOT EXISTS plan_cultural (
  id_plan SERIAL PRIMARY KEY,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
  culture VARCHAR(150) NOT NULL,
  variete VARCHAR(150),
  type_plan VARCHAR(40) DEFAULT 'itineraire_suggere',
  origine_plan VARCHAR(40) DEFAULT 'genere_par_suggestion',
  date_j0_choisie DATE,
  date_optimale_suggeree DATE,
  j0_dans_fenetre_optimale BOOLEAN DEFAULT FALSE,
  situation_culture VARCHAR(40),
  zone_agronomique_estimee VARCHAR(80),
  sous_type_courge VARCHAR(80),
  campagne VARCHAR(120),
  message_validation TEXT,
  note_localisation TEXT,
  actif BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS operation_planifiee (
  id_operation_planifiee SERIAL PRIMARY KEY,
  id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
  culture VARCHAR(150) NOT NULL,
  variete VARCHAR(150),
  categorie_operation VARCHAR(100) NOT NULL,
  nom_operation VARCHAR(180) NOT NULL,
  operation_code VARCHAR(150) NOT NULL,
  source_operation VARCHAR(40) DEFAULT 'suggeree_modele',
  type_declenchement VARCHAR(40),
  stade_associe VARCHAR(160),
  offset_jours_debut INT,
  offset_jours_cible INT,
  offset_jours_fin INT,
  date_debut_calculee DATE NOT NULL,
  date_cible_calculee DATE NOT NULL,
  date_fin_calculee DATE NOT NULL,
  date_cible_suggeree DATE,
  fenetre_recommandee_debut DATE,
  fenetre_recommandee_fin DATE,
  date_planifiee_utilisateur DATE,
  fenetre_planifiee_debut DATE,
  fenetre_planifiee_fin DATE,
  est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  statut_temporel_dynamique VARCHAR(80),
  objectif TEXT,
  instruction_courte TEXT,
  instruction_detaillee TEXT,
  signes_a_verifier JSONB,
  avertissement_eventuel TEXT,
  note_utilisateur TEXT,
  importance VARCHAR(40),
  multi_jours_possible BOOLEAN DEFAULT FALSE,
  actif_dans_plan BOOLEAN DEFAULT TRUE,
  visible_accueil BOOLEAN DEFAULT TRUE,
  ordre_affichage INT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS stade_planifie (
  id_stade_planifie SERIAL PRIMARY KEY,
  id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
  culture VARCHAR(150) NOT NULL,
  nom_stade VARCHAR(180) NOT NULL,
  date_debut_estimee DATE NOT NULL,
  date_fin_estimee DATE NOT NULL,
  description_simple TEXT,
  ordre_affichage INT DEFAULT 0,
  importance_informative VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle_actif
  ON plan_cultural(id_parcelle, actif);

CREATE INDEX IF NOT EXISTS idx_operation_planifiee_plan
  ON operation_planifiee(id_plan);

CREATE INDEX IF NOT EXISTS idx_stade_planifie_plan
  ON stade_planifie(id_plan);

-- END SOURCE: agrisense-backend/migrations/2026-05-14-planification-refonte.sql

## 8. Migration : 2026-05-14-planning-operation-code.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-14-planning-operation-code.sql
ALTER TABLE operation_agricole
ADD COLUMN IF NOT EXISTS operation_code VARCHAR(120);

-- END SOURCE: agrisense-backend/migrations/2026-05-14-planning-operation-code.sql

## 9. Migration : 2026-05-14-stock-refonte-intrants.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-14-stock-refonte-intrants.sql
ALTER TABLE stock
  ADD COLUMN IF NOT EXISTS conditionnement VARCHAR(120);

CREATE TABLE IF NOT EXISTS fertilisant_reference (
  id_fertilisant_reference SERIAL PRIMARY KEY,
  nom_normalise VARCHAR(160) UNIQUE NOT NULL,
  nom_affiche VARCHAR(160) NOT NULL,
  groupe_affichage VARCHAR(120) NOT NULL,
  ordre_affichage INTEGER DEFAULT 0,
  n_pct NUMERIC(8,3),
  p2o5_pct NUMERIC(8,3),
  k2o_pct NUMERIC(8,3),
  s_pct NUMERIC(8,3),
  so3_pct NUMERIC(8,3),
  b2o3_pct NUMERIC(8,3),
  zn_pct NUMERIC(8,3),
  composition_affichable TEXT,
  aliases TEXT,
  actif BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE fertilisant
  ADD COLUMN IF NOT EXISTS id_fertilisant_reference INTEGER,
  ADD COLUMN IF NOT EXISTS composition VARCHAR(160),
  ADD COLUMN IF NOT EXISTS marque VARCHAR(120),
  ADD COLUMN IF NOT EXISTS unite VARCHAR(20);

ALTER TABLE produit_phytosanitaire
  ADD COLUMN IF NOT EXISTS matiere_active VARCHAR(160),
  ADD COLUMN IF NOT EXISTS marque VARCHAR(120),
  ADD COLUMN IF NOT EXISTS unite VARCHAR(20),
  ADD COLUMN IF NOT EXISTS forme_produit VARCHAR(60);

ALTER TABLE semence
  ADD COLUMN IF NOT EXISTS variete VARCHAR(120),
  ADD COLUMN IF NOT EXISTS culture_associee VARCHAR(120),
  ADD COLUMN IF NOT EXISTS unite VARCHAR(20);

CREATE TABLE IF NOT EXISTS carburant_stock (
  id_carburant SERIAL PRIMARY KEY,
  id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
  type_carburant VARCHAR(60) NOT NULL,
  prix_unitaire NUMERIC(10,3),
  unite VARCHAR(20) DEFAULT 'L',
  marque VARCHAR(120)
);

CREATE TABLE IF NOT EXISTS autre_article_stock (
  id_article_autre SERIAL PRIMARY KEY,
  id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
  nom_article VARCHAR(160) NOT NULL,
  sous_type VARCHAR(100),
  prix_unitaire NUMERIC(10,3),
  unite VARCHAR(20),
  marque VARCHAR(120)
);

ALTER TABLE mouvement_stock_intrant
  ADD COLUMN IF NOT EXISTS id_carburant INTEGER,
  ADD COLUMN IF NOT EXISTS id_article_autre INTEGER,
  ADD COLUMN IF NOT EXISTS conditionnement VARCHAR(120);

CREATE INDEX IF NOT EXISTS idx_fertilisant_reference_group
  ON fertilisant_reference (groupe_affichage, ordre_affichage);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_carburant
  ON mouvement_stock_intrant (id_carburant);

CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_article_autre
  ON mouvement_stock_intrant (id_article_autre);

-- END SOURCE: agrisense-backend/migrations/2026-05-14-stock-refonte-intrants.sql

## 10. Migration : 2026-05-15-equipements-materiels.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-15-equipements-materiels.sql
CREATE TABLE IF NOT EXISTS materiel_reference (
  id_materiel_reference SERIAL PRIMARY KEY,
  nom VARCHAR(180) UNIQUE NOT NULL,
  famille VARCHAR(120) NOT NULL,
  type_materiel VARCHAR(60),
  puissance_reference_ch VARCHAR(80),
  est_motorise BOOLEAN DEFAULT FALSE,
  consomme_carburant_directement BOOLEAN DEFAULT FALSE,
  type_energie_possible VARCHAR(40),
  duree_vie_defaut_ans NUMERIC(8,2) DEFAULT 10,
  heures_annuelles_suggerees NUMERIC(10,2) DEFAULT 150,
  taux_valeur_residuelle_defaut NUMERIC(8,4) DEFAULT 0.1,
  consommation_reference_l_h NUMERIC(10,3),
  consommation_reference_libelle VARCHAR(120),
  taux_amortissement_reference_pct NUMERIC(8,2),
  taux_reparation_reference_pct NUMERIC(8,2),
  categories_operations_compatibles TEXT,
  actif BOOLEAN DEFAULT TRUE,
  ordre_affichage INTEGER DEFAULT 0,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE materiel_reference
  ADD COLUMN IF NOT EXISTS type_materiel VARCHAR(60),
  ADD COLUMN IF NOT EXISTS puissance_reference_ch VARCHAR(80),
  ADD COLUMN IF NOT EXISTS consommation_reference_libelle VARCHAR(120),
  ADD COLUMN IF NOT EXISTS taux_amortissement_reference_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS taux_reparation_reference_pct NUMERIC(8,2);

ALTER TABLE equipement_materiel
  ADD COLUMN IF NOT EXISTS id_materiel_reference INTEGER REFERENCES materiel_reference(id_materiel_reference),
  ADD COLUMN IF NOT EXISTS nom_interne VARCHAR(180),
  ADD COLUMN IF NOT EXISTS marque VARCHAR(100),
  ADD COLUMN IF NOT EXISTS modele VARCHAR(100),
  ADD COLUMN IF NOT EXISTS etat_acquisition VARCHAR(40),
  ADD COLUMN IF NOT EXISTS annee_acquisition INTEGER,
  ADD COLUMN IF NOT EXISTS annee_fabrication INTEGER,
  ADD COLUMN IF NOT EXISTS etat_actuel VARCHAR(40),
  ADD COLUMN IF NOT EXISTS actif BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS prix_achat_mad NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_annuel_entretien_mad NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS duree_vie_retenue_ans NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS heures_annuelles_retenues NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS taux_valeur_residuelle_applique NUMERIC(8,4),
  ADD COLUMN IF NOT EXISTS valeur_residuelle_estimee_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS type_carburant VARCHAR(40),
  ADD COLUMN IF NOT EXISTS puissance_ch NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS consommation_moyenne_l_h NUMERIC(10,3),
  ADD COLUMN IF NOT EXISTS amortissement_annuel_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS amortissement_horaire_mad_h NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS entretien_horaire_mad_h NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_horaire_hors_carburant_mad_h NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS remarque TEXT,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

CREATE TABLE IF NOT EXISTS operation_equipement (
  id_operation INT NOT NULL REFERENCES operation_agricole(id_operation) ON DELETE CASCADE,
  id_em INT REFERENCES equipement_materiel(id_em) ON DELETE SET NULL
);

ALTER TABLE operation_equipement
  ADD COLUMN IF NOT EXISTS id_operation_equipement SERIAL,
  ADD COLUMN IF NOT EXISTS type_usage VARCHAR(20) DEFAULT 'permanent',
  ADD COLUMN IF NOT EXISTS id_equipement_permanent INT,
  ADD COLUMN IF NOT EXISTS id_materiel_reference INT,
  ADD COLUMN IF NOT EXISTS nom_materiel_snapshot VARCHAR(180),
  ADD COLUMN IF NOT EXISTS duree_utilisation_heures NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS amortissement_horaire_snapshot NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS entretien_horaire_snapshot NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_hors_carburant NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS mode_facturation VARCHAR(30),
  ADD COLUMN IF NOT EXISTS tarif_unitaire_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS quantite_facturee NUMERIC(14,3),
  ADD COLUMN IF NOT EXISTS cout_location_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS operateur_inclus BOOLEAN,
  ADD COLUMN IF NOT EXISTS carburant_inclus_location BOOLEAN,
  ADD COLUMN IF NOT EXISTS quantite_carburant_mode VARCHAR(30),
  ADD COLUMN IF NOT EXISTS quantite_carburant_l NUMERIC(14,3),
  ADD COLUMN IF NOT EXISTS consommation_l_h_utilisee NUMERIC(10,3),
  ADD COLUMN IF NOT EXISTS origine_carburant VARCHAR(30),
  ADD COLUMN IF NOT EXISTS categorie_origine_hors_stock VARCHAR(40),
  ADD COLUMN IF NOT EXISTS mode_valorisation_hors_stock VARCHAR(30),
  ADD COLUMN IF NOT EXISTS prix_litre_hors_stock_mad NUMERIC(14,3),
  ADD COLUMN IF NOT EXISTS cout_total_carburant_hors_stock_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS id_article_stock_carburant INT,
  ADD COLUMN IF NOT EXISTS prix_pondere_stock_snapshot_mad_l NUMERIC(14,3),
  ADD COLUMN IF NOT EXISTS cout_carburant_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS cout_total_equipement_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS cout_equipement_par_ha_mad NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS niveau_precision_cout VARCHAR(40),
  ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'operation_equipement'::regclass
      AND conname = 'operation_equipement_pkey'
  ) THEN
    ALTER TABLE operation_equipement DROP CONSTRAINT operation_equipement_pkey;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'operation_equipement'::regclass
      AND conname = 'operation_equipement_id_pk'
  ) THEN
    ALTER TABLE operation_equipement
    ADD CONSTRAINT operation_equipement_id_pk PRIMARY KEY (id_operation_equipement);
  END IF;
END $$;

ALTER TABLE operation_equipement ALTER COLUMN id_em DROP NOT NULL;

-- END SOURCE: agrisense-backend/migrations/2026-05-15-equipements-materiels.sql

## 11. Migration : 2026-05-15-main-oeuvre-permanente-cnss.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-15-main-oeuvre-permanente-cnss.sql
ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS fonction VARCHAR(160),
  ADD COLUMN IF NOT EXISTS fonction_autre VARCHAR(160),
  ADD COLUMN IF NOT EXISTS date_debut DATE,
  ADD COLUMN IF NOT EXISTS salaire_mensuel_mad NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cotisations_sociales_mensuelles_mad NUMERIC(12,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS mode_calcul_cout_horaire VARCHAR(40) DEFAULT 'automatique',
  ADD COLUMN IF NOT EXISTS cout_horaire_calcule_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cout_horaire_personnalise_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cout_horaire_retenu_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS declare_cnss BOOLEAN,
  ADD COLUMN IF NOT EXISTS numero_cnss VARCHAR(80),
  ADD COLUMN IF NOT EXISTS date_affiliation_cnss DATE;

UPDATE main_oeuvre
SET
  fonction = COALESCE(fonction, poste_ou_role, poste),
  date_debut = COALESCE(date_debut, date_entree),
  salaire_mensuel_mad = COALESCE(salaire_mensuel_mad, salaire_mensuel),
  cotisations_sociales_mensuelles_mad = COALESCE(cotisations_sociales_mensuelles_mad, 0),
  mode_calcul_cout_horaire = COALESCE(
    mode_calcul_cout_horaire,
    CASE
      WHEN cout_horaire_direct IS NOT NULL OR cout IS NOT NULL THEN 'personnalise'
      ELSE 'automatique'
    END
  ),
  cout_horaire_calcule_mad_h = COALESCE(cout_horaire_calcule_mad_h, cout_horaire_calcule),
  cout_horaire_personnalise_mad_h = COALESCE(cout_horaire_personnalise_mad_h, cout_horaire_direct, cout),
  cout_horaire_retenu_mad_h = COALESCE(cout_horaire_retenu_mad_h, cout_horaire_direct, cout_horaire_calcule, cout);

-- END SOURCE: agrisense-backend/migrations/2026-05-15-main-oeuvre-permanente-cnss.sql

## 12. Migration : 2026-05-15-operation-realisees-couts-intrants.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-15-operation-realisees-couts-intrants.sql
ALTER TABLE operation_agricole
ADD COLUMN IF NOT EXISTS date_fin_reelle DATE,
ADD COLUMN IF NOT EXISTS cout_main_oeuvre_permanente NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_main_oeuvre_occasionnelle NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_total_operation NUMERIC(14,2) DEFAULT 0;

ALTER TABLE operation_intrant
ADD COLUMN IF NOT EXISTS id_carburant INT REFERENCES carburant_stock(id_carburant) ON DELETE SET NULL,
ADD COLUMN IF NOT EXISTS id_article_autre INT REFERENCES autre_article_stock(id_article_autre) ON DELETE SET NULL,
ADD COLUMN IF NOT EXISTS nom_intrant_snapshot VARCHAR(180),
ADD COLUMN IF NOT EXISTS unite VARCHAR(20),
ADD COLUMN IF NOT EXISTS prix_unitaire_pondere_snapshot NUMERIC(14,3),
ADD COLUMN IF NOT EXISTS cout_total NUMERIC(14,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS dose_par_ha_calculee NUMERIC(14,3),
ADD COLUMN IF NOT EXISTS unite_dose VARCHAR(40),
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

CREATE INDEX IF NOT EXISTS idx_operation_intrant_carburant
  ON operation_intrant(id_carburant);

CREATE INDEX IF NOT EXISTS idx_operation_intrant_article_autre
  ON operation_intrant(id_article_autre);

-- END SOURCE: agrisense-backend/migrations/2026-05-15-operation-realisees-couts-intrants.sql

## 13. Migration : 2026-05-15-planification-personnalisation.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-15-planification-personnalisation.sql
ALTER TABLE plan_cultural
  ADD COLUMN IF NOT EXISTS type_plan VARCHAR(40) DEFAULT 'itineraire_suggere';

ALTER TABLE plan_cultural
  ADD COLUMN IF NOT EXISTS origine_plan VARCHAR(40);

ALTER TABLE plan_cultural
  ALTER COLUMN date_j0_choisie DROP NOT NULL;

ALTER TABLE plan_cultural
  ALTER COLUMN situation_culture DROP NOT NULL;

ALTER TABLE operation_planifiee
  ADD COLUMN IF NOT EXISTS source_operation VARCHAR(40) DEFAULT 'suggeree_modele',
  ADD COLUMN IF NOT EXISTS date_cible_suggeree DATE,
  ADD COLUMN IF NOT EXISTS fenetre_recommandee_debut DATE,
  ADD COLUMN IF NOT EXISTS fenetre_recommandee_fin DATE,
  ADD COLUMN IF NOT EXISTS date_planifiee_utilisateur DATE,
  ADD COLUMN IF NOT EXISTS fenetre_planifiee_debut DATE,
  ADD COLUMN IF NOT EXISTS fenetre_planifiee_fin DATE,
  ADD COLUMN IF NOT EXISTS est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS note_utilisateur TEXT,
  ADD COLUMN IF NOT EXISTS actif_dans_plan BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS ordre_affichage INT;

ALTER TABLE operation_planifiee
  ALTER COLUMN type_declenchement DROP NOT NULL;

UPDATE operation_planifiee
SET date_cible_suggeree = COALESCE(date_cible_suggeree, date_cible_calculee),
    fenetre_recommandee_debut = COALESCE(fenetre_recommandee_debut, date_debut_calculee),
    fenetre_recommandee_fin = COALESCE(fenetre_recommandee_fin, date_fin_calculee),
    date_planifiee_utilisateur = COALESCE(date_planifiee_utilisateur, date_cible_calculee),
    fenetre_planifiee_debut = COALESCE(fenetre_planifiee_debut, date_debut_calculee),
    fenetre_planifiee_fin = COALESCE(fenetre_planifiee_fin, date_fin_calculee),
    source_operation = COALESCE(source_operation, 'suggeree_modele'),
    date_modifiee_par_utilisateur = COALESCE(date_modifiee_par_utilisateur, est_modifiee_par_utilisateur, FALSE),
    date_hors_fenetre_recommandee = COALESCE(date_hors_fenetre_recommandee, est_hors_fenetre_recommandee, FALSE),
    actif_dans_plan = COALESCE(actif_dans_plan, TRUE);

UPDATE operation_planifiee
SET source_operation = 'ajoutee_par_utilisateur'
WHERE source_operation IN ('ajoutee_manuellement', 'planification_manuelle');

UPDATE plan_cultural
SET origine_plan = COALESCE(
  origine_plan,
  CASE
    WHEN type_plan = 'planning_manuel' THEN 'cree_manuellement'
    ELSE 'genere_par_suggestion'
  END
);

-- END SOURCE: agrisense-backend/migrations/2026-05-15-planification-personnalisation.sql

## 14. Migration : 2026-05-16-add-indexes.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-16-add-indexes.sql
-- 2026-05-16 - Indexes sur les cles etrangeres et colonnes filtrees
-- PostgreSQL ne cree pas automatiquement d'index sur les FK : on les ajoute pour
-- les requetes les plus frequentes (lookup par exploitation, parcelle, plan).
-- Les colonnes UNIQUE (exploitant.email, materiel_reference.nom, etc.) ont deja un index implicite.

BEGIN;

-- Exploitations & parcelles
CREATE INDEX IF NOT EXISTS idx_exploitation_exploitant ON exploitation(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_parcelle_exploitation ON parcelle(id_exploitation);

-- Liaisons culture / parcelle
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_parcelle ON parcelle_culture(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_culture ON parcelle_culture(id_culture);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_itineraire ON parcelle_culture(id_itineraire);

-- Plans
CREATE INDEX IF NOT EXISTS idx_plan_operatoire_parcelle_culture ON plan_operatoire(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle ON plan_cultural(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle_culture ON plan_cultural(id_parcelle_culture);

-- Operations planifiees / realisees
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_plan ON operation_planifiee(id_plan);
CREATE INDEX IF NOT EXISTS idx_stade_planifie_plan ON stade_planifie(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_plan ON operation_agricole(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_parcelle ON operation_agricole(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_date ON operation_agricole(date_operation);

-- Main d'oeuvre & equipements
CREATE INDEX IF NOT EXISTS idx_main_oeuvre_exploitation ON main_oeuvre(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_operation ON operation_main_oeuvre(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_cin ON operation_main_oeuvre(cin);
CREATE INDEX IF NOT EXISTS idx_fournisseur_exploitant ON fournisseur(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_exploitation ON equipement_materiel(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_fournisseur ON equipement_materiel(id_fournisseur);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_reference ON equipement_materiel(id_materiel_reference);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_operation ON operation_equipement(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_em ON operation_equipement(id_em);

-- Stocks
CREATE INDEX IF NOT EXISTS idx_stock_exploitation ON stock(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_semence_stock ON semence(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_stock ON fertilisant(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_reference ON fertilisant(id_fertilisant_reference);
CREATE INDEX IF NOT EXISTS idx_produit_phyto_stock ON produit_phytosanitaire(id_stock);
CREATE INDEX IF NOT EXISTS idx_carburant_stock_ref ON carburant_stock(id_stock);
CREATE INDEX IF NOT EXISTS idx_autre_article_stock_ref ON autre_article_stock(id_stock);

-- Intrants d'operation
CREATE INDEX IF NOT EXISTS idx_operation_intrant_operation ON operation_intrant(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_semence ON operation_intrant(id_semence);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_fertilisant ON operation_intrant(id_fertilisant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_phyto ON operation_intrant(id_produit_phyto);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_carburant ON operation_intrant(id_carburant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_autre ON operation_intrant(id_article_autre);

-- Production, ventes, analyse
CREATE INDEX IF NOT EXISTS idx_production_parcelle_culture ON production(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_client_exploitant ON client(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_vente_produit ON vente(id_produit);
CREATE INDEX IF NOT EXISTS idx_vente_client ON vente(id_client);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_produit ON analyse_economique(id_produit);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_vente ON analyse_economique(id_vente);

-- Meteo & capteurs (UNIQUE meteo_prevision(id_exploitation, date_prevision) deja indexe)
CREATE INDEX IF NOT EXISTS idx_meteo_exploitation ON meteo(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_meteo_created_at ON meteo(created_at);
CREATE INDEX IF NOT EXISTS idx_capteur_parcelle ON capteur(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_mesure_capteur ON mesure(id_capteur);
CREATE INDEX IF NOT EXISTS idx_chatbot_exploitant ON chatbot(id_exploitant);

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-16-add-indexes.sql

## 15. Migration : 2026-05-16-check-constraints.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-16-check-constraints.sql
-- 2026-05-16 - Contraintes CHECK pour preserver l'integrite metier
--
-- Ajoute des contraintes au niveau base pour empecher l'enregistrement de
-- valeurs aberrantes (coordonnees GPS hors plage, superficies nulles ou
-- negatives, fenetres temporelles incoherentes).
-- Le ValidationPipe NestJS verifie deja ces regles cote API, mais on les
-- duplique au niveau SQL pour proteger contre :
--   - les scripts qui inserent en direct (seed, scripts de demo)
--   - une eventuelle migration future qui rebranche un autre frontend
--   - les bugs cote backend qui passeraient par accident

BEGIN;

-- Coordonnees GPS dans les plages valides (autorise NULL)
ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_lat;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_lat
  CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90));

ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_long;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_long
  CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180));

-- Superficies strictement positives (autorise NULL pour parcelles sans surface saisie)
ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_surface_positive;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_surface_positive
  CHECK (superficie_exp IS NULL OR superficie_exp > 0);

ALTER TABLE parcelle
  DROP CONSTRAINT IF EXISTS chk_parcelle_surface_positive;
ALTER TABLE parcelle
  ADD CONSTRAINT chk_parcelle_surface_positive
  CHECK (superficie_parcelle IS NULL OR superficie_parcelle > 0);

-- Coherence des fenetres temporelles : date_debut <= date_fin
-- (uniquement quand les deux valeurs sont presentes ; les tables tolerent NULL)
ALTER TABLE operation_planifiee
  DROP CONSTRAINT IF EXISTS chk_op_planifiee_dates;
ALTER TABLE operation_planifiee
  ADD CONSTRAINT chk_op_planifiee_dates
  CHECK (
    date_debut_calculee IS NULL
    OR date_fin_calculee IS NULL
    OR date_debut_calculee <= date_fin_calculee
  );

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-16-check-constraints.sql

## 16. Migration : 2026-05-16-postgis-enable.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-16-postgis-enable.sql
-- 2026-05-16 - Activation de PostGIS et stockage natif des polygones parcelles
--
-- Decision : on ne supprime PAS la colonne JSONB coordonnees_polygone existante,
-- on ajoute une colonne complementaire `geom GEOGRAPHY(POLYGON, 4326)` qui est
-- alimentee automatiquement depuis le JSONB lors des INSERT/UPDATE.
-- Cela permet :
--   - de calculer la superficie exacte en hectares cote DB via ST_Area
--   - de preparer les requetes spatiales futures (intersection, distance, etc.)
--   - sans casser la logique Flutter actuelle qui lit/ecrit le JSONB GeoJSON.

BEGIN;

CREATE EXTENSION IF NOT EXISTS postgis;

-- Colonne geographique : SRID 4326 = WGS84 (latitude/longitude standard GPS)
ALTER TABLE parcelle
  ADD COLUMN IF NOT EXISTS geom GEOGRAPHY(POLYGON, 4326);

-- Index spatial pour les futures requetes (ST_Intersects, ST_DWithin, ...)
CREATE INDEX IF NOT EXISTS idx_parcelle_geom ON parcelle USING GIST (geom);

-- Fonction de synchronisation : convertit le JSONB GeoJSON en geometry PostGIS.
-- Robuste aux entrees mal formees : si la conversion echoue, on stocke NULL plutot
-- que d'annuler l'INSERT/UPDATE (le JSONB reste la source de verite).
CREATE OR REPLACE FUNCTION parcelle_sync_geom()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.coordonnees_polygone IS NULL THEN
    NEW.geom := NULL;
    RETURN NEW;
  END IF;
  BEGIN
    NEW.geom := ST_SetSRID(
      ST_GeomFromGeoJSON(NEW.coordonnees_polygone::text),
      4326
    )::geography;
  EXCEPTION WHEN OTHERS THEN
    NEW.geom := NULL;
  END;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_parcelle_sync_geom ON parcelle;
CREATE TRIGGER trg_parcelle_sync_geom
  BEFORE INSERT OR UPDATE OF coordonnees_polygone ON parcelle
  FOR EACH ROW EXECUTE FUNCTION parcelle_sync_geom();

-- Backfill : peuple geom pour toutes les parcelles existantes qui ont un JSONB valide.
UPDATE parcelle p
SET coordonnees_polygone = coordonnees_polygone
WHERE coordonnees_polygone IS NOT NULL AND geom IS NULL;

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-16-postgis-enable.sql

## 17. Migration : 2026-05-16-updated-at-triggers.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-16-updated-at-triggers.sql
-- 2026-05-16 - Triggers automatiques pour la colonne updated_at
--
-- Plusieurs tables ont une colonne `updated_at` avec un DEFAULT CURRENT_TIMESTAMP
-- mais elle n'est jamais mise a jour automatiquement quand une ligne est modifiee.
-- Ce script ajoute une fonction generique + un trigger BEFORE UPDATE sur chaque
-- table concernee pour que `updated_at` reflete la date de la derniere modification.

BEGIN;

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at := CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Liste des tables ayant une colonne updated_at (extraite via information_schema).
DO $$
DECLARE
  target_tables text[] := ARRAY[
    'equipement_materiel',
    'fertilisant_reference',
    'main_oeuvre',
    'materiel_reference',
    'operation_equipement',
    'operation_planifiee',
    'plan_cultural',
    'stade_planifie'
  ];
  t text;
BEGIN
  FOREACH t IN ARRAY target_tables LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I;', t, t);
    EXECUTE format(
      'CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at();',
      t, t
    );
  END LOOP;
END $$;

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-16-updated-at-triggers.sql

## 18. Migration : 2026-05-17-main-oeuvre-photo.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-17-main-oeuvre-photo.sql
-- 2026-05-17 - Ajout d'une colonne photo_url pour la main d'oeuvre.
--
-- Stocke soit une URL distante (https://...) soit un data URL base64 inline
-- ('data:image/jpeg;base64,...') pour une persistance simple sans serveur de
-- fichiers dedie. Pour la demo PFE, on accepte les data URLs (~ 100 a 500 KB)
-- ce qui evite de gerer un stockage objet additionnel.
--
-- En production reelle, on basculerait vers un stockage S3/MinIO + url signee.

BEGIN;

ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS photo_url TEXT;

COMMENT ON COLUMN main_oeuvre.photo_url IS
  'URL ou data URL base64 de la photo de l''ouvrier. Optionnel.';

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-17-main-oeuvre-photo.sql

## 19. Migration : 2026-05-17-materiel-reference-recalibrage.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-17-materiel-reference-recalibrage.sql
-- 2026-05-17 - Recalibrage des donnees de reference du materiel agricole
--
-- Avant cette migration, toutes les entrees de materiel_reference avaient des
-- valeurs uniformes (150 h/an pour outils traines, 400 h/an pour tracteurs,
-- 10 ans de duree de vie, 10 % de valeur residuelle). Ces valeurs sous-estiment
-- l'utilisation reelle de certains materiels (motopompes, moissonneuses) et
-- surestiment celle d'autres (semoirs, sous-soleuses tres saisonniers).
--
-- Le recalibrage s'appuie sur les references scientifiques suivantes :
--   - ASABE EP496.3 "Agricultural Machinery Management Data"
--   - ASABE D497.7 "Agricultural Machinery Management"
--   - FAO Agricultural Mechanization in Sub-Saharan Africa (donnees economiques)
--   - INRA / IRSTEA "Couts d'utilisation du materiel agricole"
--   - Ministere de l'Agriculture du Maroc (etudes filieres)
--
-- Pour chaque famille, on fixe :
--   - duree_vie_defaut_ans  : duree de vie economique typique (avant remplacement)
--   - heures_annuelles_suggerees : usage annuel moyen pour une exploitation
--                                  marocaine de polyculture (Saiss, 5-20 ha)
--   - taux_valeur_residuelle_defaut : valeur de revente apres duree de vie
--                                     (en fraction du prix d'achat neuf)
--   - consommation_reference_l_h : consommation horaire des materiels motorises
--                                  en utilisation moyenne (75 % puissance)

BEGIN;

-- ===========================================================================
-- TRACTEURS (sources : ASABE D497.7 table 1, INRA bareme couts machines 2022)
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 600,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 6.0
WHERE nom = 'Tracteur agricole < 80 ch';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 800,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 9.5
WHERE nom = 'Tracteur agricole 80-149 ch';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 1000,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 14.0
WHERE nom = 'Tracteur agricole >= 150 ch';

-- ===========================================================================
-- MOTORISATION SPECIALISEE (ASABE + retours terrain Maroc)
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 8,
  heures_annuelles_suggerees = 150,
  taux_valeur_residuelle_defaut = 0.10,
  consommation_reference_l_h = 2.0
WHERE nom = 'Motoculteur';

-- Motopompes : usage intensif sur exploitation irriguee (Saiss)
-- Une motopompe diesel d'irrigation tourne 4-8 h/jour pendant la saison.
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 8,
  heures_annuelles_suggerees = 1200,
  taux_valeur_residuelle_defaut = 0.05,
  consommation_reference_l_h = 2.5
WHERE nom = 'Motopompe diesel';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 6,
  heures_annuelles_suggerees = 800,
  taux_valeur_residuelle_defaut = 0.05,
  consommation_reference_l_h = 1.8
WHERE nom = 'Motopompe essence';

-- ===========================================================================
-- TRAVAIL DU SOL (ASABE EP496.3 - outils trainés sans moteur propre)
-- Très saisonniers : 1 à 2 passages par an sur l'exploitation.
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Charrue à socs';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Charrue à disques';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Cover-crop / déchaumeur à disques';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Herse';

-- Rotavator : usure mecanique elevee (pieces tournantes), duree de vie plus courte
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Rotavator / fraise rotative';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Cultivateur / chisel';

-- Sous-soleuse : utilisation tres rare (1 fois tous les 3-5 ans)
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 50,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Sous-soleuse';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Billonneur';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Rouleau agricole';

-- ===========================================================================
-- SEMIS, PLANTATION, FERTILISATION (très saisonniers)
-- ===========================================================================
-- Semoir cereales : ~10-15 jours d'utilisation par an
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Semoir céréales';

-- Semoir maraicher : plus polyvalent, plusieurs cultures dans l'annee
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Semoir de précision / maraîcher';

-- Planteuse pommes de terre : usage tres saisonnier (1 fois par cycle)
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 50,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Planteuse de pommes de terre';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 12,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Repiqeuse / planteuse maraîchère';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 15,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Épandeur d''engrais';

-- ===========================================================================
-- TRAITEMENT PHYTOSANITAIRE
-- Valeur residuelle plus basse (corrosion par les produits chimiques).
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 120,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Pulvérisateur porté';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 150,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Pulvérisateur tracté';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 100,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Atomiseur';

-- ===========================================================================
-- RECOLTE (tres saisonnier, mais materiels chers)
-- ===========================================================================
-- Moissonneuse-batteuse : campagne de 4-6 semaines, ~8 h/jour
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 250,
  taux_valeur_residuelle_defaut = 0.15,
  consommation_reference_l_h = 17.0
WHERE nom = 'Moissonneuse-batteuse';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Arracheuse de pommes de terre';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 60,
  taux_valeur_residuelle_defaut = 0.10
WHERE nom = 'Arracheuse d''oignon';

-- ===========================================================================
-- TRANSPORT ET ENTRETIEN
-- Remorque : tres durable, utilisation polyvalente
-- ===========================================================================
UPDATE materiel_reference SET
  duree_vie_defaut_ans = 20,
  heures_annuelles_suggerees = 300,
  taux_valeur_residuelle_defaut = 0.15
WHERE nom = 'Remorque agricole';

UPDATE materiel_reference SET
  duree_vie_defaut_ans = 10,
  heures_annuelles_suggerees = 80,
  taux_valeur_residuelle_defaut = 0.05
WHERE nom = 'Gyrobroyeur / broyeur';

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-17-materiel-reference-recalibrage.sql

## 20. Migration : 2026-05-19-materiel-reference-normalisee.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-19-materiel-reference-normalisee.sql
-- 2026-05-19 - Colonnes de reference technico-economique normalisee
--
-- Les lignes du referentiel sont seedées par EquipementService.ensureSchema()
-- au demarrage du backend afin de rester synchronisees avec l'API.

ALTER TABLE materiel_reference
  ADD COLUMN IF NOT EXISTS type_materiel VARCHAR(60),
  ADD COLUMN IF NOT EXISTS puissance_reference_ch VARCHAR(80),
  ADD COLUMN IF NOT EXISTS consommation_reference_libelle VARCHAR(120),
  ADD COLUMN IF NOT EXISTS taux_amortissement_reference_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS taux_reparation_reference_pct NUMERIC(8,2);


-- END SOURCE: agrisense-backend/migrations/2026-05-19-materiel-reference-normalisee.sql

## 21. Migration : 2026-05-19-same-culture-treatment.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-19-same-culture-treatment.sql
ALTER TABLE parcelle_culture
ADD COLUMN IF NOT EXISTS mode_traitement_meme_culture VARCHAR(40),
ADD COLUMN IF NOT EXISTS groupe_traitement_meme_culture VARCHAR(120);

-- END SOURCE: agrisense-backend/migrations/2026-05-19-same-culture-treatment.sql

## 22. Migration : 2026-05-20-equipements-occasion.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-20-equipements-occasion.sql
-- Champs complémentaires pour le calcul des machines agricoles d'occasion.
-- Le coût d'entretien annuel reste stocké en snapshot dans equipement_materiel.

ALTER TABLE equipement_materiel
  ADD COLUMN IF NOT EXISTS heures_utilisation_avant_achat NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS majoration_reparation_occasion_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS cout_remise_etat_initiale_mad NUMERIC(14,2) DEFAULT 0;

-- END SOURCE: agrisense-backend/migrations/2026-05-20-equipements-occasion.sql

## 23. Migration : 2026-05-21-main-oeuvre-categorie.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-21-main-oeuvre-categorie.sql
ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS categorie_main_oeuvre VARCHAR(80);

-- END SOURCE: agrisense-backend/migrations/2026-05-21-main-oeuvre-categorie.sql

## 24. Migration : 2026-05-25-audit-log.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-25-audit-log.sql
-- 2026-05-25 - Table d'audit minimale pour tracabilite
--
-- Permet de suivre les modifications critiques sur les tables metier.
-- A completer par des triggers si necessaire.

BEGIN;

CREATE TABLE IF NOT EXISTS audit_log (
  id_audit SERIAL PRIMARY KEY,
  table_name VARCHAR(80) NOT NULL,
  record_id INTEGER NOT NULL,
  action VARCHAR(10) NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
  old_values JSONB,
  new_values JSONB,
  changed_by INTEGER,
  changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_audit_table_record ON audit_log(table_name, record_id);
CREATE INDEX IF NOT EXISTS idx_audit_changed_at ON audit_log(changed_at);

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-25-audit-log.sql

## 25. Migration : 2026-05-25-check-constraints-business.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-25-check-constraints-business.sql
-- 2026-05-25 - Contraintes CHECK metier critiques (stocks, couts, dates, mouvements)
--
-- Empêche les stocks negatifs, les couts negatifs, les dates inversées,
-- et les mouvements de stock de quantite nulle ou negative.

BEGIN;

-- 1. Stock quantite non negative
ALTER TABLE stock
  DROP CONSTRAINT IF EXISTS chk_stock_quantite_non_negative;
ALTER TABLE stock
  ADD CONSTRAINT chk_stock_quantite_non_negative
  CHECK (COALESCE(quantite_stock, 0) >= 0);

-- 2. Mouvement de stock quantite strictement positive
ALTER TABLE mouvement_stock_intrant
  DROP CONSTRAINT IF EXISTS chk_mouvement_quantite_positive;
ALTER TABLE mouvement_stock_intrant
  ADD CONSTRAINT chk_mouvement_quantite_positive
  CHECK (quantite > 0);

-- 3. Coûts d'operation non negatifs
ALTER TABLE operation_agricole
  DROP CONSTRAINT IF EXISTS chk_operation_couts_non_negatifs;
ALTER TABLE operation_agricole
  ADD CONSTRAINT chk_operation_couts_non_negatifs
  CHECK (
    COALESCE(cout_main_oeuvre, 0) >= 0
    AND COALESCE(cout_equipement, 0) >= 0
    AND COALESCE(cout_intrants, 0) >= 0
    AND COALESCE(cout_total_operation, 0) >= 0
  );

-- 4. Cohérence des dates reelles (operation)
ALTER TABLE operation_agricole
  DROP CONSTRAINT IF EXISTS chk_operation_dates_reelles;
ALTER TABLE operation_agricole
  ADD CONSTRAINT chk_operation_dates_reelles
  CHECK (
    date_fin_reelle IS NULL
    OR date_operation IS NULL
    OR date_operation <= date_fin_reelle
  );

-- 5. Cohérence parcelle_culture dates
ALTER TABLE parcelle_culture
  DROP CONSTRAINT IF EXISTS chk_parcelle_culture_dates;
ALTER TABLE parcelle_culture
  ADD CONSTRAINT chk_parcelle_culture_dates
  CHECK (
    date_debut IS NULL
    OR date_fin IS NULL
    OR date_debut <= date_fin
  );

-- 6. Superficie parcelle strictement positive si presente
ALTER TABLE parcelle
  DROP CONSTRAINT IF EXISTS chk_parcelle_surface_strictement_positive;
ALTER TABLE parcelle
  ADD CONSTRAINT chk_parcelle_surface_strictement_positive
  CHECK (superficie_parcelle IS NULL OR superficie_parcelle > 0);

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-25-check-constraints-business.sql

## 26. Migration : 2026-05-25-foreign-keys.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-25-foreign-keys.sql
-- 2026-05-25 - Cles etrangeres manquantes sur tables de liaison
--
-- Certaines colonnes de reference n'avaient pas de contrainte FK,
-- permettant des orphelins si l'enregistrement parent est supprime.

BEGIN;

-- operation_main_oeuvre -> main_oeuvre
ALTER TABLE operation_main_oeuvre
  DROP CONSTRAINT IF EXISTS fk_operation_mo_main_oeuvre;
ALTER TABLE operation_main_oeuvre
  ADD CONSTRAINT fk_operation_mo_main_oeuvre
  FOREIGN KEY (id_main_oeuvre) REFERENCES main_oeuvre(id_main_oeuvre)
  ON DELETE SET NULL;

-- operation_equipement -> materiel_reference
ALTER TABLE operation_equipement
  DROP CONSTRAINT IF EXISTS fk_opeq_materiel_reference;
ALTER TABLE operation_equipement
  ADD CONSTRAINT fk_opeq_materiel_reference
  FOREIGN KEY (id_materiel_reference) REFERENCES materiel_reference(id_materiel_reference)
  ON DELETE SET NULL;

-- operation_equipement -> carburant_stock
ALTER TABLE operation_equipement
  DROP CONSTRAINT IF EXISTS fk_opeq_carburant_stock;
ALTER TABLE operation_equipement
  ADD CONSTRAINT fk_opeq_carburant_stock
  FOREIGN KEY (id_article_stock_carburant) REFERENCES carburant_stock(id_carburant)
  ON DELETE SET NULL;

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-25-foreign-keys.sql

## 27. Migration : 2026-05-25-indexes-filter.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-25-indexes-filter.sql
-- 2026-05-25 - Indexes sur colonnes de filtre metier frequemment utilisees
--
-- Ces colonnes sont filtrees dans les dashboards, listes et rapports
-- mais n'avaient pas d'index dedie.

BEGIN;

-- Operations agricoles (filtres par type, categorie, origine)
CREATE INDEX IF NOT EXISTS idx_operation_agricole_type ON operation_agricole(type_operation);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_categorie ON operation_agricole(categorie_operation);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_origine ON operation_agricole(origine_operation);

-- Operations planifiees (filtres actif / visible)
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_actif ON operation_planifiee(actif_dans_plan);
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_visible ON operation_planifiee(visible_accueil);

-- Main d'oeuvre & equipements (filtre actif)
CREATE INDEX IF NOT EXISTS idx_main_oeuvre_actif ON main_oeuvre(actif);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_actif ON equipement_materiel(actif);

-- Ventes & mouvements (filtre par periode)
CREATE INDEX IF NOT EXISTS idx_vente_date_vente ON vente(date_vente);
CREATE INDEX IF NOT EXISTS idx_mouvement_stock_date ON mouvement_stock_intrant(date_mouvement);
CREATE INDEX IF NOT EXISTS idx_mouvement_stock_type ON mouvement_stock_intrant(type_mouvement);

-- Performance : index composite pour les requetes d'agregation cout
CREATE INDEX IF NOT EXISTS idx_operation_agricole_parcelle_date ON operation_agricole(id_parcelle, date_operation);

COMMIT;

-- END SOURCE: agrisense-backend/migrations/2026-05-25-indexes-filter.sql

## 28. Migration : 2026-05-25-recolte-stock-vente-refonte.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-25-recolte-stock-vente-refonte.sql
-- ============================================================
-- MIGRATION : Refonte économique — Stock de récolte + Lots
-- Date : 2026-05-25
-- ============================================================

-- 1. Table recolte
CREATE TABLE IF NOT EXISTS recolte (
  id_recolte SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
  id_operation INT REFERENCES operation_agricole(id_operation) ON DELETE SET NULL,
  culture_snapshot VARCHAR(150) NOT NULL,
  variete_snapshot VARCHAR(150),
  quantite_recoltee NUMERIC(12,3) NOT NULL,
  unite_recolte VARCHAR(40) NOT NULL,
  mode_recolte VARCHAR(40),
  qualite VARCHAR(40),
  date_recolte DATE NOT NULL DEFAULT CURRENT_DATE,
  remarque TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_recolte_quantite_positive CHECK (quantite_recoltee > 0)
);

CREATE INDEX IF NOT EXISTS idx_recolte_parcelle ON recolte(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_recolte_exploitation ON recolte(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_recolte_date ON recolte(date_recolte);

-- 2. Table lot_recolte (stock de récolte)
CREATE TABLE IF NOT EXISTS lot_recolte (
  id_lot_recolte SERIAL PRIMARY KEY,
  id_recolte INT NOT NULL REFERENCES recolte(id_recolte) ON DELETE CASCADE,
  id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  numero_lot VARCHAR(30) NOT NULL UNIQUE,
  culture_snapshot VARCHAR(150) NOT NULL,
  variete_snapshot VARCHAR(150),
  quantite_initiale NUMERIC(12,3) NOT NULL,
  quantite_restante NUMERIC(12,3) NOT NULL,
  unite VARCHAR(40) NOT NULL,
  qualite VARCHAR(40),
  statut VARCHAR(20) DEFAULT 'disponible',
  emplacement_stockage VARCHAR(150),
  remarque TEXT,
  date_recolte DATE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_lot_recolte_quantite_positive CHECK (quantite_initiale > 0),
  CONSTRAINT chk_lot_recolte_restante_positive CHECK (quantite_restante >= 0),
  CONSTRAINT chk_lot_recolte_restante_inf_ou_egale_initiale CHECK (quantite_restante <= quantite_initiale)
);

CREATE INDEX IF NOT EXISTS idx_lot_recolte_parcelle ON lot_recolte(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_lot_recolte_statut ON lot_recolte(statut);
CREATE INDEX IF NOT EXISTS idx_lot_recolte_exploitation ON lot_recolte(id_exploitation);

-- 3. Modification table vente
ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS id_lot_recolte INT REFERENCES lot_recolte(id_lot_recolte) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS id_recolte INT REFERENCES recolte(id_recolte) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_vente_lot_recolte ON vente(id_lot_recolte);
CREATE INDEX IF NOT EXISTS idx_vente_recolte ON vente(id_recolte);

-- 4. Trigger updated_at pour recolte
CREATE OR REPLACE FUNCTION trg_update_recolte_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_recolte_updated_at ON recolte;
CREATE TRIGGER trg_recolte_updated_at
  BEFORE UPDATE ON recolte
  FOR EACH ROW
  EXECUTE FUNCTION trg_update_recolte_updated_at();

-- 5. Trigger updated_at pour lot_recolte
CREATE OR REPLACE FUNCTION trg_update_lot_recolte_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_lot_recolte_updated_at ON lot_recolte;
CREATE TRIGGER trg_lot_recolte_updated_at
  BEFORE UPDATE ON lot_recolte
  FOR EACH ROW
  EXECUTE FUNCTION trg_update_lot_recolte_updated_at();

-- END SOURCE: agrisense-backend/migrations/2026-05-25-recolte-stock-vente-refonte.sql

## 29. Migration : 2026-05-31-charges-vente.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-31-charges-vente.sql
-- Migration : Ajout des colonnes de charges de vente sur la table vente
-- Date : 2026-05-31

ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS cout_transport NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_emballage NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_commission NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_manutention NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS autres_charges_vente NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_charges_vente NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS montant_net_recu_mad NUMERIC(14,2);

-- Backfill : calculer total_charges_vente et montant_net_recu_mad pour les ventes existantes
UPDATE vente
SET total_charges_vente = COALESCE(cout_transport, 0) + COALESCE(cout_emballage, 0)
                          + COALESCE(cout_commission, 0) + COALESCE(cout_manutention, 0)
                          + COALESCE(autres_charges_vente, 0),
    montant_net_recu_mad = COALESCE(montant_total_recu_mad, 0) - (
      COALESCE(cout_transport, 0) + COALESCE(cout_emballage, 0)
      + COALESCE(cout_commission, 0) + COALESCE(cout_manutention, 0)
      + COALESCE(autres_charges_vente, 0)
    )
WHERE total_charges_vente IS NULL OR montant_net_recu_mad IS NULL;

-- Ajout de la colonne charges_vente dans analyse_economique
ALTER TABLE analyse_economique
  ADD COLUMN IF NOT EXISTS charges_vente NUMERIC(14,2) DEFAULT 0;

-- Backfill analyse_economique
UPDATE analyse_economique
SET charges_vente = 0
WHERE charges_vente IS NULL;

-- Index pour les agrégations économiques
CREATE INDEX IF NOT EXISTS idx_vente_charges ON vente(id_lot_recolte, total_charges_vente);

-- END SOURCE: agrisense-backend/migrations/2026-05-31-charges-vente.sql

## 30. Migration : 2026-05-31-stock-non-negative.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-05-31-stock-non-negative.sql
-- Migration : empêcher le stock négatif
ALTER TABLE stock
  DROP CONSTRAINT IF EXISTS chk_stock_quantite_non_negative;

ALTER TABLE stock
  ADD CONSTRAINT chk_stock_quantite_non_negative
  CHECK (COALESCE(quantite_stock, 0) >= 0);

-- END SOURCE: agrisense-backend/migrations/2026-05-31-stock-non-negative.sql

## 31. Migration : 2026-06-06-main-oeuvre-permanente-hybride.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-06-06-main-oeuvre-permanente-hybride.sql
CREATE TABLE IF NOT EXISTS referentiel_heures_main_oeuvre (
  id SERIAL PRIMARY KEY,
  culture VARCHAR(150) NOT NULL,
  operation VARCHAR(180) NOT NULL,
  systeme_conduite VARCHAR(120),
  heures_standard_par_ha NUMERIC(10,2),
  unite VARCHAR(20) DEFAULT 'h/ha',
  source TEXT,
  modifiable BOOLEAN DEFAULT TRUE,
  actif BOOLEAN DEFAULT TRUE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE referentiel_heures_main_oeuvre
  ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS operation_type VARCHAR(180);

UPDATE referentiel_heures_main_oeuvre
SET heures_reference_par_ha = COALESCE(heures_reference_par_ha, heures_standard_par_ha),
    operation_type = COALESCE(operation_type, operation)
WHERE heures_reference_par_ha IS NULL
   OR operation_type IS NULL;

ALTER TABLE operation_planifiee
  ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS heures_estimees_utilisateur_par_ha NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS heures_utilisees_par_ha NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS source_heures VARCHAR(30),
  ADD COLUMN IF NOT EXISTS surface_concernee NUMERIC(12,3),
  ADD COLUMN IF NOT EXISTS heures_prevues_totales NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS statut_heures VARCHAR(60),
  ADD COLUMN IF NOT EXISTS heures_travail_par_ha NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS heures_main_oeuvre_par_ha NUMERIC(10,2);

ALTER TABLE operation_agricole
  ADD COLUMN IF NOT EXISTS nombre_personnes_permanentes INT,
  ADD COLUMN IF NOT EXISTS heures_reelles_main_oeuvre_permanente NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS heures_reelles_disponibles BOOLEAN DEFAULT FALSE;

CREATE TABLE IF NOT EXISTS imputation_main_oeuvre_permanente (
  id SERIAL PRIMARY KEY,
  id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  id_campagne INT,
  id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE SET NULL,
  id_culture INT,
  culture VARCHAR(150),
  mois INT NOT NULL,
  annee INT NOT NULL,
  masse_salariale_mensuelle NUMERIC(14,2) DEFAULT 0,
  effort_prevu NUMERIC(14,2),
  effort_reel NUMERIC(14,2),
  effort_restant_prevu NUMERIC(14,2),
  effort_utilise_ratio NUMERIC(14,2),
  effort_total_utilise NUMERIC(14,2),
  ratio_utilise NUMERIC(12,6),
  cout_impute NUMERIC(14,2),
  statut_ratio VARCHAR(80),
  statut_imputation VARCHAR(80),
  methode_calcul VARCHAR(80) DEFAULT 'ABC_HYBRIDE_HEURES_HOMME_V1',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

ALTER TABLE imputation_main_oeuvre_permanente
  ADD COLUMN IF NOT EXISTS id_culture INT,
  ADD COLUMN IF NOT EXISTS culture VARCHAR(150),
  ADD COLUMN IF NOT EXISTS masse_salariale_mensuelle NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS effort_prevu NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS effort_reel NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS effort_restant_prevu NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS effort_utilise_ratio NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS effort_total_utilise NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS ratio_utilise NUMERIC(12,6),
  ADD COLUMN IF NOT EXISTS cout_impute NUMERIC(14,2),
  ADD COLUMN IF NOT EXISTS statut_ratio VARCHAR(80),
  ADD COLUMN IF NOT EXISTS statut_imputation VARCHAR(80),
  ADD COLUMN IF NOT EXISTS version_snapshot INT DEFAULT 1,
  ADD COLUMN IF NOT EXISTS ajustement_de_snapshot_id INT,
  ADD COLUMN IF NOT EXISTS effort_prevu_parcelle NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS effort_reel_parcelle NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS effort_prevu_total NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS effort_reel_total NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS poids_effort_prevu NUMERIC(12,6) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS poids_effort_reel NUMERIC(12,6) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS ecart_heures NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS ecart_heures_pourcentage NUMERIC(12,4),
  ADD COLUMN IF NOT EXISTS cout_impute_prevu NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_reel_recalcule NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS ecart_cout NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_non_affecte NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS statut VARCHAR(80);

CREATE INDEX IF NOT EXISTS idx_ref_heures_mo_lookup
  ON referentiel_heures_main_oeuvre(LOWER(culture), LOWER(operation), COALESCE(LOWER(systeme_conduite), ''));

CREATE INDEX IF NOT EXISTS idx_imputation_mo_perm_exploitation_annee
  ON imputation_main_oeuvre_permanente(id_exploitation, annee, mois);

CREATE INDEX IF NOT EXISTS idx_imputation_mo_perm_snapshot
  ON imputation_main_oeuvre_permanente(id_exploitation, annee, mois, id_parcelle, created_at DESC);

-- END SOURCE: agrisense-backend/migrations/2026-06-06-main-oeuvre-permanente-hybride.sql

## 32. Migration : 2026-06-07-cloture-parcelle-culture.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-06-07-cloture-parcelle-culture.sql
ALTER TABLE parcelle_culture
  ADD COLUMN IF NOT EXISTS campagne VARCHAR(120),
  ADD COLUMN IF NOT EXISTS statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
  ADD COLUMN IF NOT EXISTS date_cloture TIMESTAMP,
  ADD COLUMN IF NOT EXISTS cloturee_par VARCHAR(120),
  ADD COLUMN IF NOT EXISTS commentaire_cloture TEXT,
  ADD COLUMN IF NOT EXISTS statut_donnees_cloture VARCHAR(80),
  ADD COLUMN IF NOT EXISTS resultats_a_recalculer BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_reouverture TIMESTAMP,
  ADD COLUMN IF NOT EXISTS commentaire_reouverture TEXT;

UPDATE parcelle_culture
SET statut_campagne = COALESCE(statut_campagne, 'EN_COURS'),
    resultats_a_recalculer = COALESCE(resultats_a_recalculer, FALSE);

UPDATE parcelle_culture pc
SET campagne = COALESCE(pc.campagne, latest_plan.campagne)
FROM (
  SELECT DISTINCT ON (id_parcelle_culture)
         id_parcelle_culture,
         campagne
  FROM plan_cultural
  WHERE id_parcelle_culture IS NOT NULL
    AND NULLIF(TRIM(COALESCE(campagne, '')), '') IS NOT NULL
  ORDER BY id_parcelle_culture, created_at DESC NULLS LAST, id_plan DESC
) latest_plan
WHERE latest_plan.id_parcelle_culture = pc.id_parcelle_culture
  AND pc.campagne IS NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'chk_parcelle_culture_statut_campagne'
  ) THEN
    ALTER TABLE parcelle_culture
      ADD CONSTRAINT chk_parcelle_culture_statut_campagne
      CHECK (
        statut_campagne IN (
          'PLANIFIEE',
          'EN_COURS',
          'A_VERIFIER',
          'CLOTUREE'
        )
      );
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_parcelle_culture_statut_campagne
  ON parcelle_culture(statut_campagne);

CREATE INDEX IF NOT EXISTS idx_parcelle_culture_cloture
  ON parcelle_culture(id_parcelle, statut_campagne, date_cloture);

-- END SOURCE: agrisense-backend/migrations/2026-06-07-cloture-parcelle-culture.sql

## 33. Migration : 2026-06-07-vente-couts-unitaires.sql

-- BEGIN SOURCE: agrisense-backend/migrations/2026-06-07-vente-couts-unitaires.sql
-- ============================================================
-- MIGRATION : Couts unitaires des ventes
-- Date : 2026-06-07
-- Objectif :
--   - conserver un snapshot du cout de revient unitaire au moment de la vente ;
--   - calculer les charges de vente unitaires par poste ;
--   - exposer une marge unitaire brute et nette par ligne de vente.
-- ============================================================

ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS cout_transport_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_emballage_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_commission_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_manutention_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS autres_charges_vente_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS total_charges_vente_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_revient_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_total_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS marge_brute_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS marge_nette_unitaire_mad NUMERIC(14,4);

UPDATE vente
SET total_charges_vente = COALESCE(total_charges_vente, 0),
    montant_net_recu_mad = COALESCE(
      montant_net_recu_mad,
      COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))
        - COALESCE(total_charges_vente, 0)
    )
WHERE total_charges_vente IS NULL
   OR montant_net_recu_mad IS NULL;

WITH production_unit AS (
  SELECT
    lr.id_lot_recolte,
    CASE
      WHEN COALESCE(NULLIF(pr.quantite_produite, 0), NULLIF(lots.quantite_recoltee, 0), NULLIF(lr.quantite_initiale, 0), 0) > 0
       AND COALESCE(NULLIF(pr.cout_production, 0), operation_cost.cout_operations, 0) > 0
      THEN ROUND((
        COALESCE(NULLIF(pr.cout_production, 0), operation_cost.cout_operations, 0)
        / COALESCE(NULLIF(pr.quantite_produite, 0), NULLIF(lots.quantite_recoltee, 0), NULLIF(lr.quantite_initiale, 0))
      )::numeric, 4)
      ELSE NULL
    END AS cout_revient_unitaire
  FROM lot_recolte lr
  JOIN recolte r ON r.id_recolte = lr.id_recolte
  LEFT JOIN LATERAL (
    SELECT pr.id_produit, pr.quantite_produite, pr.cout_production
    FROM production pr
    WHERE pr.id_parcelle_culture = r.id_parcelle_culture
    ORDER BY pr.id_produit DESC
    LIMIT 1
  ) pr ON TRUE
  LEFT JOIN LATERAL (
    SELECT COALESCE(SUM(COALESCE(lr2.quantite_initiale, 0)), 0) AS quantite_recoltee
    FROM lot_recolte lr2
    JOIN recolte r2 ON r2.id_recolte = lr2.id_recolte
    WHERE r2.id_parcelle_culture = r.id_parcelle_culture
  ) lots ON TRUE
  LEFT JOIN LATERAL (
    SELECT COALESCE(SUM(COALESCE(src.cout_operation, 0)), 0) AS cout_operations
    FROM (
      SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
      FROM plan_operatoire po
      LEFT JOIN operation_agricole oa ON oa.id_plan = po.id_plan
      WHERE po.id_parcelle_culture = r.id_parcelle_culture
        AND oa.id_operation IS NOT NULL
      UNION
      SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
      FROM operation_agricole oa
      JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
      JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
      WHERE pc.id_parcelle_culture = r.id_parcelle_culture
        AND oa.id_plan IS NULL
    ) src
  ) operation_cost ON TRUE
)
UPDATE vente v
SET cout_transport_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_transport, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_emballage_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_emballage, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_commission_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_commission, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_manutention_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_manutention, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    autres_charges_vente_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.autres_charges_vente, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    total_charges_vente_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.total_charges_vente, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_revient_unitaire_mad = COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire),
    cout_total_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL AND COALESCE(v.quantite_vendue, 0) > 0
      THEN ROUND((COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) + (COALESCE(v.total_charges_vente, 0) / v.quantite_vendue))::numeric, 4)
      ELSE NULL
    END,
    marge_brute_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL
      THEN ROUND((COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0) - COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire))::numeric, 4)
      ELSE NULL
    END,
    marge_nette_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL AND COALESCE(v.quantite_vendue, 0) > 0
      THEN ROUND((COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0) - COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) - (COALESCE(v.total_charges_vente, 0) / v.quantite_vendue))::numeric, 4)
      ELSE NULL
    END
FROM production_unit pu
WHERE v.id_lot_recolte = pu.id_lot_recolte;

UPDATE vente
SET cout_transport_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_transport, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_emballage_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_emballage, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_commission_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_commission, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_manutention_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_manutention, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    autres_charges_vente_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(autres_charges_vente, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    total_charges_vente_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(total_charges_vente, 0) / quantite_vendue)::numeric, 4) ELSE NULL END
WHERE id_lot_recolte IS NULL;

CREATE INDEX IF NOT EXISTS idx_vente_couts_unitaires
  ON vente(id_lot_recolte, cout_revient_unitaire_mad, marge_nette_unitaire_mad);

-- END SOURCE: agrisense-backend/migrations/2026-06-07-vente-couts-unitaires.sql

## Note finale

Pour une redaction academique fiable, utiliser ce fichier comme reference de structure SQL et completer avec les services backend pour les methodes de calcul economique.