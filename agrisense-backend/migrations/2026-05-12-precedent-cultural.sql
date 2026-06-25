ALTER TABLE parcelle_culture
ADD COLUMN IF NOT EXISTS precedent_cultural VARCHAR(120);
