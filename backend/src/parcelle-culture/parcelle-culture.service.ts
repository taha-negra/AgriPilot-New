import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import {
  calculateProductionCostWithDataSource,
  operationDirectCost,
} from "../common/costs";
import { operationCampaignColumn } from "../common/campaigns";
import { prepareAtStart, runOnce } from "../common/utils/once";
import { CreateParcelleCultureDto } from "./dto/create-parcelle-culture.dto";
import { UpdateParcelleCultureDto } from "./dto/update-parcelle-culture.dto";

type CampaignStatus = "PLANIFIEE" | "EN_COURS" | "A_VERIFIER" | "CLOTUREE";

type Executor = {
  query: (sql: string, params?: any[]) => Promise<any>;
};

@Injectable()
export class ParcelleCultureService implements OnModuleInit {
  private readonly logger = new Logger(ParcelleCultureService.name);
  private readonly createColumns = [
    "id_parcelle",
    "id_culture",
    "id_itineraire",
    "date_debut",
    "date_fin",
    "precedent_cultural",
    "mode_traitement_meme_culture",
    "groupe_traitement_meme_culture",
    "campagne",
  ];
  private readonly updateColumns = [
    "id_parcelle",
    "id_culture",
    "id_itineraire",
    "date_debut",
    "date_fin",
    "precedent_cultural",
    "mode_traitement_meme_culture",
    "groupe_traitement_meme_culture",
    "campagne",
  ];

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureSchema());
  }

  private readonly ensureSchema = runOnce(async () => {
    await this.dataSource.query(
      `ALTER TABLE parcelle_culture
         ADD COLUMN IF NOT EXISTS precedent_cultural VARCHAR(120),
         ADD COLUMN IF NOT EXISTS mode_traitement_meme_culture VARCHAR(40),
         ADD COLUMN IF NOT EXISTS groupe_traitement_meme_culture VARCHAR(120),
         ADD COLUMN IF NOT EXISTS campagne VARCHAR(120),
         ADD COLUMN IF NOT EXISTS statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
         ADD COLUMN IF NOT EXISTS date_cloture TIMESTAMP,
         ADD COLUMN IF NOT EXISTS cloturee_par VARCHAR(120),
         ADD COLUMN IF NOT EXISTS commentaire_cloture TEXT,
         ADD COLUMN IF NOT EXISTS statut_donnees_cloture VARCHAR(80),
         ADD COLUMN IF NOT EXISTS resultats_a_recalculer BOOLEAN DEFAULT FALSE,
         ADD COLUMN IF NOT EXISTS date_reouverture TIMESTAMP,
         ADD COLUMN IF NOT EXISTS commentaire_reouverture TEXT`,
    );
    await this.dataSource.query(
      `UPDATE parcelle_culture
         SET statut_campagne = COALESCE(statut_campagne, 'EN_COURS'),
             resultats_a_recalculer = COALESCE(resultats_a_recalculer, FALSE)`,
    );
    await this.dataSource.query(
      `ALTER TABLE IF EXISTS operation_agricole
         ${operationCampaignColumn},
         ADD COLUMN IF NOT EXISTS id_operation_planifiee INT,
         ADD COLUMN IF NOT EXISTS nombre_personnes_permanentes INT,
         ADD COLUMN IF NOT EXISTS heures_reelles_main_oeuvre_permanente NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS heures_reelles_disponibles BOOLEAN DEFAULT FALSE`,
    );
    await this.dataSource.query(
      `UPDATE parcelle_culture pc
         SET campagne = COALESCE(pc.campagne, latest_plan.campagne)
         FROM (
           SELECT DISTINCT ON (id_parcelle_culture)
                  id_parcelle_culture,
                  campagne
           FROM plan_cultural
           WHERE id_parcelle_culture IS NOT NULL
             AND NULLIF(TRIM(COALESCE(campagne, '')), '') IS NOT NULL
           ORDER BY id_parcelle_culture, created_at DESC NULLS LAST, id_plan DESC
         ) latest_plan
         WHERE latest_plan.id_parcelle_culture = pc.id_parcelle_culture
           AND pc.campagne IS NULL`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_parcelle_culture_statut_campagne
         ON parcelle_culture(statut_campagne)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_parcelle_culture_cloture
         ON parcelle_culture(id_parcelle, statut_campagne, date_cloture)`,
    );
  });

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    for (const field of [
      "precedent_cultural",
      "groupe_traitement_meme_culture",
      "campagne",
    ]) {
      if (Object.prototype.hasOwnProperty.call(data, field)) {
        data[field] = this.cleanText(data[field]);
      }
    }
    if (
      Object.prototype.hasOwnProperty.call(data, "mode_traitement_meme_culture")
    ) {
      data.mode_traitement_meme_culture = this.cleanSameCultureTreatment(
        data.mode_traitement_meme_culture,
      );
    }
    return data;
  }

  private cleanSameCultureTreatment(value: unknown): string | null {
    const cleaned = this.cleanText(value);
    if (
      cleaned === "bloc_cultural_unique" ||
      cleaned === "parcelles_distinctes"
    ) {
      return cleaned;
    }
    return null;
  }

  private cleanText(value: unknown): string | null {
    if (value == null) return null;
    const cleaned = String(value).trim();
    return cleaned.length > 0 ? cleaned : null;
  }

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  private number(value: unknown, fallback = 0): number {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : fallback;
  }

  private round(value: number, decimals = 2): number {
    const factor = 10 ** decimals;
    return Math.round((value + Number.EPSILON) * factor) / factor;
  }

  private campaignLabel(row: any) {
    const culture = [row.nom_culture, row.variete].filter(Boolean).join(" ");
    return [row.nom_parcelle, culture || null, row.campagne || null]
      .filter(Boolean)
      .join(" - ");
  }

  private normalizeCampaignStatus(value: unknown): CampaignStatus {
    const status = String(value ?? "")
      .trim()
      .toUpperCase();
    if (
      status === "PLANIFIEE" ||
      status === "EN_COURS" ||
      status === "A_VERIFIER" ||
      status === "CLOTUREE"
    ) {
      return status;
    }
    return "EN_COURS";
  }

  private baseSelectSql(whereClause: string) {
    return `SELECT pc.*,
                   p.nom_parcelle,
                   p.id_exploitation,
                   p.superficie_parcelle,
                   c.nom_culture,
                   c.variete,
                   i.nom_itineraire,
                   COALESCE(pc.campagne, latest_plan.campagne) AS campagne
            FROM parcelle_culture pc
            LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
            LEFT JOIN culture c ON c.id_culture = pc.id_culture
            LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire
            LEFT JOIN LATERAL (
              SELECT pl.campagne
              FROM plan_cultural pl
              WHERE pl.id_parcelle_culture = pc.id_parcelle_culture
                AND NULLIF(TRIM(COALESCE(pl.campagne, '')), '') IS NOT NULL
              ORDER BY pl.created_at DESC NULLS LAST, pl.id_plan DESC
              LIMIT 1
            ) latest_plan ON TRUE
            ${whereClause}`;
  }

  /**
   * Premiere campagne d'une parcelle, ou la suivante quand la derniere est
   * cloturee. Les anciennes operations gardent alors leur campagne.
   */
  async create(dto: CreateParcelleCultureDto) {
    await this.ensureSchema();
    const data = this.preparePayload(dto as Record<string, any>);
    return this.dataSource.transaction(async (manager) => {
      const previous = await this.latestCampaign(manager, data.id_parcelle);
      if (previous) {
        data.date_debut ??= new Date().toISOString().slice(0, 10);
        await this.leaveCampaign(manager, previous, data.date_debut);
      }
      const fields = this.createColumns.filter(
        (column) => data[column] !== undefined,
      );
      const values = fields.map((column) => data[column] ?? null);
      const placeholders = fields.map((_, index) => `$${index + 1}`).join(", ");
      const result = await manager.query(
        `INSERT INTO parcelle_culture (${fields.join(", ")})
         VALUES (${placeholders})
         RETURNING *`,
        values,
      );
      return this.firstRow(result);
    });
  }

  private async latestCampaign(executor: Executor, idParcelle: unknown) {
    const rows = await executor.query(
      `SELECT pc.id_parcelle_culture,
              pc.id_parcelle,
              pc.statut_campagne,
              to_char(COALESCE(pc.date_debut, (
                SELECT MIN(oa.date_operation)::date
                FROM operation_agricole oa
                WHERE oa.id_parcelle = pc.id_parcelle
              )), 'YYYY-MM-DD') AS debut
       FROM parcelle_culture pc
       WHERE pc.id_parcelle = $1
       ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
       LIMIT 1`,
      [idParcelle],
    );
    return this.firstRow(rows);
  }

  /** Range la campagne finie avant que la suivante commence le [nextStart]. */
  private async leaveCampaign(
    executor: Executor,
    previous: any,
    nextStart: string,
  ) {
    if (this.normalizeCampaignStatus(previous.statut_campagne) !== "CLOTUREE") {
      throw new BadRequestException(
        "Clôturez d'abord la campagne en cours de cette parcelle.",
      );
    }
    if (previous.debut && nextStart <= previous.debut) {
      const [year, month, day] = previous.debut.split("-");
      throw new BadRequestException(
        `La nouvelle campagne doit commencer après le ${day}/${month}/${year}, début de la précédente.`,
      );
    }
    const { id_parcelle, id_parcelle_culture } = previous;
    await executor.query(
      `UPDATE operation_agricole oa
       SET id_parcelle_culture = COALESCE((
         SELECT po.id_parcelle_culture
         FROM plan_operatoire po
         WHERE po.id_plan = oa.id_plan
       ), $2)
       WHERE oa.id_parcelle = $1 AND oa.id_parcelle_culture IS NULL`,
      [id_parcelle, id_parcelle_culture],
    );
    await executor.query(
      `UPDATE parcelle_culture
       SET date_fin = LEAST(date_fin, $2::date)
       WHERE id_parcelle_culture = $1`,
      [id_parcelle_culture, nextStart],
    );
    await executor.query(
      `UPDATE plan_cultural
       SET actif = FALSE, updated_at = CURRENT_TIMESTAMP
       WHERE id_parcelle = $1 AND actif = TRUE`,
      [id_parcelle],
    );
  }

  async findAll() {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.baseSelectSql("")}
       ORDER BY pc.id_parcelle_culture`,
    );
  }

  async findByParcelle(idParcelle: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.baseSelectSql("WHERE pc.id_parcelle = $1")}
       ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC`,
      [idParcelle],
    );
  }

  async findOne(id: number) {
    await this.ensureSchema();
    const result = await this.dataSource.query(
      this.baseSelectSql("WHERE pc.id_parcelle_culture = $1"),
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle-culture introuvable");
    }
    return row;
  }

  async update(id: number, dto: UpdateParcelleCultureDto) {
    await this.ensureSchema();
    const current = await this.findOne(id);
    const data = this.preparePayload(dto as Record<string, any>);
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    if (fields.length === 0) {
      return { message: "Aucun champ à mettre à jour" };
    }

    const closed =
      this.normalizeCampaignStatus(current.statut_campagne) === "CLOTUREE";
    const assignments = fields
      .map((column, index) => `${column} = $${index + 1}`)
      .join(", ");
    const values = fields.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `UPDATE parcelle_culture
       SET ${assignments},
           resultats_a_recalculer = CASE
             WHEN $${fields.length + 2} THEN TRUE
             ELSE resultats_a_recalculer
           END
       WHERE id_parcelle_culture = $${fields.length + 1}
       RETURNING *`,
      [...values, id, closed],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle-culture introuvable");
    }
    return {
      ...row,
      avertissement_modification: closed
        ? "Cette campagne est cloturee. Toute modification peut changer les resultats finaux."
        : null,
    };
  }

  async diagnosticCloture(id: number) {
    await this.ensureSchema();
    const campaign = await this.findOne(id);
    const plannedRows = await this.plannedOperationsForCampaign(id);
    const realizedRows = await this.realizedOperationsForCampaign(id);
    const sales = await this.salesSummaryForCampaign(id);
    const production = await this.productionSummaryForCampaign(id);

    const plannedNonRealized = plannedRows.filter((row: any) => !row.realisee);
    const plannedRealized = plannedRows.filter((row: any) => row.realisee);
    const realizedNonPlanned = realizedRows.filter(
      (row: any) => !row.id_operation_planifiee,
    );
    const realizedWithoutHours = realizedRows.filter(
      (row: any) => !row.heures_reelles_disponibles,
    );
    const realizedWithCost = realizedRows.filter(
      (row: any) =>
        this.number(row.cout_total_operation ?? row.cout_operation) > 0,
    );
    const overduePlanned = plannedNonRealized.filter(
      (row: any) => row.est_depassee,
    );
    const futurePlanned = plannedNonRealized.filter(
      (row: any) => !row.est_depassee,
    );
    // La marge brute des autres pages : sans recolte, les travaux ont deja coute.
    const operationsCost = this.round(
      realizedRows.reduce(
        (total: number, row: any) =>
          total + this.number(row.cout_total_operation),
        0,
      ),
    );
    const margin = this.round(sales.chiffreAffaires - operationsCost);
    const actualStatus = this.normalizeCampaignStatus(campaign.statut_campagne);
    const suggestedStatus = this.suggestCampaignStatus({
      actualStatus,
      plannedRows,
      realizedRows,
      salesCount: sales.nombreVentes,
      overduePlanned,
      futurePlanned,
    });
    const warnings = this.closureWarnings({
      plannedNonRealized,
      realizedNonPlanned,
      realizedWithoutHours,
      realizedRows,
      realizedWithCost,
      sales,
      production,
    });
    const dataStatus = warnings.length > 0 ? "DONNEES_INCOMPLETES" : "COMPLET";

    return {
      idParcelleCulture: Number(campaign.id_parcelle_culture),
      idParcelle: Number(campaign.id_parcelle),
      idExploitation: Number(campaign.id_exploitation),
      libelleCampagne: this.campaignLabel(campaign),
      statutCampagneActuel: actualStatus,
      statutCampagneSuggere: suggestedStatus,
      dateCloture: campaign.date_cloture ?? null,
      resultatsARecalculer: campaign.resultats_a_recalculer === true,
      peutCloturer: actualStatus !== "CLOTUREE",
      clotureBloquee: false,
      statutDonnees: dataStatus,
      compteurs: {
        operationsPlanifiees: plannedRows.length,
        operationsRealisees: realizedRows.length,
        operationsPlanifieesRealisees: plannedRealized.length,
        operationsPrevuesNonRealisees: plannedNonRealized.length,
        operationsRealiseesNonPlanifiees: realizedNonPlanned.length,
        operationsRealiseesSansHeuresReelles: realizedWithoutHours.length,
        operationsPrevuesDepassees: overduePlanned.length,
        operationsFuturesRestantes: futurePlanned.length,
        ventesEnregistrees: sales.nombreVentes,
        coutsOperationsEnregistres: realizedWithCost.length,
        productionsEnregistrees: production.nombreProductions,
      },
      margeProvisoireActuelle: {
        chiffreAffaires: sales.chiffreAffaires,
        coutOperations: operationsCost,
        coutProduction: production.coutProduction,
        marge: margin,
      },
      avertissements: warnings,
      operationsPrevuesNonRealisees: plannedNonRealized,
      operationsRealiseesNonPlanifiees: realizedNonPlanned,
      operationsRealiseesSansHeuresReelles: realizedWithoutHours,
      message:
        actualStatus === "CLOTUREE"
          ? "Campagne déjà clôturée."
          : "La clôture est volontaire. Les avertissements n'empêchent pas la confirmation.",
    };
  }

  async cloturer(id: number, dto: Record<string, any> = {}) {
    await this.ensureSchema();
    const diagnostic = await this.diagnosticCloture(id);
    if (diagnostic.statutCampagneActuel === "CLOTUREE") {
      return {
        message: "Campagne déjà clôturée.",
        diagnostic,
      };
    }

    const commentaire = this.cleanText(dto.commentaire_cloture);
    const clotureePar = this.cleanText(dto.cloturee_par);
    const result = await this.dataSource.query(
      `UPDATE parcelle_culture
       SET statut_campagne = 'CLOTUREE',
           date_cloture = CURRENT_TIMESTAMP,
           cloturee_par = $2,
           commentaire_cloture = $3,
           statut_donnees_cloture = $4,
           date_fin = COALESCE(date_fin, CURRENT_DATE),
           -- Rien n'a change depuis la cloture, qui a lieu maintenant.
           resultats_a_recalculer = FALSE
       WHERE id_parcelle_culture = $1
       RETURNING *`,
      [id, clotureePar, commentaire, diagnostic.statutDonnees],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle-culture introuvable");
    }

    return {
      message:
        diagnostic.statutDonnees === "DONNEES_INCOMPLETES"
          ? "Campagne clôturée avec données incomplètes. Les résultats finaux peuvent être partiels."
          : "Campagne clôturée. Les résultats peuvent maintenant être recalculés en final.",
      parcelleCulture: row,
      diagnostic: await this.diagnosticCloture(id),
    };
  }

  async reouvrir(id: number, dto: Record<string, any> = {}) {
    await this.ensureSchema();
    const current = await this.findOne(id);
    if (this.normalizeCampaignStatus(current.statut_campagne) !== "CLOTUREE") {
      throw new BadRequestException("Cette campagne n'est pas clôturée.");
    }
    const latest = await this.latestCampaign(
      this.dataSource,
      current.id_parcelle,
    );
    if (Number(latest?.id_parcelle_culture) !== id) {
      throw new BadRequestException(
        "Une nouvelle campagne a déjà commencé sur cette parcelle : celle-ci reste clôturée.",
      );
    }
    const result = await this.dataSource.query(
      `UPDATE parcelle_culture
       SET statut_campagne = 'EN_COURS',
           date_reouverture = CURRENT_TIMESTAMP,
           commentaire_reouverture = $2,
           date_fin = NULL,
           date_cloture = NULL,
           statut_donnees_cloture = NULL,
           resultats_a_recalculer = TRUE
       WHERE id_parcelle_culture = $1
       RETURNING *`,
      [id, this.cleanText(dto.commentaire_reouverture)],
    );
    return {
      message:
        "Campagne rouverte. Les résultats finaux devront être recalculés après modification.",
      parcelleCulture: this.firstRow(result),
    };
  }

  async recalculerResultats(id: number) {
    await this.ensureSchema();
    await this.findOne(id);
    const production = await calculateProductionCostWithDataSource(
      this.dataSource,
      id,
      true,
    );
    await this.dataSource.query(
      `UPDATE parcelle_culture
       SET resultats_a_recalculer = FALSE
       WHERE id_parcelle_culture = $1`,
      [id],
    );
    return {
      message: "Résultats recalculés pour la parcelle-culture.",
      production,
      diagnostic: await this.diagnosticCloture(id),
    };
  }

  async remove(id: number) {
    await this.ensureSchema();
    const result = await this.dataSource.query(
      `DELETE FROM parcelle_culture WHERE id_parcelle_culture = $1 RETURNING *`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle-culture introuvable");
    }
    return row;
  }

  private async plannedOperationsForCampaign(idParcelleCulture: number) {
    return this.dataSource.query(
      `SELECT op.id_operation_planifiee,
              op.nom_operation,
              op.categorie_operation,
              op.operation_code,
              COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) AS date_planifiee,
              COALESCE(op.statut_execution, 'non_executee') AS statut_execution,
              op.id_operation_reelle,
              (
                COALESCE(op.statut_execution, 'non_executee') = 'executee'
                OR op.id_operation_reelle IS NOT NULL
              ) AS realisee,
              (
                COALESCE(op.statut_execution, 'non_executee') <> 'executee'
                AND op.id_operation_reelle IS NULL
                AND COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) < CURRENT_DATE
              ) AS est_depassee
       FROM operation_planifiee op
       JOIN plan_cultural pl ON pl.id_plan = op.id_plan
       WHERE pl.id_parcelle_culture = $1
         AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
       ORDER BY date_planifiee, op.ordre_affichage NULLS LAST, op.id_operation_planifiee`,
      [idParcelleCulture],
    );
  }

  private async realizedOperationsForCampaign(idParcelleCulture: number) {
    return this.dataSource.query(
      `WITH target AS (
         SELECT *
         FROM parcelle_culture
         WHERE id_parcelle_culture = $1
       )
       SELECT DISTINCT ON (oa.id_operation)
              oa.id_operation,
              oa.id_operation_planifiee,
              oa.type_operation,
              oa.categorie_operation,
              oa.type_detaille,
              oa.date_operation,
              oa.duree_heures,
              oa.nombre_personnes_permanentes,
              oa.heures_reelles_main_oeuvre_permanente,
              COALESCE(oa.heures_reelles_disponibles, FALSE) AS heures_reelles_disponibles,
              ${operationDirectCost("oa")} AS cout_total_operation
       FROM operation_agricole oa
       JOIN target pc ON pc.id_parcelle = oa.id_parcelle
       LEFT JOIN operation_planifiee op ON op.id_operation_planifiee = oa.id_operation_planifiee
       LEFT JOIN plan_cultural pl_op ON pl_op.id_plan = op.id_plan
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       WHERE COALESCE(
           oa.id_parcelle_culture,
           pl_op.id_parcelle_culture,
           po.id_parcelle_culture,
           pc.id_parcelle_culture
         ) = pc.id_parcelle_culture
       ORDER BY oa.id_operation, oa.date_operation`,
      [idParcelleCulture],
    );
  }

  private async salesSummaryForCampaign(idParcelleCulture: number) {
    const rows = await this.dataSource.query(
      `SELECT COUNT(DISTINCT v.id_vente) AS nombre_ventes,
              COALESCE(SUM(COALESCE(v.montant_total_recu_mad, COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0))), 0) AS chiffre_affaires
       FROM vente v
       LEFT JOIN production pr ON pr.id_produit = v.id_produit
       WHERE COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture) = $1`,
      [idParcelleCulture],
    );
    const row = rows[0] ?? {};
    return {
      nombreVentes: this.number(row.nombre_ventes),
      chiffreAffaires: this.round(this.number(row.chiffre_affaires)),
    };
  }

  private async productionSummaryForCampaign(idParcelleCulture: number) {
    const rows = await this.dataSource.query(
      `SELECT COUNT(*) AS nombre_productions,
              COALESCE(SUM(COALESCE(cout_production, 0)), 0) AS cout_production,
              COALESCE(SUM(COALESCE(quantite_produite, 0)), 0) AS quantite_produite
       FROM production
       WHERE id_parcelle_culture = $1`,
      [idParcelleCulture],
    );
    const row = rows[0] ?? {};
    return {
      nombreProductions: this.number(row.nombre_productions),
      coutProduction: this.round(this.number(row.cout_production)),
      quantiteProduite: this.round(this.number(row.quantite_produite)),
    };
  }

  private suggestCampaignStatus(input: {
    actualStatus: CampaignStatus;
    plannedRows: any[];
    realizedRows: any[];
    salesCount: number;
    overduePlanned: any[];
    futurePlanned: any[];
  }): CampaignStatus {
    if (input.actualStatus === "CLOTUREE") return "CLOTUREE";
    const hasActivity = input.realizedRows.length > 0 || input.salesCount > 0;
    if (!hasActivity && input.plannedRows.length > 0) return "PLANIFIEE";
    if (
      input.overduePlanned.length > 0 ||
      (hasActivity && input.futurePlanned.length === 0)
    ) {
      return "A_VERIFIER";
    }
    return hasActivity ? "EN_COURS" : "PLANIFIEE";
  }

  private closureWarnings(input: {
    plannedNonRealized: any[];
    realizedNonPlanned: any[];
    realizedWithoutHours: any[];
    realizedRows: any[];
    realizedWithCost: any[];
    sales: { nombreVentes: number };
    production: { nombreProductions: number; coutProduction: number };
  }) {
    const warnings: Array<{
      code: string;
      niveau: "INFO" | "AVERTISSEMENT";
      message: string;
      count?: number;
    }> = [];

    if (input.plannedNonRealized.length > 0) {
      warnings.push({
        code: "OPERATIONS_PREVUES_NON_REALISEES",
        niveau: "AVERTISSEMENT",
        count: input.plannedNonRealized.length,
        message:
          input.plannedNonRealized.length === 1
            ? "Une opération prévue n'est pas réalisée."
            : `${input.plannedNonRealized.length} opérations prévues ne sont pas réalisées.`,
      });
    }
    if (input.realizedNonPlanned.length > 0) {
      warnings.push({
        code: "OPERATIONS_REALISEES_NON_PLANIFIEES",
        niveau: "AVERTISSEMENT",
        count: input.realizedNonPlanned.length,
        message:
          input.realizedNonPlanned.length === 1
            ? "Une opération réalisée n'était pas planifiée."
            : `${input.realizedNonPlanned.length} opérations réalisées n'étaient pas planifiées.`,
      });
    }
    if (input.realizedWithoutHours.length > 0) {
      warnings.push({
        code: "HEURES_REELLES_MANQUANTES",
        niveau: "AVERTISSEMENT",
        count: input.realizedWithoutHours.length,
        message:
          "Certaines opérations réalisées n'ont pas d'heures réelles de main-d'œuvre permanente.",
      });
    }
    if (input.realizedRows.length > 0 && input.realizedWithCost.length === 0) {
      warnings.push({
        code: "COUTS_NON_RENSEIGNES",
        niveau: "AVERTISSEMENT",
        message: "Aucun coût direct d'opération n'est encore enregistré.",
      });
    }
    if (input.sales.nombreVentes === 0) {
      warnings.push({
        code: "VENTES_NON_RENSEIGNEES",
        niveau: "INFO",
        message: "Aucune vente n'est enregistrée pour cette campagne.",
      });
    }
    if (
      input.production.nombreProductions === 0 ||
      input.production.coutProduction <= 0
    ) {
      warnings.push({
        code: "PRODUCTION_OU_COUTS_A_VERIFIER",
        niveau: "INFO",
        message:
          "La production ou le coût de production n'est pas encore complètement renseigné.",
      });
    }
    return warnings;
  }
}
