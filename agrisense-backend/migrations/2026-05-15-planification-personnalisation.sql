ALTER TABLE plan_cultural
  ADD COLUMN IF NOT EXISTS type_plan VARCHAR(40) DEFAULT 'itineraire_suggere';

ALTER TABLE plan_cultural
  ADD COLUMN IF NOT EXISTS origine_plan VARCHAR(40);

ALTER TABLE plan_cultural
  ALTER COLUMN date_j0_choisie DROP NOT NULL;

ALTER TABLE plan_cultural
  ALTER COLUMN situation_culture DROP NOT NULL;

ALTER TABLE operation_planifiee
  ADD COLUMN IF NOT EXISTS source_operation VARCHAR(40) DEFAULT 'suggeree_modele',
  ADD COLUMN IF NOT EXISTS date_cible_suggeree DATE,
  ADD COLUMN IF NOT EXISTS fenetre_recommandee_debut DATE,
  ADD COLUMN IF NOT EXISTS fenetre_recommandee_fin DATE,
  ADD COLUMN IF NOT EXISTS date_planifiee_utilisateur DATE,
  ADD COLUMN IF NOT EXISTS fenetre_planifiee_debut DATE,
  ADD COLUMN IF NOT EXISTS fenetre_planifiee_fin DATE,
  ADD COLUMN IF NOT EXISTS est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS note_utilisateur TEXT,
  ADD COLUMN IF NOT EXISTS actif_dans_plan BOOLEAN DEFAULT TRUE,
  ADD COLUMN IF NOT EXISTS ordre_affichage INT;

ALTER TABLE operation_planifiee
  ALTER COLUMN type_declenchement DROP NOT NULL;

UPDATE operation_planifiee
SET date_cible_suggeree = COALESCE(date_cible_suggeree, date_cible_calculee),
    fenetre_recommandee_debut = COALESCE(fenetre_recommandee_debut, date_debut_calculee),
    fenetre_recommandee_fin = COALESCE(fenetre_recommandee_fin, date_fin_calculee),
    date_planifiee_utilisateur = COALESCE(date_planifiee_utilisateur, date_cible_calculee),
    fenetre_planifiee_debut = COALESCE(fenetre_planifiee_debut, date_debut_calculee),
    fenetre_planifiee_fin = COALESCE(fenetre_planifiee_fin, date_fin_calculee),
    source_operation = COALESCE(source_operation, 'suggeree_modele'),
    date_modifiee_par_utilisateur = COALESCE(date_modifiee_par_utilisateur, est_modifiee_par_utilisateur, FALSE),
    date_hors_fenetre_recommandee = COALESCE(date_hors_fenetre_recommandee, est_hors_fenetre_recommandee, FALSE),
    actif_dans_plan = COALESCE(actif_dans_plan, TRUE);

UPDATE operation_planifiee
SET source_operation = 'ajoutee_par_utilisateur'
WHERE source_operation IN ('ajoutee_manuellement', 'planification_manuelle');

UPDATE plan_cultural
SET origine_plan = COALESCE(
  origine_plan,
  CASE
    WHEN type_plan = 'planning_manuel' THEN 'cree_manuellement'
    ELSE 'genere_par_suggestion'
  END
);
