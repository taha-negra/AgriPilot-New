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
  cout_production_unitaire_mad NUMERIC(14,4),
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

CREATE TABLE IF NOT EXISTS sensor_api_source (
  id SERIAL PRIMARY KEY,
  user_id INT REFERENCES exploitant(id_exploitant) ON DELETE SET NULL,
  exploitation_id INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  source_name VARCHAR(180) NOT NULL,
  provider_name VARCHAR(120),
  base_url TEXT NOT NULL,
  farm_external_id VARCHAR(120),
  farm_param_name VARCHAR(80) DEFAULT 'farm_id',
  auth_type VARCHAR(40) DEFAULT 'api_key_header',
  auth_header_name VARCHAR(120) DEFAULT 'x-api-key',
  api_key_encrypted TEXT NOT NULL,
  latest_endpoint VARCHAR(220) DEFAULT '/latest',
  sensors_endpoint VARCHAR(220) DEFAULT '/sensors',
  readings_endpoint VARCHAR(220) DEFAULT '/readings',
  reading_values_endpoint VARCHAR(220) DEFAULT '/reading-values',
  parameter_names JSONB DEFAULT '["farm_id","sensor_id","reading_id","date_start","date_end"]'::jsonb,
  is_active BOOLEAN DEFAULT TRUE,
  last_test_status VARCHAR(40),
  last_test_message TEXT,
  last_test_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS iot_sensor (
  id SERIAL PRIMARY KEY,
  source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
  external_sensor_id VARCHAR(160) NOT NULL,
  name VARCHAR(220),
  type VARCHAR(160),
  location TEXT,
  unit VARCHAR(40),
  status VARCHAR(60),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (source_id, external_sensor_id)
);

CREATE TABLE IF NOT EXISTS iot_reading_type (
  id SERIAL PRIMARY KEY,
  source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
  sensor_id INT REFERENCES iot_sensor(id) ON DELETE CASCADE,
  external_reading_id VARCHAR(160),
  label VARCHAR(220),
  type VARCHAR(160),
  unit VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (source_id, sensor_id, external_reading_id, label, type)
);

CREATE TABLE IF NOT EXISTS iot_sensor_value (
  id SERIAL PRIMARY KEY,
  sensor_id INT NOT NULL REFERENCES iot_sensor(id) ON DELETE CASCADE,
  reading_type VARCHAR(220),
  value NUMERIC(18,6),
  unit VARCHAR(40),
  measured_at TIMESTAMP,
  synced_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (sensor_id, reading_type, measured_at)
);

CREATE TABLE IF NOT EXISTS chatbot (
  id_interaction SERIAL PRIMARY KEY,
  id_exploitant INT NOT NULL REFERENCES exploitant(id_exploitant) ON DELETE CASCADE,
  conversation_id TEXT,
  conversation_title TEXT,
  conversation_created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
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

ALTER TABLE chatbot
  ADD COLUMN IF NOT EXISTS conversation_id TEXT,
  ADD COLUMN IF NOT EXISTS conversation_title TEXT,
  ADD COLUMN IF NOT EXISTS conversation_created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

UPDATE chatbot
SET conversation_id = 'legacy-' || id_interaction::text,
    conversation_title = COALESCE(
      conversation_title,
      NULLIF(SUBSTRING(question_utilisateur FROM 1 FOR 80), ''),
      'Conversation'
    ),
    conversation_created_at = COALESCE(conversation_created_at, date_interaction, CURRENT_TIMESTAMP)
WHERE conversation_id IS NULL OR conversation_id = '';

CREATE INDEX IF NOT EXISTS idx_chatbot_conversation_id ON chatbot(conversation_id);
CREATE INDEX IF NOT EXISTS idx_chatbot_exploitant_conversation
  ON chatbot(id_exploitant, conversation_id, date_interaction);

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
CREATE INDEX IF NOT EXISTS idx_sensor_api_source_exploitation ON sensor_api_source(exploitation_id);
CREATE INDEX IF NOT EXISTS idx_iot_sensor_source ON iot_sensor(source_id);
CREATE INDEX IF NOT EXISTS idx_iot_sensor_value_sensor ON iot_sensor_value(sensor_id, measured_at DESC);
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
