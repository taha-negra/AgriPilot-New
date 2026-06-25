-- 2026-05-17 - Ajout d'une colonne photo_url pour la main d'oeuvre.
--
-- Stocke soit une URL distante (https://...) soit un data URL base64 inline
-- ('data:image/jpeg;base64,...') pour une persistance simple sans serveur de
-- fichiers dedie. Pour la demo PFE, on accepte les data URLs (~ 100 a 500 KB)
-- ce qui evite de gerer un stockage objet additionnel.
--
-- En production reelle, on basculerait vers un stockage S3/MinIO + url signee.

BEGIN;

ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS photo_url TEXT;

COMMENT ON COLUMN main_oeuvre.photo_url IS
  'URL ou data URL base64 de la photo de l''ouvrier. Optionnel.';

COMMIT;
