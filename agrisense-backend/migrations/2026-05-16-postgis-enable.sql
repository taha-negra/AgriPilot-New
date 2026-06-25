-- 2026-05-16 - Activation de PostGIS et stockage natif des polygones parcelles
--
-- Decision : on ne supprime PAS la colonne JSONB coordonnees_polygone existante,
-- on ajoute une colonne complementaire `geom GEOGRAPHY(POLYGON, 4326)` qui est
-- alimentee automatiquement depuis le JSONB lors des INSERT/UPDATE.
-- Cela permet :
--   - de calculer la superficie exacte en hectares cote DB via ST_Area
--   - de preparer les requetes spatiales futures (intersection, distance, etc.)
--   - sans casser la logique Flutter actuelle qui lit/ecrit le JSONB GeoJSON.

BEGIN;

CREATE EXTENSION IF NOT EXISTS postgis;

-- Colonne geographique : SRID 4326 = WGS84 (latitude/longitude standard GPS)
ALTER TABLE parcelle
  ADD COLUMN IF NOT EXISTS geom GEOGRAPHY(POLYGON, 4326);

-- Index spatial pour les futures requetes (ST_Intersects, ST_DWithin, ...)
CREATE INDEX IF NOT EXISTS idx_parcelle_geom ON parcelle USING GIST (geom);

-- Fonction de synchronisation : convertit le JSONB GeoJSON en geometry PostGIS.
-- Robuste aux entrees mal formees : si la conversion echoue, on stocke NULL plutot
-- que d'annuler l'INSERT/UPDATE (le JSONB reste la source de verite).
CREATE OR REPLACE FUNCTION parcelle_sync_geom()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.coordonnees_polygone IS NULL THEN
    NEW.geom := NULL;
    RETURN NEW;
  END IF;
  BEGIN
    NEW.geom := ST_SetSRID(
      ST_GeomFromGeoJSON(NEW.coordonnees_polygone::text),
      4326
    )::geography;
  EXCEPTION WHEN OTHERS THEN
    NEW.geom := NULL;
  END;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_parcelle_sync_geom ON parcelle;
CREATE TRIGGER trg_parcelle_sync_geom
  BEFORE INSERT OR UPDATE OF coordonnees_polygone ON parcelle
  FOR EACH ROW EXECUTE FUNCTION parcelle_sync_geom();

-- Backfill : peuple geom pour toutes les parcelles existantes qui ont un JSONB valide.
UPDATE parcelle p
SET coordonnees_polygone = coordonnees_polygone
WHERE coordonnees_polygone IS NOT NULL AND geom IS NULL;

COMMIT;
