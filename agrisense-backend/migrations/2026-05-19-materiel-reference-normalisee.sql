-- 2026-05-19 - Colonnes de reference technico-economique normalisee
--
-- Les lignes du referentiel sont seedées par EquipementService.ensureSchema()
-- au demarrage du backend afin de rester synchronisees avec l'API.

ALTER TABLE materiel_reference
  ADD COLUMN IF NOT EXISTS type_materiel VARCHAR(60),
  ADD COLUMN IF NOT EXISTS puissance_reference_ch VARCHAR(80),
  ADD COLUMN IF NOT EXISTS consommation_reference_libelle VARCHAR(120),
  ADD COLUMN IF NOT EXISTS taux_amortissement_reference_pct NUMERIC(8,2),
  ADD COLUMN IF NOT EXISTS taux_reparation_reference_pct NUMERIC(8,2);

