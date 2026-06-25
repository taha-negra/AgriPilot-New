-- Champs complémentaires pour le calcul des machines agricoles d'occasion.
-- Le coût d'entretien annuel reste stocké en snapshot dans equipement_materiel.

ALTER TABLE equipement_materiel
  ADD COLUMN IF NOT EXISTS heures_utilisation_avant_achat NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS majoration_reparation_occasion_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS cout_remise_etat_initiale_mad NUMERIC(14,2) DEFAULT 0;
