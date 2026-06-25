-- Migration : empêcher le stock négatif
ALTER TABLE stock
  DROP CONSTRAINT IF EXISTS chk_stock_quantite_non_negative;

ALTER TABLE stock
  ADD CONSTRAINT chk_stock_quantite_non_negative
  CHECK (COALESCE(quantite_stock, 0) >= 0);
