ALTER TABLE parcelle_culture
ADD COLUMN IF NOT EXISTS mode_traitement_meme_culture VARCHAR(40),
ADD COLUMN IF NOT EXISTS groupe_traitement_meme_culture VARCHAR(120);
