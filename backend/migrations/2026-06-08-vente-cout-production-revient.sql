-- ============================================================
-- MIGRATION : Separation cout de production / cout de revient
-- Date : 2026-06-08
-- Objectif :
--   - cout_production_unitaire_mad = operations + imputation main-d'oeuvre permanente ;
--   - cout_revient_unitaire_mad = cout de production + charges de vente unitaires ;
--   - cout_total_unitaire_mad reste un alias de compatibilite du cout de revient.
-- ============================================================

ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS cout_production_unitaire_mad NUMERIC(14,4);

UPDATE vente
SET cout_production_unitaire_mad = COALESCE(
      cout_production_unitaire_mad,
      CASE
        WHEN cout_total_unitaire_mad IS NOT NULL
         AND total_charges_vente_unitaire_mad IS NOT NULL
        THEN ROUND((cout_total_unitaire_mad - total_charges_vente_unitaire_mad)::numeric, 4)
        ELSE cout_revient_unitaire_mad
      END
    ),
    cout_revient_unitaire_mad = CASE
      WHEN cout_total_unitaire_mad IS NOT NULL THEN cout_total_unitaire_mad
      WHEN cout_revient_unitaire_mad IS NOT NULL
       AND total_charges_vente_unitaire_mad IS NOT NULL
      THEN ROUND((cout_revient_unitaire_mad + total_charges_vente_unitaire_mad)::numeric, 4)
      ELSE cout_revient_unitaire_mad
    END,
    cout_total_unitaire_mad = COALESCE(
      cout_total_unitaire_mad,
      CASE
        WHEN cout_revient_unitaire_mad IS NOT NULL
         AND total_charges_vente_unitaire_mad IS NOT NULL
        THEN ROUND((cout_revient_unitaire_mad + total_charges_vente_unitaire_mad)::numeric, 4)
        ELSE cout_revient_unitaire_mad
      END
    );

UPDATE vente
SET marge_brute_unitaire_mad = CASE
      WHEN cout_production_unitaire_mad IS NOT NULL
      THEN ROUND((COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0) - cout_production_unitaire_mad)::numeric, 4)
      ELSE NULL
    END,
    marge_nette_unitaire_mad = CASE
      WHEN cout_revient_unitaire_mad IS NOT NULL
      THEN ROUND((COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0) - cout_revient_unitaire_mad)::numeric, 4)
      ELSE NULL
    END
WHERE cout_production_unitaire_mad IS NOT NULL
   OR cout_revient_unitaire_mad IS NOT NULL;
