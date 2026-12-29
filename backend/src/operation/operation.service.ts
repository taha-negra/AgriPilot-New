import {
  BadRequestException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { prepareAtStart } from "../common/utils/once";
import {
  calculateOperationCostWithDataSource,
  calculateProductionCostWithDataSource,
  flagClosedCampaign,
} from "../common/costs";
import { campaignAt, operationCampaignColumn } from "../common/campaigns";
import {
  prepareIntrantStock,
  recordIntrantStockMovement,
} from "../common/intrant-stock";
import { CreateOperationDto } from "./dto/create-operation.dto";
import { UpdateOperationDto } from "./dto/update-operation.dto";
import { RecolteService } from "../recolte/recolte.service";

type QueryExecutor = {
  query: (query: string, parameters?: any[]) => Promise<any>;
};

type WorkforceLineResult = {
  cin: string | null;
  idMainOeuvre: number | null;
  typeIntervenant: string;
  nomSnapshot: string;
  tache: string;
  modeRemuneration: string;
  tarif: number;
  dureeHeures: number | null;
  nombreJours: number | null;
  nombreOuvriers: number | null;
  quantiteFacturee: number | null;
  coutTotal: number;
  remarque: string | null;
};

function rowsFromQueryResult(result: any): any[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0];
  }
  return Array.isArray(result) ? result : [];
}

@Injectable()
export class OperationService implements OnModuleInit {
  private readonly logger = new Logger(OperationService.name);
  private readonly createColumns = [
    "id_plan",
    "id_operation_planifiee",
    "id_parcelle",
    "id_parcelle_culture",
    "type_operation",
    "operation_code",
    "date_operation",
    "date_fin_reelle",
    "duree_operation",
    "origine_operation",
    "categorie_operation",
    "type_detaille",
    "duree_heures",
    "multi_jours",
    "nombre_jours",
    "surface_concernee",
    "nombre_personnes_permanentes",
    "heures_reelles_main_oeuvre_permanente",
    "heures_reelles_disponibles",
    "remarques",
    "details_techniques",
  ];
  private readonly updateColumns = [
    "id_plan",
    "id_operation_planifiee",
    "id_parcelle",
    "id_parcelle_culture",
    "type_operation",
    "operation_code",
    "date_operation",
    "date_fin_reelle",
    "duree_operation",
    "origine_operation",
    "categorie_operation",
    "type_detaille",
    "duree_heures",
    "multi_jours",
    "nombre_jours",
    "surface_concernee",
    "nombre_personnes_permanentes",
    "heures_reelles_main_oeuvre_permanente",
    "heures_reelles_disponibles",
    "remarques",
    "details_techniques",
  ];
  private schemaReady?: Promise<void>;

