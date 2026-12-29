import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { countryCode } from "../common/utils/country";
import { prepareAtStart, runOnce } from "../common/utils/once";
import { CreatePlanDto } from "./dto/create-plan.dto";
import { GeneratePlanDto } from "./dto/generate-plan.dto";
import { UpdatePlanDto } from "./dto/update-plan.dto";
import {
  PlannedOperationTemplate,
  SetupWindowTemplate,
  TechnicalItineraryTemplate,
  onionTemplate,
  potatoTemplate,
  squashPumpkinTemplate,
  squashZucchiniTemplate,
  technicalItineraryTemplates,
  tomatoTemplate,
} from "./technical-itinerary.templates";
import { returnedRows } from "../common/utils/returned-rows";
import { frenchTemplate } from "./french-itineraries";

type ParcelPlanningContext = {
  id_parcelle: number;
  id_exploitation: number;
  id_parcelle_culture: number | null;
  nom_parcelle: string;
  superficie_parcelle: number | null;
  methode_irrigation: string | null;
  coordonnees_polygone: any;
  nom_culture: string | null;
  variete: string | null;
  precedent_cultural: string | null;
  exploitation_latitude: number | null;
  exploitation_longitude: number | null;
  pays?: string | null;
};

type DateWindow = {
  label: string;
  scenario?: string;
  start: Date;
  end: Date;
  template: SetupWindowTemplate;
};

type SetupDateAssessment = {
  isInside: boolean;
  suggestedDate: Date | null;
  windowLabel: string | null;
  scenario: string | null;
};

