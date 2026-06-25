-- 2026-05-25 - Cles etrangeres manquantes sur tables de liaison
--
-- Certaines colonnes de reference n'avaient pas de contrainte FK,
-- permettant des orphelins si l'enregistrement parent est supprime.

BEGIN;

-- operation_main_oeuvre -> main_oeuvre
ALTER TABLE operation_main_oeuvre
  DROP CONSTRAINT IF EXISTS fk_operation_mo_main_oeuvre;
ALTER TABLE operation_main_oeuvre
  ADD CONSTRAINT fk_operation_mo_main_oeuvre
  FOREIGN KEY (id_main_oeuvre) REFERENCES main_oeuvre(id_main_oeuvre)
  ON DELETE SET NULL;

-- operation_equipement -> materiel_reference
ALTER TABLE operation_equipement
  DROP CONSTRAINT IF EXISTS fk_opeq_materiel_reference;
ALTER TABLE operation_equipement
  ADD CONSTRAINT fk_opeq_materiel_reference
  FOREIGN KEY (id_materiel_reference) REFERENCES materiel_reference(id_materiel_reference)
  ON DELETE SET NULL;

-- operation_equipement -> carburant_stock
ALTER TABLE operation_equipement
  DROP CONSTRAINT IF EXISTS fk_opeq_carburant_stock;
ALTER TABLE operation_equipement
  ADD CONSTRAINT fk_opeq_carburant_stock
  FOREIGN KEY (id_article_stock_carburant) REFERENCES carburant_stock(id_carburant)
  ON DELETE SET NULL;

COMMIT;
