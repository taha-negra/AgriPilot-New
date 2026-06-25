-- 2026-05-16 - Indexes sur les cles etrangeres et colonnes filtrees
-- PostgreSQL ne cree pas automatiquement d'index sur les FK : on les ajoute pour
-- les requetes les plus frequentes (lookup par exploitation, parcelle, plan).
-- Les colonnes UNIQUE (exploitant.email, materiel_reference.nom, etc.) ont deja un index implicite.

BEGIN;

-- Exploitations & parcelles
CREATE INDEX IF NOT EXISTS idx_exploitation_exploitant ON exploitation(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_parcelle_exploitation ON parcelle(id_exploitation);

-- Liaisons culture / parcelle
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_parcelle ON parcelle_culture(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_culture ON parcelle_culture(id_culture);
CREATE INDEX IF NOT EXISTS idx_parcelle_culture_itineraire ON parcelle_culture(id_itineraire);

-- Plans
CREATE INDEX IF NOT EXISTS idx_plan_operatoire_parcelle_culture ON plan_operatoire(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle ON plan_cultural(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle_culture ON plan_cultural(id_parcelle_culture);

-- Operations planifiees / realisees
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_plan ON operation_planifiee(id_plan);
CREATE INDEX IF NOT EXISTS idx_stade_planifie_plan ON stade_planifie(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_plan ON operation_agricole(id_plan);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_parcelle ON operation_agricole(id_parcelle);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_date ON operation_agricole(date_operation);

-- Main d'oeuvre & equipements
CREATE INDEX IF NOT EXISTS idx_main_oeuvre_exploitation ON main_oeuvre(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_operation ON operation_main_oeuvre(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_main_oeuvre_cin ON operation_main_oeuvre(cin);
CREATE INDEX IF NOT EXISTS idx_fournisseur_exploitant ON fournisseur(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_exploitation ON equipement_materiel(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_fournisseur ON equipement_materiel(id_fournisseur);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_reference ON equipement_materiel(id_materiel_reference);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_operation ON operation_equipement(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_equipement_em ON operation_equipement(id_em);

-- Stocks
CREATE INDEX IF NOT EXISTS idx_stock_exploitation ON stock(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_semence_stock ON semence(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_stock ON fertilisant(id_stock);
CREATE INDEX IF NOT EXISTS idx_fertilisant_reference ON fertilisant(id_fertilisant_reference);
CREATE INDEX IF NOT EXISTS idx_produit_phyto_stock ON produit_phytosanitaire(id_stock);
CREATE INDEX IF NOT EXISTS idx_carburant_stock_ref ON carburant_stock(id_stock);
CREATE INDEX IF NOT EXISTS idx_autre_article_stock_ref ON autre_article_stock(id_stock);

-- Intrants d'operation
CREATE INDEX IF NOT EXISTS idx_operation_intrant_operation ON operation_intrant(id_operation);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_semence ON operation_intrant(id_semence);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_fertilisant ON operation_intrant(id_fertilisant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_phyto ON operation_intrant(id_produit_phyto);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_carburant ON operation_intrant(id_carburant);
CREATE INDEX IF NOT EXISTS idx_operation_intrant_autre ON operation_intrant(id_article_autre);

-- Production, ventes, analyse
CREATE INDEX IF NOT EXISTS idx_production_parcelle_culture ON production(id_parcelle_culture);
CREATE INDEX IF NOT EXISTS idx_client_exploitant ON client(id_exploitant);
CREATE INDEX IF NOT EXISTS idx_vente_produit ON vente(id_produit);
CREATE INDEX IF NOT EXISTS idx_vente_client ON vente(id_client);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_produit ON analyse_economique(id_produit);
CREATE INDEX IF NOT EXISTS idx_analyse_economique_vente ON analyse_economique(id_vente);

-- Meteo (UNIQUE meteo_prevision(id_exploitation, date_prevision) deja indexe)
CREATE INDEX IF NOT EXISTS idx_meteo_exploitation ON meteo(id_exploitation);
CREATE INDEX IF NOT EXISTS idx_meteo_created_at ON meteo(created_at);
CREATE INDEX IF NOT EXISTS idx_chatbot_exploitant ON chatbot(id_exploitant);

COMMIT;
