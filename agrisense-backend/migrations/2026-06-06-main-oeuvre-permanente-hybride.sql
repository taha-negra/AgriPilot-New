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
