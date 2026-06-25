ALTER TABLE main_oeuvre
ADD COLUMN IF NOT EXISTS id_main_oeuvre SERIAL,
ADD COLUMN IF NOT EXISTS type_main_oeuvre VARCHAR(40) DEFAULT 'permanent',
ADD COLUMN IF NOT EXISTS nom VARCHAR(120),
ADD COLUMN IF NOT EXISTS prenom VARCHAR(120),
ADD COLUMN IF NOT EXISTS telephone VARCHAR(40),
ADD COLUMN IF NOT EXISTS poste_ou_role VARCHAR(160),
ADD COLUMN IF NOT EXISTS date_entree DATE,
ADD COLUMN IF NOT EXISTS salaire_mensuel NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS heures_mensuelles_reference NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS cout_horaire_direct NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS cout_horaire_calcule NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS mode_remuneration_defaut VARCHAR(60),
ADD COLUMN IF NOT EXISTS tarif_defaut NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS tache_habituelle VARCHAR(160),
ADD COLUMN IF NOT EXISTS actif BOOLEAN DEFAULT TRUE,
ADD COLUMN IF NOT EXISTS remarque TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

UPDATE main_oeuvre
SET
  type_main_oeuvre = COALESCE(type_main_oeuvre, 'permanent'),
  nom = COALESCE(nom, nom_mo),
  poste_ou_role = COALESCE(poste_ou_role, poste),
  cout_horaire_direct = COALESCE(cout_horaire_direct, cout),
  mode_remuneration_defaut = COALESCE(mode_remuneration_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN 'horaire' ELSE type_mo END),
  tarif_defaut = COALESCE(tarif_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN NULL ELSE cout END),
  tache_habituelle = COALESCE(tache_habituelle, poste),
  actif = COALESCE(actif, TRUE)
WHERE nom IS NULL
   OR poste_ou_role IS NULL
   OR mode_remuneration_defaut IS NULL
   OR tarif_defaut IS NULL
   OR tache_habituelle IS NULL
   OR cout_horaire_direct IS NULL
   OR actif IS NULL;

ALTER TABLE operation_agricole
ADD COLUMN IF NOT EXISTS cout_main_oeuvre NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_equipement NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_intrants NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS cout_autres NUMERIC(12,2) DEFAULT 0;

ALTER TABLE operation_main_oeuvre
ADD COLUMN IF NOT EXISTS id_operation_main_oeuvre SERIAL,
ADD COLUMN IF NOT EXISTS id_main_oeuvre INTEGER,
ADD COLUMN IF NOT EXISTS type_intervenant_snapshot VARCHAR(40),
ADD COLUMN IF NOT EXISTS nom_snapshot VARCHAR(180),
ADD COLUMN IF NOT EXISTS tache VARCHAR(120),
ADD COLUMN IF NOT EXISTS mode_remuneration VARCHAR(60),
ADD COLUMN IF NOT EXISTS tarif_snapshot NUMERIC(12,2),
ADD COLUMN IF NOT EXISTS duree_heures_imputee NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS nombre_jours_imputes NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS nombre_ouvriers NUMERIC(8,2),
ADD COLUMN IF NOT EXISTS quantite_facturee NUMERIC(12,3),
ADD COLUMN IF NOT EXISTS cout_total NUMERIC(12,2) DEFAULT 0,
ADD COLUMN IF NOT EXISTS remarque TEXT,
ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'operation_main_oeuvre_pkey'
  ) THEN
    ALTER TABLE operation_main_oeuvre DROP CONSTRAINT operation_main_oeuvre_pkey;
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'operation_main_oeuvre_id_pk'
  ) THEN
    ALTER TABLE operation_main_oeuvre
    ADD CONSTRAINT operation_main_oeuvre_id_pk PRIMARY KEY (id_operation_main_oeuvre);
  END IF;
END $$;

ALTER TABLE operation_main_oeuvre
ALTER COLUMN cin DROP NOT NULL;

-- Le LEFT JOIN main_oeuvre sur omo.cin n'est pas autorise dans un UPDATE...FROM
-- standard Postgres (le target table ne peut pas etre reference dans le FROM).
-- On extrait d'abord les donnees via un sous-select avant de mettre a jour.
UPDATE operation_main_oeuvre omo
SET
  type_intervenant_snapshot = COALESCE(omo.type_intervenant_snapshot, src.mo_type, 'permanent'),
  id_main_oeuvre = COALESCE(omo.id_main_oeuvre, src.mo_id),
  nom_snapshot = COALESCE(omo.nom_snapshot, src.mo_nom),
  tache = COALESCE(omo.tache, src.mo_poste, 'Main-d''oeuvre'),
  mode_remuneration = COALESCE(omo.mode_remuneration, 'horaire'),
  tarif_snapshot = COALESCE(omo.tarif_snapshot, src.mo_cout, 0),
  duree_heures_imputee = COALESCE(omo.duree_heures_imputee, src.oa_duree_heures, src.oa_duree_operation, 0),
  nombre_jours_imputes = COALESCE(omo.nombre_jours_imputes, src.oa_nombre_jours, 1),
  nombre_ouvriers = COALESCE(omo.nombre_ouvriers, 1),
  cout_total = COALESCE(
    omo.cout_total,
    COALESCE(src.oa_duree_heures, src.oa_duree_operation, 0) * COALESCE(src.mo_cout, 0)
  )
FROM (
  SELECT
    omo2.id_operation_main_oeuvre,
    oa.duree_heures AS oa_duree_heures,
    oa.duree_operation AS oa_duree_operation,
    oa.nombre_jours AS oa_nombre_jours,
    mo.type_main_oeuvre AS mo_type,
    mo.id_main_oeuvre AS mo_id,
    mo.nom_mo AS mo_nom,
    mo.poste AS mo_poste,
    mo.cout AS mo_cout
  FROM operation_main_oeuvre omo2
  JOIN operation_agricole oa ON oa.id_operation = omo2.id_operation
  LEFT JOIN main_oeuvre mo ON mo.cin = omo2.cin
) AS src
WHERE src.id_operation_main_oeuvre = omo.id_operation_main_oeuvre;
