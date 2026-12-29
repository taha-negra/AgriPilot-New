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
