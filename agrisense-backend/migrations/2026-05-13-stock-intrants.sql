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
