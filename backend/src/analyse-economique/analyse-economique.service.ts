import {
  SharedReads,
  prepareAtStart,
  readOnce,
  runOnce,
} from "../common/utils/once";
import {
  BadRequestException,
  Injectable,
  NotFoundException,
  OnModuleInit,
  Logger,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import {
  calculateEconomicAnalysisForProductionWithDataSource,
  calculateProductionCostWithDataSource,
  operationDirectCost,
} from "../common/costs";
import { CreateAnalyseEconomiqueDto } from "./dto/create-analyse-economique.dto";
import { CoutFixeMainOeuvreMensuelDto } from "./dto/cout-fixe-main-oeuvre-mensuel.dto";
import {
  RepartitionSalairesMainOeuvreCategorieDto,
  RepartitionSalairesMainOeuvreDto,
} from "./dto/repartition-salaires-main-oeuvre.dto";
import { UpdateAnalyseEconomiqueDto } from "./dto/update-analyse-economique.dto";
import { returnedRows } from "../common/utils/returned-rows";
import { operationCampaignColumn } from "../common/campaigns";

const HARVEST_NAMES: Record<string, string> = {
  manuelle: "Récolte manuelle",
  mecanisee: "Récolte mécanisée",
  mixte: "Récolte manuelle et mécanisée",
};

/**
 * Le detail enregistre d'une recolte n'est que la facon de faire : « Manuelle »
 * seul ne dirait pas de quel travail il s'agit.
 */
function costOperationName(row: { operation: string; categorie?: string }) {
  const plain = (text?: string) =>
    String(text ?? "")
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .trim()
      .toLowerCase();
  if (plain(row.categorie) !== "recolte") return row.operation;
  return HARVEST_NAMES[plain(row.operation)] ?? row.operation;
}

@Injectable()
export class AnalyseEconomiqueService implements OnModuleInit {
  private readonly logger = new Logger(AnalyseEconomiqueService.name);
  private readonly updateColumns = ["id_produit", "id_vente"];

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureMainOeuvrePermanenteSchema());
  }

  private readonly ensureMainOeuvrePermanenteSchema = runOnce(async () => {
    await this.ensurePlannedOperationHoursColumns();
    await this.ensureCampaignClosureColumns();
    await this.dataSource.query(
      `CREATE TABLE IF NOT EXISTS referentiel_heures_main_oeuvre (
           id SERIAL PRIMARY KEY,
         culture VARCHAR(150) NOT NULL,
         operation VARCHAR(180) NOT NULL,
         systeme_conduite VARCHAR(120),
         heures_standard_par_ha NUMERIC(10,2),
         heures_reference_par_ha NUMERIC(10,2),
         operation_type VARCHAR(180),
         unite VARCHAR(20) DEFAULT 'h/ha',
         source TEXT,
           modifiable BOOLEAN DEFAULT TRUE,
           actif BOOLEAN DEFAULT TRUE,
           created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
           updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
         )`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_ref_heures_mo_lookup
         ON referentiel_heures_main_oeuvre(LOWER(culture), LOWER(operation), COALESCE(LOWER(systeme_conduite), ''))`,
    );
    await this.dataSource.query(
      `ALTER TABLE referentiel_heures_main_oeuvre
         ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS operation_type VARCHAR(180)`,
    );
    await this.dataSource.query(
      `UPDATE referentiel_heures_main_oeuvre
         SET heures_reference_par_ha = COALESCE(heures_reference_par_ha, heures_standard_par_ha),
             operation_type = COALESCE(operation_type, operation)
         WHERE heures_reference_par_ha IS NULL
            OR operation_type IS NULL`,
    );
    await this.dataSource.query(
      `CREATE TABLE IF NOT EXISTS imputation_main_oeuvre_permanente (
           id SERIAL PRIMARY KEY,
           id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
           id_campagne INT,
           id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE SET NULL,
           id_culture INT,
           culture VARCHAR(150),
           mois INT NOT NULL,
           annee INT NOT NULL,
           effort_prevu NUMERIC(14,2),
           effort_reel NUMERIC(14,2),
           effort_restant_prevu NUMERIC(14,2),
           effort_utilise_ratio NUMERIC(14,2),
           effort_total_utilise NUMERIC(14,2),
           ratio_utilise NUMERIC(12,6),
           cout_impute NUMERIC(14,2),
           statut_ratio VARCHAR(80),
           statut_imputation VARCHAR(80),
           effort_prevu_parcelle NUMERIC(14,2) DEFAULT 0,
           effort_reel_parcelle NUMERIC(14,2) DEFAULT 0,
           effort_prevu_total NUMERIC(14,2) DEFAULT 0,
           effort_reel_total NUMERIC(14,2) DEFAULT 0,
           poids_effort_prevu NUMERIC(12,6) DEFAULT 0,
           poids_effort_reel NUMERIC(12,6) DEFAULT 0,
           ecart_heures NUMERIC(14,2) DEFAULT 0,
           ecart_heures_pourcentage NUMERIC(12,4),
           masse_salariale_mensuelle NUMERIC(14,2) DEFAULT 0,
           cout_impute_prevu NUMERIC(14,2) DEFAULT 0,
           cout_reel_recalcule NUMERIC(14,2) DEFAULT 0,
           ecart_cout NUMERIC(14,2) DEFAULT 0,
           cout_non_affecte NUMERIC(14,2) DEFAULT 0,
           statut VARCHAR(80) NOT NULL,
           methode_calcul VARCHAR(80) DEFAULT 'ABC_HYBRIDE_HEURES_HOMME_V1',
           version_snapshot INT DEFAULT 1,
           ajustement_de_snapshot_id INT,
           created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
           updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
         )`,
    );
    await this.dataSource.query(
      `ALTER TABLE imputation_main_oeuvre_permanente
         ADD COLUMN IF NOT EXISTS id_culture INT,
         ADD COLUMN IF NOT EXISTS culture VARCHAR(150),
         ADD COLUMN IF NOT EXISTS effort_prevu NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS effort_reel NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS effort_restant_prevu NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS effort_utilise_ratio NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS effort_total_utilise NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS ratio_utilise NUMERIC(12,6),
         ADD COLUMN IF NOT EXISTS cout_impute NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS statut_ratio VARCHAR(80),
         ADD COLUMN IF NOT EXISTS statut_imputation VARCHAR(80),
         ADD COLUMN IF NOT EXISTS version_snapshot INT DEFAULT 1,
         ADD COLUMN IF NOT EXISTS ajustement_de_snapshot_id INT`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_imputation_mo_perm_exploitation_annee
         ON imputation_main_oeuvre_permanente(id_exploitation, annee, mois)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_imputation_mo_perm_snapshot
         ON imputation_main_oeuvre_permanente(id_exploitation, annee, mois, id_parcelle, created_at DESC)`,
    );
    await this.seedReferentielHeuresMainOeuvre();
  });

  private async ensurePlannedOperationHoursColumns() {
    await this.dataSource.query(
      `ALTER TABLE IF EXISTS operation_planifiee
       ADD COLUMN IF NOT EXISTS heures_travail_par_ha NUMERIC(10,2),
       ADD COLUMN IF NOT EXISTS heures_main_oeuvre_par_ha NUMERIC(10,2),
       ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
       ADD COLUMN IF NOT EXISTS heures_estimees_utilisateur_par_ha NUMERIC(10,2),
       ADD COLUMN IF NOT EXISTS heures_utilisees_par_ha NUMERIC(10,2),
       ADD COLUMN IF NOT EXISTS source_heures VARCHAR(30),
       ADD COLUMN IF NOT EXISTS surface_concernee NUMERIC(12,3),
       ADD COLUMN IF NOT EXISTS heures_prevues_totales NUMERIC(14,2),
       ADD COLUMN IF NOT EXISTS statut_heures VARCHAR(60)`,
    );
    await this.dataSource.query(
      `ALTER TABLE IF EXISTS operation_agricole
       ${operationCampaignColumn},
       ADD COLUMN IF NOT EXISTS nombre_personnes_permanentes INT,
       ADD COLUMN IF NOT EXISTS heures_reelles_main_oeuvre_permanente NUMERIC(14,2),
       ADD COLUMN IF NOT EXISTS heures_reelles_disponibles BOOLEAN DEFAULT FALSE`,
    );
  }

  private async ensureCampaignClosureColumns() {
    await this.dataSource.query(
      `ALTER TABLE IF EXISTS parcelle_culture
       ADD COLUMN IF NOT EXISTS campagne VARCHAR(120),
       ADD COLUMN IF NOT EXISTS statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
       ADD COLUMN IF NOT EXISTS date_cloture TIMESTAMP,
       ADD COLUMN IF NOT EXISTS statut_donnees_cloture VARCHAR(80),
       ADD COLUMN IF NOT EXISTS resultats_a_recalculer BOOLEAN DEFAULT FALSE`,
    );
  }

  private async seedReferentielHeuresMainOeuvre() {
    await this.dataSource.query(
      `WITH seeds(culture, operation, heures_standard_par_ha, source) AS (
         VALUES
           ('Tomate', 'Plantation', 55, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Repiquage', 55, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Transplantation', 55, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Fertilisation', 8, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Traitement phytosanitaire', 10, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Palissage', 90, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Tuteurage', 90, 'Valeur indicative initiale modifiable'),
           ('Tomate', 'Recolte', 160, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Preparation du sol', 30, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Repiquage', 90, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Plantation', 90, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Irrigation', 45, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Desherbage', 28, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Binage', 28, 'Valeur indicative initiale modifiable'),
           ('Oignon', 'Recolte', 120, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Preparation du sol', 8, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Plantation', 12, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Traitement', 20, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Traitement phytosanitaire', 20, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Buttage', 10, 'Valeur indicative initiale modifiable'),
           ('Pomme de terre', 'Recolte', 35, 'Valeur indicative initiale modifiable'),
           ('Ble', 'Preparation du sol', 1.5, 'Valeur indicative initiale modifiable'),
           ('Ble', 'Semis', 0.8, 'Valeur indicative initiale modifiable'),
           ('Ble', 'Fertilisation', 0.8, 'Valeur indicative initiale modifiable'),
           ('Ble', 'Traitement phytosanitaire', 0.7, 'Valeur indicative initiale modifiable'),
           ('Ble', 'Recolte', 1.5, 'Valeur indicative initiale modifiable'),
           ('Courge', 'Preparation du sol', 18, 'Valeur indicative initiale modifiable'),
           ('Courge', 'Semis', 20, 'Valeur indicative initiale modifiable'),
           ('Courge', 'Irrigation', 35, 'Valeur indicative initiale modifiable'),
           ('Courge', 'Fertilisation', 8, 'Valeur indicative initiale modifiable'),
           ('Courge', 'Recolte', 90, 'Valeur indicative initiale modifiable')
       )
       INSERT INTO referentiel_heures_main_oeuvre (
         culture, operation, operation_type, heures_standard_par_ha, heures_reference_par_ha, unite, source, modifiable, actif
       )
       SELECT culture, operation, operation, heures_standard_par_ha, heures_standard_par_ha, 'h/ha', source, TRUE, TRUE
       FROM seeds s
       WHERE NOT EXISTS (
         SELECT 1
         FROM referentiel_heures_main_oeuvre r
         WHERE LOWER(TRIM(r.culture)) = LOWER(TRIM(s.culture))
           AND LOWER(TRIM(r.operation)) = LOWER(TRIM(s.operation))
           AND r.systeme_conduite IS NULL
       )`,
    );
  }

  private number(value: unknown, fallback = 0): number {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : fallback;
  }

  private nullableNumber(value: unknown): number | null {
    if (value === null || value === undefined || value === "") return null;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }

  private round(value: number, decimals = 2): number {
    const factor = 10 ** decimals;
    return Math.round((value + Number.EPSILON) * factor) / factor;
  }

  private validateYear(annee: number): number {
    if (!Number.isInteger(annee) || annee < 2000 || annee > 2100) {
      throw new BadRequestException(
        "L'année doit être un entier valide entre 2000 et 2100.",
      );
    }
    return annee;
  }

  private workforceCategoryLabel(category: string): string {
    switch (category) {
      case "ingenieurs_cadres":
        return "Ingénieurs / cadres";
      case "techniciens":
        return "Techniciens";
      case "ouvriers_qualifies":
        return "Ouvriers qualifiés";
      case "ouvriers_non_qualifies_saisonniers":
        return "Ouvriers non qualifiés / saisonniers";
      case "autre":
        return "Autre";
      case "non_renseignee":
        return "Catégorie non renseignée";
      default:
        return category;
    }
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private validatePositiveInt(value: number, label: string): number {
    if (!Number.isInteger(value) || value <= 0) {
      throw new BadRequestException(`${label} doit être un entier positif.`);
    }
    return value;
  }

  private validateMonth(mois: number): number {
    if (!Number.isInteger(mois) || mois < 1 || mois > 12) {
      throw new BadRequestException("Le mois doit être compris entre 1 et 12.");
    }
    return mois;
  }

  private nullableMonth(value: number): number | null {
    if (Number.isNaN(value) || value === undefined || value === null) {
      return null;
    }
    return this.validateMonth(value);
  }

  private monthBounds(annee: number, mois: number) {
    const start = new Date(Date.UTC(annee, mois - 1, 1));
    const end = new Date(Date.UTC(annee, mois, 0));
    return { start, end, days: end.getUTCDate() };
  }

  private parseDate(value: unknown): Date | null {
    if (!value) return null;
    const date = value instanceof Date ? value : new Date(String(value));
    return Number.isNaN(date.getTime()) ? null : date;
  }

  private monthFromDate(value: unknown): number | null {
    const date = this.parseDate(value);
    if (!date) return null;
    return date.getUTCMonth() + 1;
  }

  private classifyMonthlyVariance(planned: number, actual: number) {
    if (planned > 0 && actual > planned) return "DEPASSEMENT";
    if (planned > 0 && actual < planned && actual > 0)
      return "SOUS_REALISATION";
    if (planned > 0 && actual === 0) return "NON_REALISE";
    if (planned === 0 && actual > 0) return "NON_PLANIFIE";
    if (planned === 0 && actual === 0) return "AUCUNE_ACTIVITE";
    return "CONFORME";
  }

  private classifyAnnualVariance(planned: number, actual: number) {
    if (planned > 0 && actual > planned) return "DEPASSEMENT_ANNUEL";
    if (planned > 0 && actual < planned && actual > 0) {
      return "SOUS_REALISATION_ANNUELLE";
    }
    if (planned > 0 && actual === 0) return "HEURES_REELLES_NON_DISPONIBLES";
    if (planned === 0 && actual > 0) return "NON_PLANIFIE_ANNUEL";
    if (planned === 0 && actual === 0) return "AUCUNE_ACTIVITE_ANNUELLE";
    return "CONFORME_ANNUEL";
  }

  async referentielHeuresMainOeuvre(culture?: string, operation?: string) {
    await this.ensureMainOeuvrePermanenteSchema();
    const filters = ["COALESCE(actif, TRUE) = TRUE"];
    const params: any[] = [];
    if (culture?.trim()) {
      params.push(culture.trim());
      filters.push(`LOWER(TRIM(culture)) = LOWER(TRIM($${params.length}))`);
    }
    if (operation?.trim()) {
      params.push(operation.trim());
      filters.push(
        `LOWER(operation) LIKE '%' || LOWER($${params.length}) || '%'`,
      );
    }

    return this.dataSource.query(
      `SELECT *
       FROM referentiel_heures_main_oeuvre
       WHERE ${filters.join(" AND ")}
       ORDER BY culture, operation, systeme_conduite NULLS FIRST`,
      params,
    );
  }

  private async plannedOperationRows(idExploitation: number, annee?: number) {
    await this.ensureMainOeuvrePermanenteSchema();
    const params: any[] = [idExploitation];
    const filters = [
      "p.id_exploitation = $1",
      "COALESCE(pc.actif, TRUE) = TRUE",
      "COALESCE(op.actif_dans_plan, TRUE) = TRUE",
    ];
    if (annee !== undefined) {
      const validYear = this.validateYear(annee);
      params.push(`${validYear}-01-01`);
      params.push(`${validYear + 1}-01-01`);
      filters.push(
        `COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) >= $${params.length - 1}`,
      );
      filters.push(
        `COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) < $${params.length}`,
      );
    }

    return this.dataSource.query(
      `SELECT
         op.id_operation_planifiee,
         op.id_plan,
         op.nom_operation,
         op.categorie_operation,
         op.operation_code,
         op.heures_travail_par_ha,
         op.heures_main_oeuvre_par_ha,
         op.heures_reference_par_ha,
         op.heures_estimees_utilisateur_par_ha,
         op.heures_utilisees_par_ha,
         op.source_heures,
         op.surface_concernee,
         op.heures_prevues_totales,
         op.statut_heures,
         op.statut_execution,
         op.id_operation_reelle,
         COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) AS date_planifiee,
         pc.id_parcelle_culture,
         pc.culture,
         pc.variete,
         pc.campagne,
         COALESCE(pcu.statut_campagne, 'EN_COURS') AS statut_campagne,
         pcu.date_cloture,
         pcu.statut_donnees_cloture,
         p.id_parcelle,
         p.nom_parcelle,
         p.superficie_parcelle,
         p.methode_irrigation,
         ref.id AS id_referentiel_heures,
         COALESCE(ref.heures_reference_par_ha, ref.heures_standard_par_ha) AS heures_standard_par_ha,
         ref.source AS source_referentiel_heures,
         ref.systeme_conduite AS systeme_conduite_referentiel
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT JOIN parcelle_culture pcu ON pcu.id_parcelle_culture = pc.id_parcelle_culture
       LEFT JOIN LATERAL (
         SELECT r.*
         FROM referentiel_heures_main_oeuvre r
         WHERE COALESCE(r.actif, TRUE) = TRUE
           AND LOWER(TRIM(r.culture)) = LOWER(TRIM(COALESCE(NULLIF(op.culture, ''), pc.culture)))
           AND (
             LOWER(TRIM(r.operation)) = LOWER(TRIM(op.nom_operation))
             OR LOWER(TRIM(r.operation)) = LOWER(TRIM(op.categorie_operation))
             OR LOWER(op.nom_operation) LIKE '%' || LOWER(TRIM(r.operation)) || '%'
             OR LOWER(op.categorie_operation) LIKE '%' || LOWER(TRIM(r.operation)) || '%'
             OR LOWER(COALESCE(op.operation_code, '')) LIKE '%' || LOWER(TRIM(r.operation)) || '%'
             OR LOWER(TRIM(r.operation)) LIKE '%' || LOWER(op.nom_operation) || '%'
           )
           AND (
             r.systeme_conduite IS NULL
             OR LOWER(TRIM(r.systeme_conduite)) = LOWER(TRIM(COALESCE(p.methode_irrigation, '')))
           )
         ORDER BY
           CASE WHEN r.systeme_conduite IS NULL THEN 1 ELSE 0 END,
           CASE WHEN LOWER(TRIM(r.operation)) = LOWER(TRIM(op.nom_operation)) THEN 0 ELSE 1 END,
           r.id
         LIMIT 1
       ) ref ON TRUE
       WHERE ${filters.join(" AND ")}
       ORDER BY p.nom_parcelle, date_planifiee, op.ordre_affichage NULLS LAST, op.id_operation_planifiee`,
      params,
    );
  }

  private plannedOperationFromRow(row: any) {
    const userHours =
      this.nullableNumber(row.heures_estimees_utilisateur_par_ha) ??
      this.nullableNumber(row.heures_travail_par_ha) ??
      this.nullableNumber(row.heures_main_oeuvre_par_ha);
    const referenceHours =
      this.nullableNumber(row.heures_reference_par_ha) ??
      this.nullableNumber(row.heures_standard_par_ha);
    const hoursPerHa = userHours !== null ? userHours : referenceHours;
    const surface =
      this.nullableNumber(row.surface_concernee) ??
      this.nullableNumber(row.superficie_parcelle);
    const missingHours = hoursPerHa === null;
    const missingSurface = surface === null || surface <= 0;
    const effort =
      !missingHours && !missingSurface ? this.round(surface * hoursPerHa) : 0;
    const month = this.monthFromDate(row.date_planifiee);
    const sourceHeures =
      userHours !== null
        ? "UTILISATEUR"
        : referenceHours !== null
          ? "REFERENCE"
          : "MANQUANTE";
    const statut = missingHours
      ? "HEURES_PREVUES_MANQUANTES"
      : missingSurface
        ? "SURFACE_MANQUANTE"
        : "OK";

    return {
      idOperationPlanifiee: Number(row.id_operation_planifiee),
      idPlan: Number(row.id_plan),
      idParcelleCulture: row.id_parcelle_culture
        ? Number(row.id_parcelle_culture)
        : null,
      idParcelle: Number(row.id_parcelle),
      nomParcelle: row.nom_parcelle,
      culture: row.culture,
      variete: row.variete,
      campagne: row.campagne,
      statutCampagneSource: row.statut_campagne ?? "EN_COURS",
      dateCloture: row.date_cloture ?? null,
      statutDonneesCloture: row.statut_donnees_cloture ?? null,
      categorieOperation: row.categorie_operation,
      nomOperation: row.nom_operation,
      operationCode: row.operation_code,
      datePlanifiee: row.date_planifiee,
      mois: month,
      superficieParcelle: surface,
      surfaceConcernee: surface,
      heuresReferenceParHa: referenceHours,
      heuresEstimeesUtilisateurParHa: userHours,
      heuresUtiliseesParHa: hoursPerHa,
      heuresTravailParHa: hoursPerHa,
      sourceHeures,
      idReferentielHeures: row.id_referentiel_heures
        ? Number(row.id_referentiel_heures)
        : null,
      sourceReferentielHeures: row.source_referentiel_heures ?? null,
      effortPrevu: effort,
      heuresPrevuesTotales: effort,
      statutExecution: row.statut_execution ?? "non_executee",
      idOperationReelle: row.id_operation_reelle
        ? Number(row.id_operation_reelle)
        : null,
      statut,
    };
  }

  async effortPrevisionnelMainOeuvre(
    idExploitation: number,
    annee?: number,
    plannedRows?: Promise<any[]>,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const rows = await (plannedRows ??
      this.plannedOperationRows(idExploitation, annee));
    const operations = rows.map((row) => this.plannedOperationFromRow(row));
    const parcelles = new Map<number, any>();
    const operationsSansHeuresPrevues = operations.filter(
      (operation) => operation.statut === "HEURES_PREVUES_MANQUANTES",
    );
    const operationsSansSurface = operations.filter(
      (operation) => operation.statut === "SURFACE_MANQUANTE",
    );

    for (const operation of operations) {
      if (!parcelles.has(operation.idParcelle)) {
        parcelles.set(operation.idParcelle, {
          idParcelle: operation.idParcelle,
          nomParcelle: operation.nomParcelle,
          culture: operation.culture,
          variete: operation.variete,
          superficieParcelle: operation.superficieParcelle,
          effortPrevuParcelle: 0,
          poidsEffortPrevu: 0,
          operations: [],
          operationsSansHeuresPrevues: [],
        });
      }
      const parcelle = parcelles.get(operation.idParcelle);
      parcelle.operations.push(operation);
      if (operation.statut === "OK") {
        parcelle.effortPrevuParcelle += operation.effortPrevu;
      }
      if (operation.statut === "HEURES_PREVUES_MANQUANTES") {
        parcelle.operationsSansHeuresPrevues.push(operation);
      }
    }

    const effortPrevuTotal = Array.from(parcelles.values()).reduce(
      (sum, parcelle) => sum + parcelle.effortPrevuParcelle,
      0,
    );
    for (const parcelle of parcelles.values()) {
      parcelle.effortPrevuParcelle = this.round(parcelle.effortPrevuParcelle);
      parcelle.poidsEffortPrevu =
        effortPrevuTotal > 0
          ? this.round(parcelle.effortPrevuParcelle / effortPrevuTotal, 6)
          : 0;
    }

    const statut = operationsSansHeuresPrevues.length
      ? "HEURES_PREVUES_MANQUANTES"
      : operationsSansSurface.length
        ? "SURFACE_MANQUANTE"
        : effortPrevuTotal > 0
          ? "OK"
          : "AUCUN_EFFORT_PREVISIONNEL";

    return {
      idExploitation,
      annee: annee ?? null,
      statut,
      effortPrevuTotal: this.round(effortPrevuTotal),
      parcelles: Array.from(parcelles.values()),
      operationsSansHeuresPrevues,
      operationsSansSurface,
    };
  }

  async effortRatioMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
    plannedRows?: Promise<any[]>,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const validYear = this.validateYear(annee);
    const [rowsPlanned, realized] = await Promise.all([
      plannedRows ?? this.plannedOperationRows(idExploitation, validYear),
      this.realOperationRows(idExploitation, validYear),
    ]);
    const planned = rowsPlanned.map((row) => this.plannedOperationFromRow(row));
    const parcels = new Map<number, any>();

    for (const operation of planned) {
      if (!parcels.has(operation.idParcelle)) {
        parcels.set(operation.idParcelle, {
          idParcelleCulture: operation.idParcelleCulture,
          idParcelle: operation.idParcelle,
          nomParcelle: operation.nomParcelle,
          culture: operation.culture,
          variete: operation.variete,
          superficieParcelle: operation.superficieParcelle,
          operationsPlanifiees: [],
          operationsRealisees: [],
        });
      }
      parcels.get(operation.idParcelle).operationsPlanifiees.push(operation);
    }

    for (const operation of realized) {
      if (!parcels.has(operation.idParcelle)) {
        parcels.set(operation.idParcelle, {
          idParcelleCulture: operation.idParcelleCulture,
          idParcelle: operation.idParcelle,
          nomParcelle: operation.nomParcelle,
          culture: null,
          variete: null,
          superficieParcelle: null,
          operationsPlanifiees: [],
          operationsRealisees: [],
        });
      }
      const parcel = parcels.get(operation.idParcelle);
      parcel.idParcelleCulture ??= operation.idParcelleCulture;
      parcel.culture ??= operation.culture;
      parcel.variete ??= operation.variete;
      parcels.get(operation.idParcelle).operationsRealisees.push(operation);
    }

    const rows: any[] = Array.from(parcels.values()).map((parcel) => {
      const plannedOps = parcel.operationsPlanifiees;
      const realOps = parcel.operationsRealisees;
      const realByPlanned = new Map<number, any>();
      for (const real of realOps) {
        if (real.idOperationPlanifiee) {
          realByPlanned.set(real.idOperationPlanifiee, real);
        }
      }

      const missingPlanned = plannedOps.filter(
        (operation: any) =>
          operation.statut === "HEURES_PREVUES_MANQUANTES" ||
          operation.statut === "SURFACE_MANQUANTE",
      );
      const effortPrevu = plannedOps
        .filter((operation: any) => operation.statut === "OK")
        .reduce(
          (sum: number, operation: any) => sum + operation.effortPrevu,
          0,
        );
      const effortReel = realOps
        .filter((operation: any) => operation.heuresReellesDisponibles)
        .reduce(
          (sum: number, operation: any) =>
            sum + (operation.heuresReellesMainOeuvrePermanente ?? 0),
          0,
        );

      const plannedWithReal = plannedOps.filter((operation: any) => {
        return (
          operation.idOperationReelle ||
          realByPlanned.has(operation.idOperationPlanifiee)
        );
      });
      const allPlannedExecuted =
        plannedOps.length > 0 && plannedWithReal.length === plannedOps.length;
      const anyStarted = realOps.length > 0 || plannedWithReal.length > 0;
      const remainingPlanned = plannedOps.filter((operation: any) => {
        return (
          operation.statut === "OK" &&
          !operation.idOperationReelle &&
          !realByPlanned.has(operation.idOperationPlanifiee)
        );
      });
      const executedWithoutRealHours = plannedOps.filter((operation: any) => {
        const real = realByPlanned.get(operation.idOperationPlanifiee);
        return (
          operation.statut === "OK" &&
          (operation.idOperationReelle || real) &&
          (!real || !real.heuresReellesDisponibles)
        );
      });
      const effortRestantPrevu = remainingPlanned.reduce(
        (sum: number, operation: any) => sum + operation.effortPrevu,
        0,
      );
      const effortFallbackReelManquant = executedWithoutRealHours.reduce(
        (sum: number, operation: any) => sum + operation.effortPrevu,
        0,
      );
      // Une nouvelle campagne sur la meme parcelle reste a suivre.
      const operations = [...plannedOps, ...realOps];
      const campaignClosed =
        operations.length > 0 &&
        operations.every(
          (operation: any) => operation.statutCampagneSource === "CLOTUREE",
        );
      const missingRealHours = realOps.filter(
        (operation: any) => !operation.heuresReellesDisponibles,
      );

      let effortUtiliseRatio: number | null = null;
      let statutRatio = "AUCUN_EFFORT_DISPONIBLE";
      let statutCampagne = "NON_COMMENCEE";

      if (campaignClosed) {
        statutCampagne = "CLOTUREE";
        effortUtiliseRatio = effortReel;
        statutRatio =
          missingRealHours.length > 0 ||
          (plannedOps.length > 0 && effortReel <= 0)
            ? "DONNEES_REELLES_INCOMPLETES"
            : "RATIO_FINAL";
      } else if (missingPlanned.length > 0) {
        statutRatio = "HEURES_PREVUES_MANQUANTES";
      } else if (plannedOps.length === 0 && realOps.length === 0) {
        statutRatio = "AUCUN_EFFORT_DISPONIBLE";
      } else if (plannedOps.length === 0 && effortReel > 0) {
        effortUtiliseRatio = effortReel;
        statutRatio = "RATIO_FINAL";
        statutCampagne = "TERMINEE";
      } else if (allPlannedExecuted) {
        statutCampagne = "TERMINEE";
        effortUtiliseRatio = effortReel + effortFallbackReelManquant;
        statutRatio =
          executedWithoutRealHours.length > 0
            ? "DONNEES_REELLES_INCOMPLETES"
            : "RATIO_FINAL";
      } else if (anyStarted) {
        statutCampagne = "EN_COURS";
        effortUtiliseRatio =
          effortReel + effortRestantPrevu + effortFallbackReelManquant;
        statutRatio = "RATIO_PROVISOIRE";
      } else {
        effortUtiliseRatio = effortPrevu;
        statutRatio =
          effortPrevu > 0 ? "RATIO_PREVISIONNEL" : "AUCUN_EFFORT_DISPONIBLE";
      }

      return {
        idParcelle: parcel.idParcelle,
        nomParcelle: parcel.nomParcelle,
        culture: parcel.culture,
        variete: parcel.variete,
        superficieParcelle: parcel.superficieParcelle,
        idParcelleCulture: parcel.idParcelleCulture ?? null,
        statutCampagne,
        effortPrevu: this.round(effortPrevu),
        effortReel: this.round(effortReel),
        effortRestantPrevu: this.round(effortRestantPrevu),
        effortUtiliseRatio:
          effortUtiliseRatio === null ? null : this.round(effortUtiliseRatio),
        ratioUtilise: 0,
        statutRatio,
        operationsSansHeuresPrevues: missingPlanned,
        operationsSansHeuresReelles: missingRealHours,
        operationsPlanifiees: plannedOps,
        operationsRealisees: realOps,
      };
    });

    const effortTotalUtilise = rows.reduce(
      (sum, row) => sum + (row.effortUtiliseRatio ?? 0),
      0,
    );
    for (const row of rows) {
      row.effortTotalUtilise = this.round(effortTotalUtilise);
      row.ratioUtilise =
        effortTotalUtilise > 0 && row.effortUtiliseRatio !== null
          ? this.round(row.effortUtiliseRatio / effortTotalUtilise, 6)
          : 0;
    }

    const statut =
      effortTotalUtilise <= 0
        ? "AUCUN_EFFORT_DISPONIBLE"
        : rows.some((row) => row.statutRatio === "HEURES_PREVUES_MANQUANTES")
          ? "DONNEES_PARTIELLES"
          : rows.some(
                (row) => row.statutRatio === "DONNEES_REELLES_INCOMPLETES",
              )
            ? "DONNEES_PARTIELLES"
            : rows.every((row) => row.statutRatio === "RATIO_FINAL")
              ? "RATIO_FINAL"
              : rows.some((row) => row.statutRatio === "RATIO_PROVISOIRE")
                ? "RATIO_PROVISOIRE"
                : "RATIO_PREVISIONNEL";

    return {
      idExploitation,
      annee: validYear,
      methodeCalcul: "ABC_HYBRIDE_HEURES_HOMME_V1",
      statut,
      effortTotalUtilise: this.round(effortTotalUtilise),
      parcelles: rows,
    };
  }

  private permanentWorkers(idExploitation: number): Promise<any[]> {
    return this.dataSource.query(
      `SELECT
         cin,
         COALESCE(nom_mo, TRIM(COALESCE(prenom, '') || ' ' || COALESCE(nom, ''))) AS nom_salarie,
         COALESCE(date_debut, date_entree) AS date_debut_effective,
         COALESCE(salaire_mensuel_mad, salaire_mensuel, 0)
           + COALESCE(cotisations_sociales_mensuelles_mad, 0) AS cout_mensuel
       FROM main_oeuvre
       WHERE id_exploitation = $1
         AND COALESCE(actif, TRUE) = TRUE
         AND COALESCE(type_main_oeuvre, 'permanent') = 'permanent'`,
      [idExploitation],
    );
  }

  /** Avec [workers], calcule le mois sans relire la liste des salaries. */
  private async masseSalarialePermanenteMensuelle(
    idExploitation: number,
    annee: number,
    mois: number,
    workers?: any[],
  ) {
    const { start, end, days } = this.monthBounds(annee, mois);
    const rows = workers ?? (await this.permanentWorkers(idExploitation));

    let total = 0;
    const salaries = rows.map((row) => {
      const monthlyCost = this.number(row.cout_mensuel);
      const startDate = this.parseDate(row.date_debut_effective);
      let activeDays = days;
      if (startDate && startDate > end) {
        activeDays = 0;
      } else if (startDate && startDate > start) {
        activeDays = Math.max(0, end.getUTCDate() - startDate.getUTCDate() + 1);
      }
      const prorata = days > 0 ? activeDays / days : 0;
      const cost = monthlyCost * prorata;
      total += cost;
      return {
        cin: row.cin,
        nomSalarie: row.nom_salarie,
        coutMensuelComplet: this.round(monthlyCost),
        joursActifsMois: activeDays,
        coutRetenuMois: this.round(cost),
      };
    });

    return {
      masseSalarialeMensuelle: this.round(total),
      salaries,
    };
  }

  private async realHoursByParcelMonth(idExploitation: number, annee: number) {
    await this.ensureMainOeuvrePermanenteSchema();
    const rows = await this.dataSource.query(
      `SELECT
         oa.id_parcelle,
         EXTRACT(MONTH FROM oa.date_operation)::int AS mois,
         COALESCE(SUM(COALESCE(NULLIF(oa.heures_reelles_main_oeuvre_permanente, 0), 0)), 0) AS heures_reelles
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE p.id_exploitation = $1
         AND oa.date_operation >= $2
         AND oa.date_operation < $3
         AND COALESCE(oa.heures_reelles_disponibles, FALSE) = TRUE
       GROUP BY oa.id_parcelle, EXTRACT(MONTH FROM oa.date_operation)`,
      [idExploitation, `${annee}-01-01`, `${annee + 1}-01-01`],
    );
    const map = new Map<string, number>();
    for (const row of rows) {
      map.set(
        `${Number(row.id_parcelle)}:${Number(row.mois)}`,
        this.number(row.heures_reelles),
      );
    }
    return map;
  }

  private async realOperationRows(idExploitation: number, annee: number) {
    await this.ensureMainOeuvrePermanenteSchema();
    const validYear = this.validateYear(annee);
    const rows = await this.dataSource.query(
      `SELECT
         oa.id_operation,
         oa.id_operation_planifiee,
         oa.id_parcelle,
         pcu.id_parcelle_culture,
         pcu.campagne,
         COALESCE(pcu.statut_campagne, 'EN_COURS') AS statut_campagne,
         pcu.date_cloture,
         pcu.statut_donnees_cloture,
         p.nom_parcelle,
         oa.type_operation,
         oa.categorie_operation,
         oa.type_detaille,
         oa.operation_code,
         oa.date_operation,
         EXTRACT(MONTH FROM oa.date_operation)::int AS mois,
         oa.duree_heures,
         oa.duree_operation,
         oa.nombre_personnes_permanentes,
         oa.heures_reelles_main_oeuvre_permanente,
         COALESCE(oa.heures_reelles_disponibles, FALSE) AS heures_reelles_disponibles
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN operation_planifiee op ON op.id_operation_planifiee = oa.id_operation_planifiee
       LEFT JOIN plan_cultural pl ON pl.id_plan = op.id_plan
       LEFT JOIN LATERAL (
         SELECT pc.*
         FROM parcelle_culture pc
         WHERE pc.id_parcelle = oa.id_parcelle
           AND pc.id_parcelle_culture = COALESCE(
             oa.id_parcelle_culture,
             pl.id_parcelle_culture,
             pc.id_parcelle_culture
           )
         ORDER BY
           pc.date_debut DESC NULLS LAST,
           pc.id_parcelle_culture DESC
         LIMIT 1
       ) pcu ON TRUE
       WHERE p.id_exploitation = $1
         AND oa.date_operation >= $2
         AND oa.date_operation < $3
       ORDER BY p.nom_parcelle, oa.date_operation, oa.id_operation`,
      [idExploitation, `${validYear}-01-01`, `${validYear + 1}-01-01`],
    );

    return rows.map((row: any) => {
      const directHours = this.nullableNumber(
        row.heures_reelles_main_oeuvre_permanente,
      );
      const available =
        row.heures_reelles_disponibles === true && directHours !== null;
      return {
        idOperation: Number(row.id_operation),
        idOperationPlanifiee: row.id_operation_planifiee
          ? Number(row.id_operation_planifiee)
          : null,
        idParcelleCulture: row.id_parcelle_culture
          ? Number(row.id_parcelle_culture)
          : null,
        idParcelle: Number(row.id_parcelle),
        nomParcelle: row.nom_parcelle,
        campagne: row.campagne ?? null,
        statutCampagneSource: row.statut_campagne ?? "EN_COURS",
        dateCloture: row.date_cloture ?? null,
        statutDonneesCloture: row.statut_donnees_cloture ?? null,
        typeOperation: row.type_operation,
        categorieOperation: row.categorie_operation,
        typeDetaille: row.type_detaille,
        operationCode: row.operation_code,
        dateOperation: row.date_operation,
        mois: row.mois ? Number(row.mois) : null,
        dureeHorlogeHeures:
          this.nullableNumber(row.duree_heures) ??
          this.nullableNumber(row.duree_operation),
        nombrePersonnesPermanentes: this.nullableNumber(
          row.nombre_personnes_permanentes,
        ),
        heuresReellesMainOeuvrePermanente: available ? directHours : null,
        heuresReellesDisponibles: available,
        statutHeuresReelles: available
          ? "OK"
          : "HEURES_REELLES_NON_DISPONIBLES",
      };
    });
  }

  async imputationMensuelleMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
    mois?: number | null,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const validYear = this.validateYear(annee);
    const selectedMonth = mois ? this.validateMonth(mois) : null;
    const plannedRows = this.plannedOperationRows(idExploitation, validYear);
    const [effortRatio, effortPrevisionnel, workers] = await Promise.all([
      this.effortRatioMainOeuvrePermanente(
        idExploitation,
        validYear,
        plannedRows,
      ),
      this.effortPrevisionnelMainOeuvre(idExploitation, validYear, plannedRows),
      this.permanentWorkers(idExploitation),
    ]);
    const months = selectedMonth
      ? [selectedMonth]
      : Array.from({ length: 12 }, (_, index) => index + 1);
    const rows: any[] = [];

    for (const currentMonth of months) {
      const payroll = await this.masseSalarialePermanenteMensuelle(
        idExploitation,
        validYear,
        currentMonth,
        workers,
      );
      if (effortRatio.effortTotalUtilise <= 0) {
        rows.push({
          mois: currentMonth,
          annee: validYear,
          masseSalarialeMensuelle: payroll.masseSalarialeMensuelle,
          coutNonAffecte: payroll.masseSalarialeMensuelle,
          statut: "NON_IMPUTABLE",
          statutImputation: "NON_IMPUTABLE",
          parcelles: [],
        });
        continue;
      }

      rows.push({
        mois: currentMonth,
        annee: validYear,
        masseSalarialeMensuelle: payroll.masseSalarialeMensuelle,
        coutNonAffecte: 0,
        statut:
          payroll.masseSalarialeMensuelle > 0
            ? effortRatio.statut
            : "AUCUNE_MAIN_OEUVRE_PERMANENTE_ACTIVE",
        parcelles: effortRatio.parcelles.map((parcelle: any) => {
          const statutImputation = this.imputationStatusFromRatio(
            parcelle.statutRatio,
            parcelle.statutCampagne,
          );
          const coutImpute = this.round(
            payroll.masseSalarialeMensuelle * parcelle.ratioUtilise,
          );
          return {
            idParcelle: parcelle.idParcelle,
            nomParcelle: parcelle.nomParcelle,
            culture: parcelle.culture,
            variete: parcelle.variete,
            statutCampagne: parcelle.statutCampagne,
            effortPrevu: parcelle.effortPrevu,
            effortReel: parcelle.effortReel,
            effortRestantPrevu: parcelle.effortRestantPrevu,
            effortUtiliseRatio: parcelle.effortUtiliseRatio,
            effortTotalUtilise: parcelle.effortTotalUtilise,
            ratioUtilise: parcelle.ratioUtilise,
            coutImpute,
            statutRatio: parcelle.statutRatio,
            statutImputation,
            // Alias conserves pour les ecrans et exports existants.
            effortPrevuParcelle: parcelle.effortPrevu,
            effortPrevuTotal: parcelle.effortTotalUtilise,
            poidsEffortPrevu: parcelle.ratioUtilise,
            coutImputePrevu: coutImpute,
            statut: statutImputation,
          };
        }),
      });
    }

    return {
      idExploitation,
      annee: validYear,
      mois: selectedMonth,
      methodeCalcul: "ABC_HYBRIDE_HEURES_HOMME_V1",
      effortPrevisionnel,
      effortRatio,
      imputation: rows,
    };
  }

  private imputationStatusFromRatio(
    statutRatio: string,
    statutCampagne?: string,
  ) {
    switch (statutRatio) {
      case "RATIO_FINAL":
        return "IMPUTATION_FINALE";
      case "RATIO_PROVISOIRE":
        return "IMPUTATION_PROVISOIRE";
      case "RATIO_PREVISIONNEL":
        return "IMPUTATION_PREVISIONNELLE";
      case "DONNEES_REELLES_INCOMPLETES":
        return statutCampagne === "CLOTUREE"
          ? "IMPUTATION_FINALE_PARTIELLE"
          : "IMPUTATION_PARTIELLE";
      default:
        return "NON_IMPUTABLE";
    }
  }

  async ecartsMensuelsMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
    mois?: number | null,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const validYear = this.validateYear(annee);
    const selectedMonth = mois ? this.validateMonth(mois) : null;
    const operations = (
      await this.plannedOperationRows(idExploitation, validYear)
    ).map((row) => this.plannedOperationFromRow(row));
    const realHours = await this.realHoursByParcelMonth(
      idExploitation,
      validYear,
    );
    const parcelRows = await this.dataSource.query(
      `SELECT id_parcelle, nom_parcelle FROM parcelle WHERE id_exploitation = $1 ORDER BY nom_parcelle`,
      [idExploitation],
    );
    const months = selectedMonth
      ? [selectedMonth]
      : Array.from({ length: 12 }, (_, index) => index + 1);
    const rows: any[] = [];

    for (const parcel of parcelRows) {
      const idParcelle = Number(parcel.id_parcelle);
      for (const currentMonth of months) {
        const plannedOps = operations.filter(
          (operation) =>
            operation.idParcelle === idParcelle &&
            operation.mois === currentMonth,
        );
        const missing = plannedOps.filter(
          (operation) => operation.statut === "HEURES_PREVUES_MANQUANTES",
        );
        const plannedHours = plannedOps
          .filter((operation) => operation.statut === "OK")
          .reduce((sum, operation) => sum + operation.effortPrevu, 0);
        const actualHours = realHours.get(`${idParcelle}:${currentMonth}`) ?? 0;
        const difference = actualHours - plannedHours;
        rows.push({
          idParcelle,
          nomParcelle: parcel.nom_parcelle,
          mois: currentMonth,
          annee: validYear,
          heuresPrevues: this.round(plannedHours),
          heuresReelles: this.round(actualHours),
          ecartHeures: this.round(difference),
          ecartPourcentage:
            plannedHours > 0
              ? this.round((difference / plannedHours) * 100, 2)
              : null,
          statut: missing.length
            ? "HEURES_PREVUES_MANQUANTES"
            : this.classifyMonthlyVariance(plannedHours, actualHours),
          operationsSansHeuresPrevues: missing,
        });
      }
    }

    return {
      idExploitation,
      annee: validYear,
      mois: selectedMonth,
      ecarts: rows,
    };
  }

  async ecartsAnnuelsMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
  ) {
    const monthly = await this.ecartsMensuelsMainOeuvrePermanente(
      idExploitation,
      annee,
    );
    const grouped = new Map<number, any>();
    for (const row of monthly.ecarts) {
      if (!grouped.has(row.idParcelle)) {
        grouped.set(row.idParcelle, {
          idParcelle: row.idParcelle,
          nomParcelle: row.nomParcelle,
          heuresPrevuesAnnuelles: 0,
          heuresReellesAnnuelles: 0,
          operationsSansHeuresPrevues: [],
        });
      }
      const parcel = grouped.get(row.idParcelle);
      parcel.heuresPrevuesAnnuelles += row.heuresPrevues;
      parcel.heuresReellesAnnuelles += row.heuresReelles;
      parcel.operationsSansHeuresPrevues.push(
        ...row.operationsSansHeuresPrevues,
      );
    }

    return {
      idExploitation,
      annee,
      ecarts: Array.from(grouped.values()).map((parcel) => {
        const diff =
          parcel.heuresReellesAnnuelles - parcel.heuresPrevuesAnnuelles;
        return {
          ...parcel,
          heuresPrevuesAnnuelles: this.round(parcel.heuresPrevuesAnnuelles),
          heuresReellesAnnuelles: this.round(parcel.heuresReellesAnnuelles),
          ecartAnnuel: this.round(diff),
          ecartAnnuelPourcentage:
            parcel.heuresPrevuesAnnuelles > 0
              ? this.round((diff / parcel.heuresPrevuesAnnuelles) * 100, 2)
              : null,
          statut: parcel.operationsSansHeuresPrevues.length
            ? "HEURES_PREVUES_MANQUANTES"
            : this.classifyAnnualVariance(
                parcel.heuresPrevuesAnnuelles,
                parcel.heuresReellesAnnuelles,
              ),
        };
      }),
    };
  }

  async comparaisonCampagneMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
  ) {
    const validYear = this.validateYear(annee);
    const effort = await this.effortPrevisionnelMainOeuvre(
      idExploitation,
      validYear,
    );
    const annual = await this.ecartsAnnuelsMainOeuvrePermanente(
      idExploitation,
      validYear,
    );
    const workers = await this.permanentWorkers(idExploitation);
    const annualPayrollRows = await Promise.all(
      Array.from({ length: 12 }, (_, index) =>
        this.masseSalarialePermanenteMensuelle(
          idExploitation,
          validYear,
          index + 1,
          workers,
        ),
      ),
    );
    const masseSalarialeAnnuelle = this.round(
      annualPayrollRows.reduce(
        (sum, row) => sum + row.masseSalarialeMensuelle,
        0,
      ),
    );
    const totalRealHours = annual.ecarts.reduce(
      (sum: number, row: any) => sum + row.heuresReellesAnnuelles,
      0,
    );
    const plannedTotal = effort.effortPrevuTotal;

    const comparison = annual.ecarts.map((row: any) => {
      const plannedParcel = effort.parcelles.find(
        (parcel: any) => parcel.idParcelle === row.idParcelle,
      );
      const poidsPrevu = plannedParcel?.poidsEffortPrevu ?? 0;
      const poidsReel =
        totalRealHours > 0 ? row.heuresReellesAnnuelles / totalRealHours : null;
      const coutPrevu = masseSalarialeAnnuelle * poidsPrevu;
      const coutReel =
        poidsReel === null ? null : masseSalarialeAnnuelle * poidsReel;
      return {
        idParcelle: row.idParcelle,
        nomParcelle: row.nomParcelle,
        heuresPrevuesAnnuelles: row.heuresPrevuesAnnuelles,
        heuresReellesAnnuelles: row.heuresReellesAnnuelles,
        poidsPrevu: this.round(poidsPrevu, 6),
        poidsReel: poidsReel === null ? null : this.round(poidsReel, 6),
        ecartPoids:
          poidsReel === null ? null : this.round(poidsReel - poidsPrevu, 6),
        coutMainOeuvrePermanentePrevu: this.round(coutPrevu),
        coutMainOeuvrePermanenteReelRecalcule:
          coutReel === null ? null : this.round(coutReel),
        ecartCout: coutReel === null ? null : this.round(coutReel - coutPrevu),
        statut:
          effort.statut === "HEURES_PREVUES_MANQUANTES"
            ? effort.statut
            : totalRealHours <= 0
              ? "HEURES_REELLES_NON_DISPONIBLES"
              : row.statut,
      };
    });

    const nonRealizedRows = await this.dataSource.query(
      `SELECT op.id_operation_planifiee, op.nom_operation, p.id_parcelle, p.nom_parcelle
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE p.id_exploitation = $1
         AND COALESCE(pc.actif, TRUE) = TRUE
         AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
         AND COALESCE(op.statut_execution, 'non_executee') <> 'executee'
         AND COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) >= $2
         AND COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) < $3`,
      [idExploitation, `${validYear}-01-01`, `${validYear + 1}-01-01`],
    );
    const nonPlannedRows = await this.dataSource.query(
      `SELECT oa.id_operation, oa.type_operation, oa.categorie_operation, p.id_parcelle, p.nom_parcelle
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE p.id_exploitation = $1
         AND oa.date_operation >= $2
         AND oa.date_operation < $3
         AND oa.id_operation_planifiee IS NULL`,
      [idExploitation, `${validYear}-01-01`, `${validYear + 1}-01-01`],
    );

    return {
      idExploitation,
      annee: validYear,
      methodeCalcul: "ABC_PREVISIONNEL_HEURES_HA",
      masseSalarialeAnnuelle,
      effortPrevuTotal: plannedTotal,
      effortReelTotal: this.round(totalRealHours),
      statut:
        effort.statut === "OK" && totalRealHours > 0
          ? "OK"
          : effort.statut === "OK"
            ? "HEURES_REELLES_NON_DISPONIBLES"
            : effort.statut,
      parcelles: comparison,
      operationsPrevuesNonRealisees: nonRealizedRows,
      operationsRealiseesNonPlanifiees: nonPlannedRows,
      operationsSansHeuresPrevues: effort.operationsSansHeuresPrevues,
    };
  }

  async comparaisonPrevuRealiseMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const validYear = this.validateYear(annee);
    const planned = (
      await this.plannedOperationRows(idExploitation, validYear)
    ).map((row) => this.plannedOperationFromRow(row));
    const realized = await this.realOperationRows(idExploitation, validYear);
    const realByPlanned = new Map<number, any[]>();
    for (const real of realized) {
      if (!real.idOperationPlanifiee) continue;
      const list = realByPlanned.get(real.idOperationPlanifiee) ?? [];
      list.push(real);
      realByPlanned.set(real.idOperationPlanifiee, list);
    }

    const rows = planned.map((operation: any) => {
      const realRows = realByPlanned.get(operation.idOperationPlanifiee) ?? [];
      const hasReal = realRows.length > 0 || operation.idOperationReelle;
      const realAvailableRows = realRows.filter(
        (row) => row.heuresReellesDisponibles,
      );
      const realHours = realAvailableRows.reduce(
        (sum, row) => sum + (row.heuresReellesMainOeuvrePermanente ?? 0),
        0,
      );
      const plannedHours =
        operation.statut === "OK" ? operation.effortPrevu : null;
      const difference =
        plannedHours !== null && realAvailableRows.length > 0
          ? realHours - plannedHours
          : null;
      return {
        idParcelle: operation.idParcelle,
        nomParcelle: operation.nomParcelle,
        culture: operation.culture,
        idOperationPlanifiee: operation.idOperationPlanifiee,
        idOperation: realRows[0]?.idOperation ?? operation.idOperationReelle,
        nomOperation: operation.nomOperation,
        categorieOperation: operation.categorieOperation,
        datePlanifiee: operation.datePlanifiee,
        dateOperation: realRows[0]?.dateOperation ?? null,
        heuresPrevues: plannedHours,
        heuresReelles:
          realAvailableRows.length > 0 ? this.round(realHours) : null,
        ecartHeures: difference === null ? null : this.round(difference),
        ecartPourcentage:
          difference !== null && plannedHours && plannedHours > 0
            ? this.round((difference / plannedHours) * 100, 2)
            : null,
        statut:
          operation.statut !== "OK"
            ? operation.statut
            : !hasReal
              ? "NON_REALISE"
              : realAvailableRows.length === 0
                ? "HEURES_REELLES_NON_DISPONIBLES"
                : this.classifyPlannedActualOperation(plannedHours, realHours),
      };
    });

    for (const real of realized.filter((row) => !row.idOperationPlanifiee)) {
      rows.push({
        idParcelle: real.idParcelle,
        nomParcelle: real.nomParcelle,
        culture: null,
        idOperationPlanifiee: null,
        idOperation: real.idOperation,
        nomOperation: real.typeDetaille ?? real.typeOperation,
        categorieOperation: real.categorieOperation,
        datePlanifiee: null,
        dateOperation: real.dateOperation,
        heuresPrevues: 0,
        heuresReelles: real.heuresReellesDisponibles
          ? this.round(real.heuresReellesMainOeuvrePermanente ?? 0)
          : null,
        ecartHeures: real.heuresReellesDisponibles
          ? this.round(real.heuresReellesMainOeuvrePermanente ?? 0)
          : null,
        ecartPourcentage: null,
        statut: real.heuresReellesDisponibles
          ? "NON_PLANIFIE"
          : "HEURES_REELLES_NON_DISPONIBLES",
      });
    }

    return {
      idExploitation,
      annee: validYear,
      methodeCalcul: "ABC_HYBRIDE_HEURES_HOMME_V1",
      operations: rows,
    };
  }

  private classifyPlannedActualOperation(planned: number, actual: number) {
    if (planned <= 0 && actual > 0) return "NON_PLANIFIE";
    if (planned > 0 && actual <= 0) return "NON_REALISE";
    const diff = actual - planned;
    if (Math.abs(diff) <= 0.01) return "CONFORME";
    return diff > 0 ? "DEPASSEMENT" : "SOUS_REALISATION";
  }

  async ajustementFinalMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
    mois?: number | null,
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const validYear = this.validateYear(annee);
    const selectedMonth = mois ? this.validateMonth(mois) : null;
    const effortRatio = await this.effortRatioMainOeuvrePermanente(
      idExploitation,
      validYear,
    );
    const notFinal = effortRatio.parcelles.filter(
      (row: any) => row.statutRatio !== "RATIO_FINAL",
    );
    if (notFinal.length > 0 || effortRatio.effortTotalUtilise <= 0) {
      return {
        idExploitation,
        annee: validYear,
        mois: selectedMonth,
        statut: "DONNEES_INSUFFISANTES",
        parcellesNonFinales: notFinal.map((row: any) => ({
          idParcelle: row.idParcelle,
          nomParcelle: row.nomParcelle,
          statutRatio: row.statutRatio,
        })),
        ajustements: [],
      };
    }

    const months = selectedMonth
      ? [selectedMonth]
      : Array.from({ length: 12 }, (_, index) => index + 1);
    const workers = await this.permanentWorkers(idExploitation);
    const payrollRows = await Promise.all(
      months.map((month) =>
        this.masseSalarialePermanenteMensuelle(
          idExploitation,
          validYear,
          month,
          workers,
        ),
      ),
    );
    const payrollTotal = this.round(
      payrollRows.reduce((sum, row) => sum + row.masseSalarialeMensuelle, 0),
    );
    const snapshotRows = await this.dataSource.query(
      `SELECT DISTINCT ON (id_parcelle, mois)
         id, id_parcelle, mois, COALESCE(cout_impute, cout_impute_prevu, 0) AS cout_impute,
         COALESCE(ratio_utilise, poids_effort_prevu, 0) AS ratio_utilise
       FROM imputation_main_oeuvre_permanente
       WHERE id_exploitation = $1
         AND annee = $2
         AND mois = ANY($3::int[])
         AND id_parcelle IS NOT NULL
         AND COALESCE(methode_calcul, '') <> 'AJUSTEMENT_FINAL_HYBRIDE_V1'
       ORDER BY id_parcelle, mois, created_at DESC, id DESC`,
      [idExploitation, validYear, months],
    );
    const alreadyImputed = new Map<number, number>();
    for (const row of snapshotRows) {
      const idParcelle = Number(row.id_parcelle);
      alreadyImputed.set(
        idParcelle,
        (alreadyImputed.get(idParcelle) ?? 0) + this.number(row.cout_impute),
      );
    }

    const adjustmentMonth = selectedMonth ?? 12;
    const adjustments: any[] = [];
    for (const parcel of effortRatio.parcelles) {
      const finalCost = this.round(payrollTotal * parcel.ratioUtilise);
      const previousCost = this.round(
        alreadyImputed.get(parcel.idParcelle) ?? 0,
      );
      const delta = this.round(finalCost - previousCost);
      const status =
        Math.abs(delta) <= 0.01
          ? "AUCUN_AJUSTEMENT"
          : delta > 0
            ? "AJUSTEMENT_POSITIF"
            : "AJUSTEMENT_NEGATIF";
      const version = await this.nextImputationSnapshotVersion(
        idExploitation,
        validYear,
        adjustmentMonth,
        parcel.idParcelle,
      );
      const inserted = await this.dataSource.query(
        `INSERT INTO imputation_main_oeuvre_permanente (
           id_exploitation, id_parcelle, culture, mois, annee,
           masse_salariale_mensuelle, effort_prevu, effort_reel,
           effort_restant_prevu, effort_utilise_ratio, effort_total_utilise,
           ratio_utilise, cout_impute, cout_impute_prevu, ecart_cout,
           statut_ratio, statut_imputation, statut, methode_calcul,
           version_snapshot
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10,
                 $11, $12, $13, $14, $15, $16, $17, $17,
                 'AJUSTEMENT_FINAL_HYBRIDE_V1', $18)
         RETURNING *`,
        [
          idExploitation,
          parcel.idParcelle,
          parcel.culture,
          adjustmentMonth,
          validYear,
          payrollTotal,
          parcel.effortPrevu,
          parcel.effortReel,
          parcel.effortRestantPrevu,
          parcel.effortUtiliseRatio,
          parcel.effortTotalUtilise,
          parcel.ratioUtilise,
          delta,
          finalCost,
          delta,
          parcel.statutRatio,
          status,
          version,
        ],
      );
      adjustments.push({
        idParcelle: parcel.idParcelle,
        nomParcelle: parcel.nomParcelle,
        culture: parcel.culture,
        ratioFinal: parcel.ratioUtilise,
        coutFinalRecalcule: finalCost,
        coutDejaImpute: previousCost,
        ecartCout: delta,
        statut: status,
        snapshot: inserted[0],
      });
    }

    return {
      idExploitation,
      annee: validYear,
      mois: selectedMonth,
      statut: "AJUSTEMENT_FINAL_CALCULE",
      masseSalarialeRetenue: payrollTotal,
      ajustements: adjustments,
    };
  }

  async recalculerImputationMainOeuvrePermanente(
    idExploitation: number,
    annee: number,
    mois?: number | null,
  ) {
    const imputation = await this.imputationMensuelleMainOeuvrePermanente(
      idExploitation,
      annee,
      mois,
    );
    const ecarts = await this.ecartsMensuelsMainOeuvrePermanente(
      idExploitation,
      annee,
      mois,
    );
    const saved: any[] = [];
    for (const monthRow of imputation.imputation) {
      if (monthRow.parcelles.length === 0) {
        const version = await this.nextImputationSnapshotVersion(
          idExploitation,
          annee,
          monthRow.mois,
          null,
        );
        const result = await this.dataSource.query(
          `INSERT INTO imputation_main_oeuvre_permanente (
             id_exploitation, id_parcelle, mois, annee, masse_salariale_mensuelle,
             cout_non_affecte, statut, statut_imputation, methode_calcul,
             version_snapshot
           )
           VALUES ($1, NULL, $2, $3, $4, $5, $6, $7, 'ABC_HYBRIDE_HEURES_HOMME_V1', $8)
           RETURNING *`,
          [
            idExploitation,
            monthRow.mois,
            annee,
            monthRow.masseSalarialeMensuelle,
            monthRow.coutNonAffecte,
            monthRow.statut,
            monthRow.statutImputation ?? "NON_IMPUTABLE",
            version,
          ],
        );
        saved.push(result[0]);
        continue;
      }
      for (const parcelRow of monthRow.parcelles) {
        const variance = ecarts.ecarts.find(
          (row: any) =>
            row.idParcelle === parcelRow.idParcelle &&
            row.mois === monthRow.mois,
        );
        const version = await this.nextImputationSnapshotVersion(
          idExploitation,
          annee,
          monthRow.mois,
          parcelRow.idParcelle,
        );
        const result = await this.dataSource.query(
          `INSERT INTO imputation_main_oeuvre_permanente (
             id_exploitation, id_parcelle, culture, mois, annee,
             effort_prevu, effort_reel, effort_restant_prevu,
             effort_utilise_ratio, effort_total_utilise, ratio_utilise,
             cout_impute, statut_ratio, statut_imputation,
             effort_prevu_parcelle, effort_reel_parcelle, effort_prevu_total,
             effort_reel_total,
             poids_effort_prevu, ecart_heures, ecart_heures_pourcentage,
             masse_salariale_mensuelle, cout_impute_prevu, cout_non_affecte,
             statut, methode_calcul, version_snapshot
           )
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12,
                   $13, $14, $15, $16, $17, $18, $19, $20, $21, $22,
                   $23, 0, $24, 'ABC_HYBRIDE_HEURES_HOMME_V1', $25)
           RETURNING *`,
          [
            idExploitation,
            parcelRow.idParcelle,
            parcelRow.culture,
            monthRow.mois,
            annee,
            parcelRow.effortPrevu,
            parcelRow.effortReel,
            parcelRow.effortRestantPrevu,
            parcelRow.effortUtiliseRatio,
            parcelRow.effortTotalUtilise,
            parcelRow.ratioUtilise,
            parcelRow.coutImpute,
            parcelRow.statutRatio,
            parcelRow.statutImputation,
            parcelRow.effortPrevu,
            variance?.heuresReelles ?? 0,
            parcelRow.effortTotalUtilise,
            parcelRow.effortTotalUtilise,
            parcelRow.ratioUtilise,
            variance?.ecartHeures ?? 0,
            variance?.ecartPourcentage ?? null,
            monthRow.masseSalarialeMensuelle,
            parcelRow.coutImpute,
            variance?.statut ?? parcelRow.statutImputation,
            version,
          ],
        );
        saved.push(result[0]);
      }
    }
    return {
      idExploitation,
      annee,
      mois: mois ?? null,
      lignesSauvegardees: saved.length,
      imputation,
    };
  }

  private async nextImputationSnapshotVersion(
    idExploitation: number,
    annee: number,
    mois: number,
    idParcelle: number | null,
  ) {
    const rows = await this.dataSource.query(
      `SELECT COALESCE(MAX(version_snapshot), 0) + 1 AS version
       FROM imputation_main_oeuvre_permanente
       WHERE id_exploitation = $1
         AND annee = $2
         AND mois = $3
         AND (
           ($4::int IS NULL AND id_parcelle IS NULL)
           OR id_parcelle = $4
         )`,
      [idExploitation, annee, mois, idParcelle],
    );
    return Math.max(1, Math.trunc(this.number(rows[0]?.version, 1)));
  }

  private normalizeMarginFilters(filters: Record<string, any>) {
    const annee =
      filters.annee !== undefined &&
      filters.annee !== null &&
      filters.annee !== ""
        ? this.validateYear(Number(filters.annee))
        : null;
    const mois =
      filters.mois !== undefined && filters.mois !== null && filters.mois !== ""
        ? this.validateMonth(Number(filters.mois))
        : null;
    const idParcelle =
      (filters.parcelleId ?? filters.idParcelle)
        ? this.validatePositiveInt(
            Number(filters.parcelleId ?? filters.idParcelle),
            "idParcelle",
          )
        : null;
    const idParcelleCulture =
      (filters.parcelleCultureId ?? filters.idParcelleCulture)
        ? this.validatePositiveInt(
            Number(filters.parcelleCultureId ?? filters.idParcelleCulture),
            "idParcelleCulture",
          )
        : null;
    const culture = String(filters.culture ?? "").trim() || null;
    const dateDebut = String(filters.dateDebut ?? "").trim() || null;
    const dateFin = String(filters.dateFin ?? "").trim() || null;
    const campagneCloturee =
      String(filters.campagneCloturee ?? filters.cloturee ?? "")
        .trim()
        .toLowerCase() === "true";

    return {
      annee,
      mois,
      idParcelle,
      idParcelleCulture,
      culture,
      dateDebut,
      dateFin,
      campagneCloturee,
      campagneEntiere: filters.campagneEntiere === true,
    };
  }

  private addDateFilters(
    filters: {
      annee: number | null;
      mois: number | null;
      dateDebut: string | null;
      dateFin: string | null;
      campagneEntiere?: boolean;
    },
    column: string,
    sqlFilters: string[],
    params: any[],
  ) {
    if (filters.campagneEntiere) return;
    if (filters.dateDebut) {
      params.push(filters.dateDebut);
      sqlFilters.push(`${column} >= $${params.length}`);
    }
    if (filters.dateFin) {
      params.push(filters.dateFin);
      sqlFilters.push(`${column} <= $${params.length}`);
    }
    if (!filters.dateDebut && !filters.dateFin && filters.annee) {
      params.push(`${filters.annee}-01-01`);
      params.push(`${filters.annee + 1}-01-01`);
      sqlFilters.push(`${column} >= $${params.length - 1}`);
      sqlFilters.push(`${column} < $${params.length}`);
    }
    if (filters.mois) {
      params.push(filters.mois);
      sqlFilters.push(`EXTRACT(MONTH FROM ${column})::int = $${params.length}`);
    }
  }

  private saleAmountExpression(alias = "v") {
    return `COALESCE(${alias}.montant_total_recu_mad, COALESCE(${alias}.quantite_vendue, 0) * COALESCE(${alias}.prix_unitaire_calcule_mad, ${alias}.prix_unitaire, 0), 0)`;
  }

  private dateOnly(value: unknown): string | null {
    if (value === null || value === undefined || value === "") return null;
    if (value instanceof Date) return value.toISOString().slice(0, 10);
    const text = String(value).trim();
    return text.length >= 10 ? text.slice(0, 10) : text || null;
  }

  private yearFromDate(value: string | null): number | null {
    if (!value || value.length < 4) return null;
    const parsed = Number(value.slice(0, 4));
    return Number.isInteger(parsed) ? parsed : null;
  }

  private monthWindow(dateDebut: string | null, dateFin: string | null) {
    const startText = dateDebut ?? dateFin;
    const endText = dateFin ?? dateDebut ?? startText;
    if (!startText || !endText) {
      const now = new Date();
      return [{ annee: now.getFullYear(), mois: now.getMonth() + 1 }];
    }
    const start = new Date(`${startText.slice(0, 10)}T00:00:00Z`);
    const end = new Date(`${endText.slice(0, 10)}T00:00:00Z`);
    if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime())) {
      const fallbackYear =
        this.yearFromDate(endText) ?? new Date().getFullYear();
      return [{ annee: fallbackYear, mois: 12 }];
    }
    const from = start <= end ? start : end;
    const to = start <= end ? end : start;
    const cursor = new Date(
      Date.UTC(from.getUTCFullYear(), from.getUTCMonth(), 1),
    );
    const limit = new Date(Date.UTC(to.getUTCFullYear(), to.getUTCMonth(), 1));
    const months: { annee: number; mois: number }[] = [];
    while (cursor <= limit && months.length < 48) {
      months.push({
        annee: cursor.getUTCFullYear(),
        mois: cursor.getUTCMonth() + 1,
      });
      cursor.setUTCMonth(cursor.getUTCMonth() + 1);
    }
    return months.length
      ? months
      : [{ annee: to.getUTCFullYear(), mois: to.getUTCMonth() + 1 }];
  }

  private marginStatus(
    recettes: number,
    coutsDirects: number,
    surface: number | null,
    campagneCloturee: boolean,
    fixedStatus?: string | null,
    surfaceRequired = true,
  ) {
    const statuts: string[] = [];
    if (recettes <= 0 && coutsDirects > 0) statuts.push("SANS_RECETTE");
    if (recettes > 0 && coutsDirects <= 0) statuts.push("SANS_COUT");
    if (surfaceRequired && (surface === null || surface <= 0)) {
      statuts.push("SURFACE_NON_DISPONIBLE");
    }
    if (fixedStatus) statuts.push(fixedStatus);
    statuts.push(campagneCloturee ? "FINALE" : "PROVISOIRE");

    return {
      statut: statuts[0],
      statuts,
      statutCampagne: campagneCloturee ? "FINALE" : "PROVISOIRE",
      message: campagneCloturee
        ? "Marge finale calculée après clôture de la campagne."
        : "La campagne n'est pas encore clôturée : les résultats peuvent évoluer.",
    };
  }

  private buildMarginRow(input: {
    recettes: number;
    coutsDirects: number;
    coutsFixesImputes: number | null;
    fixedAvailable: boolean;
    surface: number | null;
    campagneCloturee: boolean;
    surfaceRequired?: boolean;
    chargesVente?: number;
  }) {
    const recettes = this.round(input.recettes);
    const coutsDirects = this.round(input.coutsDirects);
    const chargesVente = this.round(input.chargesVente ?? 0);
    const margeBrute = this.round(recettes - coutsDirects);
    const coutsFixesImputes = input.fixedAvailable
      ? this.round(input.coutsFixesImputes ?? 0)
      : null;
    const margeComplete =
      coutsFixesImputes === null
        ? null
        : this.round(
            recettes - coutsDirects - chargesVente - coutsFixesImputes,
          );
    const surface = input.surface !== null ? Number(input.surface) : null;
    const fixedStatus = input.fixedAvailable
      ? null
      : "COUT_FIXE_NON_DISPONIBLE";
    const status = this.marginStatus(
      recettes,
      coutsDirects,
      surface,
      input.campagneCloturee,
      fixedStatus,
      input.surfaceRequired ?? true,
    );

    return {
      recettes,
      coutsDirects,
      chargesVente,
      coutsFixesImputes,
      coutMainOeuvrePermanenteImputee: coutsFixesImputes,
      margeBrute,
      margeComplete,
      tauxMargeBrute:
        recettes > 0 ? this.round((margeBrute / recettes) * 100, 2) : null,
      tauxMargeComplete:
        recettes > 0 && margeComplete !== null
          ? this.round((margeComplete / recettes) * 100, 2)
          : null,
      recetteParHa:
        surface && surface > 0 ? this.round(recettes / surface) : null,
      coutDirectParHa:
        surface && surface > 0 ? this.round(coutsDirects / surface) : null,
      margeBruteParHa:
        surface && surface > 0 ? this.round(margeBrute / surface) : null,
      margeCompleteParHa:
        surface && surface > 0 && margeComplete !== null
          ? this.round(margeComplete / surface)
          : null,
      ...status,
    };
  }

  private async marginBaseParcels(idExploitation: number, filters: any) {
    const params: any[] = [idExploitation];
    const where = ["p.id_exploitation = $1"];
    const campaignWhere = ["pc.id_parcelle = p.id_parcelle"];
    if (filters.idParcelle) {
      params.push(filters.idParcelle);
      where.push(`p.id_parcelle = $${params.length}`);
    }
    if (filters.culture) {
      params.push(filters.culture);
      where.push(
        `LOWER(COALESCE(pc.nom_culture, '')) = LOWER($${params.length})`,
      );
    }
    if (filters.idParcelleCulture) {
      params.push(filters.idParcelleCulture);
      campaignWhere.push(`pc.id_parcelle_culture = $${params.length}`);
    }

    return this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.nom_parcelle,
         p.superficie_parcelle,
         pc.id_parcelle_culture,
         pc.nom_culture AS culture,
         pc.variete,
         pc.statut_campagne
       FROM parcelle p
       LEFT JOIN LATERAL (
         SELECT pc.id_parcelle_culture, pc.statut_campagne, cu.nom_culture, cu.variete
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE ${campaignWhere.join(" AND ")}
         ORDER BY (pc.date_fin IS NULL) DESC, pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON TRUE
       WHERE ${where.join(" AND ")}
       ORDER BY p.nom_parcelle`,
      params,
    );
  }

  private async marginCostsByParcel(idExploitation: number, filters: any) {
    const params: any[] = [idExploitation];
    const where = ["p.id_exploitation = $1"];
    if (filters.idParcelle) {
      params.push(filters.idParcelle);
      where.push(`oa.id_parcelle = $${params.length}`);
    }
    if (filters.idParcelleCulture) {
      params.push(filters.idParcelleCulture);
      where.push(
        `COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture, $${params.length}) = $${params.length}`,
      );
    }
    this.addDateFilters(filters, "oa.date_operation", where, params);
    const costExpression = operationDirectCost("oa");
    const rows = await this.dataSource.query(
      `SELECT
         oa.id_parcelle,
         COALESCE(SUM(${costExpression}), 0) AS couts_directs,
         COALESCE(SUM(COALESCE(oa.cout_intrants, 0)), 0) AS cout_intrants,
         COALESCE(SUM(COALESCE(oa.cout_carburant_mad, 0)), 0) AS cout_carburant,
         COALESCE(SUM(COALESCE(oa.cout_equipement, 0)), 0) AS cout_equipement,
         COALESCE(SUM(COALESCE(oa.cout_main_oeuvre_occasionnelle, oa.cout_main_oeuvre, 0)), 0) AS cout_main_oeuvre_occasionnelle,
         COALESCE(SUM(COALESCE(oa.cout_autres, 0)), 0) AS cout_autres
       FROM operation_agricole oa
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE ${where.join(" AND ")}
       GROUP BY oa.id_parcelle`,
      params,
    );
    return new Map(rows.map((row: any) => [Number(row.id_parcelle), row]));
  }

  private async marginSalesByParcel(idExploitation: number, filters: any) {
    const params: any[] = [idExploitation];
    const where = ["p.id_exploitation = $1"];
    if (filters.idParcelle) {
      params.push(filters.idParcelle);
      where.push(
        `COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle) = $${params.length}`,
      );
    }
    if (filters.idParcelleCulture) {
      params.push(filters.idParcelleCulture);
      where.push(
        `COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture, r.id_parcelle_culture) = $${params.length}`,
      );
    }
    this.addDateFilters(filters, "v.date_vente", where, params);
    const amountExpression = this.saleAmountExpression("v");
    const rows = await this.dataSource.query(
      `SELECT
         COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle) AS id_parcelle,
         COALESCE(SUM(${amountExpression}), 0) AS recettes,
         COALESCE(SUM(COALESCE(v.total_charges_vente, 0)), 0) AS charges_vente,
         COUNT(*) AS nombre_ventes
       FROM vente v
       LEFT JOIN production pr ON pr.id_produit = v.id_produit
       LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
       LEFT JOIN recolte r ON r.id_recolte = COALESCE(v.id_recolte, lr.id_recolte)
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture, r.id_parcelle_culture)
       JOIN parcelle p ON p.id_parcelle = COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle)
       WHERE ${where.join(" AND ")}
       GROUP BY COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle)`,
      params,
    );
    return new Map(rows.map((row: any) => [Number(row.id_parcelle), row]));
  }

  private async fixedCostsByActualHours(
    idExploitation: number,
    filters: any,
    parcelIds: number[],
    shared: SharedReads,
  ) {
    const years =
      filters.annee !== null ? [filters.annee] : [new Date().getFullYear()];
    const selectedMonths = filters.mois
      ? [filters.mois]
      : Array.from({ length: 12 }, (_, index) => index + 1);
    const [exploitationParcels, workers, hoursByYear] = await Promise.all([
      readOnce(shared, "parcelles", () =>
        this.dataSource.query(
          `SELECT id_parcelle FROM parcelle WHERE id_exploitation = $1`,
          [idExploitation],
        ),
      ),
      readOnce(shared, "salaries", () => this.permanentWorkers(idExploitation)),
      Promise.all(
        years.map((year) =>
          readOnce(shared, `heures:${year}`, () =>
            this.realHoursByParcelMonth(idExploitation, year),
          ),
        ),
      ),
    ]);
    const exploitationParcelIds = exploitationParcels.map((row: any) =>
      Number(row.id_parcelle),
    );
    const fixed = new Map<number, number>();
    let totalPayroll = 0;
    let hasImputedCosts = false;

    for (const [index, year] of years.entries()) {
      const realHours = hoursByYear[index];
      for (const month of selectedMonths) {
        const payroll = await this.masseSalarialePermanenteMensuelle(
          idExploitation,
          year,
          month,
          workers,
        );
        const monthlyPayroll = this.number(payroll.masseSalarialeMensuelle);
        totalPayroll += monthlyPayroll;
        if (monthlyPayroll <= 0) continue;

        const totalHours = exploitationParcelIds.reduce(
          (sum, id) => sum + (realHours.get(`${id}:${month}`) ?? 0),
          0,
        );
        if (totalHours <= 0) continue;

        hasImputedCosts = true;
        for (const id of parcelIds) {
          const parcelHours = realHours.get(`${id}:${month}`) ?? 0;
          if (parcelHours <= 0) continue;
          fixed.set(
            id,
            (fixed.get(id) ?? 0) + monthlyPayroll * (parcelHours / totalHours),
          );
        }
      }
    }

    return {
      fixed,
      available: totalPayroll <= 0 || hasImputedCosts,
      status:
        totalPayroll <= 0 || hasImputedCosts
          ? null
          : "COUT_FIXE_NON_DISPONIBLE",
    };
  }

  /** Repartition des douze mois, calculee une fois par annee. */
  private yearlyImputation(
    idExploitation: number,
    annee: number,
    shared: SharedReads,
  ) {
    return readOnce(shared, `imputation:${annee}`, () =>
      this.imputationMensuelleMainOeuvrePermanente(idExploitation, annee, null),
    );
  }

  private async fixedCostsByParcel(
    idExploitation: number,
    filters: any,
    parcelIds: number[],
    shared: SharedReads = new Map(),
  ) {
    const years =
      filters.annee !== null
        ? [filters.annee]
        : Array.from(
            new Set(
              [new Date().getFullYear()].filter((year) =>
                Number.isInteger(year),
              ),
            ),
          );
    const fixed = new Map<number, number>();
    let available = true;
    let status: string | null = null;
    const selectedMonths = filters.mois
      ? [filters.mois]
      : Array.from({ length: 12 }, (_, index) => index + 1);

    for (const year of years) {
      const imputation = await this.yearlyImputation(
        idExploitation,
        year,
        shared,
      );
      if (
        imputation.effortPrevisionnel?.statut === "HEURES_PREVUES_MANQUANTES" ||
        imputation.effortPrevisionnel?.statut === "SURFACE_MANQUANTE" ||
        imputation.effortPrevisionnel?.statut === "AUCUN_EFFORT_PREVISIONNEL"
      ) {
        available = false;
        status = "COUT_FIXE_NON_DISPONIBLE";
      }
      for (const monthRow of imputation.imputation ?? []) {
        if (!selectedMonths.includes(Number(monthRow.mois))) continue;
        for (const parcelRow of monthRow.parcelles ?? []) {
          const id = Number(parcelRow.idParcelle);
          if (!parcelIds.includes(id)) continue;
          fixed.set(
            id,
            (fixed.get(id) ?? 0) + Number(parcelRow.coutImputePrevu ?? 0),
          );
        }
      }
    }
    if (!available || fixed.size === 0) {
      const actual = await this.fixedCostsByActualHours(
        idExploitation,
        filters,
        parcelIds,
        shared,
      );
      if (actual.available) {
        return actual;
      }
    }
    return { fixed, available, status };
  }

  async margesParParcelle(
    idExploitation: number,
    rawFilters: Record<string, any> = {},
    shared: SharedReads = new Map(),
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const filters = this.normalizeMarginFilters(rawFilters);
    const readingParcels = this.marginBaseParcels(idExploitation, filters);
    const [parcels, costs, sales, fixed] = await Promise.all([
      readingParcels,
      this.marginCostsByParcel(idExploitation, filters),
      this.marginSalesByParcel(idExploitation, filters),
      readingParcels.then((rows: any[]) =>
        this.fixedCostsByParcel(
          idExploitation,
          filters,
          rows.map((row) => Number(row.id_parcelle)),
          shared,
        ),
      ),
    ]);

    return parcels.map((parcel: any) => {
      const idParcelle = Number(parcel.id_parcelle);
      const costRow: any = costs.get(idParcelle) ?? {};
      const saleRow: any = sales.get(idParcelle) ?? {};
      const margin = this.buildMarginRow({
        recettes: this.number(saleRow.recettes),
        coutsDirects: this.number(costRow.couts_directs),
        coutsFixesImputes: fixed.fixed.get(idParcelle) ?? 0,
        fixedAvailable: fixed.available,
        surface:
          parcel.superficie_parcelle !== null &&
          parcel.superficie_parcelle !== undefined
            ? this.number(parcel.superficie_parcelle)
            : null,
        // Une campagne cloturee donne un resultat final, meme sans filtre.
        campagneCloturee:
          filters.campagneCloturee || parcel.statut_campagne === "CLOTUREE",
        chargesVente: this.number(saleRow.charges_vente),
      });
      return {
        idParcelle,
        nomParcelle: parcel.nom_parcelle,
        culture: parcel.culture,
        variete: parcel.variete,
        surface:
          parcel.superficie_parcelle !== null &&
          parcel.superficie_parcelle !== undefined
            ? this.number(parcel.superficie_parcelle)
            : null,
        nombreVentes: Math.trunc(this.number(saleRow.nombre_ventes)),
        detailCouts: {
          intrants: this.round(this.number(costRow.cout_intrants)),
          carburant: this.round(this.number(costRow.cout_carburant)),
          equipements: this.round(this.number(costRow.cout_equipement)),
          mainOeuvreOccasionnelle: this.round(
            this.number(costRow.cout_main_oeuvre_occasionnelle),
          ),
          autres: this.round(this.number(costRow.cout_autres)),
        },
        ...margin,
      };
    });
  }

  async margesParCulture(
    idExploitation: number,
    rawFilters: Record<string, any> = {},
  ) {
    const byParcel = await this.margesParParcelle(idExploitation, rawFilters);
    const grouped = new Map<string, any>();
    for (const parcel of byParcel) {
      const key = parcel.culture ?? "Culture non renseignee";
      if (!grouped.has(key)) {
        grouped.set(key, {
          culture: key,
          surfaceTotale: 0,
          recettes: 0,
          coutsDirects: 0,
          chargesVente: 0,
          coutsFixesImputes: 0,
          fixedAvailable: true,
          cloturee: true,
          statuts: new Set<string>(),
        });
      }
      const group = grouped.get(key);
      group.surfaceTotale += Number(parcel.surface ?? 0);
      group.recettes += parcel.recettes;
      group.coutsDirects += parcel.coutsDirects;
      group.chargesVente += Number(parcel.chargesVente ?? 0);
      if (parcel.coutsFixesImputes === null) group.fixedAvailable = false;
      if (parcel.statutCampagne !== "FINALE") group.cloturee = false;
      group.coutsFixesImputes += Number(parcel.coutsFixesImputes ?? 0);
      for (const status of parcel.statuts ?? []) group.statuts.add(status);
    }
    return Array.from(grouped.values()).map((group) => {
      const margin = this.buildMarginRow({
        recettes: group.recettes,
        coutsDirects: group.coutsDirects,
        coutsFixesImputes: group.coutsFixesImputes,
        fixedAvailable: group.fixedAvailable,
        surface: group.surfaceTotale > 0 ? group.surfaceTotale : null,
        campagneCloturee: group.cloturee,
        chargesVente: group.chargesVente,
      });
      return {
        culture: group.culture,
        surfaceTotale: this.round(group.surfaceTotale),
        ...margin,
      };
    });
  }

  async margesMensuelles(
    idExploitation: number,
    rawFilters: Record<string, any> = {},
  ) {
    this.validatePositiveInt(idExploitation, "idExploitation");
    const filters = this.normalizeMarginFilters(rawFilters);
    const annee = filters.annee ?? new Date().getFullYear();
    const months = filters.mois
      ? [filters.mois]
      : Array.from({ length: 12 }, (_, index) => index + 1);
    const shared: SharedReads = new Map();
    const parcelsByMonth = await Promise.all(
      months.map((mois) =>
        this.margesParParcelle(
          idExploitation,
          { ...filters, annee, mois },
          shared,
        ),
      ),
    );
    const rows: any[] = [];
    for (const [index, mois] of months.entries()) {
      const parcels = parcelsByMonth[index];
      const recettes = parcels.reduce(
        (sum: number, row: any) => sum + row.recettes,
        0,
      );
      const coutsDirects = parcels.reduce(
        (sum: number, row: any) => sum + row.coutsDirects,
        0,
      );
      const chargesVente = parcels.reduce(
        (sum: number, row: any) => sum + Number(row.chargesVente ?? 0),
        0,
      );
      const fixedAvailable = parcels.every(
        (row: any) => row.coutsFixesImputes !== null,
      );
      const fixedCosts = parcels.reduce(
        (sum: number, row: any) => sum + Number(row.coutsFixesImputes ?? 0),
        0,
      );
      rows.push({
        mois,
        annee,
        ...this.buildMarginRow({
          recettes,
          coutsDirects,
          coutsFixesImputes: fixedCosts,
          fixedAvailable,
          surface: null,
          campagneCloturee: filters.campagneCloturee,
          surfaceRequired: false,
          chargesVente,
        }),
      });
    }
    return rows;
  }

  async margesCumulees(
    idExploitation: number,
    rawFilters: Record<string, any> = {},
  ) {
    const monthly = await this.margesMensuelles(idExploitation, rawFilters);
    let recettesCumulees = 0;
    let coutsDirectsCumules = 0;
    let chargesVenteCumulees = 0;
    let coutsFixesCumules = 0;
    return monthly.map((row: any) => {
      recettesCumulees += row.recettes;
      coutsDirectsCumules += row.coutsDirects;
      chargesVenteCumulees += Number(row.chargesVente ?? 0);
      coutsFixesCumules += Number(row.coutsFixesImputes ?? 0);
      return {
        mois: row.mois,
        annee: row.annee,
        recettesCumulees: this.round(recettesCumulees),
        coutsDirectsCumules: this.round(coutsDirectsCumules),
        chargesVenteCumulees: this.round(chargesVenteCumulees),
        coutsFixesCumules:
          row.coutsFixesImputes === null ? null : this.round(coutsFixesCumules),
        margeBruteCumulee: this.round(recettesCumulees - coutsDirectsCumules),
        margeCompleteCumulee:
          row.coutsFixesImputes === null
            ? null
            : this.round(
                recettesCumulees -
                  coutsDirectsCumules -
                  chargesVenteCumulees -
                  coutsFixesCumules,
              ),
        statut: row.statutCampagne,
        message: row.message,
      };
    });
  }

  async margesCampagne(
    idExploitation: number,
    rawFilters: Record<string, any> = {},
  ) {
    const filters = this.normalizeMarginFilters(rawFilters);
    const byParcel = await this.margesParParcelle(idExploitation, filters);
    const recettes = byParcel.reduce(
      (sum: number, row: any) => sum + row.recettes,
      0,
    );
    const coutsDirects = byParcel.reduce(
      (sum: number, row: any) => sum + row.coutsDirects,
      0,
    );
    const chargesVente = byParcel.reduce(
      (sum: number, row: any) => sum + Number(row.chargesVente ?? 0),
      0,
    );
    const fixedAvailable = byParcel.every(
      (row: any) => row.coutsFixesImputes !== null,
    );
    const fixedCosts = byParcel.reduce(
      (sum: number, row: any) => sum + Number(row.coutsFixesImputes ?? 0),
      0,
    );
    const surface = byParcel.reduce(
      (sum: number, row: any) => sum + Number(row.surface ?? 0),
      0,
    );
    return {
      idExploitation,
      annee: filters.annee,
      ...this.buildMarginRow({
        recettes,
        coutsDirects,
        coutsFixesImputes: fixedCosts,
        fixedAvailable,
        surface: surface > 0 ? surface : null,
        campagneCloturee: filters.campagneCloturee,
        chargesVente,
      }),
      parcelles: byParcel,
    };
  }

  private async marginParcelContext(idParcelle: number) {
    this.validatePositiveInt(idParcelle, "idParcelle");
    const rows = await this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.id_exploitation,
         p.nom_parcelle,
         p.superficie_parcelle,
         pc.nom_culture AS culture,
         pc.variete,
         pc.statut_campagne,
         pc.date_debut
       FROM parcelle p
       LEFT JOIN LATERAL (
         SELECT cu.nom_culture, cu.variete, pc.statut_campagne, pc.date_debut
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY (pc.date_fin IS NULL) DESC,
                  pc.date_debut DESC NULLS LAST,
                  pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON TRUE
       WHERE p.id_parcelle = $1`,
      [idParcelle],
    );
    const row = rows[0];
    if (!row?.id_exploitation) {
      throw new NotFoundException("Parcelle introuvable.");
    }
    return {
      idParcelle: Number(row.id_parcelle),
      idExploitation: Number(row.id_exploitation),
      nomParcelle: row.nom_parcelle,
      culture: row.culture ?? null,
      variete: row.variete ?? null,
      campagneCloturee: row.statut_campagne === "CLOTUREE",
      dateDebut: this.dateOnly(row.date_debut),
      surface:
        row.superficie_parcelle !== null &&
        row.superficie_parcelle !== undefined
          ? this.number(row.superficie_parcelle)
          : null,
    };
  }

  private async finalCampaignContext(
    idParcelle: number,
    idParcelleCulture?: number | null,
  ) {
    this.validatePositiveInt(idParcelle, "idParcelle");
    const params: any[] = [idParcelle];
    const where = ["p.id_parcelle = $1"];
    if (idParcelleCulture !== undefined && idParcelleCulture !== null) {
      params.push(
        this.validatePositiveInt(idParcelleCulture, "idParcelleCulture"),
      );
      where.push(`pc.id_parcelle_culture = $${params.length}`);
    }

    const rows = await this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.id_exploitation,
         p.nom_parcelle,
         p.superficie_parcelle,
         pc.id_parcelle_culture,
         pc.campagne,
         pc.date_debut,
         pc.date_fin,
         pc.statut_campagne,
         pc.date_cloture,
         pc.statut_donnees_cloture,
         pc.resultats_a_recalculer,
         cu.nom_culture AS culture,
         cu.variete,
         (
           SELECT MIN(oa.date_operation)
           FROM operation_agricole oa
           WHERE oa.id_parcelle = pc.id_parcelle
             AND COALESCE(oa.id_parcelle_culture, pc.id_parcelle_culture) = pc.id_parcelle_culture
         ) AS premiere_operation,
         (
           SELECT MAX(autre.date_fin)
           FROM parcelle_culture autre
           WHERE autre.id_parcelle = pc.id_parcelle
             AND autre.id_parcelle_culture <> pc.id_parcelle_culture
             AND autre.date_fin <= pc.date_debut
         ) AS fin_campagne_precedente
       FROM parcelle p
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
       WHERE ${where.join(" AND ")}
       ORDER BY
         CASE WHEN COALESCE(pc.statut_campagne, 'EN_COURS') = 'CLOTUREE' THEN 0 ELSE 1 END,
         pc.date_cloture DESC NULLS LAST,
         pc.date_fin DESC NULLS LAST,
         pc.date_debut DESC NULLS LAST,
         pc.id_parcelle_culture DESC
       LIMIT 1`,
      params,
    );
    const row = rows[0];
    if (!row?.id_parcelle_culture) {
      throw new NotFoundException("Campagne de parcelle introuvable.");
    }
    if (String(row.statut_campagne ?? "EN_COURS") !== "CLOTUREE") {
      throw new BadRequestException(
        "Le bilan économique final est accessible seulement après clôture de la campagne.",
      );
    }
    // Sans date saisie, la campagne commence a son premier travail.
    const dateDebut =
      this.dateOnly(row.date_debut) ?? this.dateOnly(row.premiere_operation);
    const dateFin =
      this.dateOnly(row.date_fin) ?? this.dateOnly(row.date_cloture);
    const dateCloture = this.dateOnly(row.date_cloture);
    return {
      idParcelle: Number(row.id_parcelle),
      idExploitation: Number(row.id_exploitation),
      idParcelleCulture: Number(row.id_parcelle_culture),
      nomParcelle: row.nom_parcelle,
      surface:
        row.superficie_parcelle !== null &&
        row.superficie_parcelle !== undefined
          ? this.number(row.superficie_parcelle)
          : null,
      culture: row.culture ?? null,
      variete: row.variete ?? null,
      campagne: row.campagne ?? null,
      dateDebut,
      dateFin,
      finPrecedente: this.dateOnly(row.fin_campagne_precedente),
      dateCloture,
      statutDonneesCloture: row.statut_donnees_cloture ?? null,
      resultatsARecalculer: row.resultats_a_recalculer === true,
      annee: this.yearFromDate(dateFin ?? dateCloture ?? dateDebut),
    };
  }

  /** Part des salaires permanents, avec le meme calcul que la page Marges. */
  private async fixedCostsForFinalCampaign(
    idExploitation: number,
    idParcelle: number,
    dateDebut: string | null,
    dateFin: string | null,
    shared: SharedReads,
    finPrecedente: string | null = null,
  ) {
    const window = this.monthWindow(dateDebut, dateFin);
    // Le mois ou les deux campagnes se suivent est deja compte dans la premiere.
    const counted = finPrecedente?.slice(0, 7);
    const months =
      window.length > 1 &&
      counted ===
        `${window[0].annee}-${String(window[0].mois).padStart(2, "0")}`
        ? window.slice(1)
        : window;
    const byMonth = await Promise.all(
      months.map(({ annee, mois }) =>
        this.fixedCostsByParcel(
          idExploitation,
          { annee, mois },
          [idParcelle],
          shared,
        ),
      ),
    );
    // Un mois sans aucun travail ne rend pas le total inconnu.
    const disponible = byMonth.some((month) => month.available);
    const total = byMonth.reduce(
      (sum, month) =>
        month.available ? sum + (month.fixed.get(idParcelle) ?? 0) : sum,
      0,
    );
    return {
      cout: disponible ? this.round(total) : null,
      disponible,
      moisPrisEnCompte: months,
    };
  }

  private async campaignProductionSummary(idParcelleCulture: number) {
    const rows = await this.dataSource.query(
      `WITH recoltes_campaign AS (
         SELECT *
         FROM recolte
         WHERE id_parcelle_culture = $1
       ),
       recolte_totals AS (
         SELECT
           COUNT(*) AS nombre_recoltes,
           COUNT(DISTINCT unite_recolte) AS nombre_unites_recolte,
           MIN(unite_recolte) AS unite_recolte,
           CASE
             WHEN COUNT(DISTINCT unite_recolte) <= 1
             THEN COALESCE(SUM(quantite_recoltee), 0)
             ELSE NULL
           END AS quantite_recoltee
         FROM recoltes_campaign
       ),
       lots_campaign AS (
         SELECT lr.*
         FROM lot_recolte lr
         JOIN recoltes_campaign r ON r.id_recolte = lr.id_recolte
       ),
       lot_totals AS (
         SELECT
           COUNT(*) AS nombre_lots,
           COUNT(DISTINCT unite) AS nombre_unites_lot,
           MIN(unite) AS unite_lot,
           CASE
             WHEN COUNT(DISTINCT unite) <= 1
             THEN COALESCE(SUM(quantite_initiale), 0)
             ELSE NULL
           END AS quantite_lots_initiale,
           CASE
             WHEN COUNT(DISTINCT unite) <= 1
             THEN COALESCE(SUM(quantite_restante), 0)
             ELSE NULL
           END AS quantite_restante
         FROM lots_campaign
       ),
       ventes_campaign AS (
         SELECT v.*
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = COALESCE(v.id_recolte, lr.id_recolte)
         WHERE v.id_parcelle_culture = $1
            OR r.id_parcelle_culture = $1
       ),
       vente_totals AS (
         SELECT
           COUNT(*) AS nombre_ventes,
           COUNT(DISTINCT COALESCE(unite_quantite, 'kg')) AS nombre_unites_vente,
           MIN(COALESCE(unite_quantite, 'kg')) AS unite_vente,
           CASE
             WHEN COUNT(DISTINCT COALESCE(unite_quantite, 'kg')) <= 1
             THEN COALESCE(SUM(quantite_vendue), 0)
             ELSE NULL
           END AS quantite_vendue,
           COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) AS recettes,
           COALESCE(AVG(NULLIF(COALESCE(prix_unitaire_calcule_mad, prix_unitaire), 0)), 0) AS prix_vente_moyen
         FROM ventes_campaign
       ),
       unit_totals AS (
         SELECT
           COUNT(DISTINCT unite) AS nombre_unites,
           MIN(unite) AS unite
         FROM (
           SELECT unite_recolte AS unite
           FROM recoltes_campaign
           WHERE unite_recolte IS NOT NULL
           UNION ALL
           SELECT unite
           FROM lots_campaign
           WHERE unite IS NOT NULL
           UNION ALL
           SELECT COALESCE(unite_quantite, 'kg') AS unite
           FROM ventes_campaign
         ) u
       )
       SELECT
         rt.nombre_recoltes,
         lt.nombre_lots,
         vt.nombre_ventes,
         CASE
           WHEN COALESCE(ut.nombre_unites, 0) > 1
           THEN 'mixte'
           ELSE ut.unite
         END AS unite,
         rt.quantite_recoltee,
         lt.quantite_lots_initiale,
         lt.quantite_restante,
         vt.quantite_vendue,
         vt.recettes,
         vt.prix_vente_moyen
       FROM recolte_totals rt
       CROSS JOIN lot_totals lt
       CROSS JOIN vente_totals vt
       CROSS JOIN unit_totals ut`,
      [idParcelleCulture],
    );
    const row = rows[0] ?? {};
    return {
      nombreRecoltes: Math.trunc(this.number(row.nombre_recoltes)),
      nombreLots: Math.trunc(this.number(row.nombre_lots)),
      nombreVentes: Math.trunc(this.number(row.nombre_ventes)),
      unite: row.unite ?? null,
      quantiteRecoltee: this.nullableNumber(row.quantite_recoltee),
      quantiteLotsInitiale: this.nullableNumber(row.quantite_lots_initiale),
      quantiteVendue: this.nullableNumber(row.quantite_vendue),
      quantiteRestante: this.nullableNumber(row.quantite_restante),
      recettes: this.round(this.number(row.recettes)),
      prixVenteMoyen:
        this.number(row.prix_vente_moyen) > 0
          ? this.round(this.number(row.prix_vente_moyen), 4)
          : null,
    };
  }

  private async marginDetailSales(idParcelle: number, filters: any) {
    const params: any[] = [idParcelle];
    const where = [
      "COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle) = $1",
    ];
    if (filters.idParcelleCulture) {
      params.push(filters.idParcelleCulture);
      where.push(
        `COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture, r.id_parcelle_culture) = $${params.length}`,
      );
    }
    this.addDateFilters(filters, "v.date_vente", where, params);
    const amountExpression = this.saleAmountExpression("v");
    const rows = await this.dataSource.query(
      `SELECT
         v.date_vente AS date,
         COALESCE(v.produit_vendu_snapshot, cu.nom_culture, r.culture_snapshot, 'Produit vendu') AS produit,
         COALESCE(v.quantite_vendue, 0) AS quantite,
         CASE
           WHEN v.unite_quantite = 'autre' AND COALESCE(v.unite_autre_libelle, '') <> '' THEN v.unite_autre_libelle
           ELSE COALESCE(v.unite_quantite, 'kg')
         END AS unite,
         COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0) AS prix_unitaire,
         ${amountExpression} AS montant_total,
         COALESCE(v.total_charges_vente, 0) AS charges_vente,
         v.total_charges_vente_unitaire_mad AS charges_vente_unitaire,
         v.cout_revient_unitaire_mad AS cout_revient_unitaire,
         v.cout_total_unitaire_mad AS cout_total_unitaire,
         v.marge_brute_unitaire_mad AS marge_brute_unitaire,
         v.marge_nette_unitaire_mad AS marge_nette_unitaire,
         COALESCE(v.montant_net_recu_mad, ${amountExpression}) AS montant_net,
         COALESCE(c.nom_client, v.acheteur) AS client
       FROM vente v
       LEFT JOIN production pr ON pr.id_produit = v.id_produit
       LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
       LEFT JOIN recolte r ON r.id_recolte = COALESCE(v.id_recolte, lr.id_recolte)
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture, r.id_parcelle_culture)
       LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
       LEFT JOIN client c ON c.id_client = v.id_client
       WHERE ${where.join(" AND ")}
       ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC`,
      params,
    );
    return rows.map((row: any) => ({
      date: row.date,
      produit: row.produit,
      quantite: this.round(this.number(row.quantite), 3),
      unite: row.unite ?? "kg",
      prixUnitaire: this.round(this.number(row.prix_unitaire), 4),
      montantTotal: this.round(this.number(row.montant_total)),
      chargesVente: this.round(this.number(row.charges_vente)),
      chargesVenteUnitaire: this.nullableNumber(row.charges_vente_unitaire),
      coutRevientUnitaire: this.nullableNumber(row.cout_revient_unitaire),
      coutTotalUnitaire: this.nullableNumber(row.cout_total_unitaire),
      margeBruteUnitaire: this.nullableNumber(row.marge_brute_unitaire),
      margeNetteUnitaire: this.nullableNumber(row.marge_nette_unitaire),
      montantNet: this.round(this.number(row.montant_net)),
      client: row.client ?? null,
    }));
  }

  private async marginDetailCosts(idParcelle: number, filters: any) {
    const params: any[] = [idParcelle];
    const where = ["oa.id_parcelle = $1"];
    if (filters.idParcelleCulture) {
      params.push(filters.idParcelleCulture);
      where.push(
        `COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture, $${params.length}) = $${params.length}`,
      );
    }
    this.addDateFilters(filters, "oa.date_operation", where, params);
    const totalExpression = operationDirectCost("oa");
    const rows = await this.dataSource.query(
      `SELECT
         oa.date_operation AS date,
         COALESCE(NULLIF(oa.type_detaille, ''), NULLIF(oa.type_operation, ''), NULLIF(oa.categorie_operation, ''), 'Operation agricole') AS operation,
         oa.categorie_operation AS categorie,
         COALESCE(oa.cout_intrants, 0) AS cout_intrants,
         COALESCE(oa.cout_equipement, 0) AS cout_equipements,
         COALESCE(oa.cout_carburant_mad, 0) AS cout_carburant,
         COALESCE(oa.cout_main_oeuvre_occasionnelle, oa.cout_main_oeuvre, 0) AS cout_main_oeuvre,
         COALESCE(oa.cout_autres, 0) AS autres,
         ${totalExpression} AS cout_total
       FROM operation_agricole oa
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       WHERE ${where.join(" AND ")}
       ORDER BY oa.date_operation DESC NULLS LAST, oa.id_operation DESC`,
      params,
    );
    return rows.map((row: any) => ({
      date: row.date,
      operation: costOperationName(row),
      coutIntrants: this.round(this.number(row.cout_intrants)),
      coutEquipements: this.round(this.number(row.cout_equipements)),
      coutCarburant: this.round(this.number(row.cout_carburant)),
      coutMainOeuvre: this.round(this.number(row.cout_main_oeuvre)),
      autres: this.round(this.number(row.autres)),
      coutTotal: this.round(this.number(row.cout_total)),
    }));
  }

  async margeDetailsParcelle(
    idParcelle: number,
    rawFilters: Record<string, any> = {},
  ) {
    const context = await this.marginParcelContext(idParcelle);
    const filters = this.normalizeMarginFilters({
      ...rawFilters,
      idParcelle,
    });
    const [rows, ventes, couts] = await Promise.all([
      this.margesParParcelle(context.idExploitation, filters),
      this.marginDetailSales(idParcelle, filters),
      this.marginDetailCosts(idParcelle, filters),
    ]);
    const margin = rows[0] ?? {
      idParcelle: context.idParcelle,
      nomParcelle: context.nomParcelle,
      culture: context.culture,
      variete: context.variete,
      surface: context.surface,
      nombreVentes: 0,
      recettes: 0,
      coutsDirects: 0,
      coutsFixesImputes: null,
      margeBrute: 0,
      margeComplete: null,
      statut: "PROVISOIRE",
      statutCampagne: "PROVISOIRE",
      message: "Aucune donnée économique disponible pour cette parcelle.",
      detailCouts: {
        intrants: 0,
        carburant: 0,
        equipements: 0,
        mainOeuvreOccasionnelle: 0,
        autres: 0,
      },
    };
    const detailCouts = margin.detailCouts ?? {};
    const coutsFixes = margin.coutsFixesImputes ?? null;

    return {
      idParcelle: context.idParcelle,
      nomParcelle: context.nomParcelle,
      culture: context.culture,
      variete: context.variete,
      surface: context.surface,
      annee: filters.annee,
      recettesTotales: margin.recettes,
      chargesTotales: margin.coutsDirects,
      coutsFixesImputes: coutsFixes,
      margeBrute: margin.margeBrute,
      margeComplete: margin.margeComplete,
      statut: margin.statutCampagne ?? margin.statut,
      message: margin.message,
      syntheseCharges: {
        intrants: this.round(this.number(detailCouts.intrants)),
        equipements: this.round(this.number(detailCouts.equipements)),
        carburant: this.round(this.number(detailCouts.carburant)),
        mainOeuvreOccasionnelle: this.round(
          this.number(detailCouts.mainOeuvreOccasionnelle),
        ),
        mainOeuvrePermanenteImputee:
          coutsFixes === null ? null : this.round(this.number(coutsFixes)),
        autres: this.round(this.number(detailCouts.autres)),
      },
      ventes,
      couts,
    };
  }

  async bilanFinalParcelle(
    idParcelle: number,
    rawFilters: Record<string, any> = {},
  ) {
    const rawParcelleCultureId =
      rawFilters.idParcelleCulture ?? rawFilters.parcelleCultureId;
    const idParcelleCulture =
      rawParcelleCultureId !== undefined &&
      rawParcelleCultureId !== null &&
      rawParcelleCultureId !== ""
        ? Number(rawParcelleCultureId)
        : null;
    const campaign = await this.finalCampaignContext(
      idParcelle,
      idParcelleCulture,
    );
    const filters = this.normalizeMarginFilters({
      ...rawFilters,
      idParcelle,
      idParcelleCulture: campaign.idParcelleCulture,
      // Un achat, un travail ou une vente notes apres la cloture en font partie.
      campagneEntiere: true,
      annee:
        rawFilters.annee ??
        campaign.annee ??
        this.yearFromDate(campaign.dateCloture) ??
        new Date().getFullYear(),
      campagneCloturee: "true",
    });

    const shared: SharedReads = new Map();
    const [marginRows, ventes, couts, fixed, production] = await Promise.all([
      this.margesParParcelle(campaign.idExploitation, filters, shared),
      this.marginDetailSales(idParcelle, filters),
      this.marginDetailCosts(idParcelle, filters),
      this.fixedCostsForFinalCampaign(
        campaign.idExploitation,
        idParcelle,
        campaign.dateDebut,
        campaign.dateFin ?? campaign.dateCloture,
        shared,
        campaign.finPrecedente,
      ),
      this.campaignProductionSummary(campaign.idParcelleCulture),
    ]);

    const margin = marginRows[0] ?? {
      recettes: 0,
      coutsDirects: 0,
      chargesVente: 0,
      detailCouts: {},
      nombreVentes: 0,
    };
    const recettes = this.round(this.number(margin.recettes));
    const coutsDirects = this.round(this.number(margin.coutsDirects));
    const chargesVente = this.round(this.number(margin.chargesVente));
    const coutsFixes = fixed.cout;
    const margeBrute = this.round(recettes - coutsDirects);
    const margeApresChargesVente = this.round(
      recettes - coutsDirects - chargesVente,
    );
    const margeComplete =
      coutsFixes === null
        ? null
        : this.round(margeApresChargesVente - coutsFixes);
    const coutTotal =
      coutsFixes === null
        ? null
        : this.round(coutsDirects + chargesVente + coutsFixes);
    const surface = campaign.surface;
    const safeRate = (value: number | null) =>
      recettes > 0 && value !== null
        ? this.round((value / recettes) * 100, 2)
        : null;
    const perHa = (value: number | null) =>
      surface && surface > 0 && value !== null
        ? this.round(value / surface)
        : null;
    const warnings: string[] = [];
    if (!fixed.disponible) {
      warnings.push(
        "La part des salaires permanents n’a pas pu être calculée : elle n’est pas déduite de la marge.",
      );
    }
    if (campaign.resultatsARecalculer) {
      warnings.push(
        "Des données ont changé depuis la clôture. Les chiffres ci-dessous en tiennent compte.",
      );
    }
    if (campaign.statutDonneesCloture === "DONNEES_INCOMPLETES") {
      warnings.push("Certaines données manquaient au moment de la clôture.");
    }

    const detailCouts = margin.detailCouts ?? {};
    return {
      idParcelle: campaign.idParcelle,
      idParcelleCulture: campaign.idParcelleCulture,
      nomParcelle: campaign.nomParcelle,
      culture: campaign.culture,
      variete: campaign.variete,
      campagne: campaign.campagne,
      surface,
      statutCampagne: "CLOTUREE",
      dateDebut: campaign.dateDebut,
      dateFin: campaign.dateFin,
      dateCloture: campaign.dateCloture,
      statutDonneesCloture: campaign.statutDonneesCloture,
      accessibilite: "FIN_CAMPAGNE_SEULEMENT",
      periode: {
        dateDebut: campaign.dateDebut,
        dateFin: campaign.dateFin ?? campaign.dateCloture,
        moisPrisEnCompte: fixed.moisPrisEnCompte,
      },
      synthese: {
        recettesTotales: recettes,
        coutsDirects,
        chargesVente,
        coutsFixesImputes: coutsFixes,
        coutTotal,
        margeBrute,
        margeApresChargesVente,
        margeComplete,
        tauxMargeBrute: safeRate(margeBrute),
        tauxMargeApresChargesVente: safeRate(margeApresChargesVente),
        tauxMargeComplete: safeRate(margeComplete),
        recetteParHa: perHa(recettes),
        coutTotalParHa: perHa(coutTotal),
        margeCompleteParHa: perHa(margeComplete),
        nombreVentes: Math.trunc(this.number(margin.nombreVentes)),
        nombreOperations: couts.length,
      },
      syntheseCharges: {
        intrants: this.round(this.number(detailCouts.intrants)),
        equipements: this.round(this.number(detailCouts.equipements)),
        carburant: this.round(this.number(detailCouts.carburant)),
        mainOeuvreOccasionnelle: this.round(
          this.number(detailCouts.mainOeuvreOccasionnelle),
        ),
        mainOeuvrePermanenteImputee: coutsFixes,
        autres: this.round(this.number(detailCouts.autres)),
        chargesVente,
      },
      production,
      ventes,
      couts,
      avertissements: warnings,
      message: "Bilan économique final calculé après clôture de la campagne.",
    };
  }

  async historiqueEconomiqueParcelle(idParcelle: number) {
    const context = await this.marginParcelContext(idParcelle);
    const amountExpression = this.saleAmountExpression("v");
    const costExpression = operationDirectCost("oa");
    const readingSales = this.dataSource.query(
      `SELECT
         EXTRACT(YEAR FROM v.date_vente)::int AS annee,
         COALESCE(SUM(${amountExpression}), 0) AS recettes,
         COALESCE(SUM(COALESCE(v.total_charges_vente, 0)), 0) AS charges_vente
       FROM vente v
       LEFT JOIN production pr ON pr.id_produit = v.id_produit
       LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
       LEFT JOIN recolte r ON r.id_recolte = COALESCE(v.id_recolte, lr.id_recolte)
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture, r.id_parcelle_culture)
       WHERE v.date_vente IS NOT NULL
         AND COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle) = $1
       GROUP BY EXTRACT(YEAR FROM v.date_vente)::int`,
      [idParcelle],
    );
    const readingCosts = this.dataSource.query(
      `SELECT
         EXTRACT(YEAR FROM oa.date_operation)::int AS annee,
         COALESCE(SUM(${costExpression}), 0) AS charges_directes
       FROM operation_agricole oa
       WHERE oa.id_parcelle = $1
         AND oa.date_operation IS NOT NULL
       GROUP BY EXTRACT(YEAR FROM oa.date_operation)::int`,
      [idParcelle],
    );
    const [salesRows, costRows] = await Promise.all([
      readingSales,
      readingCosts,
    ]);

    const byYear = new Map<
      number,
      { recettes: number; chargesDirectes: number; chargesVente: number }
    >();
    for (const row of salesRows) {
      const year = Number(row.annee);
      if (!Number.isInteger(year)) continue;
      byYear.set(year, {
        recettes: this.number(row.recettes),
        chargesDirectes: byYear.get(year)?.chargesDirectes ?? 0,
        chargesVente: this.number(row.charges_vente),
      });
    }
    for (const row of costRows) {
      const year = Number(row.annee);
      if (!Number.isInteger(year)) continue;
      const existing = byYear.get(year) ?? {
        recettes: 0,
        chargesDirectes: 0,
        chargesVente: 0,
      };
      existing.chargesDirectes = this.number(row.charges_directes);
      byYear.set(year, existing);
    }

    const currentYear = new Date().getFullYear();
    // Une annee n'est finale que si la campagne en cours n'y a pas commence.
    const openSince = context.campagneCloturee
      ? null
      : this.yearFromDate(context.dateDebut ?? null);
    const isFinal = (year: number) =>
      context.campagneCloturee ||
      (openSince === null ? year < currentYear : year < openSince);
    const years = Array.from(byYear.keys()).sort((a, b) => a - b);
    const shared: SharedReads = new Map();
    const fixedByYear = await Promise.all(
      years.map((year) =>
        this.fixedCostsByParcel(
          context.idExploitation,
          {
            annee: year,
            mois: null,
            dateDebut: null,
            dateFin: null,
            idParcelle,
            culture: null,
            campagneCloturee: isFinal(year),
          },
          [idParcelle],
          shared,
        ),
      ),
    );
    const rows: any[] = [];
    for (const [index, year] of years.entries()) {
      const values = byYear.get(year)!;
      const fixed = fixedByYear[index];
      const fixedValue = fixed.available
        ? this.round(this.number(fixed.fixed.get(idParcelle) ?? 0))
        : null;
      // Meme calcul que buildMarginRow : sans cout fixe connu, la marge reste
      // brute et seules les charges directes sont deduites.
      const charges = this.round(
        fixedValue === null
          ? values.chargesDirectes
          : values.chargesDirectes + values.chargesVente + fixedValue,
      );
      const margeBrute = this.round(values.recettes - values.chargesDirectes);
      const margeComplete =
        fixedValue === null ? null : this.round(values.recettes - charges);
      rows.push({
        annee: year,
        recettes: this.round(values.recettes),
        chargesDirectes: this.round(values.chargesDirectes),
        chargesVente: this.round(values.chargesVente),
        coutsFixesImputes: fixedValue,
        charges,
        margeBrute,
        marge: margeComplete ?? margeBrute,
        margeComplete,
        statut: isFinal(year) ? "FINAL" : "PROVISOIRE",
        message: isFinal(year)
          ? "Campagne historique calculée à partir des données enregistrées."
          : "Les résultats sont provisoires et peuvent évoluer.",
      });
    }
    return rows;
  }

  async calculerCoutFixeMainOeuvreMensuel(
    idParcelle: number,
    annee: number,
  ): Promise<CoutFixeMainOeuvreMensuelDto[]> {
    if (!Number.isInteger(idParcelle) || idParcelle <= 0) {
      throw new BadRequestException("idParcelle doit être un entier positif.");
    }

    const validYear = this.validateYear(annee);
    const parcelle = await this.dataSource
      .createQueryBuilder()
      .select("p.id_parcelle", "id_parcelle")
      .addSelect("p.id_exploitation", "id_exploitation")
      .from("parcelle", "p")
      .where("p.id_parcelle = :idParcelle", { idParcelle })
      .getRawOne<{ id_parcelle: number; id_exploitation: number }>();

    if (!parcelle?.id_exploitation) {
      throw new NotFoundException("Parcelle introuvable.");
    }

    const idExploitation = Number(parcelle.id_exploitation);

    const masseSalarialeRow = await this.dataSource
      .createQueryBuilder()
      .select(
        `COALESCE(SUM(
          COALESCE(mo.salaire_mensuel_mad, mo.salaire_mensuel, 0)
          + COALESCE(mo.cotisations_sociales_mensuelles_mad, 0)
        ), 0)`,
        "masse_salariale_globale",
      )
      .from("main_oeuvre", "mo")
      .where("mo.id_exploitation = :idExploitation", { idExploitation })
      .andWhere("COALESCE(mo.actif, TRUE) = TRUE")
      .andWhere("COALESCE(mo.type_main_oeuvre, 'permanent') = 'permanent'")
      .getRawOne<{ masse_salariale_globale: string | number }>();

    const masseSalarialeGlobale = this.number(
      masseSalarialeRow?.masse_salariale_globale,
    );

    const startDate = `${validYear}-01-01`;
    const endDate = `${validYear + 1}-01-01`;

    const hoursExpression =
      "COALESCE(NULLIF(oa.duree_heures, 0), NULLIF(oa.duree_operation, 0), 0)";

    const hourRows = await this.dataSource
      .createQueryBuilder()
      .select("EXTRACT(MONTH FROM oa.date_operation)", "mois")
      .addSelect(
        `COALESCE(SUM(CASE
          WHEN oa.id_parcelle = :idParcelle THEN ${hoursExpression}
          ELSE 0
        END), 0)`,
        "heures_parcelle",
      )
      .addSelect(
        `COALESCE(SUM(${hoursExpression}), 0)`,
        "heures_totales_exploitation",
      )
      .from("operation_agricole", "oa")
      .innerJoin("parcelle", "p", "p.id_parcelle = oa.id_parcelle")
      .where("p.id_exploitation = :idExploitation", { idExploitation })
      .andWhere("oa.date_operation >= :startDate", { startDate })
      .andWhere("oa.date_operation < :endDate", { endDate })
      .setParameter("idParcelle", idParcelle)
      .groupBy("EXTRACT(MONTH FROM oa.date_operation)")
      .getRawMany<{
        mois: string | number;
        heures_parcelle: string | number;
        heures_totales_exploitation: string | number;
      }>();

    const hoursByMonth = new Map<
      number,
      { heuresParcelle: number; heuresTotalesExploitation: number }
    >();
    for (const row of hourRows) {
      const mois = Math.trunc(this.number(row.mois));
      if (mois < 1 || mois > 12) {
        continue;
      }
      hoursByMonth.set(mois, {
        heuresParcelle: this.number(row.heures_parcelle),
        heuresTotalesExploitation: this.number(row.heures_totales_exploitation),
      });
    }

    let cumulative = 0;

    // Imputation ABC (Activity-Based Costing) :
    // le cout fixe mensuel de la main-d'oeuvre permanente est affecte a la parcelle
    // selon son ratio d'effort reel : heures parcelle / heures totales exploitation.
    return Array.from({ length: 12 }, (_, index) => {
      const mois = index + 1;
      const hours = hoursByMonth.get(mois) ?? {
        heuresParcelle: 0,
        heuresTotalesExploitation: 0,
      };
      const ratioEffort =
        hours.heuresTotalesExploitation > 0
          ? hours.heuresParcelle / hours.heuresTotalesExploitation
          : 0;
      const coutImputeMensuel = masseSalarialeGlobale * ratioEffort;
      cumulative += coutImputeMensuel;

      return {
        mois,
        masseSalarialeGlobale: this.round(masseSalarialeGlobale),
        heuresParcelle: this.round(hours.heuresParcelle),
        heuresTotalesExploitation: this.round(hours.heuresTotalesExploitation),
        ratioEffort: this.round(ratioEffort, 4),
        coutImputeMensuel: this.round(coutImputeMensuel),
        coutImputeCumule: this.round(cumulative),
      };
    });
  }

  async repartitionSalairesMainOeuvrePermanente(
    idExploitation: number,
  ): Promise<RepartitionSalairesMainOeuvreDto> {
    if (!Number.isInteger(idExploitation) || idExploitation <= 0) {
      throw new BadRequestException(
        "idExploitation doit être un entier positif.",
      );
    }

    const exploitation = await this.dataSource
      .createQueryBuilder()
      .select("e.id_exploitation", "id_exploitation")
      .from("exploitation", "e")
      .where("e.id_exploitation = :idExploitation", { idExploitation })
      .getRawOne<{ id_exploitation: number }>();

    if (!exploitation?.id_exploitation) {
      throw new NotFoundException("Exploitation introuvable.");
    }

    const rows = await this.dataSource
      .createQueryBuilder()
      .select(
        `COALESCE(NULLIF(TRIM(mo.categorie_main_oeuvre), ''), 'non_renseignee')`,
        "categorie",
      )
      .addSelect("COUNT(*)", "nombre_salaries")
      .addSelect(
        `COALESCE(SUM(COALESCE(mo.salaire_mensuel_mad, mo.salaire_mensuel, 0)), 0)`,
        "salaire_mensuel",
      )
      .addSelect(
        `COALESCE(SUM(COALESCE(mo.cotisations_sociales_mensuelles_mad, 0)), 0)`,
        "cotisations_mensuelles",
      )
      .addSelect(
        `COALESCE(SUM(
          COALESCE(mo.salaire_mensuel_mad, mo.salaire_mensuel, 0)
          + COALESCE(mo.cotisations_sociales_mensuelles_mad, 0)
        ), 0)`,
        "cout_mensuel_total",
      )
      .addSelect(
        `AVG(NULLIF(COALESCE(mo.cout_horaire_retenu_mad_h, mo.cout, 0), 0))`,
        "cout_horaire_retenu_moyen",
      )
      .from("main_oeuvre", "mo")
      .where("mo.id_exploitation = :idExploitation", { idExploitation })
      .andWhere("COALESCE(mo.actif, TRUE) = TRUE")
      .andWhere("COALESCE(mo.type_main_oeuvre, 'permanent') = 'permanent'")
      .groupBy(
        `COALESCE(NULLIF(TRIM(mo.categorie_main_oeuvre), ''), 'non_renseignee')`,
      )
      .orderBy("cout_mensuel_total", "DESC")
      .getRawMany<{
        categorie: string;
        nombre_salaries: string | number;
        salaire_mensuel: string | number;
        cotisations_mensuelles: string | number;
        cout_mensuel_total: string | number;
        cout_horaire_retenu_moyen: string | number | null;
      }>();

    const salaryTotal = rows.reduce(
      (sum, row) => sum + this.number(row.salaire_mensuel),
      0,
    );
    const contributionsTotal = rows.reduce(
      (sum, row) => sum + this.number(row.cotisations_mensuelles),
      0,
    );
    const monthlyTotal = rows.reduce(
      (sum, row) => sum + this.number(row.cout_mensuel_total),
      0,
    );
    const workersTotal = rows.reduce(
      (sum, row) => sum + Math.trunc(this.number(row.nombre_salaries)),
      0,
    );

    const categories: RepartitionSalairesMainOeuvreCategorieDto[] = rows.map(
      (row) => {
        const coutMensuelTotal = this.number(row.cout_mensuel_total);
        const averageHourly = row.cout_horaire_retenu_moyen;
        return {
          categorie: row.categorie,
          libelle: this.workforceCategoryLabel(row.categorie),
          nombreSalaries: Math.trunc(this.number(row.nombre_salaries)),
          salaireMensuel: this.round(this.number(row.salaire_mensuel)),
          cotisationsMensuelles: this.round(
            this.number(row.cotisations_mensuelles),
          ),
          coutMensuelTotal: this.round(coutMensuelTotal),
          partPourcentage:
            monthlyTotal > 0
              ? this.round((coutMensuelTotal / monthlyTotal) * 100, 1)
              : 0,
          coutHoraireRetenuMoyen:
            averageHourly === null || averageHourly === undefined
              ? null
              : this.round(this.number(averageHourly), 2),
        };
      },
    );

    return {
      idExploitation,
      nombreSalaries: workersTotal,
      salaireMensuelTotal: this.round(salaryTotal),
      cotisationsMensuellesTotal: this.round(contributionsTotal),
      masseSalarialeMensuelle: this.round(monthlyTotal),
      categories,
    };
  }

  async create(dto: CreateAnalyseEconomiqueDto) {
    if (!dto.id_produit) {
      return {
        message:
          "id_produit est obligatoire pour calculer automatiquement une analyse economique",
      };
    }
    return calculateEconomicAnalysisForProductionWithDataSource(
      this.dataSource,
      Number(dto.id_produit),
      true,
    );
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT ae.*, pr.id_parcelle_culture
       FROM analyse_economique ae
       LEFT JOIN production pr ON pr.id_produit = ae.id_produit
       ORDER BY ae.id_analyse_eco`,
    );
  }

  async calculateForProduction(idProduit: number) {
    return calculateEconomicAnalysisForProductionWithDataSource(
      this.dataSource,
      idProduit,
      true,
    );
  }

  async comparaisonParcelles(idExploitation: number) {
    const parcelleCultures = await this.dataSource.query(
      `SELECT pc.id_parcelle_culture
       FROM parcelle p
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       WHERE p.id_exploitation = $1`,
      [idExploitation],
    );

    for (const parcelleCulture of parcelleCultures) {
      await calculateProductionCostWithDataSource(
        this.dataSource,
        Number(parcelleCulture.id_parcelle_culture),
        true,
      );
    }

    return this.dataSource.query(
      `SELECT
         p.nom_parcelle,
         c.nom_culture,
         p.superficie_parcelle,
         pr.quantite_produite,
         pr.cout_production,
         COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) AS chiffre_affaires,
         COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) - COALESCE(pr.cout_production, 0) AS marge,
         pr.rendement_hectare,
         CASE
           WHEN COALESCE(p.superficie_parcelle, 0) > 0
           THEN ROUND(((COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) - COALESCE(pr.cout_production, 0)) / p.superficie_parcelle)::numeric, 2)
           ELSE 0
         END AS marge_hectare
       FROM parcelle p
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       LEFT JOIN production pr ON pr.id_parcelle_culture = pc.id_parcelle_culture
       LEFT JOIN (
         SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
       ) vc ON vc.id_produit_effectif = pr.id_produit
       WHERE p.id_exploitation = $1
       GROUP BY p.nom_parcelle, c.nom_culture, p.superficie_parcelle, pr.id_produit, pr.quantite_produite, pr.cout_production, pr.rendement_hectare
       ORDER BY p.nom_parcelle`,
      [idExploitation],
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      "SELECT * FROM analyse_economique WHERE id_analyse_eco = $1",
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Analyse économique introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateAnalyseEconomiqueDto) {
    const current = await this.dataSource.query(
      "SELECT * FROM analyse_economique WHERE id_analyse_eco = $1",
      [id],
    );
    if (!current.length) {
      throw new NotFoundException("Analyse économique introuvable");
    }

    const data = this.preparePayload(dto as Record<string, any>);
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    if (fields.length === 0) {
      return calculateEconomicAnalysisForProductionWithDataSource(
        this.dataSource,
        Number(current[0].id_produit),
        true,
      );
    }
    const assignments = fields
      .map((column, index) => `${column} = $${index + 1}`)
      .join(", ");
    const values = fields.map((column) => data[column] ?? null);
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE analyse_economique SET ${assignments} WHERE id_analyse_eco = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    const updated = result[0];
    if (!updated?.id_produit) {
      if (!updated) {
        throw new NotFoundException("Analyse économique introuvable");
      }
      return updated;
    }
    return calculateEconomicAnalysisForProductionWithDataSource(
      this.dataSource,
      Number(updated.id_produit),
      true,
    );
  }

  async remove(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        "DELETE FROM analyse_economique WHERE id_analyse_eco = $1 RETURNING *",
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Analyse économique introuvable");
    }
    return result[0];
  }
}
