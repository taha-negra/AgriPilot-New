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