@Injectable()
export class PlanService implements OnModuleInit {
  private readonly logger = new Logger(PlanService.name);
  private readonly createColumns = [
    "id_parcelle_culture",
    "date_demande",
    "date_operation",
    "etat",
  ];
  private readonly updateColumns = [
    "id_parcelle_culture",
    "date_demande",
    "date_operation",
    "etat",
  ];

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureGeneratedPlanningSchema());
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  async create(dto: CreatePlanDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO plan_operatoire (id_parcelle_culture, date_demande, date_operation, etat) VALUES ($1, $2, $3, $4) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT po.*, pc.id_parcelle, p.nom_parcelle, c.nom_culture, i.nom_itineraire FROM plan_operatoire po LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = po.id_parcelle_culture LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle LEFT JOIN culture c ON c.id_culture = pc.id_culture LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire ORDER BY po.id_plan`,
    );
  }

  async findByParcelleCulture(idParcelleCulture: number) {
    return this.dataSource.query(
      `SELECT po.*, pc.id_parcelle, p.nom_parcelle, c.nom_culture, i.nom_itineraire FROM plan_operatoire po LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = po.id_parcelle_culture LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle LEFT JOIN culture c ON c.id_culture = pc.id_culture LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire WHERE po.id_parcelle_culture = $1 ORDER BY po.date_operation DESC NULLS LAST`,
      [idParcelleCulture],
    );
  }

  async findOne(id: number) {
    await this.ensureGeneratedPlanningSchema();
    const generated = await this.findGeneratedPlanRow(id);
    if (generated) {
      return {
        ...this.formatPlanRow(generated),
        operations: await this.findGeneratedOperations(id),
        stades: await this.findGeneratedStages(id),
      };
    }

    const result = await this.dataSource.query(
      `SELECT po.*, pc.id_parcelle, p.nom_parcelle, c.nom_culture, i.nom_itineraire FROM plan_operatoire po LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = po.id_parcelle_culture LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle LEFT JOIN culture c ON c.id_culture = pc.id_culture LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire WHERE po.id_plan = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Plan opératoire introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdatePlanDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    if (fields.length === 0) {
      return { message: "Aucun champ à mettre à jour" };
    }
    const assignments = fields
      .map((column, index) => `${column} = $${index + 1}`)
      .join(", ");
    const values = fields.map((column) => data[column] ?? null);
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE plan_operatoire SET ${assignments} WHERE id_plan = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Plan opératoire introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    await this.ensureGeneratedPlanningSchema();
    const generated = returnedRows(
      await this.dataSource.query(
        `UPDATE plan_cultural SET actif = FALSE, updated_at = CURRENT_TIMESTAMP WHERE id_plan = $1 RETURNING *`,
        [id],
      ),
    );
    if (generated[0]) return generated[0];

    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM plan_operatoire WHERE id_plan = $1 RETURNING *`,
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Plan opératoire introuvable");
    }
    return result[0];
  }

  async generateTechnicalPlan(dto: GeneratePlanDto) {
    await this.ensureGeneratedPlanningSchema();
    const parcel = await this.findParcelPlanningContext(
      Number(dto.id_parcelle),
    );
    if (!parcel) {
      throw new NotFoundException("Parcelle introuvable");
    }
    if (!parcel.nom_culture) {
      throw new BadRequestException(
        "Cette parcelle n'a pas encore de culture associée.",
      );
    }

    const situation = this.normalizeSituation(dto.situation_culture);
    const j0 = this.parseDateOnly(dto.date_j0_choisie);
    const agronomicZone = this.inferAgronomicZoneFromParcelLocation(parcel);
    const template = this.localTemplate(
      this.resolveTemplate(parcel, dto.sous_type_courge),
      agronomicZone,
      j0,
    );
    const windows = this.windowsForTemplate(template, agronomicZone);
    const assessment = this.assessSetupDate(j0, windows);
    const minimumDateForPreparation = this.minimumDateForPreparation(template);
    const acceptableOptimalDate = this.findAcceptableSetupDate(
      j0,
      windows,
      minimumDateForPreparation,
    );
    const campaign = this.resolveScenario(template, assessment, agronomicZone);
    const subtype = this.resolveSquashSubtype(
      parcel.variete,
      dto.sous_type_courge,
    );
    const suggestedOptimalDate =
      acceptableOptimalDate ?? assessment.suggestedDate;
    const pastTaskAssessment = this.assessPastPlannedTasks(
      template,
      j0,
      suggestedOptimalDate,
      minimumDateForPreparation,
    );
    const message = assessment.isInside
      ? "Cette date se situe dans une période généralement recommandée pour cette culture."
      : "La date choisie est en dehors de la période généralement recommandée pour cette culture. Vous pouvez tout de même continuer : l'itinéraire sera généré à partir de votre date.";
    const locationNote =
      agronomicZone === "france"
        ? template.note
        : template.key === tomatoTemplate.key
          ? "La zone de production a été estimée automatiquement à partir de la localisation de la parcelle."
          : null;

    if (dto.preview === true) {
      const previewPlan = {
        id_plan: null,
        id_parcelle: parcel.id_parcelle,
        id_parcelle_culture: parcel.id_parcelle_culture,
        culture: parcel.nom_culture,
        variete: parcel.variete,
        type_plan: "itineraire_suggere",
        origine_plan: "genere_par_suggestion",
        date_j0_choisie: this.formatDateOnly(j0),
        date_optimale_suggeree: suggestedOptimalDate
          ? this.formatDateOnly(suggestedOptimalDate)
          : null,
        j0_dans_fenetre_optimale: assessment.isInside,
        situation_culture: situation,
        zone_agronomique_estimee: agronomicZone,
        sous_type_courge:
          template.key.startsWith("cour") || template.key.includes("potiron")
            ? subtype
            : null,
        campagne: campaign,
        message_validation: message,
        note_localisation: locationNote,
        actif: false,
        nom_parcelle: parcel.nom_parcelle,
        superficie_parcelle: parcel.superficie_parcelle,
        methode_irrigation: parcel.methode_irrigation,
        mode_apercu: true,
      };
      const operations = this.buildGeneratedOperationRows(
        null,
        template,
        parcel,
        j0,
        situation,
      );
      const stades = this.buildGeneratedStageRows(null, template, parcel, j0);
      return {
        ...this.formatPlanRow(previewPlan),
        ...pastTaskAssessment,
        operations: operations.map((operation) =>
          this.formatOperationRow(operation),
        ),
        stades: stades.map((stage) => this.formatStageRow(stage)),
      };
    }

    return this.dataSource.transaction(async (manager) => {
      await manager.query(
        `UPDATE plan_cultural
         SET actif = FALSE, updated_at = CURRENT_TIMESTAMP
         WHERE id_parcelle = $1 AND actif = TRUE`,
        [parcel.id_parcelle],
      );

      const planRows = await manager.query(
        `INSERT INTO plan_cultural (
          id_parcelle,
          id_parcelle_culture,
          culture,
          variete,
          type_plan,
          origine_plan,
          date_j0_choisie,
          date_optimale_suggeree,
          j0_dans_fenetre_optimale,
          situation_culture,
          zone_agronomique_estimee,
          sous_type_courge,
          campagne,
          message_validation,
          note_localisation,
          actif
        ) VALUES ($1, $2, $3, $4, 'itineraire_suggere', 'genere_par_suggestion', $5, $6, $7, $8, $9, $10, $11, $12, $13, TRUE)
        RETURNING *`,
        [
          parcel.id_parcelle,
          parcel.id_parcelle_culture,
          parcel.nom_culture,
          parcel.variete,
          this.formatDateOnly(j0),
          suggestedOptimalDate
            ? this.formatDateOnly(suggestedOptimalDate)
            : null,
          assessment.isInside,
          situation,
          agronomicZone,
          template.key.startsWith("cour") || template.key.includes("potiron")
            ? subtype
            : null,
          campaign,
          message,
          locationNote,
        ],
      );
      const plan = planRows[0];
      const operations = await this.insertGeneratedOperations(
        manager,
        plan.id_plan,
        template,
        parcel,
        j0,
        situation,
      );
      const stades = await this.insertGeneratedStages(
        manager,
        plan.id_plan,
        template,
        parcel,
        j0,
      );
      return {
        ...this.formatPlanRow(plan),
        ...pastTaskAssessment,
        operations: operations.map((operation) =>
          this.formatOperationRow(operation),
        ),
        stades: stades.map((stage) => this.formatStageRow(stage)),
      };
    });
  }

  async suggestOptimalStartDate(dto: GeneratePlanDto) {
    const parcel = await this.findParcelPlanningContext(
      Number(dto.id_parcelle),
    );
    if (!parcel) {
      throw new NotFoundException("Parcelle introuvable");
    }
    if (!parcel.nom_culture) {
      throw new BadRequestException(
        "Cette parcelle n'a pas encore de culture associée.",
      );
    }

    const requestedDate = this.parseDateOnly(dto.date_j0_choisie);
    const agronomicZone = this.inferAgronomicZoneFromParcelLocation(parcel);
    const template = this.localTemplate(
      this.resolveTemplate(parcel, dto.sous_type_courge),
      agronomicZone,
      requestedDate,
    );
    const windows = this.windowsForTemplate(template, agronomicZone);
    const minimumDateForPreparation = this.minimumDateForPreparation(template);
    const optimalDate = this.findAcceptableSetupDate(
      requestedDate,
      windows,
      minimumDateForPreparation,
    );
    const suggestedDate = optimalDate ?? minimumDateForPreparation;
    const assessment = this.assessSetupDate(suggestedDate, windows);
    const pastTaskAssessment = this.assessPastPlannedTasks(
      template,
      suggestedDate,
      optimalDate,
      minimumDateForPreparation,
    );

    return {
      id_parcelle: parcel.id_parcelle,
      culture: parcel.nom_culture,
      variete: parcel.variete,
      libelle_date: template.j0Label,
      date_reference: this.formatDateOnly(requestedDate),
      date_optimale_suggeree: this.formatDateOnly(suggestedDate),
      respecte_fenetre_optimale: assessment.isInside,
      respecte_taches_preparatoires:
        pastTaskAssessment.taches_avant_aujourdhui_count === 0,
      respecte_criteres:
        assessment.isInside &&
        pastTaskAssessment.taches_avant_aujourdhui_count === 0,
      periode_conseillee: assessment.windowLabel,
      scenario: assessment.scenario,
      date_minimale_preparation: this.formatDateOnly(minimumDateForPreparation),
      message:
        assessment.isInside &&
        pastTaskAssessment.taches_avant_aujourdhui_count === 0
          ? "Cette date respecte la période agronomique recommandée et laisse le temps aux tâches préparatoires."
          : "Aucune date parfaite n'a été trouvée à proximité immédiate. La date proposée est la meilleure option calculée avec les informations disponibles.",
    };
  }

  async findLatestGeneratedPlanByParcel(idParcelle: number) {
    await this.ensureGeneratedPlanningSchema();
    const rows = await this.dataSource.query(
      `SELECT pc.*, p.nom_parcelle, p.superficie_parcelle, p.methode_irrigation
       FROM plan_cultural pc
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE pc.id_parcelle = $1
         AND pc.actif = TRUE
       ORDER BY pc.created_at DESC, pc.id_plan DESC
       LIMIT 1`,
      [idParcelle],
    );
    if (!rows[0]) return null;
    const plan = this.formatPlanRow(rows[0]);
    return {
      ...plan,
      operations: await this.findGeneratedOperations(plan.id_plan),
      stades: await this.findGeneratedStages(plan.id_plan),
    };
  }

  async findGeneratedOperations(idPlan: number) {
    await this.ensureGeneratedPlanningSchema();
    const rows = await this.dataSource.query(
      `SELECT op.*, pc.id_parcelle, pc.id_parcelle_culture, pc.date_j0_choisie,
              pc.situation_culture, pc.campagne, p.nom_parcelle, p.superficie_parcelle,
              p.methode_irrigation,
              COALESCE(ref.heures_reference_par_ha, ref.heures_standard_par_ha) AS heures_reference_calculee_par_ha,
              ref.source AS source_referentiel_heures
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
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
       WHERE op.id_plan = $1
         AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
       ORDER BY COALESCE(op.fenetre_planifiee_debut, op.date_debut_calculee),
                COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee),
                op.ordre_affichage NULLS LAST,
                op.id_operation_planifiee`,
      [idPlan],
    );
    return rows.map((row) =>
      this.formatOperationRow(this.withDynamicStatus(row)),
    );
  }

  async findPlannedOperationInPlan(idPlan: number, idOperation: number) {
    await this.ensureGeneratedPlanningSchema();
    const rows = await this.dataSource.query(
      `SELECT op.*, pc.id_parcelle, pc.id_parcelle_culture, pc.date_j0_choisie,
              pc.situation_culture, pc.campagne, p.nom_parcelle, p.superficie_parcelle,
              p.methode_irrigation
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE op.id_plan = $1
         AND op.id_operation_planifiee = $2
         AND COALESCE(op.actif_dans_plan, TRUE) = TRUE`,
      [idPlan, idOperation],
    );
    if (!rows[0])
      throw new NotFoundException("Opération planifiée introuvable");
    return this.formatOperationRow(this.withDynamicStatus(rows[0]));
  }

  async findGeneratedStages(idPlan: number) {
    await this.ensureGeneratedPlanningSchema();
    const rows = await this.dataSource.query(
      `SELECT sp.*
       FROM stade_planifie sp
       WHERE sp.id_plan = $1
       ORDER BY sp.ordre_affichage, sp.date_debut_estimee`,
      [idPlan],
    );
    return rows.map((row) => this.formatStageRow(row));
  }

  async findOperationsToDoByExploitation(idExploitation: number) {
    await this.ensureGeneratedPlanningSchema();
    const rows = await this.dataSource.query(
      `SELECT op.*, pc.id_parcelle, pc.id_parcelle_culture, pc.date_j0_choisie,
              pc.situation_culture, pc.campagne, p.nom_parcelle, p.superficie_parcelle,
              p.methode_irrigation
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE p.id_exploitation = $1
         AND pc.actif = TRUE
         AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
         AND op.visible_accueil = TRUE
         AND COALESCE(op.statut_execution, 'non_executee') <> 'executee'
         AND op.id_operation_reelle IS NULL
       ORDER BY COALESCE(op.fenetre_planifiee_debut, op.date_debut_calculee),
                COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee)`,
      [idExploitation],
    );
    const today = this.todayDate();
    return rows
      .map((row) => this.formatOperationRow(this.withDynamicStatus(row)))
      .filter((row) => this.shouldShowOnHome(row, today))
      .sort((a, b) => {
        const statusOrder =
          this.statusPriority(a.statut_temporel_dynamique) -
          this.statusPriority(b.statut_temporel_dynamique);
        if (statusOrder !== 0) return statusOrder;
        return `${a.date_planifiee_utilisateur ?? a.date_cible_calculee}`.localeCompare(
          `${b.date_planifiee_utilisateur ?? b.date_cible_calculee}`,
        );
      })
      .slice(0, 6);
  }

  async createManualPlanning(dto: Record<string, any>) {
    await this.ensureGeneratedPlanningSchema();
    const parcel = await this.findParcelPlanningContext(
      Number(dto.id_parcelle),
    );
    if (!parcel) throw new NotFoundException("Parcelle introuvable");
    if (!parcel.nom_culture) {
      throw new BadRequestException(
        "Cette parcelle n'a pas encore de culture associée.",
      );
    }

    return this.dataSource.transaction(async (manager) => {
      await manager.query(
        `UPDATE plan_cultural
         SET actif = FALSE, updated_at = CURRENT_TIMESTAMP
         WHERE id_parcelle = $1 AND actif = TRUE`,
        [parcel.id_parcelle],
      );
      const rows = await manager.query(
        `INSERT INTO plan_cultural (
          id_parcelle,
          id_parcelle_culture,
          culture,
          variete,
          type_plan,
          origine_plan,
          date_j0_choisie,
          j0_dans_fenetre_optimale,
          situation_culture,
          actif
        ) VALUES ($1, $2, $3, $4, 'planning_manuel', 'cree_manuellement', NULL, NULL, NULL, TRUE)
        RETURNING *`,
        [
          parcel.id_parcelle,
          parcel.id_parcelle_culture,
          parcel.nom_culture,
          parcel.variete,
        ],
      );
      return {
        ...this.formatPlanRow(rows[0]),
        operations: [],
        stades: [],
      };
    });
  }

  async findSuggestedOperationsForAdd(idPlan: number) {
    await this.ensureGeneratedPlanningSchema();
    const plan = await this.findGeneratedPlanRow(idPlan);
    if (!plan) throw new NotFoundException("Plan introuvable");
    return this.suggestedOperationsForPlan(plan);
  }

  async addPlannedOperation(idPlan: number, dto: Record<string, any>) {
    await this.ensureGeneratedPlanningSchema();
    const plan = await this.findGeneratedPlanRow(idPlan);
    if (!plan) throw new NotFoundException("Plan introuvable");
    if (plan.actif === false) {
      throw new BadRequestException("Ce planning n'est plus actif.");
    }

    const suggestion = this.resolveSuggestedOperationForPlan(plan, dto);
    const sourceOperation = suggestion.isCustom
      ? "operation_personnalisee"
      : "ajoutee_par_utilisateur";
    const plannedDate = this.parseDateOnly(dto.date_planifiee_utilisateur);
    const windowStart = dto.fenetre_planifiee_debut
      ? this.parseDateOnly(dto.fenetre_planifiee_debut)
      : plannedDate;
    const windowEnd = dto.fenetre_planifiee_fin
      ? this.parseDateOnly(dto.fenetre_planifiee_fin)
      : plannedDate;
    const outside = this.isPlannedWindowOutsideRecommendedWindow(
      { start: windowStart, target: plannedDate, end: windowEnd },
      suggestion.recommendedStart,
      suggestion.recommendedEnd,
    );
    const dates = {
      start: windowStart,
      target: plannedDate,
      end: windowEnd,
    };
    const userHours = this.numberOrNull(
      dto.heures_estimees_utilisateur_par_ha ??
        dto.heures_travail_par_ha ??
        dto.heures_main_oeuvre_par_ha,
    );
    const surfaceConcernee = this.numberOrNull(dto.surface_concernee);
    const status = this.computeTemporalStatus(
      {
        operationCode: suggestion.operationCode,
        name: suggestion.name,
        category: suggestion.category,
        trigger: "apres_j0",
        targetOffset: 0,
        objective: suggestion.objective,
        shortInstruction: suggestion.shortInstruction,
        detailedInstruction: suggestion.detailedInstruction,
        checks: suggestion.checks,
        importance: suggestion.importance as any,
        multiDays: suggestion.multiDays,
      },
      dates,
      plan.date_j0_choisie
        ? this.parseDateOnly(plan.date_j0_choisie)
        : plannedDate,
      plan.situation_culture ?? "a_planifier",
    );

    const rows = await this.dataSource.query(
      `INSERT INTO operation_planifiee (
        id_plan,
        culture,
        variete,
        categorie_operation,
        nom_operation,
        operation_code,
        source_operation,
        type_declenchement,
        date_debut_calculee,
        date_cible_calculee,
        date_fin_calculee,
        date_cible_suggeree,
        fenetre_recommandee_debut,
        fenetre_recommandee_fin,
        date_planifiee_utilisateur,
        fenetre_planifiee_debut,
        fenetre_planifiee_fin,
        est_modifiee_par_utilisateur,
        date_modifiee_par_utilisateur,
        est_hors_fenetre_recommandee,
        date_hors_fenetre_recommandee,
        statut_temporel_dynamique,
        objectif,
        instruction_courte,
        instruction_detaillee,
        signes_a_verifier,
        avertissement_eventuel,
        note_utilisateur,
        importance,
        multi_jours_possible,
        actif_dans_plan,
        visible_accueil,
        heures_estimees_utilisateur_par_ha,
        heures_travail_par_ha,
        surface_concernee,
        ordre_affichage
      ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14,
        $15, $16, $17, TRUE, TRUE, $18, $18, $19, $20, $21, $22, $23::jsonb, $24, $25, $26, $27, TRUE, TRUE,
        $28, $28, $29,
        COALESCE((SELECT MAX(ordre_affichage) + 1 FROM operation_planifiee WHERE id_plan = $1), 1))
      RETURNING *`,
      [
        idPlan,
        plan.culture,
        plan.variete,
        suggestion.category,
        suggestion.name,
        suggestion.operationCode,
        sourceOperation,
        suggestion.trigger,
        this.formatDateOnly(suggestion.recommendedStart ?? windowStart),
        this.formatDateOnly(suggestion.recommendedTarget ?? plannedDate),
        this.formatDateOnly(suggestion.recommendedEnd ?? windowEnd),
        suggestion.recommendedTarget
          ? this.formatDateOnly(suggestion.recommendedTarget)
          : null,
        suggestion.recommendedStart
          ? this.formatDateOnly(suggestion.recommendedStart)
          : null,
        suggestion.recommendedEnd
          ? this.formatDateOnly(suggestion.recommendedEnd)
          : null,
        this.formatDateOnly(plannedDate),
        this.formatDateOnly(windowStart),
        this.formatDateOnly(windowEnd),
        outside,
        status,
        suggestion.objective,
        suggestion.shortInstruction,
        suggestion.detailedInstruction,
        JSON.stringify(suggestion.checks),
        suggestion.warning,
        dto.note_utilisateur ?? null,
        suggestion.importance,
        suggestion.multiDays,
        userHours,
        surfaceConcernee,
      ],
    );
    return this.formatOperationRow(
      this.withDynamicStatus({ ...rows[0], ...plan }),
    );
  }

  async updatePlannedOperation(idOperation: number, dto: Record<string, any>) {
    await this.ensureGeneratedPlanningSchema();
    const current = await this.findPlannedOperationRow(idOperation);
    if (!current)
      throw new NotFoundException("Opération planifiée introuvable");
    if (this.isPlannedOperationExecuted(current)) {
      throw new BadRequestException(
        "Cette opération est déjà réalisée. Ses dates de planification ne peuvent plus être modifiées.",
      );
    }

    const plannedDate = dto.date_planifiee_utilisateur
      ? this.parseDateOnly(dto.date_planifiee_utilisateur)
      : this.parseDateOnly(
          current.date_planifiee_utilisateur ?? current.date_cible_calculee,
        );
    const windowStart = dto.fenetre_planifiee_debut
      ? this.parseDateOnly(dto.fenetre_planifiee_debut)
      : current.fenetre_planifiee_debut
        ? this.parseDateOnly(current.fenetre_planifiee_debut)
        : plannedDate;
    const windowEnd = dto.fenetre_planifiee_fin
      ? this.parseDateOnly(dto.fenetre_planifiee_fin)
      : current.fenetre_planifiee_fin
        ? this.parseDateOnly(current.fenetre_planifiee_fin)
        : plannedDate;
    const recommendedStart = current.fenetre_recommandee_debut
      ? this.parseDateOnly(current.fenetre_recommandee_debut)
      : null;
    const recommendedEnd = current.fenetre_recommandee_fin
      ? this.parseDateOnly(current.fenetre_recommandee_fin)
      : null;
    const outside = this.isPlannedWindowOutsideRecommendedWindow(
      { start: windowStart, target: plannedDate, end: windowEnd },
      recommendedStart,
      recommendedEnd,
    );
    const canEditContent =
      current.source_operation === "operation_personnalisee";
    const canEditNote = current.source_operation !== "suggeree_modele";
    const hasUserHours =
      Object.prototype.hasOwnProperty.call(
        dto,
        "heures_estimees_utilisateur_par_ha",
      ) ||
      Object.prototype.hasOwnProperty.call(dto, "heures_travail_par_ha") ||
      Object.prototype.hasOwnProperty.call(dto, "heures_main_oeuvre_par_ha");
    const userHours = this.numberOrNull(
      dto.heures_estimees_utilisateur_par_ha ??
        dto.heures_travail_par_ha ??
        dto.heures_main_oeuvre_par_ha,
    );
    const hasSurface = Object.prototype.hasOwnProperty.call(
      dto,
      "surface_concernee",
    );
    const surfaceConcernee = this.numberOrNull(dto.surface_concernee);
    const dates = { start: windowStart, target: plannedDate, end: windowEnd };
    const status = this.computeTemporalStatus(
      {
        operationCode: current.operation_code,
        name: current.nom_operation,
        category: current.categorie_operation,
        trigger: current.type_declenchement ?? "apres_j0",
        targetOffset: Number(current.offset_jours_cible ?? 0),
        objective: current.objectif ?? "",
        shortInstruction: current.instruction_courte ?? "",
        detailedInstruction: current.instruction_detaillee ?? "",
        checks: Array.isArray(current.signes_a_verifier)
          ? current.signes_a_verifier
          : [],
        importance: current.importance ?? "moyenne",
        multiDays: current.multi_jours_possible === true,
      },
      dates,
      current.date_j0_choisie
        ? this.parseDateOnly(current.date_j0_choisie)
        : plannedDate,
      current.situation_culture ?? "a_planifier",
    );

    await this.dataSource.query(
      `UPDATE operation_planifiee
       SET nom_operation = CASE WHEN $11 THEN COALESCE($2, nom_operation) ELSE nom_operation END,
           categorie_operation = CASE WHEN $11 THEN COALESCE($3, categorie_operation) ELSE categorie_operation END,
           date_planifiee_utilisateur = $4,
           fenetre_planifiee_debut = $5,
           fenetre_planifiee_fin = $6,
           note_utilisateur = CASE WHEN $12 THEN $7 ELSE note_utilisateur END,
           instruction_courte = CASE WHEN $11 THEN COALESCE($8, instruction_courte) ELSE instruction_courte END,
           heures_estimees_utilisateur_par_ha = CASE WHEN $13 THEN $14 ELSE heures_estimees_utilisateur_par_ha END,
           heures_travail_par_ha = CASE WHEN $13 THEN $14 ELSE heures_travail_par_ha END,
           surface_concernee = CASE WHEN $15 THEN $16 ELSE surface_concernee END,
           est_modifiee_par_utilisateur = TRUE,
           date_modifiee_par_utilisateur = TRUE,
           est_hors_fenetre_recommandee = $9,
           date_hors_fenetre_recommandee = $9,
           statut_temporel_dynamique = $10,
           updated_at = CURRENT_TIMESTAMP
       WHERE id_operation_planifiee = $1
       RETURNING *`,
      [
        idOperation,
        dto.nom_operation ?? null,
        dto.categorie_operation ?? null,
        this.formatDateOnly(plannedDate),
        this.formatDateOnly(windowStart),
        this.formatDateOnly(windowEnd),
        dto.note_utilisateur ?? current.note_utilisateur ?? null,
        dto.instruction_courte ?? null,
        outside,
        status,
        canEditContent,
        canEditNote,
        hasUserHours,
        userHours,
        hasSurface,
        surfaceConcernee,
      ],
    );
    const full = await this.findPlannedOperationRow(idOperation);
    return this.formatOperationRow(this.withDynamicStatus(full));
  }

  async retirePlannedOperation(idOperation: number) {
    await this.ensureGeneratedPlanningSchema();
    const current = await this.findPlannedOperationRow(idOperation);
    if (!current)
      throw new NotFoundException("Opération planifiée introuvable");
    if (this.isPlannedOperationExecuted(current)) {
      throw new BadRequestException(
        "Cette opération est déjà réalisée. Elle ne peut plus être retirée du planning.",
      );
    }
    const rows = returnedRows(
      await this.dataSource.query(
        `UPDATE operation_planifiee
       SET actif_dans_plan = FALSE,
           visible_accueil = FALSE,
           updated_at = CURRENT_TIMESTAMP
       WHERE id_operation_planifiee = $1
       RETURNING *`,
        [idOperation],
      ),
    );
    if (!rows[0])
      throw new NotFoundException("Opération planifiée introuvable");
    return rows[0];
  }

  async resetPlannedOperation(idOperation: number) {
    await this.ensureGeneratedPlanningSchema();
    const current = await this.findPlannedOperationRow(idOperation);
    if (!current)
      throw new NotFoundException("Opération planifiée introuvable");
    if (this.isPlannedOperationExecuted(current)) {
      throw new BadRequestException(
        "Cette opération est déjà réalisée. Elle ne peut plus être réinitialisée.",
      );
    }
    const rows = returnedRows(
      await this.dataSource.query(
        `UPDATE operation_planifiee
       SET date_planifiee_utilisateur = COALESCE(date_cible_suggeree, date_cible_calculee),
           fenetre_planifiee_debut = COALESCE(fenetre_recommandee_debut, date_debut_calculee),
           fenetre_planifiee_fin = COALESCE(fenetre_recommandee_fin, date_fin_calculee),
           est_modifiee_par_utilisateur = FALSE,
           date_modifiee_par_utilisateur = FALSE,
           est_hors_fenetre_recommandee = FALSE,
           date_hors_fenetre_recommandee = FALSE,
           note_utilisateur = NULL,
           actif_dans_plan = TRUE,
           visible_accueil = TRUE,
           updated_at = CURRENT_TIMESTAMP
       WHERE id_operation_planifiee = $1
       RETURNING *`,
        [idOperation],
      ),
    );
    if (!rows[0])
      throw new NotFoundException("Opération planifiée introuvable");
    const full = await this.findPlannedOperationRow(idOperation);
    return this.formatOperationRow(this.withDynamicStatus(full));
  }

  async findPlannedOperationExecutionContext(idOperation: number) {
    await this.ensureGeneratedPlanningSchema();
    const row = await this.findPlannedOperationRow(idOperation);
    if (!row) {
      throw new NotFoundException("Opération planifiée introuvable");
    }
    if (row.actif_dans_plan === false) {
      throw new BadRequestException(
        "Cette opération a été retirée du planning.",
      );
    }
    if (this.isPlannedOperationExecuted(row)) {
      throw new BadRequestException(
        "Cette opération est déjà reliée à une opération réalisée.",
      );
    }
    const formatted = this.formatOperationRow(this.withDynamicStatus(row));
    return {
      operation_planifiee: formatted,
      parcelle: {
        id_parcelle: Number(row.id_parcelle),
        nom_parcelle: row.nom_parcelle,
        superficie_parcelle: row.superficie_parcelle,
        nom_culture: row.culture,
        variete: row.variete,
        methode_irrigation: row.methode_irrigation,
      },
      categorie_operation_reelle: this.mapPlannedOperationToRealCategory(
        row.categorie_operation,
        row.nom_operation,
      ),
      type_operation_planifiee: row.nom_operation,
      date_planifiee:
        formatted.date_planifiee_utilisateur ?? formatted.date_cible_calculee,
      message: "Cette opération provient de votre calendrier de planification.",
    };
  }

  private readonly ensureGeneratedPlanningSchema = runOnce(async () => {
    await this.dataSource.query(`
        CREATE TABLE IF NOT EXISTS plan_cultural (
          id_plan SERIAL PRIMARY KEY,
          id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
          id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
          culture VARCHAR(150) NOT NULL,
          variete VARCHAR(150),
          type_plan VARCHAR(40) DEFAULT 'itineraire_suggere',
          origine_plan VARCHAR(40) DEFAULT 'genere_par_suggestion',
          date_j0_choisie DATE,
          date_optimale_suggeree DATE,
          j0_dans_fenetre_optimale BOOLEAN,
          situation_culture VARCHAR(40),
          zone_agronomique_estimee VARCHAR(80),
          sous_type_courge VARCHAR(80),
          campagne VARCHAR(120),
          message_validation TEXT,
          note_localisation TEXT,
          actif BOOLEAN DEFAULT TRUE,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )`);
    await this.dataSource.query(`
        CREATE TABLE IF NOT EXISTS operation_planifiee (
          id_operation_planifiee SERIAL PRIMARY KEY,
          id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
          culture VARCHAR(150) NOT NULL,
          variete VARCHAR(150),
          categorie_operation VARCHAR(100) NOT NULL,
          nom_operation VARCHAR(180) NOT NULL,
          operation_code VARCHAR(150) NOT NULL,
          source_operation VARCHAR(40) DEFAULT 'suggeree_modele',
          type_declenchement VARCHAR(40),
          stade_associe VARCHAR(160),
          offset_jours_debut INT,
          offset_jours_cible INT,
          offset_jours_fin INT,
          date_debut_calculee DATE NOT NULL,
          date_cible_calculee DATE NOT NULL,
          date_fin_calculee DATE NOT NULL,
          date_cible_suggeree DATE,
          fenetre_recommandee_debut DATE,
          fenetre_recommandee_fin DATE,
          date_planifiee_utilisateur DATE,
          fenetre_planifiee_debut DATE,
          fenetre_planifiee_fin DATE,
          est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
          date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE,
          est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
          date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE,
          statut_temporel_dynamique VARCHAR(80),
          objectif TEXT,
          instruction_courte TEXT,
          instruction_detaillee TEXT,
          signes_a_verifier JSONB,
          avertissement_eventuel TEXT,
          note_utilisateur TEXT,
          importance VARCHAR(40),
          multi_jours_possible BOOLEAN DEFAULT FALSE,
          actif_dans_plan BOOLEAN DEFAULT TRUE,
          visible_accueil BOOLEAN DEFAULT TRUE,
          statut_execution VARCHAR(40) DEFAULT 'non_executee',
          id_operation_reelle INT,
          date_execution_reelle DATE,
          ecart_jours_execution INT,
          ordre_affichage INT,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )`);
    await this.dataSource.query(`
        CREATE TABLE IF NOT EXISTS referentiel_heures_main_oeuvre (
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
        )`);
    await this.dataSource.query(
      `ALTER TABLE plan_cultural ADD COLUMN IF NOT EXISTS type_plan VARCHAR(40) DEFAULT 'itineraire_suggere'`,
    );
    await this.dataSource.query(
      `ALTER TABLE plan_cultural ADD COLUMN IF NOT EXISTS origine_plan VARCHAR(40)`,
    );
    await this.dataSource.query(
      `ALTER TABLE plan_cultural ALTER COLUMN date_j0_choisie DROP NOT NULL`,
    );
    await this.dataSource.query(
      `ALTER TABLE plan_cultural ALTER COLUMN situation_culture DROP NOT NULL`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS source_operation VARCHAR(40) DEFAULT 'suggeree_modele'`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ALTER COLUMN type_declenchement DROP NOT NULL`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS date_cible_suggeree DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS fenetre_recommandee_debut DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS fenetre_recommandee_fin DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS date_planifiee_utilisateur DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS fenetre_planifiee_debut DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS fenetre_planifiee_fin DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS est_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS date_modifiee_par_utilisateur BOOLEAN DEFAULT FALSE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS est_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS date_hors_fenetre_recommandee BOOLEAN DEFAULT FALSE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS note_utilisateur TEXT`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS actif_dans_plan BOOLEAN DEFAULT TRUE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS ordre_affichage INT`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS statut_execution VARCHAR(40) DEFAULT 'non_executee'`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS id_operation_reelle INT`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS date_execution_reelle DATE`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee ADD COLUMN IF NOT EXISTS ecart_jours_execution INT`,
    );
    await this.dataSource.query(
      `ALTER TABLE operation_planifiee
         ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS heures_estimees_utilisateur_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS heures_utilisees_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS source_heures VARCHAR(30),
         ADD COLUMN IF NOT EXISTS surface_concernee NUMERIC(12,3),
         ADD COLUMN IF NOT EXISTS heures_prevues_totales NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS statut_heures VARCHAR(60),
         ADD COLUMN IF NOT EXISTS heures_travail_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS heures_main_oeuvre_par_ha NUMERIC(10,2)`,
    );
    await this.dataSource.query(
      `ALTER TABLE referentiel_heures_main_oeuvre
         ADD COLUMN IF NOT EXISTS heures_reference_par_ha NUMERIC(10,2),
         ADD COLUMN IF NOT EXISTS operation_type VARCHAR(180)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_ref_heures_mo_lookup
         ON referentiel_heures_main_oeuvre(LOWER(culture), LOWER(operation), COALESCE(LOWER(systeme_conduite), ''))`,
    );
    await this.dataSource.query(`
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
            actif_dans_plan = COALESCE(actif_dans_plan, TRUE),
            statut_execution = COALESCE(statut_execution, 'non_executee')
      `);
    await this.dataSource.query(`
        UPDATE operation_planifiee
        SET source_operation = 'ajoutee_par_utilisateur'
        WHERE source_operation IN ('ajoutee_manuellement', 'planification_manuelle')
      `);
    await this.dataSource.query(`
        UPDATE plan_cultural
        SET origine_plan = COALESCE(
          origine_plan,
          CASE
            WHEN type_plan = 'planning_manuel' THEN 'cree_manuellement'
            ELSE 'genere_par_suggestion'
          END
        )
      `);
    await this.dataSource.query(`
        CREATE TABLE IF NOT EXISTS stade_planifie (
          id_stade_planifie SERIAL PRIMARY KEY,
          id_plan INT NOT NULL REFERENCES plan_cultural(id_plan) ON DELETE CASCADE,
          culture VARCHAR(150) NOT NULL,
          nom_stade VARCHAR(180) NOT NULL,
          date_debut_estimee DATE NOT NULL,
          date_fin_estimee DATE NOT NULL,
          description_simple TEXT,
          ordre_affichage INT DEFAULT 0,
          importance_informative VARCHAR(40),
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
        )`);
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_plan_cultural_parcelle_actif ON plan_cultural(id_parcelle, actif)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_operation_planifiee_plan ON operation_planifiee(id_plan)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_operation_planifiee_operation_reelle ON operation_planifiee(id_operation_reelle)`,
    );
    await this.dataSource.query(
      `CREATE INDEX IF NOT EXISTS idx_stade_planifie_plan ON stade_planifie(id_plan)`,
    );
  });

  private async findGeneratedPlanRow(idPlan: number) {
    const rows = await this.dataSource.query(
      `SELECT pc.*, p.nom_parcelle, p.superficie_parcelle, p.methode_irrigation
       FROM plan_cultural pc
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE pc.id_plan = $1`,
      [idPlan],
    );
    return rows[0] ?? null;
  }

  private async findPlannedOperationRow(idOperation: number) {
    const rows = await this.dataSource.query(
      `SELECT op.*, pc.id_parcelle, pc.id_parcelle_culture, pc.date_j0_choisie,
              pc.situation_culture, pc.campagne, pc.type_plan, p.nom_parcelle,
              p.superficie_parcelle, p.methode_irrigation,
              COALESCE(ref.heures_reference_par_ha, ref.heures_standard_par_ha) AS heures_reference_calculee_par_ha,
              ref.source AS source_referentiel_heures
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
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
       WHERE op.id_operation_planifiee = $1`,
      [idOperation],
    );
    return rows[0] ?? null;
  }

  private isPlannedOperationExecuted(row: Record<string, any>) {
    return (
      String(row.statut_execution ?? "").trim() === "executee" ||
      (row.id_operation_reelle !== null &&
        row.id_operation_reelle !== undefined)
    );
  }

  private mapPlannedOperationToRealCategory(
    plannedCategory: unknown,
    plannedName: unknown,
  ) {
    const text = this.normalizeText(
      `${plannedCategory ?? ""} ${plannedName ?? ""}`,
    );
    if (text.includes("preparation") && text.includes("sol")) {
      return "Preparation du sol";
    }
    if (
      text.includes("semis") ||
      text.includes("plantation") ||
      text.includes("repiquage") ||
      text.includes("tubercule")
    ) {
      return "Semis & plantation";
    }
    if (text.includes("irrigation")) return "Irrigation";
    if (
      text.includes("fertilisation") ||
      text.includes("fumure") ||
      text.includes("apport")
    ) {
      return "Fertilisation";
    }
    if (text.includes("traitement") || text.includes("phyto")) {
      return "Traitement phytosanitaire";
    }
    if (
      text.includes("surveillance") ||
      text.includes("suivi") ||
      text.includes("observation")
    ) {
      return "Surveillance / suivi cultural";
    }
    if (
      text.includes("binage") ||
      text.includes("desherbage") ||
      text.includes("sarclage") ||
      text.includes("buttage") ||
      text.includes("eclaircissage") ||
      text.includes("entretien") ||
      text.includes("remplacement") ||
      text.includes("palissage")
    ) {
      return "Entretien cultural";
    }
    if (text.includes("recolte") || text.includes("arrachage")) {
      return "Recolte";
    }
    return "Autre";
  }

  private suggestedOperationsForPlan(plan: Record<string, any>) {
    const template = this.templateFromPlan(plan);
    const suggestions = template.operations.map((operation) => ({
      operation_code: operation.operationCode,
      nom_operation: operation.name,
      categorie_operation: operation.category,
      instruction_courte: operation.shortInstruction,
      instruction_detaillee: operation.detailedInstruction,
      objectif: operation.objective,
      signes_a_verifier: operation.checks,
      importance: operation.importance ?? "moyenne",
      multi_jours_possible: operation.multiDays ?? false,
      type_declenchement: operation.trigger,
    }));
    suggestions.push({
      operation_code: "CUSTOM_OPERATION",
      nom_operation: "Autre opération personnalisée",
      categorie_operation: "autre",
      instruction_courte: "",
      instruction_detaillee: "",
      objectif: "",
      signes_a_verifier: [],
      importance: "moyenne",
      multi_jours_possible: false,
      type_declenchement: "apres_j0",
    });
    return suggestions;
  }

  private resolveSuggestedOperationForPlan(
    plan: Record<string, any>,
    dto: Record<string, any>,
  ) {
    const template = this.templateFromPlan(plan);
    const code = `${dto.operation_code ?? ""}`.trim();
    const templateOperation = template.operations.find(
      (operation) => operation.operationCode === code,
    );
    const isCustom = !templateOperation || code === "CUSTOM_OPERATION";
    const name = isCustom
      ? `${dto.nom_operation ?? ""}`.trim()
      : templateOperation.name;
    if (!name)
      throw new BadRequestException("Le nom de l'opération est obligatoire.");

    const baseDate = dto.date_planifiee_utilisateur
      ? this.parseDateOnly(dto.date_planifiee_utilisateur)
      : this.todayDate();
    let recommendedStart: Date | null = null;
    let recommendedTarget: Date | null = null;
    let recommendedEnd: Date | null = null;
    if (templateOperation && plan.date_j0_choisie) {
      const dates = this.operationDates(
        this.parseDateOnly(plan.date_j0_choisie),
        templateOperation,
      );
      recommendedStart = dates.start;
      recommendedTarget = dates.target;
      recommendedEnd = dates.end;
    }

    return {
      isCustom,
      operationCode: isCustom
        ? this.operationCodeFromLabel(name)
        : templateOperation.operationCode,
      name,
      category: isCustom
        ? `${dto.categorie_operation ?? "autre"}`.trim()
        : templateOperation.category,
      trigger: templateOperation?.trigger ?? "apres_j0",
      objective: isCustom ? "" : templateOperation.objective,
      shortInstruction: isCustom
        ? `${dto.instruction_courte ?? dto.note_utilisateur ?? ""}`.trim()
        : templateOperation.shortInstruction,
      detailedInstruction: isCustom
        ? `${dto.instruction_detaillee ?? ""}`.trim()
        : templateOperation.detailedInstruction,
      checks: templateOperation?.checks ?? [],
      warning: templateOperation?.warning ?? null,
      importance: `${dto.importance ?? templateOperation?.importance ?? "moyenne"}`,
      multiDays: Boolean(
        dto.multi_jours_possible ?? templateOperation?.multiDays ?? false,
      ),
      recommendedStart,
      recommendedTarget: recommendedTarget ?? baseDate,
      recommendedEnd,
    };
  }

  /** L'itineraire aux dates du pays : la France a ses propres calendriers. */
  private localTemplate(
    template: TechnicalItineraryTemplate,
    agronomicZone: string | null,
    j0: Date,
  ) {
    return agronomicZone === "france" ? frenchTemplate(template, j0) : template;
  }

  private templateFromPlan(plan: Record<string, any>) {
    return this.localTemplate(
      this.cropTemplateFromPlan(plan),
      plan.zone_agronomique_estimee ?? null,
      plan.date_j0_choisie
        ? this.parseDateOnly(plan.date_j0_choisie)
        : this.todayDate(),
    );
  }

  private cropTemplateFromPlan(plan: Record<string, any>) {
    const culture = this.normalizeText(plan.culture ?? "");
    if (this.matchesTemplate(potatoTemplate, culture)) return potatoTemplate;
    if (this.matchesTemplate(tomatoTemplate, culture)) return tomatoTemplate;
    if (this.matchesTemplate(onionTemplate, culture)) return onionTemplate;
    if (culture.includes("courge") || culture.includes("courgette")) {
      return plan.sous_type_courge === "potiron_citrouille"
        ? squashPumpkinTemplate
        : squashZucchiniTemplate;
    }
    throw new BadRequestException(
      "Désolé, l'itinéraire de cette culture sera ajouté prochainement.",
    );
  }

  private isOutsideWindow(date: Date, start?: Date | null, end?: Date | null) {
    if (!start || !end) return false;
    return date < start || date > end;
  }

  private isPlannedWindowOutsideRecommendedWindow(
    dates: { start: Date; target: Date; end: Date },
    recommendedStart?: Date | null,
    recommendedEnd?: Date | null,
  ) {
    if (!recommendedStart || !recommendedEnd) return false;
    return (
      this.isOutsideWindow(dates.start, recommendedStart, recommendedEnd) ||
      this.isOutsideWindow(dates.target, recommendedStart, recommendedEnd) ||
      this.isOutsideWindow(dates.end, recommendedStart, recommendedEnd)
    );
  }

  private operationCodeFromLabel(label: string) {
    return this.normalizeText(label)
      .replace(/[^a-z0-9]+/g, "_")
      .replace(/^_+|_+$/g, "")
      .toUpperCase();
  }

  private async findParcelPlanningContext(
    idParcelle: number,
  ): Promise<ParcelPlanningContext | null> {
    const rows = await this.dataSource.query(
      `SELECT p.id_parcelle,
              p.id_exploitation,
              p.nom_parcelle,
              p.superficie_parcelle,
              p.methode_irrigation,
              p.coordonnees_polygone,
              e.latitude AS exploitation_latitude,
              e.longitude AS exploitation_longitude,
              ex.pays,
              pc.id_parcelle_culture,
              pc.precedent_cultural,
              c.nom_culture,
              c.variete
       FROM parcelle p
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       JOIN exploitant ex ON ex.id_exploitant = e.id_exploitant
       LEFT JOIN LATERAL (
         SELECT *
         FROM parcelle_culture pc
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON TRUE
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       WHERE p.id_parcelle = $1`,
      [idParcelle],
    );
    return rows[0] ?? null;
  }

  private resolveTemplate(
    parcel: ParcelPlanningContext,
    requestedSquashSubtype?: string | null,
  ) {
    const culture = this.normalizeText(parcel.nom_culture ?? "");
    if (this.matchesTemplate(potatoTemplate, culture)) return potatoTemplate;
    if (this.matchesTemplate(tomatoTemplate, culture)) return tomatoTemplate;
    if (this.matchesTemplate(onionTemplate, culture)) return onionTemplate;
    if (culture.includes("courge") || culture.includes("courgette")) {
      const subtype = this.resolveSquashSubtype(
        parcel.variete,
        requestedSquashSubtype,
      );
      return subtype === "potiron_citrouille"
        ? squashPumpkinTemplate
        : squashZucchiniTemplate;
    }

    const supported = technicalItineraryTemplates
      .map((template) => template.cultureLabel)
      .join(", ");
    throw new BadRequestException(
      `Désolé, l'itinéraire de cette culture sera ajouté prochainement. Cultures disponibles : ${supported}.`,
    );
  }

  private matchesTemplate(
    template: TechnicalItineraryTemplate,
    culture: string,
  ) {
    return template.aliases.some((alias) =>
      culture.includes(this.normalizeText(alias)),
    );
  }

  private resolveSquashSubtype(
    variety?: string | null,
    requested?: string | null,
  ) {
    if (requested === "courgette" || requested === "potiron_citrouille") {
      return requested;
    }
    const normalized = this.normalizeText(variety ?? "");
    if (
      normalized.includes("potiron") ||
      normalized.includes("citrouille") ||
      normalized.includes("pumpkin")
    ) {
      return "potiron_citrouille";
    }
    return "courgette";
  }

  private normalizeSituation(value: string) {
    return value === "deja_mise_en_place" ? value : "a_planifier";
  }

  private windowsForTemplate(
    template: TechnicalItineraryTemplate,
    agronomicZone: string | null,
  ) {
    if (
      agronomicZone !== "france" &&
      template.key === tomatoTemplate.key
    ) {
      if (agronomicZone === "zone_littorale") {
        return template.setupWindows.filter((window) =>
          this.normalizeText(window.scenario ?? "").includes("littorale"),
        );
      }
      if (agronomicZone === "zone_interieure") {
        return template.setupWindows.filter((window) =>
          this.normalizeText(window.scenario ?? "").includes("interieure"),
        );
      }
    }
    return template.setupWindows;
  }

  private assessSetupDate(
    j0: Date,
    windows: SetupWindowTemplate[],
  ): SetupDateAssessment {
    if (windows.length === 0) {
      return {
        isInside: true,
        suggestedDate: null,
        windowLabel: null,
        scenario: null,
      };
    }
    const candidates = this.windowCandidates(windows, j0.getUTCFullYear());
    const inside = candidates.find(
      (window) => !j0.valueOf() || (j0 >= window.start && j0 <= window.end),
    );
    if (inside) {
      return {
        isInside: true,
        suggestedDate: null,
        windowLabel: inside.label,
        scenario: inside.scenario ?? null,
      };
    }

    let closest: {
      window: DateWindow;
      suggestedDate: Date;
      distance: number;
    } | null = null;
    for (const window of candidates) {
      const suggestedDate = j0 < window.start ? window.start : window.end;
      const distance = Math.abs(this.daysBetween(j0, suggestedDate));
      if (!closest || distance < closest.distance) {
        closest = { window, suggestedDate, distance };
      }
    }

    return {
      isInside: false,
      suggestedDate: closest?.suggestedDate ?? null,
      windowLabel: closest?.window.label ?? null,
      scenario: closest?.window.scenario ?? null,
    };
  }

  private minimumDateForPreparation(template: TechnicalItineraryTemplate) {
    const earliestStartOffset = Math.min(
      0,
      ...template.operations.map(
        (operation) => operation.startOffset ?? operation.targetOffset,
      ),
    );
    return this.addDays(this.todayDate(), -earliestStartOffset);
  }

  private findAcceptableSetupDate(
    requestedDate: Date,
    windows: SetupWindowTemplate[],
    minimumDate: Date,
  ) {
    if (windows.length === 0) return minimumDate;
    const candidates = this.windowCandidates(
      windows,
      requestedDate.getUTCFullYear(),
    );
    let closest: { date: Date; distance: number } | null = null;

    for (const window of candidates) {
      if (window.end < minimumDate) continue;

      let candidate: Date;
      if (requestedDate < window.start) {
        candidate = window.start > minimumDate ? window.start : minimumDate;
      } else if (requestedDate > window.end) {
        candidate = window.end;
      } else {
        candidate = requestedDate > minimumDate ? requestedDate : minimumDate;
      }

      if (candidate < window.start) candidate = window.start;
      if (candidate > window.end || candidate < minimumDate) continue;

      const distance = Math.abs(this.daysBetween(requestedDate, candidate));
      if (!closest || distance < closest.distance) {
        closest = { date: candidate, distance };
      }
    }

    return closest?.date ?? null;
  }

  private windowCandidates(
    windows: SetupWindowTemplate[],
    referenceYear: number,
  ): DateWindow[] {
    const candidates: DateWindow[] = [];
    for (const year of [
      referenceYear - 1,
      referenceYear,
      referenceYear + 1,
      referenceYear + 2,
    ]) {
      for (const template of windows) {
        const start = new Date(
          Date.UTC(year, template.startMonth - 1, template.startDay),
        );
        let end = new Date(
          Date.UTC(year, template.endMonth - 1, template.endDay),
        );
        if (end < start) {
          end = new Date(
            Date.UTC(year + 1, template.endMonth - 1, template.endDay),
          );
        }
        candidates.push({
          label: template.label,
          scenario: template.scenario,
          start,
          end,
          template,
        });
      }
    }
    return candidates;
  }

  private resolveScenario(
    template: TechnicalItineraryTemplate,
    assessment: SetupDateAssessment,
    agronomicZone: string | null,
  ) {
    if (template.key === potatoTemplate.key) {
      return assessment.scenario ?? "Campagne estimée";
    }
    if (agronomicZone === "france") return assessment.scenario ?? null;
    if (template.key === tomatoTemplate.key) {
      if (agronomicZone === "zone_littorale") return "Zone littorale estimée";
      if (agronomicZone === "zone_interieure") {
        return "Zone intérieure / continentale estimée";
      }
      return "Scénario générique";
    }
    return assessment.scenario ?? null;
  }

  private inferAgronomicZoneFromParcelLocation(parcel: ParcelPlanningContext) {
    if (countryCode(parcel.pays) === "FR") return "france";
    const point = this.centroidFromPolygon(parcel.coordonnees_polygone);
    const longitude = point?.longitude ?? parcel.exploitation_longitude;
    if (longitude == null || Number.isNaN(Number(longitude)))
      return "zone_generique";
    return Number(longitude) <= -7 ? "zone_littorale" : "zone_interieure";
  }

  private centroidFromPolygon(
    raw: any,
  ): { latitude: number; longitude: number } | null {
    const value = typeof raw === "string" ? this.safeJsonParse(raw) : raw;
    if (!Array.isArray(value)) return null;
    const points = value
      .map((item) => {
        if (!item || typeof item !== "object") return null;
        const latitude = Number(item.latitude ?? item.lat);
        const longitude = Number(item.longitude ?? item.lng ?? item.lon);
        if (!Number.isFinite(latitude) || !Number.isFinite(longitude)) {
          return null;
        }
        return { latitude, longitude };
      })
      .filter(Boolean) as { latitude: number; longitude: number }[];
    if (points.length === 0) return null;
    return {
      latitude:
        points.reduce((total, point) => total + point.latitude, 0) /
        points.length,
      longitude:
        points.reduce((total, point) => total + point.longitude, 0) /
        points.length,
    };
  }

  private safeJsonParse(value: string) {
    try {
      return JSON.parse(value);
    } catch {
      return null;
    }
  }

  private buildGeneratedOperationRows(
    idPlan: number | null,
    template: TechnicalItineraryTemplate,
    parcel: ParcelPlanningContext,
    j0: Date,
    situation: string,
  ) {
    return template.operations.map((operation, index) => {
      const dates = this.operationDates(j0, operation);
      const status = this.computeTemporalStatus(
        operation,
        dates,
        j0,
        situation,
      );
      const warning = this.warningForOperation(operation, dates, j0, situation);
      return {
        id_operation_planifiee: null,
        id_plan: idPlan,
        id_parcelle: parcel.id_parcelle,
        id_parcelle_culture: parcel.id_parcelle_culture,
        nom_parcelle: parcel.nom_parcelle,
        superficie_parcelle: parcel.superficie_parcelle,
        methode_irrigation: parcel.methode_irrigation,
        culture: parcel.nom_culture,
        variete: parcel.variete,
        categorie_operation: operation.category,
        nom_operation: operation.name,
        operation_code: operation.operationCode,
        source_operation: "suggeree_modele",
        type_declenchement: operation.trigger,
        stade_associe: operation.stage ?? null,
        offset_jours_debut: operation.startOffset ?? operation.targetOffset,
        offset_jours_cible: operation.targetOffset,
        offset_jours_fin: operation.endOffset ?? operation.targetOffset,
        date_debut_calculee: this.formatDateOnly(dates.start),
        date_cible_calculee: this.formatDateOnly(dates.target),
        date_fin_calculee: this.formatDateOnly(dates.end),
        date_cible_suggeree: this.formatDateOnly(dates.target),
        fenetre_recommandee_debut: this.formatDateOnly(dates.start),
        fenetre_recommandee_fin: this.formatDateOnly(dates.end),
        date_planifiee_utilisateur: this.formatDateOnly(dates.target),
        fenetre_planifiee_debut: this.formatDateOnly(dates.start),
        fenetre_planifiee_fin: this.formatDateOnly(dates.end),
        est_modifiee_par_utilisateur: false,
        date_modifiee_par_utilisateur: false,
        est_hors_fenetre_recommandee: false,
        date_hors_fenetre_recommandee: false,
        statut_temporel_dynamique: status,
        objectif: operation.objective,
        instruction_courte: operation.shortInstruction,
        instruction_detaillee: operation.detailedInstruction,
        signes_a_verifier: operation.checks,
        avertissement_eventuel: warning,
        note_utilisateur: null,
        importance: operation.importance ?? "moyenne",
        multi_jours_possible: operation.multiDays ?? false,
        actif_dans_plan: true,
        ordre_affichage: index + 1,
        visible_accueil: operation.visibleHome ?? true,
      };
    });
  }

  private async insertGeneratedOperations(
    manager: any,
    idPlan: number,
    template: TechnicalItineraryTemplate,
    parcel: ParcelPlanningContext,
    j0: Date,
    situation: string,
  ) {
    const created = [];
    const generatedOperations = this.buildGeneratedOperationRows(
      idPlan,
      template,
      parcel,
      j0,
      situation,
    );
    for (const operation of generatedOperations) {
      const rows = await manager.query(
        `INSERT INTO operation_planifiee (
          id_plan,
          culture,
          variete,
          categorie_operation,
          nom_operation,
          operation_code,
          source_operation,
          type_declenchement,
          stade_associe,
          offset_jours_debut,
          offset_jours_cible,
          offset_jours_fin,
          date_debut_calculee,
          date_cible_calculee,
          date_fin_calculee,
          date_cible_suggeree,
          fenetre_recommandee_debut,
          fenetre_recommandee_fin,
          date_planifiee_utilisateur,
          fenetre_planifiee_debut,
          fenetre_planifiee_fin,
          est_modifiee_par_utilisateur,
          date_modifiee_par_utilisateur,
          est_hors_fenetre_recommandee,
          date_hors_fenetre_recommandee,
          statut_temporel_dynamique,
          objectif,
          instruction_courte,
          instruction_detaillee,
          signes_a_verifier,
          avertissement_eventuel,
          note_utilisateur,
          importance,
          multi_jours_possible,
          actif_dans_plan,
          ordre_affichage,
          visible_accueil
        ) VALUES ($1, $2, $3, $4, $5, $6, 'suggeree_modele', $7, $8, $9, $10, $11, $12, $13, $14,
          $15, $16, $17, $18, $19, $20, FALSE, FALSE, FALSE, FALSE, $21, $22, $23, $24, $25::jsonb, $26, NULL, $27, $28, TRUE, $29, $30)
        RETURNING *`,
        [
          idPlan,
          operation.culture,
          operation.variete,
          operation.categorie_operation,
          operation.nom_operation,
          operation.operation_code,
          operation.type_declenchement,
          operation.stade_associe,
          operation.offset_jours_debut,
          operation.offset_jours_cible,
          operation.offset_jours_fin,
          operation.date_debut_calculee,
          operation.date_cible_calculee,
          operation.date_fin_calculee,
          operation.date_cible_suggeree,
          operation.fenetre_recommandee_debut,
          operation.fenetre_recommandee_fin,
          operation.date_planifiee_utilisateur,
          operation.fenetre_planifiee_debut,
          operation.fenetre_planifiee_fin,
          operation.statut_temporel_dynamique,
          operation.objectif,
          operation.instruction_courte,
          operation.instruction_detaillee,
          JSON.stringify(operation.signes_a_verifier),
          operation.avertissement_eventuel,
          operation.importance,
          operation.multi_jours_possible,
          operation.ordre_affichage,
          operation.visible_accueil,
        ],
      );
      created.push(rows[0]);
    }
    return created;
  }

  private buildGeneratedStageRows(
    idPlan: number | null,
    template: TechnicalItineraryTemplate,
    parcel: ParcelPlanningContext,
    j0: Date,
  ) {
    return template.stages.map((stage, index) => ({
      id_stade_planifie: null,
      id_plan: idPlan,
      culture: parcel.nom_culture,
      nom_stade: stage.name,
      date_debut_estimee: this.formatDateOnly(
        this.addDays(j0, stage.startOffset),
      ),
      date_fin_estimee: this.formatDateOnly(this.addDays(j0, stage.endOffset)),
      description_simple: stage.description,
      ordre_affichage: index + 1,
      importance_informative: stage.importance ?? "informative",
    }));
  }

  private async insertGeneratedStages(
    manager: any,
    idPlan: number,
    template: TechnicalItineraryTemplate,
    parcel: ParcelPlanningContext,
    j0: Date,
  ) {
    const created = [];
    const generatedStages = this.buildGeneratedStageRows(
      idPlan,
      template,
      parcel,
      j0,
    );
    for (const stage of generatedStages) {
      const rows = await manager.query(
        `INSERT INTO stade_planifie (
          id_plan,
          culture,
          nom_stade,
          date_debut_estimee,
          date_fin_estimee,
          description_simple,
          ordre_affichage,
          importance_informative
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
        RETURNING *`,
        [
          idPlan,
          stage.culture,
          stage.nom_stade,
          stage.date_debut_estimee,
          stage.date_fin_estimee,
          stage.description_simple,
          stage.ordre_affichage,
          stage.importance_informative,
        ],
      );
      created.push(rows[0]);
    }
    return created;
  }

  private operationDates(j0: Date, operation: PlannedOperationTemplate) {
    return {
      start: this.addDays(j0, operation.startOffset ?? operation.targetOffset),
      target: this.addDays(j0, operation.targetOffset),
      end: this.addDays(j0, operation.endOffset ?? operation.targetOffset),
    };
  }

  private assessPastPlannedTasks(
    template: TechnicalItineraryTemplate,
    j0: Date,
    acceptableOptimalDate: Date | null,
    preparationDate: Date,
  ) {
    const today = this.todayDate();
    const pastTasks = template.operations
      .map((operation) => ({
        operation,
        dates: this.operationDates(j0, operation),
      }))
      .filter(({ dates }) => dates.target < today);

    if (pastTasks.length === 0) {
      return {
        taches_avant_aujourdhui_count: 0,
        date_suggeree_taches_avant_aujourdhui: null,
        date_optimale_acceptable_suggeree: acceptableOptimalDate
          ? this.formatDateOnly(acceptableOptimalDate)
          : null,
        message_taches_avant_aujourdhui: null,
        exemples_taches_avant_aujourdhui: [],
      };
    }

    const examples = pastTasks
      .slice(0, 3)
      .map(({ operation }) => operation.name);

    return {
      taches_avant_aujourdhui_count: pastTasks.length,
      date_suggeree_taches_avant_aujourdhui: this.formatDateOnly(
        acceptableOptimalDate ?? preparationDate,
      ),
      date_optimale_acceptable_suggeree: acceptableOptimalDate
        ? this.formatDateOnly(acceptableOptimalDate)
        : null,
      message_taches_avant_aujourdhui:
        "Le calendrier généré contient des tâches dont la date conseillée est déjà avant aujourd'hui. Vous pouvez continuer si ces tâches sont déjà faites, ou utiliser une date optimale acceptable qui respecte aussi le temps de préparation.",
      exemples_taches_avant_aujourdhui: examples,
    };
  }

  private warningForOperation(
    operation: PlannedOperationTemplate,
    dates: { start: Date; target: Date; end: Date },
    j0: Date,
    situation: string,
  ) {
    const today = this.todayDate();
    if (operation.trigger === "avant_j0" && dates.end < today) {
      return "Cette opération est normalement réalisée avant la mise en place au champ. Si elle a déjà été faite, vous pouvez la considérer comme vérifiée. Sinon, vérifiez si elle doit encore être réalisée.";
    }
    if (
      operation.trigger === "avant_j0" &&
      situation === "deja_mise_en_place"
    ) {
      return "Cette opération est normalement réalisée avant la mise en place au champ. Vérifiez qu'elle a bien été faite.";
    }
    if (operation.trigger === "avant_j0" && dates.target >= j0) {
      return "Cette opération doit rester préparatoire et être réalisée avant J0.";
    }
    return operation.warning ?? null;
  }

  private withDynamicStatus(row: Record<string, any>) {
    const operation: PlannedOperationTemplate = {
      operationCode: row.operation_code,
      name: row.nom_operation,
      category: row.categorie_operation,
      trigger: row.type_declenchement ?? "apres_j0",
      targetOffset: Number(row.offset_jours_cible ?? 0),
      startOffset: Number(
        row.offset_jours_debut ?? row.offset_jours_cible ?? 0,
      ),
      endOffset: Number(row.offset_jours_fin ?? row.offset_jours_cible ?? 0),
      objective: row.objectif ?? "",
      shortInstruction: row.instruction_courte ?? "",
      detailedInstruction: row.instruction_detaillee ?? "",
      checks: Array.isArray(row.signes_a_verifier) ? row.signes_a_verifier : [],
      importance: row.importance ?? "moyenne",
      multiDays: row.multi_jours_possible === true,
    };
    const dates = {
      start: this.parseDateOnly(
        row.fenetre_planifiee_debut ?? row.date_debut_calculee,
      ),
      target: this.parseDateOnly(
        row.date_planifiee_utilisateur ?? row.date_cible_calculee,
      ),
      end: this.parseDateOnly(
        row.fenetre_planifiee_fin ?? row.date_fin_calculee,
      ),
    };
    const j0 = row.date_j0_choisie
      ? this.parseDateOnly(row.date_j0_choisie)
      : dates.target;
    const status = this.computeTemporalStatus(
      operation,
      dates,
      j0,
      row.situation_culture ?? "a_planifier",
    );
    return { ...row, statut_temporel_dynamique: status };
  }

  private computeTemporalStatus(
    operation: PlannedOperationTemplate,
    dates: { start: Date; target: Date; end: Date },
    _j0: Date,
    _situation: string,
  ) {
    const today = this.todayDate();
    if (operation.trigger === "avant_j0" && dates.end < today) {
      return "À vérifier avant J0";
    }
    if (today < dates.start) return "À venir";
    if (this.isSameDate(today, dates.target)) return "Recommandée aujourd'hui";
    if (today >= dates.start && today <= dates.end) {
      const remainingDays = this.daysBetween(today, dates.end);
      return remainingDays <= 2
        ? "À réaliser rapidement"
        : "Peut être réalisée";
    }
    return "Hors période recommandée";
  }

  private shouldShowOnHome(row: Record<string, any>, today: Date) {
    const status = row.statut_temporel_dynamique;
    if (
      status === "Recommandée aujourd'hui" ||
      status === "Peut être réalisée" ||
      status === "À réaliser rapidement" ||
      status === "À vérifier avant J0" ||
      status === "Hors période recommandée"
    ) {
      return true;
    }
    const start = this.parseDateOnly(row.date_debut_calculee);
    return (
      this.daysBetween(today, start) >= 0 &&
      this.daysBetween(today, start) <= 14
    );
  }

  private statusPriority(status: string) {
    switch (status) {
      case "Recommandée aujourd'hui":
        return 0;
      case "Peut être réalisée":
        return 1;
      case "À réaliser rapidement":
        return 2;
      case "Hors période recommandée":
        return 3;
      case "À vérifier avant J0":
        return 4;
      default:
        return 5;
    }
  }

  private parseDateOnly(value: string | Date) {
    if (value instanceof Date) {
      return new Date(
        Date.UTC(
          value.getUTCFullYear(),
          value.getUTCMonth(),
          value.getUTCDate(),
        ),
      );
    }
    const match = `${value}`.match(/^(\d{4})-(\d{2})-(\d{2})/);
    if (!match) {
      throw new BadRequestException(
        "Date invalide. Format attendu : YYYY-MM-DD.",
      );
    }
    return new Date(
      Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3])),
    );
  }

  private todayDate() {
    const now = new Date();
    return new Date(Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()));
  }

  private addDays(date: Date, days: number) {
    return new Date(date.getTime() + days * 24 * 60 * 60 * 1000);
  }

  private daysBetween(a: Date, b: Date) {
    const ms =
      this.parseDateOnly(b).getTime() - this.parseDateOnly(a).getTime();
    return Math.round(ms / (24 * 60 * 60 * 1000));
  }

  private isSameDate(a: Date, b: Date) {
    return this.formatDateOnly(a) === this.formatDateOnly(b);
  }

  private formatDateOnly(date: Date) {
    return date.toISOString().slice(0, 10);
  }

  private formatPlanRow(row: Record<string, any>) {
    const formatted = this.formatDates(row, [
      "date_j0_choisie",
      "date_optimale_suggeree",
    ]);
    formatted.origine_plan =
      formatted.origine_plan ??
      (formatted.type_plan === "planning_manuel"
        ? "cree_manuellement"
        : "genere_par_suggestion");
    return formatted;
  }

  private formatOperationRow(row: Record<string, any>) {
    const formatted = this.formatDates(row, [
      "date_j0_choisie",
      "date_debut_calculee",
      "date_cible_calculee",
      "date_fin_calculee",
      "date_cible_suggeree",
      "fenetre_recommandee_debut",
      "fenetre_recommandee_fin",
      "date_planifiee_utilisateur",
      "fenetre_planifiee_debut",
      "fenetre_planifiee_fin",
      "date_execution_reelle",
    ]);
    formatted.date_modifiee_par_utilisateur =
      formatted.date_modifiee_par_utilisateur ??
      formatted.est_modifiee_par_utilisateur;
    formatted.date_hors_fenetre_recommandee =
      formatted.date_hors_fenetre_recommandee ??
      formatted.est_hors_fenetre_recommandee;
    return this.withLaborHourSelection(formatted);
  }

  private formatStageRow(row: Record<string, any>) {
    return this.formatDates(row, ["date_debut_estimee", "date_fin_estimee"]);
  }

  private formatDates(row: Record<string, any>, fields: string[]) {
    const next = { ...row };
    for (const field of fields) {
      if (next[field] !== undefined && next[field] !== null) {
        next[field] = this.formatDbDate(next[field]);
      }
    }
    return next;
  }

  private formatDbDate(value: unknown) {
    if (value instanceof Date) {
      const stableDate = new Date(value.getTime() + 12 * 60 * 60 * 1000);
      return stableDate.toISOString().slice(0, 10);
    }
    const text = `${value ?? ""}`.trim();
    if (text.length >= 10 && /^\d{4}-\d{2}-\d{2}/.test(text)) {
      return text.slice(0, 10);
    }
    return text;
  }

  private normalizeText(value: string) {
    return value
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase()
      .trim();
  }

  private numberOrNull(value: unknown): number | null {
    if (value === null || value === undefined || value === "") return null;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }

  private roundNumber(value: number, decimals = 2) {
    const factor = 10 ** decimals;
    return Math.round((value + Number.EPSILON) * factor) / factor;
  }

  private withLaborHourSelection(row: Record<string, any>) {
    const next = { ...row };
    const reference =
      this.numberOrNull(next.heures_reference_par_ha) ??
      this.numberOrNull(next.heures_reference_calculee_par_ha) ??
      this.numberOrNull(next.heures_standard_par_ha);
    const user =
      this.numberOrNull(next.heures_estimees_utilisateur_par_ha) ??
      this.numberOrNull(next.heures_travail_par_ha) ??
      this.numberOrNull(next.heures_main_oeuvre_par_ha);
    const used = user ?? reference;
    const surface =
      this.numberOrNull(next.surface_concernee) ??
      this.numberOrNull(next.superficie_parcelle);
    next.heures_reference_par_ha = reference;
    next.heures_estimees_utilisateur_par_ha = user;
    next.heures_utilisees_par_ha = used;
    next.source_heures =
      user !== null
        ? "UTILISATEUR"
        : reference !== null
          ? "REFERENCE"
          : "MANQUANTE";
    next.surface_concernee = surface;
    next.heures_prevues_totales =
      used !== null && surface !== null && surface > 0
        ? this.roundNumber(used * surface)
        : null;
    next.statut_heures =
      used === null
        ? "HEURES_PREVUES_MANQUANTES"
        : surface === null || surface <= 0
          ? "SURFACE_MANQUANTE"
          : "OK";
    return next;
  }
}
