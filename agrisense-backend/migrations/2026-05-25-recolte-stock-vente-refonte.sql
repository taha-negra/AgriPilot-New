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
