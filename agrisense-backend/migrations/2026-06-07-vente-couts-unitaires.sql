-- ============================================================
-- MIGRATION : Couts unitaires des ventes
-- Date : 2026-06-07
-- Objectif :
--   - conserver un snapshot du cout de revient unitaire au moment de la vente ;
--   - calculer les charges de vente unitaires par poste ;
--   - exposer une marge unitaire brute et nette par ligne de vente.
-- ============================================================

ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS cout_transport_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_emballage_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_commission_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_manutention_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS autres_charges_vente_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS total_charges_vente_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_revient_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS cout_total_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS marge_brute_unitaire_mad NUMERIC(14,4),
  ADD COLUMN IF NOT EXISTS marge_nette_unitaire_mad NUMERIC(14,4);

UPDATE vente
SET total_charges_vente = COALESCE(total_charges_vente, 0),
    montant_net_recu_mad = COALESCE(
      montant_net_recu_mad,
      COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))
        - COALESCE(total_charges_vente, 0)
    )
WHERE total_charges_vente IS NULL
   OR montant_net_recu_mad IS NULL;

WITH production_unit AS (
  SELECT
    lr.id_lot_recolte,
    CASE
      WHEN COALESCE(NULLIF(pr.quantite_produite, 0), NULLIF(lots.quantite_recoltee, 0), NULLIF(lr.quantite_initiale, 0), 0) > 0
       AND COALESCE(NULLIF(pr.cout_production, 0), operation_cost.cout_operations, 0) > 0
      THEN ROUND((
        COALESCE(NULLIF(pr.cout_production, 0), operation_cost.cout_operations, 0)
        / COALESCE(NULLIF(pr.quantite_produite, 0), NULLIF(lots.quantite_recoltee, 0), NULLIF(lr.quantite_initiale, 0))
      )::numeric, 4)
      ELSE NULL
    END AS cout_revient_unitaire
  FROM lot_recolte lr
  JOIN recolte r ON r.id_recolte = lr.id_recolte
  LEFT JOIN LATERAL (
    SELECT pr.id_produit, pr.quantite_produite, pr.cout_production
    FROM production pr
    WHERE pr.id_parcelle_culture = r.id_parcelle_culture
    ORDER BY pr.id_produit DESC
    LIMIT 1
  ) pr ON TRUE
  LEFT JOIN LATERAL (
    SELECT COALESCE(SUM(COALESCE(lr2.quantite_initiale, 0)), 0) AS quantite_recoltee
    FROM lot_recolte lr2
    JOIN recolte r2 ON r2.id_recolte = lr2.id_recolte
    WHERE r2.id_parcelle_culture = r.id_parcelle_culture
  ) lots ON TRUE
  LEFT JOIN LATERAL (
    SELECT COALESCE(SUM(COALESCE(src.cout_operation, 0)), 0) AS cout_operations
    FROM (
      SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
      FROM plan_operatoire po
      LEFT JOIN operation_agricole oa ON oa.id_plan = po.id_plan
      WHERE po.id_parcelle_culture = r.id_parcelle_culture
        AND oa.id_operation IS NOT NULL
      UNION
      SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
      FROM operation_agricole oa
      JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
      JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
      WHERE pc.id_parcelle_culture = r.id_parcelle_culture
        AND oa.id_plan IS NULL
    ) src
  ) operation_cost ON TRUE
)
UPDATE vente v
SET cout_transport_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_transport, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_emballage_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_emballage, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_commission_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_commission, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_manutention_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.cout_manutention, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    autres_charges_vente_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.autres_charges_vente, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    total_charges_vente_unitaire_mad = CASE WHEN COALESCE(v.quantite_vendue, 0) > 0 THEN ROUND((COALESCE(v.total_charges_vente, 0) / v.quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_revient_unitaire_mad = COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire),
    cout_total_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL AND COALESCE(v.quantite_vendue, 0) > 0
      THEN ROUND((COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) + (COALESCE(v.total_charges_vente, 0) / v.quantite_vendue))::numeric, 4)
      ELSE NULL
    END,
    marge_brute_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL
      THEN ROUND((COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0) - COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire))::numeric, 4)
      ELSE NULL
    END,
    marge_nette_unitaire_mad = CASE
      WHEN COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) IS NOT NULL AND COALESCE(v.quantite_vendue, 0) > 0
      THEN ROUND((COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0) - COALESCE(v.cout_revient_unitaire_mad, pu.cout_revient_unitaire) - (COALESCE(v.total_charges_vente, 0) / v.quantite_vendue))::numeric, 4)
      ELSE NULL
    END
FROM production_unit pu
WHERE v.id_lot_recolte = pu.id_lot_recolte;

UPDATE vente
SET cout_transport_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_transport, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_emballage_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_emballage, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_commission_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_commission, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    cout_manutention_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(cout_manutention, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    autres_charges_vente_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(autres_charges_vente, 0) / quantite_vendue)::numeric, 4) ELSE NULL END,
    total_charges_vente_unitaire_mad = CASE WHEN COALESCE(quantite_vendue, 0) > 0 THEN ROUND((COALESCE(total_charges_vente, 0) / quantite_vendue)::numeric, 4) ELSE NULL END
WHERE id_lot_recolte IS NULL;

CREATE INDEX IF NOT EXISTS idx_vente_couts_unitaires
  ON vente(id_lot_recolte, cout_revient_unitaire_mad, marge_nette_unitaire_mad);
