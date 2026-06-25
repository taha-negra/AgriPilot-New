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
