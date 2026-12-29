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
