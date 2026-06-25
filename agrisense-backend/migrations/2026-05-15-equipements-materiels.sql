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
