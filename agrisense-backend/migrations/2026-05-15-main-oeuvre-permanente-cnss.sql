ALTER TABLE main_oeuvre
  ADD COLUMN IF NOT EXISTS fonction VARCHAR(160),
  ADD COLUMN IF NOT EXISTS fonction_autre VARCHAR(160),
  ADD COLUMN IF NOT EXISTS date_debut DATE,
  ADD COLUMN IF NOT EXISTS salaire_mensuel_mad NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cotisations_sociales_mensuelles_mad NUMERIC(12,2) DEFAULT 0,
  ADD COLUMN IF NOT EXISTS mode_calcul_cout_horaire VARCHAR(40) DEFAULT 'automatique',
  ADD COLUMN IF NOT EXISTS cout_horaire_calcule_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cout_horaire_personnalise_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS cout_horaire_retenu_mad_h NUMERIC(12,2),
  ADD COLUMN IF NOT EXISTS declare_cnss BOOLEAN,
  ADD COLUMN IF NOT EXISTS numero_cnss VARCHAR(80),
  ADD COLUMN IF NOT EXISTS date_affiliation_cnss DATE;

UPDATE main_oeuvre
SET
  fonction = COALESCE(fonction, poste_ou_role, poste),
  date_debut = COALESCE(date_debut, date_entree),
  salaire_mensuel_mad = COALESCE(salaire_mensuel_mad, salaire_mensuel),
  cotisations_sociales_mensuelles_mad = COALESCE(cotisations_sociales_mensuelles_mad, 0),
  mode_calcul_cout_horaire = COALESCE(
    mode_calcul_cout_horaire,
    CASE
      WHEN cout_horaire_direct IS NOT NULL OR cout IS NOT NULL THEN 'personnalise'
      ELSE 'automatique'
    END
  ),
  cout_horaire_calcule_mad_h = COALESCE(cout_horaire_calcule_mad_h, cout_horaire_calcule),
  cout_horaire_personnalise_mad_h = COALESCE(cout_horaire_personnalise_mad_h, cout_horaire_direct, cout),
  cout_horaire_retenu_mad_h = COALESCE(cout_horaire_retenu_mad_h, cout_horaire_direct, cout_horaire_calcule, cout);
