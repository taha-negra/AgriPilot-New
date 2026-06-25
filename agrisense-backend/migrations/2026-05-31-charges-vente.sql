-- Migration : Ajout des colonnes de charges de vente sur la table vente
-- Date : 2026-05-31

ALTER TABLE vente
  ADD COLUMN IF NOT EXISTS cout_transport NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_emballage NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_commission NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS cout_manutention NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS autres_charges_vente NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_charges_vente NUMERIC(14,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS montant_net_recu_mad NUMERIC(14,2);

-- Backfill : calculer total_charges_vente et montant_net_recu_mad pour les ventes existantes
UPDATE vente
SET total_charges_vente = COALESCE(cout_transport, 0) + COALESCE(cout_emballage, 0)
                          + COALESCE(cout_commission, 0) + COALESCE(cout_manutention, 0)
                          + COALESCE(autres_charges_vente, 0),
    montant_net_recu_mad = COALESCE(montant_total_recu_mad, 0) - (
      COALESCE(cout_transport, 0) + COALESCE(cout_emballage, 0)
      + COALESCE(cout_commission, 0) + COALESCE(cout_manutention, 0)
      + COALESCE(autres_charges_vente, 0)
    )
WHERE total_charges_vente IS NULL OR montant_net_recu_mad IS NULL;

-- Ajout de la colonne charges_vente dans analyse_economique
ALTER TABLE analyse_economique
  ADD COLUMN IF NOT EXISTS charges_vente NUMERIC(14,2) DEFAULT 0;

-- Backfill analyse_economique
UPDATE analyse_economique
SET charges_vente = 0
WHERE charges_vente IS NULL;

-- Index pour les agrégations économiques
CREATE INDEX IF NOT EXISTS idx_vente_charges ON vente(id_lot_recolte, total_charges_vente);
