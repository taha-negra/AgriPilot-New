-- 2026-05-25 - Table d'audit minimale pour tracabilite
--
-- Permet de suivre les modifications critiques sur les tables metier.
-- A completer par des triggers si necessaire.

BEGIN;

CREATE TABLE IF NOT EXISTS audit_log (
  id_audit SERIAL PRIMARY KEY,
  table_name VARCHAR(80) NOT NULL,
  record_id INTEGER NOT NULL,
  action VARCHAR(10) NOT NULL CHECK (action IN ('INSERT', 'UPDATE', 'DELETE')),
  old_values JSONB,
  new_values JSONB,
  changed_by INTEGER,
  changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_audit_table_record ON audit_log(table_name, record_id);
CREATE INDEX IF NOT EXISTS idx_audit_changed_at ON audit_log(changed_at);

COMMIT;