  constructor(
    private readonly dataSource: DataSource,
    private readonly recolteService: RecolteService,
  ) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureOperationSchema());
  }

  private async ensureOperationSchema() {
    this.schemaReady ??= this.dataSource
      .query(
        `ALTER TABLE operation_agricole
         ${operationCampaignColumn},
         ADD COLUMN IF NOT EXISTS origine_operation VARCHAR(40) DEFAULT 'planification',
         ADD COLUMN IF NOT EXISTS id_operation_planifiee INT,
         ADD COLUMN IF NOT EXISTS operation_code VARCHAR(120),
         ADD COLUMN IF NOT EXISTS categorie_operation VARCHAR(80),
         ADD COLUMN IF NOT EXISTS type_detaille VARCHAR(120),
         ADD COLUMN IF NOT EXISTS duree_heures NUMERIC(8,2),
         ADD COLUMN IF NOT EXISTS multi_jours BOOLEAN DEFAULT FALSE,
         ADD COLUMN IF NOT EXISTS nombre_jours INT,
         ADD COLUMN IF NOT EXISTS date_fin_reelle DATE,
         ADD COLUMN IF NOT EXISTS surface_concernee NUMERIC(12,3),
         ADD COLUMN IF NOT EXISTS nombre_personnes_permanentes INT,
         ADD COLUMN IF NOT EXISTS heures_reelles_main_oeuvre_permanente NUMERIC(14,2),
         ADD COLUMN IF NOT EXISTS heures_reelles_disponibles BOOLEAN DEFAULT FALSE,
         ADD COLUMN IF NOT EXISTS remarques TEXT,
         ADD COLUMN IF NOT EXISTS details_techniques JSONB,
         ADD COLUMN IF NOT EXISTS cout_main_oeuvre NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_main_oeuvre_permanente NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_main_oeuvre_occasionnelle NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_equipement NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_intrants NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_autres NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_carburant_mad NUMERIC(14,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS cout_total_operation NUMERIC(14,2) DEFAULT 0`,
      )
      .then(() =>
        this.dataSource.query(
          `CREATE INDEX IF NOT EXISTS idx_operation_agricole_planifiee ON operation_agricole(id_operation_planifiee)`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `CREATE INDEX IF NOT EXISTS idx_operation_agricole_campagne ON operation_agricole(id_parcelle_culture)`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE IF EXISTS operation_planifiee
           ADD COLUMN IF NOT EXISTS statut_execution VARCHAR(40) DEFAULT 'non_executee',
           ADD COLUMN IF NOT EXISTS id_operation_reelle INT,
           ADD COLUMN IF NOT EXISTS date_execution_reelle DATE,
           ADD COLUMN IF NOT EXISTS ecart_jours_execution INT`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE main_oeuvre
           ADD COLUMN IF NOT EXISTS mode_remuneration_defaut VARCHAR(60),
           ADD COLUMN IF NOT EXISTS tarif_defaut NUMERIC(12,2),
           ADD COLUMN IF NOT EXISTS tache_habituelle VARCHAR(160)`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE operation_main_oeuvre
           ADD COLUMN IF NOT EXISTS id_operation_main_oeuvre SERIAL,
           ADD COLUMN IF NOT EXISTS id_main_oeuvre INT,
           ADD COLUMN IF NOT EXISTS type_intervenant_snapshot VARCHAR(40),
           ADD COLUMN IF NOT EXISTS nom_snapshot VARCHAR(180),
           ADD COLUMN IF NOT EXISTS tache VARCHAR(160),
           ADD COLUMN IF NOT EXISTS mode_remuneration VARCHAR(60),
           ADD COLUMN IF NOT EXISTS tarif_snapshot NUMERIC(12,2),
           ADD COLUMN IF NOT EXISTS duree_heures_imputee NUMERIC(8,2),
           ADD COLUMN IF NOT EXISTS nombre_jours_imputes NUMERIC(8,2),
           ADD COLUMN IF NOT EXISTS nombre_ouvriers INT,
           ADD COLUMN IF NOT EXISTS quantite_facturee NUMERIC(12,3),
           ADD COLUMN IF NOT EXISTS cout_total NUMERIC(12,2) DEFAULT 0,
           ADD COLUMN IF NOT EXISTS remarque TEXT,
           ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `DO $$
           BEGIN
             IF EXISTS (
               SELECT 1
               FROM pg_constraint
               WHERE conrelid = 'operation_main_oeuvre'::regclass
                 AND conname = 'operation_main_oeuvre_pkey'
             ) THEN
               ALTER TABLE operation_main_oeuvre DROP CONSTRAINT operation_main_oeuvre_pkey;
             END IF;

             IF NOT EXISTS (
               SELECT 1
               FROM pg_constraint
               WHERE conrelid = 'operation_main_oeuvre'::regclass
                 AND conname = 'operation_main_oeuvre_id_pk'
             ) THEN
               ALTER TABLE operation_main_oeuvre
               ADD CONSTRAINT operation_main_oeuvre_id_pk PRIMARY KEY (id_operation_main_oeuvre);
             END IF;
           END $$;`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE operation_main_oeuvre
           ALTER COLUMN cin DROP NOT NULL`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE operation_intrant
           ADD COLUMN IF NOT EXISTS id_carburant INT,
           ADD COLUMN IF NOT EXISTS id_article_autre INT,
           ADD COLUMN IF NOT EXISTS nom_intrant_snapshot VARCHAR(180),
           ADD COLUMN IF NOT EXISTS unite VARCHAR(20),
           ADD COLUMN IF NOT EXISTS prix_unitaire_pondere_snapshot NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS cout_total NUMERIC(14,2) DEFAULT 0,
           ADD COLUMN IF NOT EXISTS dose_par_ha_calculee NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS unite_dose VARCHAR(40),
           ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `CREATE TABLE IF NOT EXISTS operation_equipement (
             id_operation INT NOT NULL REFERENCES operation_agricole(id_operation) ON DELETE CASCADE,
             id_em INT REFERENCES equipement_materiel(id_em) ON DELETE SET NULL
           )`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE operation_equipement
           ADD COLUMN IF NOT EXISTS id_operation_equipement SERIAL,
           ADD COLUMN IF NOT EXISTS type_usage VARCHAR(20) DEFAULT 'permanent',
           ADD COLUMN IF NOT EXISTS id_equipement_permanent INT,
           ADD COLUMN IF NOT EXISTS id_materiel_reference INT,
           ADD COLUMN IF NOT EXISTS nom_materiel_snapshot VARCHAR(180),
           ADD COLUMN IF NOT EXISTS duree_utilisation_heures NUMERIC(10,2),
           ADD COLUMN IF NOT EXISTS amortissement_horaire_snapshot NUMERIC(14,4),
           ADD COLUMN IF NOT EXISTS entretien_horaire_snapshot NUMERIC(14,4),
           ADD COLUMN IF NOT EXISTS cout_hors_carburant NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS fournisseur_snapshot VARCHAR(150),
           ADD COLUMN IF NOT EXISTS mode_facturation VARCHAR(30),
           ADD COLUMN IF NOT EXISTS tarif_unitaire_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS quantite_facturee NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS cout_location_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS operateur_inclus BOOLEAN,
           ADD COLUMN IF NOT EXISTS tarif_chauffeur_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS mode_remuneration_chauffeur VARCHAR(30),
           ADD COLUMN IF NOT EXISTS nombre_jours_chauffeur NUMERIC(10,2),
           ADD COLUMN IF NOT EXISTS cout_chauffeur_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS carburant_inclus_location BOOLEAN,
           ADD COLUMN IF NOT EXISTS quantite_carburant_mode VARCHAR(30),
           ADD COLUMN IF NOT EXISTS quantite_carburant_l NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS consommation_l_h_utilisee NUMERIC(10,3),
           ADD COLUMN IF NOT EXISTS origine_carburant VARCHAR(30),
           ADD COLUMN IF NOT EXISTS categorie_origine_hors_stock VARCHAR(40),
           ADD COLUMN IF NOT EXISTS mode_valorisation_hors_stock VARCHAR(30),
           ADD COLUMN IF NOT EXISTS prix_litre_hors_stock_mad NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS cout_total_carburant_hors_stock_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS id_article_stock_carburant INT,
           ADD COLUMN IF NOT EXISTS prix_pondere_stock_snapshot_mad_l NUMERIC(14,3),
           ADD COLUMN IF NOT EXISTS cout_carburant_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS cout_total_equipement_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS cout_equipement_par_ha_mad NUMERIC(14,2),
           ADD COLUMN IF NOT EXISTS niveau_precision_cout VARCHAR(40),
           ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
           ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `DO $$
           BEGIN
             IF EXISTS (
               SELECT 1
               FROM pg_constraint
               WHERE conrelid = 'operation_equipement'::regclass
                 AND conname = 'operation_equipement_pkey'
             ) THEN
               ALTER TABLE operation_equipement DROP CONSTRAINT operation_equipement_pkey;
             END IF;

             IF NOT EXISTS (
               SELECT 1
               FROM pg_constraint
               WHERE conrelid = 'operation_equipement'::regclass
                 AND conname = 'operation_equipement_id_pk'
             ) THEN
               ALTER TABLE operation_equipement
               ADD CONSTRAINT operation_equipement_id_pk PRIMARY KEY (id_operation_equipement);
             END IF;
           END $$;`,
        ),
      )
      .then(() =>
        this.dataSource.query(
          `ALTER TABLE operation_equipement ALTER COLUMN id_em DROP NOT NULL`,
        ),
      )
      .then(() => undefined);
    return this.schemaReady;
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    const hasPermanentLaborPayload =
      Object.prototype.hasOwnProperty.call(
        data,
        "nombre_personnes_permanentes",
      ) ||
      Object.prototype.hasOwnProperty.call(
        data,
        "heures_reelles_main_oeuvre_permanente",
      ) ||
      Object.prototype.hasOwnProperty.call(data, "heures_reelles_disponibles");
    if (data.date_reelle !== undefined && data.date_operation === undefined) {
      data.date_operation = data.date_reelle;
    }
    if (data.date_fin !== undefined && data.date_fin_reelle === undefined) {
      data.date_fin_reelle = data.date_fin;
    }
    if (
      data.origine_operation === undefined ||
      data.origine_operation === null
    ) {
      data.origine_operation = "planification";
    }
    if (data.duree_heures !== undefined && data.duree_heures !== null) {
      const duration = Number(data.duree_heures);
      data.duree_heures = Number.isFinite(duration) ? duration : null;
      if (data.duree_operation === undefined || data.duree_operation === null) {
        data.duree_operation = Number.isFinite(duration)
          ? Math.max(1, Math.round(duration))
          : null;
      }
    }
    if (data.duree_operation !== undefined && data.duree_operation !== null) {
      const duration = Number(data.duree_operation);
      data.duree_operation = Number.isFinite(duration)
        ? Math.max(0, Math.round(duration))
        : null;
      if (data.duree_heures === undefined || data.duree_heures === null) {
        data.duree_heures = Number.isFinite(duration) ? duration : null;
      }
    }
    if (data.multi_jours === undefined || data.multi_jours === null) {
      data.multi_jours = false;
    }
    if (
      data.surface_concernee !== undefined &&
      data.surface_concernee !== null
    ) {
      const area = Number(data.surface_concernee);
      data.surface_concernee = Number.isFinite(area) ? area : null;
    }
    if (
      data.nombre_personnes_permanentes !== undefined &&
      data.nombre_personnes_permanentes !== null
    ) {
      const workers = Number(data.nombre_personnes_permanentes);
      data.nombre_personnes_permanentes =
        Number.isFinite(workers) && workers >= 0 ? Math.round(workers) : null;
    }
    if (
      data.heures_reelles_main_oeuvre_permanente !== undefined &&
      data.heures_reelles_main_oeuvre_permanente !== null
    ) {
      const hours = Number(data.heures_reelles_main_oeuvre_permanente);
      data.heures_reelles_main_oeuvre_permanente =
        Number.isFinite(hours) && hours >= 0 ? hours : null;
    }
    const permanentHours = this.numberOrNull(
      data.heures_reelles_main_oeuvre_permanente,
    );
    const permanentWorkers = this.numberOrNull(
      data.nombre_personnes_permanentes,
    );
    const durationForPermanent = this.numberOrNull(data.duree_heures);
    if (
      permanentHours === null &&
      permanentWorkers !== null &&
      permanentWorkers > 0 &&
      durationForPermanent !== null &&
      durationForPermanent > 0
    ) {
      data.heures_reelles_main_oeuvre_permanente =
        durationForPermanent * Math.round(permanentWorkers);
    }
    if (
      data.heures_reelles_disponibles === undefined &&
      hasPermanentLaborPayload
    ) {
      data.heures_reelles_disponibles =
        this.numberOrNull(data.heures_reelles_main_oeuvre_permanente) !== null;
    } else if (data.heures_reelles_disponibles !== undefined) {
      data.heures_reelles_disponibles =
        data.heures_reelles_disponibles === true ||
        String(data.heures_reelles_disponibles).trim().toLowerCase() ===
          "true";
    }
    if (data.nombre_jours !== undefined && data.nombre_jours !== null) {
      const days = Number(data.nombre_jours);
      data.nombre_jours = Number.isFinite(days) ? Math.round(days) : null;
    }
    if (
      data.details_techniques !== undefined &&
      data.details_techniques !== null &&
      typeof data.details_techniques !== "string"
    ) {
      data.details_techniques = JSON.stringify(data.details_techniques);
    }
    if (
      data.categorie_operation !== undefined &&
      data.categorie_operation !== null
    ) {
      data.categorie_operation = this.normalizeOperationCategory(
        data.categorie_operation,
      );
    }
    return data;
  }

  private intArray(value: unknown): number[] {
    if (!Array.isArray(value)) {
      return [];
    }
    return [
      ...new Set(
        value
          .map((item) => Number(item))
          .filter((item) => Number.isFinite(item) && item > 0),
      ),
    ];
  }

  private stringArray(value: unknown): string[] {
    if (!Array.isArray(value)) {
      return [];
    }
    return [
      ...new Set(
        value
          .map((item) => String(item ?? "").trim())
          .filter((item) => item.length > 0),
      ),
    ];
  }

  private objectArray(value: unknown): Record<string, any>[] {
    if (!Array.isArray(value)) {
      return [];
    }
    return value.filter(
      (item): item is Record<string, any> =>
        !!item && typeof item === "object" && !Array.isArray(item),
    );
  }

  private text(value: unknown): string | null {
    const text = String(value ?? "").trim();
    return text.length ? text : null;
  }

  private numberOrNull(value: unknown): number | null {
    if (value === undefined || value === null || value === "") {
      return null;
    }
    const number = Number(value);
    return Number.isFinite(number) ? number : null;
  }

  private normalizeKeyword(value: unknown): string {
    return String(value ?? "")
      .trim()
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/ã©|ã¨|ãª|ã«|Ã©|Ã¨|Ãª|Ã«/g, "e")
      .replace(/ã |ã¢|ã¤|Ã |Ã¢|Ã¤/g, "a")
      .replace(/ã®|ã¯|Ã®|Ã¯/g, "i")
      .replace(/ã´|ã¶|Ã´|Ã¶/g, "o")
      .replace(/ã¹|ã»|ã¼|Ã¹|Ã»|Ã¼/g, "u")
      .replace(/ã§|Ã§/g, "c")
      .replace(/œ/g, "oe")
      .replace(/æ/g, "ae")
      .replace(/['’]/g, "")
      .replace(/[&/]+/g, " ")
      .replace(/[\s-]+/g, "_");
  }

  private normalizeOperationCategory(value: unknown): string {
    const text = String(value ?? "").trim();
    const normalized = this.normalizeKeyword(text);
    if (
      normalized.includes("preparation") ||
      (normalized.includes("paration") && normalized.includes("sol"))
    ) {
      return "Preparation du sol";
    }
    if (normalized.includes("semis") || normalized.includes("plantation")) {
      return "Semis & plantation";
    }
    if (normalized.includes("irrigation")) return "Irrigation";
    if (normalized.includes("fertilisation")) return "Fertilisation";
    if (
      normalized.includes("traitement") ||
      normalized.includes("protection") ||
      normalized.includes("phyto")
    ) {
      return "Traitement phytosanitaire";
    }
    if (
      normalized.includes("entretien") ||
      normalized.includes("binage") ||
      normalized.includes("sarclage") ||
      normalized.includes("desherbage") ||
      normalized.includes("buttage") ||
      normalized.includes("eclaircissage")
    ) {
      return "Entretien cultural";
    }
    if (
      normalized.includes("surveillance") ||
      normalized.includes("suivi") ||
      normalized.includes("observation")
    ) {
      return "Surveillance / suivi cultural";
    }
    if (normalized.includes("recolte") || normalized.includes("colte")) {
      return "Recolte";
    }
    if (normalized.includes("autre")) return "Autre";
    return text;
  }

  private isHarvestCategory(value: unknown): boolean {
    return this.normalizeOperationCategory(value) === "Recolte";
  }

  private formatDbDate(value: unknown): unknown {
    if (value instanceof Date) {
      // PostgreSQL DATE columns are parsed as UTC instants by node-postgres.
      // Adding midday preserves the agricultural calendar date in local zones.
      const stableDate = new Date(value.getTime() + 12 * 60 * 60 * 1000);
      return stableDate.toISOString().slice(0, 10);
    }
    const text = `${value ?? ""}`.trim();
    if (text.length >= 10 && /^\d{4}-\d{2}-\d{2}/.test(text)) {
      return text.slice(0, 10);
    }
    return value;
  }

  private formatOperationRow(row: Record<string, any>) {
    const formatted = { ...row };
    for (const field of [
      "date_operation",
      "date_fin_reelle",
      "date_planifiee_source",
    ]) {
      if (formatted[field] !== undefined && formatted[field] !== null) {
        formatted[field] = this.formatDbDate(formatted[field]);
      }
    }
    return formatted;
  }

  private formatOperationRows(rows: any) {
    return rowsFromQueryResult(rows).map((row) => this.formatOperationRow(row));
  }

  private plannedOperationIdFromPayload(data: Record<string, any>) {
    const id = Number(data.id_operation_planifiee);
    return Number.isFinite(id) && id > 0 ? id : null;
  }

  private mapPlannedOperationToRealCategory(
    plannedCategory: unknown,
    plannedName: unknown,
  ) {
    const normalized = this.normalizeKeyword(
      `${plannedCategory ?? ""} ${plannedName ?? ""}`,
    );
    if (normalized.includes("preparation") && normalized.includes("sol")) {
      return "Preparation du sol";
    }
    if (
      normalized.includes("semis") ||
      normalized.includes("plantation") ||
      normalized.includes("repiquage") ||
      normalized.includes("tubercule")
    ) {
      return "Semis & plantation";
    }
    if (normalized.includes("irrigation")) return "Irrigation";
    if (
      normalized.includes("fertilisation") ||
      normalized.includes("fumure") ||
      normalized.includes("apport")
    ) {
      return "Fertilisation";
    }
    if (normalized.includes("traitement") || normalized.includes("phyto")) {
      return "Traitement phytosanitaire";
    }
    if (
      normalized.includes("surveillance") ||
      normalized.includes("suivi") ||
      normalized.includes("observation")
    ) {
      return "Surveillance / suivi cultural";
    }
    if (
      normalized.includes("binage") ||
      normalized.includes("desherbage") ||
      normalized.includes("sarclage") ||
      normalized.includes("buttage") ||
      normalized.includes("eclaircissage") ||
      normalized.includes("entretien") ||
      normalized.includes("remplacement") ||
      normalized.includes("palissage")
    ) {
      return "Entretien cultural";
    }
    if (normalized.includes("recolte") || normalized.includes("arrachage")) {
      return "Recolte";
    }
    return "Autre";
  }

  private async findExecutablePlannedOperation(
    executor: QueryExecutor,
    idOperationPlanifiee: number,
  ) {
    const rows = await executor.query(
      `SELECT op.*, pc.id_parcelle, pc.id_parcelle_culture, pc.culture, pc.variete, p.nom_parcelle
       FROM operation_planifiee op
       JOIN plan_cultural pc ON pc.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE op.id_operation_planifiee = $1`,
      [idOperationPlanifiee],
    );
    const planned = rowsFromQueryResult(rows)[0] ?? rows[0];
    if (!planned) {
      throw new BadRequestException("Opération planifiée introuvable.");
    }
    if (planned.actif_dans_plan === false) {
      throw new BadRequestException(
        "Cette opération a été retirée du planning.",
      );
    }
    if (
      String(planned.statut_execution ?? "").trim() === "executee" ||
      planned.id_operation_reelle !== null
    ) {
      throw new BadRequestException(
        "Cette opération planifiée est déjà enregistrée comme réalisée.",
      );
    }
    return planned;
  }

  private applyPlanningContextToRealOperation(
    data: Record<string, any>,
    planned: Record<string, any>,
  ) {
    const plannedParcelId = Number(planned.id_parcelle);
    const requestedParcelId = Number(data.id_parcelle);
    if (
      Number.isFinite(requestedParcelId) &&
      requestedParcelId > 0 &&
      requestedParcelId !== plannedParcelId
    ) {
      throw new BadRequestException(
        "La parcelle de l'opération réalisée doit rester identique à celle de la planification.",
      );
    }

    data.id_parcelle = plannedParcelId;
    data.id_operation_planifiee = Number(planned.id_operation_planifiee);
    data.origine_operation = "issue_planification";
    data.categorie_operation = this.mapPlannedOperationToRealCategory(
      planned.categorie_operation,
      planned.nom_operation,
    );
    data.operation_code = data.operation_code ?? planned.operation_code ?? null;
    data.type_detaille = String(data.type_detaille ?? "").trim()
      ? data.type_detaille
      : planned.nom_operation;
    data.type_operation = String(data.type_operation ?? "").trim()
      ? data.type_operation
      : planned.nom_operation;

    if (data.categorie_operation === "Autre") {
      const details = this.detailsObject(data.details_techniques);
      details.intitule = details.intitule ?? planned.nom_operation;
      details.description_courte =
        details.description_courte ??
        planned.instruction_courte ??
        "Operation enregistree depuis la planification.";
      data.details_techniques = JSON.stringify(details);
    }
  }

  private normalizeWorkforceType(value: unknown): string {
    const normalized = this.normalizeKeyword(value);
    if (normalized.includes("globale")) return "occasionnelle_globale";
    if (normalized.includes("equipe")) return "equipe_saisonniere";
    if (normalized.includes("prestataire") || normalized.includes("tacheron")) {
      return "prestataire";
    }
    if (normalized.includes("occasionnel")) return "occasionnel_individuel";
    return "permanent";
  }

  private normalizeRemunerationMode(value: unknown): string {
    const normalized = this.normalizeKeyword(value);
    if (normalized.includes("personne") && normalized.includes("heure")) {
      return "personne_heure";
    }
    if (normalized.includes("personne") && normalized.includes("jour")) {
      return "personne_jour";
    }
    if (normalized.includes("montant") && normalized.includes("global")) {
      return "montant_global";
    }
    if (normalized.includes("global")) return "forfait_global";
    if (normalized.includes("forfait")) return "forfaitaire";
    if (normalized.includes("hectare")) return "hectare";
    if (normalized.includes("tonne")) return "tonne";
    if (normalized.includes("jour")) return "journalier";
    return "horaire";
  }

  private generateWorkforceCin(type: string) {
    const prefix = type === "permanent" ? "PERM" : "MO";
    const stamp = Date.now().toString(36).toUpperCase();
    const random = Math.random().toString(36).slice(2, 7).toUpperCase();
    return `${prefix}-${stamp}-${random}`;
  }

  private compatibleTasks(category: unknown): string[] {
    const normalized = this.normalizeKeyword(category);
    if (normalized.includes("preparation")) {
      return [
        "Manoeuvre",
        "Aide au labour",
        "Aide au billonnage",
        "Conducteur d'engin",
        "Autre",
      ];
    }
    if (normalized.includes("semis") || normalized.includes("plantation")) {
      return ["Semeur", "Planteur", "Repiqueur", "Manoeuvre", "Autre"];
    }
    if (normalized.includes("irrigation")) {
      return [
        "Ouvrier irrigation",
        "Surveillance de l'irrigation",
        "Aide a la distribution de l'eau",
        "Autre",
      ];
    }
    if (normalized.includes("fertilisation")) {
      return ["Applicateur", "Epandage manuel", "Aide au chargement", "Autre"];
    }
    if (normalized.includes("traitement") || normalized.includes("phyto")) {
      return [
        "Applicateur",
        "Aide au remplissage",
        "Operateur pulverisateur",
        "Autre",
      ];
    }
    if (normalized.includes("entretien")) {
      return [
        "Binage",
        "Desherbage manuel",
        "Buttage",
        "Eclaircissage",
        "Remplacement des manquants",
        "Palissage",
        "Paillage",
        "Manoeuvre",
        "Autre",
      ];
    }
    if (normalized.includes("surveillance") || normalized.includes("suivi")) {
      return ["Observation terrain", "Suivi cultural", "Manoeuvre", "Autre"];
    }
    if (normalized.includes("recolte")) {
      return [
        "Cueilleur",
        "Arracheur",
        "Ramasseur",
        "Chargeur",
        "Trieur",
        "Autre",
      ];
    }
    return ["Manoeuvre", "Suivi", "Autre"];
  }

  private assertCompatibleTask(category: unknown, task: string) {
    const normalizedTask = this.normalizeKeyword(task);
    const allowed = this.compatibleTasks(category);
    if (
      normalizedTask === "autre" ||
      allowed.some((item) => this.normalizeKeyword(item) === normalizedTask)
    ) {
      return;
    }
    throw new BadRequestException(
      `La tâche "${task}" n'est pas compatible avec cette catégorie d'opération.`,
    );
  }

  private nonNegativeNumber(value: unknown, message: string): number {
    const number = Number(value);
    if (!Number.isFinite(number) || number < 0) {
      throw new BadRequestException(message);
    }
    return number;
  }

  private defaultOperationDays(operation: Record<string, any>): number {
    const days = this.numberOrNull(operation.nombre_jours);
    return days && days > 0 ? days : 1;
  }

  private harvestTons(operation: Record<string, any>): number | null {
    const details = this.detailsObject(operation.details_techniques);
    const quantity = this.numberOrNull(details.quantite_recoltee);
    if (quantity === null || quantity <= 0) {
      return null;
    }
    const unit = this.normalizeKeyword(details.unite_recolte);
    if (unit === "kg" || unit.includes("kilogram")) {
      return quantity / 1000;
    }
    if (unit.includes("tonne")) {
      return quantity;
    }
    return null;
  }

  private normalizeIntrant(row: Record<string, any>) {
    const rawType = String(row.type_intrant ?? "")
      .toLowerCase()
      .replace(/[\s-]/g, "_");
    const type = rawType.includes("semence")
      ? "semence"
      : rawType.includes("fertilisant")
        ? "fertilisant"
        : rawType.includes("phyto") || rawType.includes("produit")
          ? "produit_phyto"
          : rawType.includes("carburant")
            ? "carburant"
            : rawType.includes("autre") || rawType.includes("article")
              ? "autre"
              : row.id_semence
                ? "semence"
                : row.id_fertilisant
                  ? "fertilisant"
                  : row.id_produit_phyto
                    ? "produit_phyto"
                    : row.id_carburant
                      ? "carburant"
                      : row.id_article_autre
                        ? "autre"
                        : "";

    const normalized = {
      type_intrant: type,
      id_semence:
        type === "semence" && row.id_semence ? Number(row.id_semence) : null,
      id_fertilisant:
        type === "fertilisant" && row.id_fertilisant
          ? Number(row.id_fertilisant)
          : null,
      id_produit_phyto:
        type === "produit_phyto" && row.id_produit_phyto
          ? Number(row.id_produit_phyto)
          : null,
      id_carburant:
        type === "carburant" && row.id_carburant
          ? Number(row.id_carburant)
          : null,
      id_article_autre:
        type === "autre" && row.id_article_autre
          ? Number(row.id_article_autre)
          : null,
      quantite_utilisee: Number(row.quantite_utilisee ?? 0),
    };

    const selected = [
      normalized.id_semence,
      normalized.id_fertilisant,
      normalized.id_produit_phyto,
      normalized.id_carburant,
      normalized.id_article_autre,
    ].filter((item) => item !== null);

    if (!type || selected.length !== 1) {
      throw new BadRequestException(
        "Chaque intrant doit avoir un type valide et pointer vers un seul article de stock.",
      );
    }

    if (
      !Number.isFinite(normalized.quantite_utilisee) ||
      normalized.quantite_utilisee <= 0
    ) {
      throw new BadRequestException(
        "La quantité utilisée de chaque intrant doit être strictement positive.",
      );
    }

    return normalized;
  }

  private normalizeIntrants(value: unknown) {
    if (!Array.isArray(value)) {
      return [];
    }
    return value.map((item) =>
      this.normalizeIntrant((item ?? {}) as Record<string, any>),
    );
  }

  private isRealizedOperation(data: Record<string, any>) {
    return ["realisation", "saisie_libre", "issue_planification", "manuel"].includes(
      String(data.origine_operation ?? "").trim(),
    );
  }

  private detailsObject(value: unknown): Record<string, any> {
    if (!value) return {};
    if (typeof value === "string") {
      try {
        const parsed = JSON.parse(value);
        return parsed && typeof parsed === "object" && !Array.isArray(parsed)
          ? parsed
          : {};
      } catch {
        return {};
      }
    }
    return typeof value === "object" && !Array.isArray(value)
      ? (value as Record<string, any>)
      : {};
  }

  private requiredText(value: unknown, message: string): string {
    const text = String(value ?? "").trim();
    if (!text) {
      throw new BadRequestException(message);
    }
    return text;
  }

  private positiveNumber(value: unknown, message: string): number {
    const number = Number(value);
    if (!Number.isFinite(number) || number <= 0) {
      throw new BadRequestException(message);
    }
    return number;
  }

  private parseDateOnly(value: unknown): Date | null {
    const text = String(value ?? "").trim();
    if (!text) return null;
    const date = new Date(`${text.slice(0, 10)}T00:00:00.000Z`);
    return Number.isNaN(date.getTime()) ? null : date;
  }

  private formatDateOnly(date: Date): string {
    return date.toISOString().slice(0, 10);
  }

  private validateRealizedOperation(data: Record<string, any>) {
    this.requiredText(data.date_operation, "La date reelle est obligatoire.");
    const duration = this.positiveNumber(
      data.duree_heures ?? data.duree_operation,
      "La durée totale doit être supérieure à 0 heure.",
    );
    data.duree_heures = duration;
    data.duree_operation = Math.max(1, Math.round(duration));

    const area = this.positiveNumber(
      data.surface_concernee,
      "La surface concernée doit être supérieure à 0.",
    );
    data.surface_concernee = area;

    const category = this.normalizeOperationCategory(
      this.requiredText(
        data.categorie_operation,
        "La catégorie d'opération est obligatoire.",
      ),
    );
    data.categorie_operation = category;

    this.requiredText(
      data.categorie_operation,
      "La catégorie d'opération est obligatoire.",
    );

    if (data.multi_jours) {
      const startDate = this.parseDateOnly(data.date_operation);
      const endDate = this.parseDateOnly(data.date_fin_reelle);
      const rawDays = this.numberOrNull(data.nombre_jours);
      if (endDate) {
        if (!startDate || endDate < startDate) {
          throw new BadRequestException(
            "La date de fin réelle doit être postérieure ou égale à la date de début.",
          );
        }
        const diffDays =
          Math.floor((endDate.getTime() - startDate.getTime()) / 86400000) + 1;
        data.nombre_jours = diffDays;
        data.date_fin_reelle = this.formatDateOnly(endDate);
      } else if (rawDays && rawDays > 0) {
        const days = Math.round(rawDays);
        data.nombre_jours = days;
        if (startDate) {
          const computedEnd = new Date(startDate);
          computedEnd.setUTCDate(startDate.getUTCDate() + days - 1);
          data.date_fin_reelle = this.formatDateOnly(computedEnd);
        }
      } else {
        throw new BadRequestException(
          "La date de fin réelle ou le nombre de jours est obligatoire si l'opération dure plusieurs jours.",
        );
      }
    } else {
      data.nombre_jours = null;
      data.date_fin_reelle = null;
    }

    const details = this.detailsObject(data.details_techniques);
    let detailedType = String(data.type_detaille ?? "").trim();

    switch (category) {
      case "Preparation du sol":
        detailedType = this.requiredText(
          details.type_travail ?? detailedType,
          "Veuillez choisir le type de travail du sol.",
        );
        break;
      case "Semis & plantation":
        detailedType = this.requiredText(
          details.mode_implantation ?? detailedType,
          "Veuillez choisir le mode d'implantation.",
        );
        break;
      case "Fertilisation":
        detailedType = this.requiredText(
          details.mode_application ?? detailedType,
          "Veuillez choisir le mode d'application.",
        );
        break;
      case "Traitement phytosanitaire":
      case "Traitement phyto":
        detailedType = this.requiredText(
          details.type_traitement ?? details.cible ?? detailedType,
          "Veuillez choisir le type de traitement.",
        );
        data.categorie_operation = "Traitement phytosanitaire";
        break;
      case "Entretien cultural":
        detailedType = this.requiredText(
          details.type_entretien ?? detailedType,
          "Veuillez choisir le type d'entretien cultural.",
        );
        break;
      case "Surveillance / suivi cultural":
        detailedType = this.requiredText(
          details.type_surveillance ?? detailedType,
          "Veuillez choisir le type de surveillance.",
        );
        break;
      case "Recolte": {
        const quantity = this.positiveNumber(
          details.quantite_recoltee,
          "La quantité récoltée doit être supérieure à 0.",
        );
        const unit = this.requiredText(
          details.unite_recolte,
          "Veuillez choisir l'unité de récolte.",
        );
        detailedType = this.requiredText(
          details.mode_recolte ?? detailedType,
          "Veuillez choisir le mode de récolte.",
        );
        details.quantite_recoltee = quantity;
        details.unite_recolte = unit;
        details.mode_recolte = detailedType;
        data.details_techniques = JSON.stringify(details);
        break;
      }
      case "Autre":
        detailedType = this.requiredText(
          details.intitule ?? detailedType,
          "Veuillez saisir l'intitulé de l'opération.",
        );
        this.requiredText(
          details.description_courte ?? data.remarques,
          "Veuillez ajouter une courte description de l'opération.",
        );
        break;
      case "Irrigation":
        detailedType = detailedType || "Irrigation";
        break;
      default:
        throw new BadRequestException("Catégorie d'opération non reconnue.");
    }

    data.type_detaille = detailedType;
    if (!String(data.type_operation ?? "").trim()) {
      data.type_operation =
        category === "Autre"
          ? detailedType
          : `${data.categorie_operation} - ${detailedType}`;
    }
  }

  private async getIntrantStock(
    executor: QueryExecutor,
    row: Record<string, any>,
  ) {
    if (row.id_semence) {
      const rows = await executor.query(
        `SELECT 'semence' AS label,
                se.id_stock,
                s.id_exploitation,
                s.quantite_stock,
                se.nom_semence AS nom_intrant,
                COALESCE(se.unite, 'kg') AS unite,
                COALESCE(se.prix_unitaire, 0) AS prix_unitaire
         FROM semence se
         LEFT JOIN stock s ON s.id_stock = se.id_stock
         WHERE se.id_semence = $1`,
        [row.id_semence],
      );
      return rows[0];
    }
    if (row.id_fertilisant) {
      const rows = await executor.query(
        `SELECT 'fertilisant' AS label,
                fe.id_stock,
                s.id_exploitation,
                s.quantite_stock,
                COALESCE(fr.nom_affiche, fe.nom_fertilisant) AS nom_intrant,
                COALESCE(fe.unite, 'kg') AS unite,
                COALESCE(fe.prix_unitaire, 0) AS prix_unitaire
         FROM fertilisant fe
         LEFT JOIN fertilisant_reference fr ON fr.id_fertilisant_reference = fe.id_fertilisant_reference
         LEFT JOIN stock s ON s.id_stock = fe.id_stock
         WHERE fe.id_fertilisant = $1`,
        [row.id_fertilisant],
      );
      return rows[0];
    }
    if (row.id_produit_phyto) {
      const rows = await executor.query(
        `SELECT 'produit phyto' AS label,
                pp.id_stock,
                s.id_exploitation,
                s.quantite_stock,
                pp.nom_produit AS nom_intrant,
                COALESCE(pp.unite, CASE WHEN LOWER(COALESCE(pp.forme_produit, '')) LIKE '%liquide%' THEN 'L' ELSE 'kg' END) AS unite,
                COALESCE(pp.prix_unitaire, 0) AS prix_unitaire
         FROM produit_phytosanitaire pp
         LEFT JOIN stock s ON s.id_stock = pp.id_stock
         WHERE pp.id_produit_phyto = $1`,
        [row.id_produit_phyto],
      );
      return rows[0];
    }
    if (row.id_carburant) {
      const rows = await executor.query(
        `SELECT 'carburant' AS label,
                ca.id_stock,
                s.id_exploitation,
                s.quantite_stock,
                ca.type_carburant AS nom_intrant,
                COALESCE(ca.unite, 'L') AS unite,
                COALESCE(ca.prix_unitaire, 0) AS prix_unitaire
         FROM carburant_stock ca
         LEFT JOIN stock s ON s.id_stock = ca.id_stock
         WHERE ca.id_carburant = $1`,
        [row.id_carburant],
      );
      return rows[0];
    }
    if (row.id_article_autre) {
      const rows = await executor.query(
        `SELECT 'article' AS label,
                aa.id_stock,
                s.id_exploitation,
                s.quantite_stock,
                aa.nom_article AS nom_intrant,
                COALESCE(aa.unite, 'unite') AS unite,
                COALESCE(aa.prix_unitaire, 0) AS prix_unitaire
         FROM autre_article_stock aa
         LEFT JOIN stock s ON s.id_stock = aa.id_stock
         WHERE aa.id_article_autre = $1`,
        [row.id_article_autre],
      );
      return rows[0];
    }
    return null;
  }

  private async assertAvailable(
    executor: QueryExecutor,
    row: Record<string, any>,
    idExploitation: number,
  ) {
    const stock = await this.getIntrantStock(executor, row);
    const label = stock?.label ?? "intrant";
    if (!stock) {
      throw new BadRequestException(`${label} introuvable.`);
    }
    if (!stock.id_stock) {
      throw new BadRequestException(
        `${label} non lié à un stock. La quantité disponible doit venir du stock.`,
      );
    }
    if (Number(stock.id_exploitation) !== idExploitation) {
      throw new BadRequestException(
        `L'intrant ${label} n'appartient pas à l'exploitation de cette opération.`,
      );
    }
    const available = Number(stock.quantite_stock ?? 0);
    const requested = Number(row.quantite_utilisee ?? 0);
    if (available < requested) {
      throw new BadRequestException(
        `Stock ${label} insuffisant. Disponible : ${available}, demandé : ${requested}.`,
      );
    }
  }

  private async applyStockMovement(
    executor: QueryExecutor,
    row: Record<string, any>,
    quantityDelta: number,
  ) {
    if (!quantityDelta) {
      return;
    }
    await recordIntrantStockMovement(executor, row, {
      stockDelta: quantityDelta,
      typeMouvement: quantityDelta < 0 ? "sortie_operation" : "ajustement",
      unite: this.text(row.unite),
      prixUnitaire: this.numberOrNull(row.prix_unitaire_pondere_snapshot),
      sourceModule: "operations",
      referenceType: "operation_intrant",
      referenceId: Number(row.id_operation_intrant ?? 0) || null,
      note:
        quantityDelta < 0
          ? "Utilisation automatique dans une operation agricole"
          : "Restitution automatique apres modification d'une operation",
    });
  }

  private async findOperationContext(
    executor: QueryExecutor,
    idOperation: number,
  ): Promise<Record<string, any>> {
    const rows = await executor.query(
      `SELECT oa.*, p.id_exploitation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE oa.id_operation = $1`,
      [idOperation],
    );
    const operation = rows[0];
    if (!operation) {
      throw new BadRequestException("Opération agricole introuvable.");
    }
    return operation;
  }

  private async assertSurfaceWithinParcel(
    executor: QueryExecutor,
    idParcelle: unknown,
    surfaceConcernee: unknown,
  ) {
    const parcelId = Number(idParcelle);
    const surface = Number(surfaceConcernee);
    if (!Number.isFinite(parcelId) || parcelId <= 0) {
      throw new BadRequestException("La parcelle est obligatoire.");
    }
    if (!Number.isFinite(surface) || surface <= 0) {
      throw new BadRequestException(
        "La surface concernée doit être supérieure à 0.",
      );
    }
    const rows = await executor.query(
      `SELECT superficie_parcelle
       FROM parcelle
       WHERE id_parcelle = $1`,
      [parcelId],
    );
    const parcel = rows[0];
    if (!parcel) {
      throw new BadRequestException("Parcelle introuvable.");
    }
    const parcelArea = Number(parcel.superficie_parcelle ?? 0);
    if (
      Number.isFinite(parcelArea) &&
      parcelArea > 0 &&
      surface > parcelArea + 0.0001
    ) {
      throw new BadRequestException(
        `La surface concernée (${surface} ha) ne peut pas dépasser la surface de la parcelle (${parcelArea} ha).`,
      );
    }
  }

  private async findWorkforce(
    executor: QueryExecutor,
    cin: string,
    idExploitation: number,
  ) {
    const rows = await executor.query(
      `SELECT *
       FROM main_oeuvre
       WHERE cin = $1 AND id_exploitation = $2`,
      [cin, idExploitation],
    );
    return rows[0] ?? null;
  }

  private async createReusableWorkforce(
    executor: QueryExecutor,
    idExploitation: number,
    line: Record<string, any>,
    type: string,
    fallbackTask: string,
  ) {
    const nom = this.requiredText(
      line.nom ?? line.nom_snapshot,
      "Le nom de l'intervenant est obligatoire.",
    );
    const prenom = this.text(line.prenom);
    const poste = this.text(line.poste_ou_role) ?? fallbackTask;
    const cin = this.text(line.cin) ?? this.generateWorkforceCin(type);
    const nomMo = [nom, prenom].filter(Boolean).join(" ").trim();
    const mode = this.normalizeRemunerationMode(line.mode_remuneration);
    const tarif = this.nonNegativeNumber(
      line.tarif ?? line.tarif_snapshot,
      "Le tarif habituel de l'intervenant doit être positif ou nul.",
    );
    const result = await executor.query(
      `INSERT INTO main_oeuvre
       (cin, id_exploitation, nom_mo, type_mo, poste, cout, type_main_oeuvre, nom, prenom, telephone, poste_ou_role, mode_remuneration_defaut, tarif_defaut, tache_habituelle, actif, remarque)
       VALUES ($1, $2, $3, $4, $5, $10, $4, $6, $7, $8, $5, $11, $10, $12, TRUE, $9)
       RETURNING *`,
      [
        cin,
        idExploitation,
        nomMo,
        type,
        poste,
        nom,
        prenom,
        this.text(line.telephone),
        this.text(line.remarque),
        tarif,
        mode,
        this.text(line.tache_habituelle) ?? fallbackTask,
      ],
    );
    return result[0];
  }

  private calculateWorkforceLineCost(
    line: Record<string, any>,
    operation: Record<string, any>,
    type: string,
    mode: string,
    tarif: number,
  ) {
    const duration = this.numberOrNull(
      line.duree_heures_imputee ??
        operation.duree_heures ??
        operation.duree_operation,
    );
    const days =
      this.numberOrNull(line.nombre_jours_imputes) ??
      this.defaultOperationDays(operation);
    const workers = this.numberOrNull(line.nombre_ouvriers);
    const surface = this.numberOrNull(operation.surface_concernee);
    const billedQuantity = this.numberOrNull(line.quantite_facturee);
    const isHarvest = this.normalizeKeyword(
      operation.categorie_operation,
    ).includes("recolte");

    let coutTotal = 0;
    let usedDuration: number | null = null;
    let usedDays: number | null = null;
    let usedWorkers: number | null = null;
    let usedQuantity: number | null = null;

    if (type === "permanent" || mode === "horaire") {
      if (duration === null || duration <= 0) {
        throw new BadRequestException(
          "La durée en heures est obligatoire pour une rémunération horaire.",
        );
      }
      usedDuration = duration;
      coutTotal = tarif * duration;
    } else if (mode === "journalier" || mode === "journee") {
      if (days === null || days <= 0) {
        throw new BadRequestException(
          "Le nombre de jours est obligatoire pour une rémunération journalière.",
        );
      }
      usedDays = days;
      coutTotal = tarif * days;
    } else if (mode === "forfaitaire" || mode === "forfait_global") {
      coutTotal = tarif;
    } else if (mode === "personne_heure") {
      if (workers === null || workers <= 0) {
        throw new BadRequestException(
          "Le nombre d'ouvriers est obligatoire pour une équipe rémunérée par heure.",
        );
      }
      if (duration === null || duration <= 0) {
        throw new BadRequestException(
          "La durée en heures est obligatoire pour une équipe rémunérée par heure.",
        );
      }
      usedWorkers = Math.round(workers);
      usedDuration = duration;
      coutTotal = usedWorkers * tarif * duration;
    } else if (mode === "personne_jour") {
      if (workers === null || workers <= 0) {
        throw new BadRequestException(
          "Le nombre d'ouvriers est obligatoire pour une équipe rémunérée par jour.",
        );
      }
      if (days === null || days <= 0) {
        throw new BadRequestException(
          "Le nombre de jours est obligatoire pour une équipe rémunérée par jour.",
        );
      }
      usedWorkers = Math.round(workers);
      usedDays = days;
      coutTotal = usedWorkers * tarif * days;
    } else if (mode === "hectare") {
      if (surface === null || surface <= 0) {
        throw new BadRequestException(
          "La surface concernée est obligatoire pour une facturation par hectare.",
        );
      }
      usedQuantity = surface;
      coutTotal = tarif * surface;
    } else if (mode === "tonne") {
      if (!isHarvest) {
        throw new BadRequestException(
          "La facturation par tonne est disponible seulement pour une opération de récolte.",
        );
      }
      const harvestQuantity = billedQuantity ?? this.harvestTons(operation);
      if (harvestQuantity === null || harvestQuantity <= 0) {
        throw new BadRequestException(
          "La quantité récoltée en tonnes est obligatoire pour une facturation par tonne.",
        );
      }
      usedQuantity = harvestQuantity;
      coutTotal = tarif * harvestQuantity;
    } else {
      throw new BadRequestException("Mode de rémunération non reconnu.");
    }

    if (!Number.isFinite(coutTotal) || coutTotal < 0) {
      throw new BadRequestException(
        "Le coût de main-d'œuvre calculé doit être positif ou nul.",
      );
    }

    return {
      coutTotal: Number(coutTotal.toFixed(2)),
      dureeHeures: usedDuration,
      nombreJours: usedDays,
      nombreOuvriers: usedWorkers,
      quantiteFacturee: usedQuantity,
    };
  }

  private async normalizeWorkforceLine(
    executor: QueryExecutor,
    operation: Record<string, any>,
    line: Record<string, any>,
  ): Promise<WorkforceLineResult> {
    const type = this.normalizeWorkforceType(line.type_intervenant);
    if (type === "permanent") {
      throw new BadRequestException(
        "La main-d'œuvre permanente n'est pas imputée dans les opérations. Elle sera traitée comme coût fixe de campagne; ajoutez uniquement la main-d'œuvre occasionnelle ici.",
      );
    }
    if (type === "occasionnelle_globale") {
      const dureeHeures = this.positiveNumber(
        line.heures_totales_travaillees ?? line.duree_heures_imputee,
        "Les heures totales de main-d'œuvre occasionnelle doivent être supérieures à 0.",
      );
      const coutTotal = this.nonNegativeNumber(
        line.montant_total_paye ?? line.cout_total,
        "Le montant total payé pour la main-d'œuvre occasionnelle doit être positif ou nul.",
      );
      const nombreOuvriers = this.numberOrNull(line.nombre_ouvriers);
      const tarif = dureeHeures > 0 ? coutTotal / dureeHeures : 0;
      return {
        cin: null,
        idMainOeuvre: null,
        typeIntervenant: "occasionnelle_globale",
        nomSnapshot: "Main-d'oeuvre occasionnelle",
        tache: "Main-d'oeuvre occasionnelle",
        modeRemuneration: "montant_global",
        tarif: Number(tarif.toFixed(3)),
        dureeHeures,
        nombreJours: null,
        nombreOuvriers:
          nombreOuvriers && nombreOuvriers > 0
            ? Math.round(nombreOuvriers)
            : null,
        quantiteFacturee: null,
        coutTotal: Number(coutTotal.toFixed(2)),
        remarque: this.text(line.remarque),
      };
    }
    const tache = this.requiredText(
      line.tache,
      "La tache de l'intervenant est obligatoire.",
    );
    this.assertCompatibleTask(operation.categorie_operation, tache);

    const idExploitation = Number(operation.id_exploitation);
    let workforce = null;
    let cin = this.text(line.cin);
    let idMainOeuvre: number | null = null;
    let nomSnapshot = this.text(line.nom_snapshot) ?? "";
    const rawMode = this.text(line.mode_remuneration);
    let mode = rawMode ? this.normalizeRemunerationMode(rawMode) : "";
    let tarif = 0;

    if (type === "permanent") {
      if (!cin) {
        throw new BadRequestException(
          "Veuillez sélectionner un permanent déjà enregistré.",
        );
      }
      workforce = await this.findWorkforce(executor, cin, idExploitation);
      if (!workforce) {
        throw new BadRequestException(
          "Le permanent sélectionné n'appartient pas à cette exploitation.",
        );
      }
      if (workforce.actif === false) {
        throw new BadRequestException("Le permanent sélectionné est inactif.");
      }
      tarif = this.nonNegativeNumber(
        workforce.cout_horaire_retenu_mad_h ??
          workforce.cout_horaire_personnalise_mad_h ??
          workforce.cout_horaire_calcule ??
          workforce.cout_horaire_calcule_mad_h ??
          workforce.cout_horaire_direct ??
          workforce.cout,
        "Impossible de calculer le cout: ce permanent n'a pas de cout horaire.",
      );
      if (tarif <= 0) {
        throw new BadRequestException(
          "Impossible de calculer le coût: ce permanent n'a pas de coût horaire.",
        );
      }
      mode = "horaire";
      idMainOeuvre = workforce.id_main_oeuvre
        ? Number(workforce.id_main_oeuvre)
        : null;
      nomSnapshot = workforce.nom_mo ?? workforce.nom ?? cin;
    } else if (cin) {
      workforce = await this.findWorkforce(executor, cin, idExploitation);
      if (!workforce) {
        throw new BadRequestException(
          "L'intervenant sélectionné n'appartient pas à cette exploitation.",
        );
      }
      idMainOeuvre = workforce.id_main_oeuvre
        ? Number(workforce.id_main_oeuvre)
        : null;
      nomSnapshot = workforce.nom_mo ?? workforce.nom ?? cin;
      mode =
        mode ||
        this.normalizeRemunerationMode(
          workforce.mode_remuneration_defaut ?? workforce.type_mo,
        );
      tarif = this.nonNegativeNumber(
        line.tarif ??
          line.tarif_snapshot ??
          workforce.tarif_defaut ??
          workforce.cout,
        "Le tarif de main-d'œuvre doit être positif ou nul.",
      );
    } else {
      mode = mode || this.normalizeRemunerationMode(line.mode_remuneration);
      tarif = this.nonNegativeNumber(
        line.tarif ?? line.tarif_snapshot,
        "Le tarif de main-d'œuvre doit être positif ou nul.",
      );
      const shouldSave = line.enregistrer_intervenant !== false;
      if (shouldSave) {
        workforce = await this.createReusableWorkforce(
          executor,
          idExploitation,
          line,
          type,
          tache,
        );
        cin = workforce.cin;
        idMainOeuvre = workforce.id_main_oeuvre
          ? Number(workforce.id_main_oeuvre)
          : null;
        nomSnapshot = workforce.nom_mo ?? workforce.nom ?? "";
      } else {
        const nom = this.requiredText(
          line.nom,
          "Le nom de l'intervenant est obligatoire.",
        );
        const prenom = this.text(line.prenom);
        nomSnapshot = [nom, prenom].filter(Boolean).join(" ").trim();
      }
    }

    const cost = this.calculateWorkforceLineCost(
      line,
      operation,
      type,
      mode,
      tarif,
    );

    return {
      cin,
      idMainOeuvre,
      typeIntervenant: type,
      nomSnapshot: nomSnapshot || "Intervenant",
      tache,
      modeRemuneration: mode,
      tarif,
      dureeHeures: cost.dureeHeures,
      nombreJours: cost.nombreJours,
      nombreOuvriers: cost.nombreOuvriers,
      quantiteFacturee: cost.quantiteFacturee,
      coutTotal: cost.coutTotal,
      remarque: this.text(line.remarque),
    };
  }

  private legacyWorkforceLines(cins: string[]) {
    return cins.map((cin) => ({
      type_intervenant: "permanent",
      cin,
      tache: "Autre",
      mode_remuneration: "horaire",
      tarif: 0,
    }));
  }

  private async syncMainOeuvre(
    executor: QueryExecutor,
    idOperation: number,
    lines: Record<string, any>[],
  ) {
    const operation = await this.findOperationContext(executor, idOperation);
    await executor.query(
      "DELETE FROM operation_main_oeuvre WHERE id_operation = $1",
      [idOperation],
    );
    for (const rawLine of lines) {
      const line = await this.normalizeWorkforceLine(
        executor,
        operation,
        rawLine,
      );
      await executor.query(
        `INSERT INTO operation_main_oeuvre
         (id_operation, cin, id_main_oeuvre, type_intervenant_snapshot, nom_snapshot, tache, mode_remuneration, tarif_snapshot, duree_heures_imputee, nombre_jours_imputes, nombre_ouvriers, quantite_facturee, cout_total, remarque)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)`,
        [
          idOperation,
          line.cin,
          line.idMainOeuvre,
          line.typeIntervenant,
          line.nomSnapshot,
          line.tache,
          line.modeRemuneration,
          line.tarif,
          line.dureeHeures,
          line.nombreJours,
          line.nombreOuvriers,
          line.quantiteFacturee,
          line.coutTotal,
          line.remarque,
        ],
      );
    }
  }

  private async syncEquipements(
    executor: QueryExecutor,
    idOperation: number,
    equipements: number[],
  ) {
    const operation = await this.findOperationContext(executor, idOperation);
    const idExploitation = await this.findOperationExploitation(
      executor,
      idOperation,
    );
    const oldRows = await executor.query(
      "SELECT * FROM operation_equipement WHERE id_operation = $1",
      [idOperation],
    );
    await this.reverseEquipmentFuelMovements(executor, operation, oldRows);
    await executor.query(
      "DELETE FROM operation_equipement WHERE id_operation = $1",
      [idOperation],
    );
    await executor.query(
      `DELETE FROM operation_main_oeuvre
       WHERE id_operation = $1
         AND remarque LIKE '%Genere automatiquement depuis la location avec chauffeur non inclus.%'`,
      [idOperation],
    );
    for (const idEm of equipements) {
      const allowed = await executor.query(
        "SELECT 1 FROM equipement_materiel WHERE id_em = $1 AND id_exploitation = $2",
        [idEm, idExploitation],
      );
      if (!allowed.length) {
        throw new BadRequestException(
          "L'équipement sélectionné n'appartient pas à l'exploitation de cette opération.",
        );
      }
      await executor.query(
        "INSERT INTO operation_equipement (id_operation, id_em) VALUES ($1, $2)",
        [idOperation, idEm],
      );
    }
  }

  private booleanValue(value: unknown, defaultValue = false): boolean {
    if (value === undefined || value === null || value === "") {
      return defaultValue;
    }
    if (typeof value === "boolean") return value;
    const normalized = this.normalizeKeyword(value);
    return ["oui", "true", "1", "yes", "vrai"].includes(normalized);
  }

  private normalizeEquipmentUsage(value: unknown): "permanent" | "loue" {
    const normalized = this.normalizeKeyword(value);
    if (
      normalized.includes("loue") ||
      normalized.includes("location") ||
      normalized.includes("prestation")
    ) {
      return "loue";
    }
    return "permanent";
  }

  private normalizeBillingMode(value: unknown): string {
    const normalized = this.normalizeKeyword(value);
    if (normalized.includes("heure")) return "heure";
    if (normalized.includes("jour")) return "jour";
    if (normalized.includes("hectare") || normalized === "ha") {
      return "hectare";
    }
    return "forfait";
  }

  private normalizeFuelMode(value: unknown): string {
    const normalized = this.normalizeKeyword(value);
    if (normalized.includes("estime")) return "estimee";
    if (normalized.includes("reel") || normalized.includes("exact")) {
      return "reelle";
    }
    return "non_integree";
  }

  private normalizeFuelOrigin(value: unknown): string {
    const normalized = this.normalizeKeyword(value);
    if (
      normalized.includes("hors") ||
      normalized.includes("outside") ||
      normalized.includes("achat") ||
      normalized.includes("prestataire")
    ) {
      return "hors_stock";
    }
    if (normalized === "stock" || normalized.includes("exploitation")) {
      return "stock";
    }
    return "";
  }

  private normalizeFuelType(value: unknown): "diesel" | "essence" | "autre" {
    const normalized = this.normalizeKeyword(value);
    if (normalized.includes("essence")) return "essence";
    if (normalized.includes("diesel") || normalized.includes("gasoil")) {
      return "diesel";
    }
    return "autre";
  }

  private async findFuelStock(
    executor: QueryExecutor,
    idExploitation: number,
    fuelType: unknown,
    preferredId?: number | null,
  ) {
    if (preferredId) {
      const prefRows = await executor.query(
        `SELECT ca.id_carburant,
                ca.id_stock,
                ca.type_carburant,
                COALESCE(ca.prix_unitaire, 0) AS prix_unitaire,
                COALESCE(ca.unite, s.unite, 'L') AS unite,
                s.id_exploitation,
                COALESCE(s.quantite_stock, 0) AS quantite_stock
         FROM carburant_stock ca
         JOIN stock s ON s.id_stock = ca.id_stock
         WHERE ca.id_carburant = $1
           AND s.id_exploitation = $2
         LIMIT 1`,
        [preferredId, idExploitation],
      );
      if (prefRows[0]) return prefRows[0];
    }
    const normalized = this.normalizeFuelType(fuelType);
    const clauses =
      normalized === "essence"
        ? ["%essence%"]
        : normalized === "diesel"
          ? ["%diesel%", "%gasoil%"]
          : ["%%"];
    const rows = await executor.query(
      `SELECT ca.id_carburant,
              ca.id_stock,
              ca.type_carburant,
              COALESCE(ca.prix_unitaire, 0) AS prix_unitaire,
              COALESCE(ca.unite, s.unite, 'L') AS unite,
              s.id_exploitation,
              COALESCE(s.quantite_stock, 0) AS quantite_stock
       FROM carburant_stock ca
       JOIN stock s ON s.id_stock = ca.id_stock
       WHERE s.id_exploitation = $1
         AND (${clauses.map((_, index) => `LOWER(ca.type_carburant) LIKE $${index + 2}`).join(" OR ")})
       ORDER BY COALESCE(s.quantite_stock, 0) DESC, ca.id_carburant
       LIMIT 1`,
      [idExploitation, ...clauses],
    );
    return rows[0] ?? null;
  }

  private async calculateEquipmentFuel(
    executor: QueryExecutor,
    operation: Record<string, any>,
    line: Record<string, any>,
    consumesFuel: boolean,
    fuelType: unknown,
    durationHours: number | null,
    consumptionLH: number | null,
  ) {
    if (!consumesFuel) {
      return {
        quantite_carburant_mode: null,
        quantite_carburant_l: null,
        consommation_l_h_utilisee: null,
        origine_carburant: null,
        categorie_origine_hors_stock: null,
        mode_valorisation_hors_stock: null,
        prix_litre_hors_stock_mad: null,
        cout_total_carburant_hors_stock_mad: null,
        id_article_stock_carburant: null,
        prix_pondere_stock_snapshot_mad_l: null,
        cout_carburant_mad: 0,
        niveau_precision_cout: "hors_carburant",
      };
    }

    const mode = this.normalizeFuelMode(line.quantite_carburant_mode);
    if (mode === "non_integree") {
      return {
        quantite_carburant_mode: "non_integree",
        quantite_carburant_l: null,
        consommation_l_h_utilisee: null,
        origine_carburant: null,
        categorie_origine_hors_stock: null,
        mode_valorisation_hors_stock: null,
        prix_litre_hors_stock_mad: null,
        cout_total_carburant_hors_stock_mad: null,
        id_article_stock_carburant: null,
        prix_pondere_stock_snapshot_mad_l: null,
        cout_carburant_mad: 0,
        niveau_precision_cout: "hors_carburant",
      };
    }

    let quantity =
      mode === "reelle" ? this.numberOrNull(line.quantite_carburant_l) : null;
    let usedConsumption: number | null = null;
    if (mode === "estimee") {
      const consumption = this.numberOrNull(consumptionLH);
      if (!durationHours || !consumption || consumption <= 0) {
        throw new BadRequestException(
          "Impossible d'estimer le carburant sans durée d'utilisation et consommation moyenne.",
        );
      }
      usedConsumption = consumption;
      quantity = Number((durationHours * consumption).toFixed(3));
    }
    if (!quantity || quantity <= 0) {
      throw new BadRequestException(
        "La quantité de carburant utilisée doit être supérieure à 0.",
      );
    }

    const origin = this.normalizeFuelOrigin(line.origine_carburant);
    if (origin !== "stock") {
      throw new BadRequestException(
        "Le carburant utilisé dans une opération doit provenir du stock de l'exploitation. Enregistrez d'abord ce carburant dans le stock.",
      );
    }
    if (origin === "stock") {
      const stock = await this.findFuelStock(
        executor,
        Number(operation.id_exploitation),
        fuelType,
        this.numberOrNull(line.id_article_stock_carburant),
      );
      if (!stock) {
        throw new BadRequestException(
          "Aucun stock de carburant correspondant n'est disponible pour cette exploitation.",
        );
      }
      const available = Number(stock.quantite_stock ?? 0);
      if (available < quantity) {
        throw new BadRequestException(
          `Stock de carburant insuffisant. Disponible: ${available} L, demandé: ${quantity} L.`,
        );
      }
      const unitPrice = Number(stock.prix_unitaire ?? 0);
      return {
        quantite_carburant_mode: mode,
        quantite_carburant_l: quantity,
        consommation_l_h_utilisee: usedConsumption,
        origine_carburant: "stock",
        categorie_origine_hors_stock: null,
        mode_valorisation_hors_stock: null,
        prix_litre_hors_stock_mad: null,
        cout_total_carburant_hors_stock_mad: null,
        id_article_stock_carburant: Number(stock.id_carburant),
        prix_pondere_stock_snapshot_mad_l: unitPrice,
        cout_carburant_mad: Number((quantity * unitPrice).toFixed(2)),
        niveau_precision_cout:
          mode === "estimee" ? "estimation_carburant" : "complet",
      };
    }

    const valuation = this.normalizeKeyword(line.mode_valorisation_hors_stock);
    const outOfStockOrigin = this.text(line.categorie_origine_hors_stock);
    if (valuation.includes("cout") || valuation.includes("total")) {
      const total = this.nonNegativeNumber(
        line.cout_total_carburant_hors_stock_mad,
        "Le coût total du carburant hors stock doit être positif ou nul.",
      );
      return {
        quantite_carburant_mode: mode,
        quantite_carburant_l: quantity,
        consommation_l_h_utilisee: usedConsumption,
        origine_carburant: "hors_stock",
        categorie_origine_hors_stock: outOfStockOrigin,
        mode_valorisation_hors_stock: "cout_total",
        prix_litre_hors_stock_mad: null,
        cout_total_carburant_hors_stock_mad: total,
        id_article_stock_carburant: null,
        prix_pondere_stock_snapshot_mad_l: null,
        cout_carburant_mad: total,
        niveau_precision_cout:
          mode === "estimee" ? "estimation_carburant" : "complet",
      };
    }

    const price = this.positiveNumber(
      line.prix_litre_hors_stock_mad,
      "Le prix du carburant hors stock doit être supérieur à 0.",
    );
    return {
      quantite_carburant_mode: mode,
      quantite_carburant_l: quantity,
      consommation_l_h_utilisee: usedConsumption,
      origine_carburant: "hors_stock",
      categorie_origine_hors_stock: outOfStockOrigin,
      mode_valorisation_hors_stock: "prix_litre",
      prix_litre_hors_stock_mad: price,
      cout_total_carburant_hors_stock_mad: null,
      id_article_stock_carburant: null,
      prix_pondere_stock_snapshot_mad_l: null,
      cout_carburant_mad: Number((quantity * price).toFixed(2)),
      niveau_precision_cout:
        mode === "estimee" ? "estimation_carburant" : "complet",
    };
  }

  private equipmentPrecision(current: string, underEstimated: boolean): string {
    return underEstimated ? "sous_estime" : current;
  }

  private async reverseEquipmentFuelMovements(
    executor: QueryExecutor,
    operation: Record<string, any>,
    oldRows: Record<string, any>[],
  ) {
    for (const oldRow of oldRows) {
      const idCarburant = Number(oldRow.id_article_stock_carburant ?? 0);
      const quantity = Number(oldRow.quantite_carburant_l ?? 0);
      if (
        String(oldRow.origine_carburant ?? "") === "stock" &&
        idCarburant &&
        quantity > 0
      ) {
        await recordIntrantStockMovement(
          executor,
          { type_intrant: "carburant", id_carburant: idCarburant },
          {
            stockDelta: quantity,
            typeMouvement: "annulation_sortie_operation",
            dateMouvement: this.text(operation.date_operation),
            unite: "L",
            prixUnitaire: this.numberOrNull(
              oldRow.prix_pondere_stock_snapshot_mad_l,
            ),
            sourceModule: "operations",
            referenceType: "operation_equipement",
            referenceId: Number(oldRow.id_operation_equipement ?? 0) || null,
            note: "Restitution automatique du carburant après modification d'une opération.",
          },
        );
      }
    }
  }

  private async normalizePermanentEquipmentLine(
    executor: QueryExecutor,
    operation: Record<string, any>,
    line: Record<string, any>,
  ) {
    const idEquipment = Number(line.id_equipement_permanent ?? line.id_em ?? 0);
    if (!idEquipment) {
      throw new BadRequestException(
        "Veuillez choisir un équipement permanent.",
      );
    }
    const rows = await executor.query(
      `SELECT em.*, mr.nom AS nom_reference, mr.est_motorise,
              mr.consomme_carburant_directement, mr.type_energie_possible,
              mr.consommation_reference_l_h
       FROM equipement_materiel em
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = em.id_materiel_reference
       WHERE em.id_em = $1
         AND em.id_exploitation = $2
         AND COALESCE(em.actif, TRUE) = TRUE`,
      [idEquipment, Number(operation.id_exploitation)],
    );
    const equipment = rows[0];
    if (!equipment) {
      throw new BadRequestException(
        "L'équipement sélectionné n'appartient pas à l'exploitation de cette opération.",
      );
    }

    const duration = this.positiveNumber(
      line.duree_utilisation_heures,
      "La durée d'utilisation de chaque équipement doit être supérieure à 0.",
    );
    const amortizationHour = Number(equipment.amortissement_horaire_mad_h ?? 0);
    const maintenanceHour = Number(equipment.entretien_horaire_mad_h ?? 0);
    const costWithoutFuel = Number(
      ((amortizationHour + maintenanceHour) * duration).toFixed(2),
    );
    const consumesFuel =
      equipment.consomme_carburant_directement === true ||
      equipment.consomme_carburant_directement === "t";
    const fuel = await this.calculateEquipmentFuel(
      executor,
      operation,
      line,
      consumesFuel,
      equipment.type_carburant ?? equipment.type_energie_possible,
      duration,
      this.numberOrNull(equipment.consommation_moyenne_l_h) ??
        this.numberOrNull(equipment.consommation_reference_l_h),
    );
    const total = Number(
      (costWithoutFuel + Number(fuel.cout_carburant_mad ?? 0)).toFixed(2),
    );
    const area = this.numberOrNull(operation.surface_concernee);
    const underEstimated =
      Number(equipment.cout_annuel_entretien_mad ?? 0) === 0 ||
      (Number(equipment.amortissement_annuel_mad ?? 0) === 0 &&
        Number(equipment.prix_achat_mad ?? 0) > 0);

    return {
      type_usage: "permanent",
      id_em: idEquipment,
      id_equipement_permanent: idEquipment,
      id_materiel_reference: equipment.id_materiel_reference
        ? Number(equipment.id_materiel_reference)
        : null,
      nom_materiel_snapshot:
        this.text(equipment.nom_interne) ??
        this.text(equipment.nom_reference) ??
        "Équipement permanent",
      duree_utilisation_heures: duration,
      amortissement_horaire_snapshot: amortizationHour,
      entretien_horaire_snapshot: maintenanceHour,
      cout_hors_carburant: costWithoutFuel,
      mode_facturation: null,
      tarif_unitaire_mad: null,
      quantite_facturee: null,
      cout_location_mad: null,
      operateur_inclus: null,
      carburant_inclus_location: null,
      ...fuel,
      cout_total_equipement_mad: total,
      cout_equipement_par_ha_mad:
        area && area > 0 ? Number((total / area).toFixed(2)) : null,
      niveau_precision_cout: this.equipmentPrecision(
        fuel.niveau_precision_cout,
        underEstimated,
      ),
    };
  }

  private async normalizeRentedEquipmentLine(
    executor: QueryExecutor,
    operation: Record<string, any>,
    line: Record<string, any>,
  ) {
    const idReference = Number(line.id_materiel_reference ?? 0);
    if (!idReference) {
      throw new BadRequestException(
        "Veuillez choisir le type de matériel loué.",
      );
    }
    const refs = await executor.query(
      "SELECT * FROM materiel_reference WHERE id_materiel_reference = $1",
      [idReference],
    );
    const reference = refs[0];
    if (!reference) {
      throw new BadRequestException("Type de matériel loué introuvable.");
    }

    const billingMode = this.normalizeBillingMode(line.mode_facturation);
    const tariff = this.positiveNumber(
      line.tarif_unitaire_mad,
      "Le tarif du matériel loué doit être supérieur à 0.",
    );
    let billedQuantity = this.numberOrNull(line.quantite_facturee);
    if (billingMode === "forfait") {
      billedQuantity = 1;
    } else if (
      billingMode === "hectare" &&
      (!billedQuantity || billedQuantity <= 0)
    ) {
      billedQuantity = this.positiveNumber(
        operation.surface_concernee,
        "La surface facturée est obligatoire pour une location à l'hectare.",
      );
    } else if (!billedQuantity || billedQuantity <= 0) {
      throw new BadRequestException(
        "La quantité facturée du matériel loué doit être supérieure à 0.",
      );
    }
    const locationCost = Number((tariff * billedQuantity).toFixed(2));
    const duration =
      this.numberOrNull(line.duree_utilisation_heures) ??
      (billingMode === "heure" ? billedQuantity : null);
    const fuelIncluded = this.booleanValue(
      line.carburant_inclus_location,
      false,
    );
    const operatorIncluded = this.booleanValue(line.operateur_inclus, true);
    let operatorTariff: number | null = null;
    let operatorBillingMode: string | null = null;
    let operatorDays: number | null = null;
    let operatorQuantity = 0;
    let operatorCost = 0;
    if (!operatorIncluded) {
      operatorTariff = this.positiveNumber(
        line.tarif_chauffeur_mad,
        "Le tarif de l'opérateur non inclus doit être supérieur à 0.",
      );
      operatorBillingMode = this.normalizeBillingMode(
        line.mode_remuneration_chauffeur ?? "heure",
      );
      if (operatorBillingMode === "heure") {
        operatorQuantity = this.positiveNumber(
          duration,
          "La durée réelle est obligatoire pour calculer le coût de l'opérateur.",
        );
      } else if (operatorBillingMode === "jour") {
        operatorDays = this.positiveNumber(
          line.nombre_jours_chauffeur,
          "Le nombre de jours de l'opérateur est obligatoire.",
        );
        operatorQuantity = operatorDays;
      } else if (operatorBillingMode === "hectare") {
        operatorQuantity = this.positiveNumber(
          operation.surface_concernee,
          "La surface concernée est obligatoire pour calculer le coût de l'opérateur à l'hectare.",
        );
      } else {
        operatorBillingMode = "forfait";
        operatorQuantity = 1;
      }
      operatorCost = Number((operatorTariff * operatorQuantity).toFixed(2));
    }
    const consumesFuel =
      !fuelIncluded &&
      (reference.consomme_carburant_directement === true ||
        reference.consomme_carburant_directement === "t");
    const fuel = await this.calculateEquipmentFuel(
      executor,
      operation,
      line,
      consumesFuel,
      reference.type_energie_possible,
      duration,
      this.numberOrNull(reference.consommation_reference_l_h),
    );
    const total = Number(
      (locationCost + Number(fuel.cout_carburant_mad ?? 0)).toFixed(2),
    );
    const area = this.numberOrNull(operation.surface_concernee);

    return {
      type_usage: "loue",
      id_em: null,
      id_equipement_permanent: null,
      id_materiel_reference: idReference,
      nom_materiel_snapshot:
        this.text(line.nom_materiel_snapshot) ??
        this.text(line.nom_precision) ??
        reference.nom,
      duree_utilisation_heures: duration,
      amortissement_horaire_snapshot: null,
      entretien_horaire_snapshot: null,
      cout_hors_carburant: null,
      fournisseur_snapshot:
        this.text(line.fournisseur_snapshot)?.slice(0, 150) ?? null,
      mode_facturation: billingMode,
      tarif_unitaire_mad: tariff,
      quantite_facturee: billedQuantity,
      cout_location_mad: locationCost,
      operateur_inclus: operatorIncluded,
      tarif_chauffeur_mad: operatorTariff,
      mode_remuneration_chauffeur: operatorBillingMode,
      nombre_jours_chauffeur: operatorDays,
      cout_chauffeur_mad: operatorCost,
      carburant_inclus_location: fuelIncluded,
      ...fuel,
      cout_total_equipement_mad: total,
      cout_equipement_par_ha_mad:
        area && area > 0 ? Number((total / area).toFixed(2)) : null,
      niveau_precision_cout: fuel.niveau_precision_cout,
    };
  }

  private async normalizeEquipmentLine(
    executor: QueryExecutor,
    operation: Record<string, any>,
    line: Record<string, any>,
  ) {
    const usage = this.normalizeEquipmentUsage(line.type_usage);
    return usage === "loue"
      ? this.normalizeRentedEquipmentLine(executor, operation, line)
      : this.normalizePermanentEquipmentLine(executor, operation, line);
  }

  private async syncEquipementLines(
    executor: QueryExecutor,
    idOperation: number,
    lines: Record<string, any>[],
  ) {
    const operation = await this.findOperationContext(executor, idOperation);
    const oldRows = await executor.query(
      "SELECT * FROM operation_equipement WHERE id_operation = $1",
      [idOperation],
    );
    await this.reverseEquipmentFuelMovements(executor, operation, oldRows);
    await executor.query(
      "DELETE FROM operation_equipement WHERE id_operation = $1",
      [idOperation],
    );
    await executor.query(
      `DELETE FROM operation_main_oeuvre
       WHERE id_operation = $1
         AND remarque LIKE '%Genere automatiquement depuis la location avec chauffeur non inclus.%'`,
      [idOperation],
    );

    const columns = [
      "id_operation",
      "id_em",
      "type_usage",
      "id_equipement_permanent",
      "id_materiel_reference",
      "nom_materiel_snapshot",
      "duree_utilisation_heures",
      "amortissement_horaire_snapshot",
      "entretien_horaire_snapshot",
      "cout_hors_carburant",
      "fournisseur_snapshot",
      "mode_facturation",
      "tarif_unitaire_mad",
      "quantite_facturee",
      "cout_location_mad",
      "operateur_inclus",
      "tarif_chauffeur_mad",
      "mode_remuneration_chauffeur",
      "nombre_jours_chauffeur",
      "cout_chauffeur_mad",
      "carburant_inclus_location",
      "quantite_carburant_mode",
      "quantite_carburant_l",
      "consommation_l_h_utilisee",
      "origine_carburant",
      "categorie_origine_hors_stock",
      "mode_valorisation_hors_stock",
      "prix_litre_hors_stock_mad",
      "cout_total_carburant_hors_stock_mad",
      "id_article_stock_carburant",
      "prix_pondere_stock_snapshot_mad_l",
      "cout_carburant_mad",
      "cout_total_equipement_mad",
      "cout_equipement_par_ha_mad",
      "niveau_precision_cout",
    ];

    for (const rawLine of lines) {
      const line = await this.normalizeEquipmentLine(
        executor,
        operation,
        rawLine,
      );
      const values = columns.map((column) =>
        column === "id_operation"
          ? idOperation
          : ((line as any)[column] ?? null),
      );
      const inserted = rowsFromQueryResult(
        await executor.query(
          `INSERT INTO operation_equipement (${columns.join(", ")})
           VALUES (${columns.map((_, index) => `$${index + 1}`).join(", ")})
           RETURNING *`,
          values,
        ),
      )[0];
      if (
        String(inserted.origine_carburant ?? "") === "stock" &&
        inserted.id_article_stock_carburant &&
        Number(inserted.quantite_carburant_l ?? 0) > 0
      ) {
        await recordIntrantStockMovement(
          executor,
          {
            type_intrant: "carburant",
            id_carburant: Number(inserted.id_article_stock_carburant),
          },
          {
            stockDelta: -Number(inserted.quantite_carburant_l),
            typeMouvement: "sortie_operation",
            dateMouvement: this.text(operation.date_operation),
            unite: "L",
            prixUnitaire: this.numberOrNull(
              inserted.prix_pondere_stock_snapshot_mad_l,
            ),
            sourceModule: "operations",
            referenceType: "operation_equipement",
            referenceId: Number(inserted.id_operation_equipement),
            note: "Utilisation automatique de carburant par équipement dans une opération agricole.",
          },
        );
      }
      if (
        !inserted.operateur_inclus &&
        Number(inserted.cout_chauffeur_mad ?? 0) > 0
      ) {
        await executor.query(
          `INSERT INTO operation_main_oeuvre (
             id_operation, type_intervenant_snapshot, nom_snapshot,
             tache, mode_remuneration, tarif_snapshot,
             duree_heures_imputee, nombre_jours_imputes, cout_total, remarque
           )
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)`,
          [
            idOperation,
            "occasionnelle_globale",
            "Chauffeur / Opérateur",
            `Conduite ${inserted.nom_materiel_snapshot ?? "materiel"}`,
            inserted.mode_remuneration_chauffeur ?? "horaire",
            inserted.tarif_chauffeur_mad ?? 0,
            inserted.mode_remuneration_chauffeur === "heure"
              ? (inserted.duree_utilisation_heures ?? null)
              : null,
            inserted.mode_remuneration_chauffeur === "jour"
              ? (inserted.nombre_jours_chauffeur ?? null)
              : null,
            Number(inserted.cout_chauffeur_mad),
            "Genere automatiquement depuis la location avec chauffeur non inclus.",
          ],
        );
      }
    }
  }

  private async syncIntrants(
    executor: QueryExecutor,
    idOperation: number,
    intrants: Record<string, any>[],
  ) {
    const operation = await this.findOperationContext(executor, idOperation);
    const idExploitation = await this.findOperationExploitation(
      executor,
      idOperation,
    );
    const oldRows = await executor.query(
      "SELECT * FROM operation_intrant WHERE id_operation = $1",
      [idOperation],
    );
    for (const oldRow of oldRows) {
      await this.applyStockMovement(
        executor,
        oldRow,
        Number(oldRow.quantite_utilisee ?? 0),
      );
    }
    await executor.query(
      "DELETE FROM operation_intrant WHERE id_operation = $1",
      [idOperation],
    );

    for (const intrant of intrants) {
      await this.assertAvailable(executor, intrant, idExploitation);
      const stock = await this.getIntrantStock(executor, intrant);
      const unit = this.text(stock?.unite) ?? "unite";
      const unitPrice = this.nonNegativeNumber(
        stock?.prix_unitaire,
        "Le prix unitaire pondéré de l'intrant doit être positif ou nul.",
      );
      const quantity = Number(intrant.quantite_utilisee ?? 0);
      const area = this.positiveNumber(
        operation.surface_concernee,
        "La surface concernée est obligatoire pour calculer la dose par hectare.",
      );
      const cost = Number((quantity * unitPrice).toFixed(2));
      const dose = Number((quantity / area).toFixed(3));
      const result = rowsFromQueryResult(
        await executor.query(
          `INSERT INTO operation_intrant (
             id_operation,
             type_intrant,
             id_semence,
             id_fertilisant,
             id_produit_phyto,
             id_carburant,
             id_article_autre,
             quantite_utilisee,
             nom_intrant_snapshot,
             unite,
             prix_unitaire_pondere_snapshot,
             cout_total,
             dose_par_ha_calculee,
             unite_dose
           )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
         RETURNING *`,
          [
            idOperation,
            intrant.type_intrant,
            intrant.id_semence,
            intrant.id_fertilisant,
            intrant.id_produit_phyto,
            intrant.id_carburant,
            intrant.id_article_autre,
            quantity,
            this.text(stock?.nom_intrant) ?? "Intrant",
            unit,
            unitPrice,
            cost,
            dose,
            `${unit}/ha`,
          ],
        ),
      );
      await this.applyStockMovement(
        executor,
        result[0],
        -Number(result[0].quantite_utilisee ?? 0),
      );
    }
  }

  private async findOperationExploitation(
    executor: QueryExecutor,
    idOperation: number,
  ) {
    const rows = await executor.query(
      `SELECT p.id_exploitation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE oa.id_operation = $1`,
      [idOperation],
    );
    const idExploitation = Number(rows[0]?.id_exploitation ?? 0);
    if (!idExploitation) {
      throw new BadRequestException(
        "Impossible de trouver l'exploitation de cette opération.",
      );
    }
    return idExploitation;
  }

  /** Campagne d'une operation enregistree. */
  private async findCampaign(operation: Record<string, any>) {
    if (operation.id_parcelle_culture) {
      return Number(operation.id_parcelle_culture);
    }
    const idPlan = operation.id_plan;
    if (!idPlan) {
      return null;
    }
    const rows = await this.dataSource.query(
      "SELECT id_parcelle_culture FROM plan_operatoire WHERE id_plan = $1",
      [idPlan],
    );
    return rows[0]?.id_parcelle_culture
      ? Number(rows[0].id_parcelle_culture)
      : null;
  }

  async create(dto: CreateOperationDto) {
    await this.ensureOperationSchema();
    await prepareIntrantStock(this.dataSource);
    const data = this.preparePayload(dto as Record<string, any>);
    const plannedOperationId = this.plannedOperationIdFromPayload(data);
    if (plannedOperationId) {
      data.origine_operation = "issue_planification";
    }
    if (
      (data.id_parcelle == null || data.id_parcelle === 0) &&
      !plannedOperationId
    ) {
      throw new BadRequestException("La parcelle est obligatoire.");
    }
    const hasMainOeuvreLines = data.main_oeuvre_lignes !== undefined;
    const mainOeuvreLines = hasMainOeuvreLines
      ? this.objectArray(data.main_oeuvre_lignes)
      : this.legacyWorkforceLines(this.stringArray(data.main_oeuvre_cins));
    const mainOeuvreCins = this.stringArray(data.main_oeuvre_cins);
    const equipementsIds = this.intArray(data.equipements_ids);
    const hasEquipementLines = data.equipements_lignes !== undefined;
    const equipementLines = hasEquipementLines
      ? this.objectArray(data.equipements_lignes)
      : [];
    const intrants = this.normalizeIntrants(data.intrants);

    const inserted = await this.dataSource.transaction(async (manager) => {
      let plannedCampaign: number | null = null;
      if (plannedOperationId) {
        const planned = await this.findExecutablePlannedOperation(
          manager,
          plannedOperationId,
        );
        plannedCampaign = planned.id_parcelle_culture ?? null;
        this.applyPlanningContextToRealOperation(data, planned);
      }
      data.id_parcelle_culture =
        plannedCampaign ??
        (await campaignAt(manager, data.id_parcelle, data.date_operation));
      if (this.isRealizedOperation(data)) {
        this.validateRealizedOperation(data);
        await this.assertSurfaceWithinParcel(
          manager,
          data.id_parcelle,
          data.surface_concernee,
        );
      }
      const values = this.createColumns.map((column) => data[column] ?? null);
      const placeholders = this.createColumns
        .map((_, index) => `$${index + 1}`)
        .join(", ");
      const result = await manager.query(
        `INSERT INTO operation_agricole (${this.createColumns.join(", ")}, cout_operation)
         VALUES (${placeholders}, 0)
         RETURNING *`,
        values,
      );
      const operation = result[0];
      const idOperation = Number(operation.id_operation);
      await this.syncMainOeuvre(
        manager,
        idOperation,
        hasMainOeuvreLines
          ? mainOeuvreLines
          : this.legacyWorkforceLines(mainOeuvreCins),
      );
      if (hasEquipementLines) {
        await this.syncEquipementLines(manager, idOperation, equipementLines);
      } else {
        await this.syncEquipements(manager, idOperation, equipementsIds);
      }
      await this.syncIntrants(manager, idOperation, intrants);
      if (plannedOperationId) {
        await manager.query(
          `UPDATE operation_planifiee
           SET statut_execution = 'executee',
               id_operation_reelle = $2,
               date_execution_reelle = $3::date,
               ecart_jours_execution = ($3::date - COALESCE(date_planifiee_utilisateur, date_cible_calculee)::date),
               visible_accueil = FALSE,
               updated_at = CURRENT_TIMESTAMP
           WHERE id_operation_planifiee = $1`,
          [plannedOperationId, idOperation, data.date_operation],
        );
      }

      // Recolte = operation agricole reelle + entree automatique en stock de production.
      if (this.isHarvestCategory(data.categorie_operation)) {
        const details = this.detailsObject(data.details_techniques);
        const quantite = Number(details.quantite_recoltee ?? 0);
        const unite = String(details.unite_recolte ?? "").trim() || "kg";
        if (quantite > 0) {
          await this.recolteService.syncFromOperation(
            idOperation,
            {
              quantite_recoltee: quantite,
              unite_recolte: unite,
              mode_recolte: details.mode_recolte,
            },
            manager,
          );
        }
      }

      return operation;
    });

    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      Number(inserted.id_operation),
    );
    return {
      operation: this.formatOperationRow(inserted),
      cout_operation: cout,
    };
  }

  async findAll() {
    await this.ensureOperationSchema();
    const rows = await this.dataSource.query(
      `SELECT oa.*, p.nom_parcelle,
              COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture) AS id_parcelle_culture
       FROM operation_agricole oa
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       ORDER BY oa.id_operation`,
    );
    return this.formatOperationRows(rows);
  }

  async findByParcelle(idParcelle: number, origine?: string) {
    await this.ensureOperationSchema();
    const cleanOrigin = String(origine ?? "").trim();
    const realizedFilter = cleanOrigin === "realisation";
    const originFilter = realizedFilter
      ? "AND COALESCE(oa.origine_operation, 'planification') IN ('realisation', 'saisie_libre', 'issue_planification', 'manuel')"
      : cleanOrigin
        ? "AND COALESCE(oa.origine_operation, 'planification') = $2"
        : "";
    const params =
      cleanOrigin && !realizedFilter ? [idParcelle, cleanOrigin] : [idParcelle];
    const rows = await this.dataSource.query(
      `SELECT oa.*, p.nom_parcelle,
              COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture) AS id_parcelle_culture
       FROM operation_agricole oa
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       WHERE oa.id_parcelle = $1
       ${originFilter}
       ORDER BY oa.date_operation DESC NULLS LAST`,
      params,
    );
    return this.formatOperationRows(rows);
  }

  async findByExploitation(idExploitation: number, origine?: string) {
    await this.ensureOperationSchema();
    const cleanOrigin = String(origine ?? "").trim();
    const realizedFilter = cleanOrigin === "realisation";
    const originFilter = realizedFilter
      ? "AND COALESCE(oa.origine_operation, 'planification') IN ('realisation', 'saisie_libre', 'issue_planification', 'manuel')"
      : cleanOrigin
        ? "AND COALESCE(oa.origine_operation, 'planification') = $2"
        : "";
    const params =
      cleanOrigin && !realizedFilter
        ? [idExploitation, cleanOrigin]
        : [idExploitation];
    const rows = await this.dataSource.query(
      `SELECT oa.*,
              p.nom_parcelle,
              p.id_exploitation,
              COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture) AS id_parcelle_culture,
              COALESCE(labor.nombre_intervenants, 0) AS nombre_intervenants
       FROM operation_agricole oa
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       LEFT JOIN (
         SELECT id_operation, COUNT(*) AS nombre_intervenants
         FROM operation_main_oeuvre
         GROUP BY id_operation
       ) labor ON labor.id_operation = oa.id_operation
       WHERE p.id_exploitation = $1
       ${originFilter}
       ORDER BY oa.date_operation DESC NULLS LAST, oa.id_operation DESC`,
      params,
    );
    return this.formatOperationRows(rows);
  }

  async findByPlan(idPlan: number) {
    await this.ensureOperationSchema();
    const rows = await this.dataSource.query(
      `SELECT oa.*, p.nom_parcelle,
              COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture) AS id_parcelle_culture
       FROM operation_agricole oa
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       WHERE oa.id_plan = $1
       ORDER BY oa.date_operation DESC NULLS LAST`,
      [idPlan],
    );
    return this.formatOperationRows(rows);
  }

  async calculateOperationCost(idOperation: number) {
    return calculateOperationCostWithDataSource(this.dataSource, idOperation);
  }

  private async findMainOeuvreByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT
         omo.*,
         mo.nom_mo,
         mo.type_main_oeuvre,
         mo.poste_ou_role,
         mo.actif
       FROM operation_main_oeuvre omo
       LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
       WHERE omo.id_operation = $1
       ORDER BY omo.id_operation_main_oeuvre`,
      [idOperation],
    );
  }

  private async findIntrantsByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT
         oi.*,
         COALESCE(
           oi.nom_intrant_snapshot,
           se.nom_semence,
           fr.nom_affiche,
           fe.nom_fertilisant,
           pp.nom_produit,
           ca.type_carburant,
           aa.nom_article
         ) AS nom_intrant,
         COALESCE(
           oi.unite,
           se.unite,
           fe.unite,
           pp.unite,
           ca.unite,
           aa.unite,
           'unite'
         ) AS unite_affichee
       FROM operation_intrant oi
       LEFT JOIN semence se ON se.id_semence = oi.id_semence
       LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
       LEFT JOIN fertilisant_reference fr ON fr.id_fertilisant_reference = fe.id_fertilisant_reference
       LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
       LEFT JOIN carburant_stock ca ON ca.id_carburant = oi.id_carburant
       LEFT JOIN autre_article_stock aa ON aa.id_article_autre = oi.id_article_autre
       WHERE oi.id_operation = $1
       ORDER BY oi.id_operation_intrant`,
      [idOperation],
    );
  }

  private async findEquipementsByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT oe.*,
              em.nom_interne,
              em.type_carburant,
              mr.nom AS nom_reference,
              mr.famille,
              mr.consomme_carburant_directement
       FROM operation_equipement oe
       LEFT JOIN equipement_materiel em ON em.id_em = COALESCE(oe.id_equipement_permanent, oe.id_em)
       LEFT JOIN materiel_reference mr ON mr.id_materiel_reference = COALESCE(oe.id_materiel_reference, em.id_materiel_reference)
       WHERE oe.id_operation = $1
       ORDER BY oe.id_operation_equipement`,
      [idOperation],
    );
  }

  async findOne(id: number) {
    await this.ensureOperationSchema();
    const result = await this.dataSource.query(
      `SELECT oa.*, p.nom_parcelle,
              COALESCE(oa.id_parcelle_culture, po.id_parcelle_culture) AS id_parcelle_culture,
              op.nom_operation AS nom_operation_planifiee,
              COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee) AS date_planifiee_source,
              op.ecart_jours_execution
       FROM operation_agricole oa
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       LEFT JOIN operation_planifiee op ON op.id_operation_planifiee = oa.id_operation_planifiee
       WHERE oa.id_operation = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Opération agricole introuvable");
    }
    const operation = this.formatOperationRow(result[0]);
    const mainOeuvre = await this.findMainOeuvreByOperation(id);
    const intrants = await this.findIntrantsByOperation(id);
    const equipements = await this.findEquipementsByOperation(id);
    return {
      ...operation,
      main_oeuvre_lignes: mainOeuvre,
      intrants,
      equipements_lignes: equipements,
    };
  }

  async update(id: number, dto: UpdateOperationDto) {
    await this.ensureOperationSchema();
    await prepareIntrantStock(this.dataSource);
    const currentRows = await this.dataSource.query(
      "SELECT * FROM operation_agricole WHERE id_operation = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Opération agricole introuvable");
    }
    const oldParcelleCulture = await this.findCampaign(currentRows[0]);

    const data = this.preparePayload(dto as Record<string, any>);
    delete data.id_parcelle_culture;
    const candidate = { ...currentRows[0], ...data };
    // Une autre date ou une autre parcelle peut changer de campagne.
    if (
      (data.date_operation !== undefined || data.id_parcelle !== undefined) &&
      !this.plannedOperationIdFromPayload(candidate)
    ) {
      candidate.id_parcelle_culture = await campaignAt(
        this.dataSource,
        candidate.id_parcelle,
        candidate.date_operation,
      );
      data.id_parcelle_culture = candidate.id_parcelle_culture;
    }
    if (this.isRealizedOperation(candidate)) {
      this.validateRealizedOperation(candidate);
      for (const column of this.updateColumns) {
        if (candidate[column] !== currentRows[0][column]) {
          data[column] = candidate[column];
        }
      }
    }
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    const hasMainOeuvrePayload =
      data.main_oeuvre_lignes !== undefined ||
      data.main_oeuvre_cins !== undefined;
    const hasEquipementPayload =
      data.equipements_ids !== undefined ||
      data.equipements_lignes !== undefined;
    const hasIntrantPayload = data.intrants !== undefined;
    if (
      fields.length === 0 &&
      !hasMainOeuvrePayload &&
      !hasEquipementPayload &&
      !hasIntrantPayload
    ) {
      return { message: "Aucun champ à mettre à jour" };
    }

    const updated = await this.dataSource.transaction(async (manager) => {
      let operation = currentRows[0];
      if (fields.length) {
        const assignments = fields
          .map((column, index) => `${column} = $${index + 1}`)
          .join(", ");
        const values = fields.map((column) => data[column] ?? null);
        const result = rowsFromQueryResult(
          await manager.query(
            `UPDATE operation_agricole SET ${assignments} WHERE id_operation = $${fields.length + 1} RETURNING *`,
            [...values, id],
          ),
        );
        operation = result[0];
      }
      if (this.isRealizedOperation(operation)) {
        await this.assertSurfaceWithinParcel(
          manager,
          operation.id_parcelle,
          operation.surface_concernee,
        );
      }

      if (hasMainOeuvrePayload) {
        await this.syncMainOeuvre(
          manager,
          id,
          data.main_oeuvre_lignes !== undefined
            ? this.objectArray(data.main_oeuvre_lignes)
            : this.legacyWorkforceLines(
                this.stringArray(data.main_oeuvre_cins),
              ),
        );
      }
      if (hasEquipementPayload) {
        if (data.equipements_lignes !== undefined) {
          await this.syncEquipementLines(
            manager,
            id,
            this.objectArray(data.equipements_lignes),
          );
        } else {
          await this.syncEquipements(
            manager,
            id,
            this.intArray(data.equipements_ids),
          );
        }
      }
      if (hasIntrantPayload) {
        await this.syncIntrants(
          manager,
          id,
          this.normalizeIntrants(data.intrants),
        );
      }
      if (this.isHarvestCategory(operation.categorie_operation)) {
        const details = this.detailsObject(operation.details_techniques);
        const quantite = Number(details.quantite_recoltee ?? 0);
        const unite = String(details.unite_recolte ?? "").trim() || "kg";
        if (quantite > 0) {
          await this.recolteService.syncFromOperation(
            id,
            {
              quantite_recoltee: quantite,
              unite_recolte: unite,
              mode_recolte: details.mode_recolte,
            },
            manager,
          );
        }
      } else {
        await this.recolteService.removeByOperation(id, manager);
      }
      return operation;
    });

    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      id,
    );
    const newParcelleCulture = await this.findCampaign(updated);
    const changedCampaign =
      oldParcelleCulture !== null && oldParcelleCulture !== newParcelleCulture;
    if (changedCampaign) {
      await flagClosedCampaign(this.dataSource, {
        id_parcelle_culture: oldParcelleCulture,
      });
    }
    const ancienneProduction =
      changedCampaign
        ? await calculateProductionCostWithDataSource(
            this.dataSource,
            oldParcelleCulture,
            true,
          )
        : null;

    return {
      operation: this.formatOperationRow(updated),
      cout_operation: cout,
      ancienne_production_recalculee: ancienneProduction,
    };
  }

  async remove(id: number) {
    await this.ensureOperationSchema();
    await prepareIntrantStock(this.dataSource);
    const currentRows = await this.dataSource.query(
      "SELECT * FROM operation_agricole WHERE id_operation = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Opération agricole introuvable");
    }
    const oldParcelleCulture = await this.findCampaign(currentRows[0]);
    const result = await this.dataSource.transaction(async (manager) => {
      const oldIntrants = await manager.query(
        "SELECT * FROM operation_intrant WHERE id_operation = $1",
        [id],
      );
      for (const intrant of oldIntrants) {
        await this.applyStockMovement(
          manager,
          intrant,
          Number(intrant.quantite_utilisee ?? 0),
        );
      }
      const oldEquipements = await manager.query(
        "SELECT * FROM operation_equipement WHERE id_operation = $1",
        [id],
      );
      await this.reverseEquipmentFuelMovements(
        manager,
        currentRows[0],
        oldEquipements,
      );
      await this.recolteService.removeByOperation(id, manager);
      await manager.query(
        "DELETE FROM operation_main_oeuvre WHERE id_operation = $1",
        [id],
      );
      const linkedPlannedOperationId = this.plannedOperationIdFromPayload(
        currentRows[0],
      );
      if (linkedPlannedOperationId) {
        await manager.query(
          `UPDATE operation_planifiee
           SET statut_execution = 'non_executee',
               id_operation_reelle = NULL,
               date_execution_reelle = NULL,
               ecart_jours_execution = NULL,
               visible_accueil = TRUE,
               updated_at = CURRENT_TIMESTAMP
           WHERE id_operation_planifiee = $1
              OR id_operation_reelle = $2`,
          [linkedPlannedOperationId, id],
        );
      }
      return rowsFromQueryResult(
        await manager.query(
          "DELETE FROM operation_agricole WHERE id_operation = $1 RETURNING *",
          [id],
        ),
      );
    });
    await flagClosedCampaign(this.dataSource, {
      id_parcelle: currentRows[0].id_parcelle,
      id_parcelle_culture: oldParcelleCulture,
    });
    const productionRecalculee = oldParcelleCulture
      ? await calculateProductionCostWithDataSource(
          this.dataSource,
          oldParcelleCulture,
          true,
        )
      : null;
    return {
      operation: this.formatOperationRow(result[0]),
      production_recalculee: productionRecalculee,
    };
  }
}
