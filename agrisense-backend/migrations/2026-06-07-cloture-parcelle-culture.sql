ALTER TABLE parcelle_culture
  ADD COLUMN IF NOT EXISTS campagne VARCHAR(120),
  ADD COLUMN IF NOT EXISTS statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
  ADD COLUMN IF NOT EXISTS date_cloture TIMESTAMP,
  ADD COLUMN IF NOT EXISTS cloturee_par VARCHAR(120),
  ADD COLUMN IF NOT EXISTS commentaire_cloture TEXT,
  ADD COLUMN IF NOT EXISTS statut_donnees_cloture VARCHAR(80),
  ADD COLUMN IF NOT EXISTS resultats_a_recalculer BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_reouverture TIMESTAMP,
  ADD COLUMN IF NOT EXISTS commentaire_reouverture TEXT;

UPDATE parcelle_culture
SET statut_campagne = COALESCE(statut_campagne, 'EN_COURS'),
    resultats_a_recalculer = COALESCE(resultats_a_recalculer, FALSE);

UPDATE parcelle_culture pc
SET campagne = COALESCE(pc.campagne, latest_plan.campagne)
FROM (
  SELECT DISTINCT ON (id_parcelle_culture)
         id_parcelle_culture,
         campagne
  FROM plan_cultural
  WHERE id_parcelle_culture IS NOT NULL
    AND NULLIF(TRIM(COALESCE(campagne, '')), '') IS NOT NULL
  ORDER BY id_parcelle_culture, created_at DESC NULLS LAST, id_plan DESC
) latest_plan
WHERE latest_plan.id_parcelle_culture = pc.id_parcelle_culture
  AND pc.campagne IS NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'chk_parcelle_culture_statut_campagne'
  ) THEN
    ALTER TABLE parcelle_culture
      ADD CONSTRAINT chk_parcelle_culture_statut_campagne
      CHECK (
        statut_campagne IN (
          'PLANIFIEE',
          'EN_COURS',
          'A_VERIFIER',
          'CLOTUREE'
        )
      );
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_parcelle_culture_statut_campagne
  ON parcelle_culture(statut_campagne);

CREATE INDEX IF NOT EXISTS idx_parcelle_culture_cloture
  ON parcelle_culture(id_parcelle, statut_campagne, date_cloture);
