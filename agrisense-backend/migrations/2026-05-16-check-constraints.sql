-- 2026-05-16 - Contraintes CHECK pour preserver l'integrite metier
--
-- Ajoute des contraintes au niveau base pour empecher l'enregistrement de
-- valeurs aberrantes (coordonnees GPS hors plage, superficies nulles ou
-- negatives, fenetres temporelles incoherentes).
-- Le ValidationPipe NestJS verifie deja ces regles cote API, mais on les
-- duplique au niveau SQL pour proteger contre :
--   - les scripts qui inserent en direct (seed, scripts de demo)
--   - une eventuelle migration future qui rebranche un autre frontend
--   - les bugs cote backend qui passeraient par accident

BEGIN;

-- Coordonnees GPS dans les plages valides (autorise NULL)
ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_lat;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_lat
  CHECK (latitude IS NULL OR (latitude BETWEEN -90 AND 90));

ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_long;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_long
  CHECK (longitude IS NULL OR (longitude BETWEEN -180 AND 180));

-- Superficies strictement positives (autorise NULL pour parcelles sans surface saisie)
ALTER TABLE exploitation
  DROP CONSTRAINT IF EXISTS chk_exploitation_surface_positive;
ALTER TABLE exploitation
  ADD CONSTRAINT chk_exploitation_surface_positive
  CHECK (superficie_exp IS NULL OR superficie_exp > 0);

ALTER TABLE parcelle
  DROP CONSTRAINT IF EXISTS chk_parcelle_surface_positive;
ALTER TABLE parcelle
  ADD CONSTRAINT chk_parcelle_surface_positive
  CHECK (superficie_parcelle IS NULL OR superficie_parcelle > 0);

-- Coherence des fenetres temporelles : date_debut <= date_fin
-- (uniquement quand les deux valeurs sont presentes ; les tables tolerent NULL)
ALTER TABLE operation_planifiee
  DROP CONSTRAINT IF EXISTS chk_op_planifiee_dates;
ALTER TABLE operation_planifiee
  ADD CONSTRAINT chk_op_planifiee_dates
  CHECK (
    date_debut_calculee IS NULL
    OR date_fin_calculee IS NULL
    OR date_debut_calculee <= date_fin_calculee
  );

COMMIT;
