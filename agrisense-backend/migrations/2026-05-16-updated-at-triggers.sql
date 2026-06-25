-- 2026-05-16 - Triggers automatiques pour la colonne updated_at
--
-- Plusieurs tables ont une colonne `updated_at` avec un DEFAULT CURRENT_TIMESTAMP
-- mais elle n'est jamais mise a jour automatiquement quand une ligne est modifiee.
-- Ce script ajoute une fonction generique + un trigger BEFORE UPDATE sur chaque
-- table concernee pour que `updated_at` reflete la date de la derniere modification.

BEGIN;

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at := CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Liste des tables ayant une colonne updated_at (extraite via information_schema).
DO $$
DECLARE
  target_tables text[] := ARRAY[
    'equipement_materiel',
    'fertilisant_reference',
    'main_oeuvre',
    'materiel_reference',
    'operation_equipement',
    'operation_planifiee',
    'plan_cultural',
    'stade_planifie'
  ];
  t text;
BEGIN
  FOREACH t IN ARRAY target_tables LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I;', t, t);
    EXECUTE format(
      'CREATE TRIGGER trg_%I_updated_at BEFORE UPDATE ON %I FOR EACH ROW EXECUTE FUNCTION set_updated_at();',
      t, t
    );
  END LOOP;
END $$;

COMMIT;
