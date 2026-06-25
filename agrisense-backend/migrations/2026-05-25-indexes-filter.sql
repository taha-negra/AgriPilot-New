-- 2026-05-25 - Indexes sur colonnes de filtre metier frequemment utilisees
--
-- Ces colonnes sont filtrees dans les dashboards, listes et rapports
-- mais n'avaient pas d'index dedie.

BEGIN;

-- Operations agricoles (filtres par type, categorie, origine)
CREATE INDEX IF NOT EXISTS idx_operation_agricole_type ON operation_agricole(type_operation);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_categorie ON operation_agricole(categorie_operation);
CREATE INDEX IF NOT EXISTS idx_operation_agricole_origine ON operation_agricole(origine_operation);

-- Operations planifiees (filtres actif / visible)
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_actif ON operation_planifiee(actif_dans_plan);
CREATE INDEX IF NOT EXISTS idx_operation_planifiee_visible ON operation_planifiee(visible_accueil);

-- Main d'oeuvre & equipements (filtre actif)
CREATE INDEX IF NOT EXISTS idx_main_oeuvre_actif ON main_oeuvre(actif);
CREATE INDEX IF NOT EXISTS idx_equipement_materiel_actif ON equipement_materiel(actif);

-- Ventes & mouvements (filtre par periode)
CREATE INDEX IF NOT EXISTS idx_vente_date_vente ON vente(date_vente);
CREATE INDEX IF NOT EXISTS idx_mouvement_stock_date ON mouvement_stock_intrant(date_mouvement);
CREATE INDEX IF NOT EXISTS idx_mouvement_stock_type ON mouvement_stock_intrant(type_mouvement);

-- Performance : index composite pour les requetes d'agregation cout
CREATE INDEX IF NOT EXISTS idx_operation_agricole_parcelle_date ON operation_agricole(id_parcelle, date_operation);

COMMIT;
