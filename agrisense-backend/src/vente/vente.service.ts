import { BadRequestException, Injectable, NotFoundException, Logger } from "@nestjs/common";
import { DataSource } from "typeorm";
import { prepareAtStart } from "../common/utils/once";
import { AnalyseEconomiqueService } from "../analyse-economique/analyse-economique.service";
import {
  calculateEconomicAnalysisForProductionWithDataSource,
  flagClosedCampaign,
} from "../common/costs";
import { CreateVenteDto } from "./dto/create-vente.dto";
import { UpdateVenteDto } from "./dto/update-vente.dto";

@Injectable()
export class VenteService {
  private readonly logger = new Logger(VenteService.name);
  private readonly updateColumns = [
    "id_produit",
    "id_parcelle",
    "id_parcelle_culture",
    "id_lot_recolte",
    "id_recolte",
    "id_client",
    "culture_snapshot",
    "variete_snapshot",
    "produit_vendu_snapshot",
    "date_vente",
    "quantite_vendue",
    "prix_unitaire",
    "unite_quantite",
    "unite_autre_libelle",
    "montant_total_recu_mad",
    "prix_unitaire_calcule_mad",
    "cout_transport",
    "cout_emballage",
    "cout_commission",
    "cout_manutention",
    "autres_charges_vente",
    "total_charges_vente",
    "cout_transport_unitaire_mad",
    "cout_emballage_unitaire_mad",
    "cout_commission_unitaire_mad",
    "cout_manutention_unitaire_mad",
    "autres_charges_vente_unitaire_mad",
    "total_charges_vente_unitaire_mad",
    "cout_production_unitaire_mad",
    "cout_revient_unitaire_mad",
    "cout_total_unitaire_mad",
    "marge_brute_unitaire_mad",
    "marge_nette_unitaire_mad",
    "montant_net_recu_mad",
    "acheteur",
    "canal_vente",
    "canal_vente_autre",
    "remarque",
  ];
  private schemaReady?: Promise<void>;

  constructor(
    private readonly dataSource: DataSource,
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {
    prepareAtStart(this.logger, () => this.ensureSchema());
  }

  private async ensureSchema() {
    this.schemaReady ??= (async () => {
      await this.dataSource.query(
        `ALTER TABLE IF EXISTS vente ALTER COLUMN id_produit DROP NOT NULL`,
      );
      await this.dataSource.query(
        `ALTER TABLE vente
          ADD COLUMN IF NOT EXISTS id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
          ADD COLUMN IF NOT EXISTS id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
          ADD COLUMN IF NOT EXISTS id_lot_recolte INT REFERENCES lot_recolte(id_lot_recolte) ON DELETE SET NULL,
          ADD COLUMN IF NOT EXISTS id_recolte INT REFERENCES recolte(id_recolte) ON DELETE SET NULL,
          ADD COLUMN IF NOT EXISTS culture_snapshot VARCHAR(150),
          ADD COLUMN IF NOT EXISTS variete_snapshot VARCHAR(150),
          ADD COLUMN IF NOT EXISTS produit_vendu_snapshot VARCHAR(150),
          ADD COLUMN IF NOT EXISTS unite_quantite VARCHAR(40),
          ADD COLUMN IF NOT EXISTS unite_autre_libelle VARCHAR(80),
          ADD COLUMN IF NOT EXISTS montant_total_recu_mad NUMERIC(14,2),
          ADD COLUMN IF NOT EXISTS prix_unitaire_calcule_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS acheteur VARCHAR(180),
          ADD COLUMN IF NOT EXISTS canal_vente VARCHAR(80),
          ADD COLUMN IF NOT EXISTS canal_vente_autre VARCHAR(120),
          ADD COLUMN IF NOT EXISTS remarque TEXT,
          ADD COLUMN IF NOT EXISTS cout_transport NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS cout_emballage NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS cout_commission NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS cout_manutention NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS autres_charges_vente NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS total_charges_vente NUMERIC(14,2) DEFAULT 0,
          ADD COLUMN IF NOT EXISTS cout_transport_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_emballage_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_commission_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_manutention_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS autres_charges_vente_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS total_charges_vente_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_production_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_revient_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS cout_total_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS marge_brute_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS marge_nette_unitaire_mad NUMERIC(14,4),
          ADD COLUMN IF NOT EXISTS montant_net_recu_mad NUMERIC(14,2),
          ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_parcelle ON vente(id_parcelle)`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_parcelle_culture ON vente(id_parcelle_culture)`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_lot_recolte ON vente(id_lot_recolte)`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_recolte ON vente(id_recolte)`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_charges ON vente(id_lot_recolte, total_charges_vente)`,
      );
      await this.dataSource.query(
        `CREATE INDEX IF NOT EXISTS idx_vente_couts_unitaires ON vente(id_lot_recolte, cout_revient_unitaire_mad, marge_nette_unitaire_mad)`,
      );
      await this.dataSource.query(
        `UPDATE vente
         SET cout_production_unitaire_mad = COALESCE(
               cout_production_unitaire_mad,
               CASE
                 WHEN cout_total_unitaire_mad IS NOT NULL
                  AND total_charges_vente_unitaire_mad IS NOT NULL
                 THEN ROUND((cout_total_unitaire_mad - total_charges_vente_unitaire_mad)::numeric, 4)
                 ELSE cout_revient_unitaire_mad
               END
             ),
             cout_revient_unitaire_mad = CASE
               WHEN cout_total_unitaire_mad IS NOT NULL THEN cout_total_unitaire_mad
               WHEN cout_revient_unitaire_mad IS NOT NULL
                AND total_charges_vente_unitaire_mad IS NOT NULL
               THEN ROUND((cout_revient_unitaire_mad + total_charges_vente_unitaire_mad)::numeric, 4)
               ELSE cout_revient_unitaire_mad
             END,
             cout_total_unitaire_mad = COALESCE(
               cout_total_unitaire_mad,
               CASE
                 WHEN cout_revient_unitaire_mad IS NOT NULL
                  AND total_charges_vente_unitaire_mad IS NOT NULL
                 THEN ROUND((cout_revient_unitaire_mad + total_charges_vente_unitaire_mad)::numeric, 4)
                 ELSE cout_revient_unitaire_mad
               END
             )
         WHERE cout_production_unitaire_mad IS NULL
            OR (cout_total_unitaire_mad IS NOT NULL
                AND cout_revient_unitaire_mad IS DISTINCT FROM cout_total_unitaire_mad)`,
      );
      await this.dataSource.query(
        `UPDATE vente
         SET marge_brute_unitaire_mad = CASE
               WHEN cout_production_unitaire_mad IS NOT NULL
               THEN ROUND((COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0) - cout_production_unitaire_mad)::numeric, 4)
               ELSE NULL
             END,
             marge_nette_unitaire_mad = CASE
               WHEN cout_revient_unitaire_mad IS NOT NULL
               THEN ROUND((COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0) - cout_revient_unitaire_mad)::numeric, 4)
               ELSE NULL
             END
         WHERE cout_production_unitaire_mad IS NOT NULL
            OR cout_revient_unitaire_mad IS NOT NULL`,
      );
    })();
    return this.schemaReady;
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private cleanText(value: unknown): string | null {
    if (typeof value !== "string") return value == null ? null : String(value);
    const cleaned = value.trim();
    return cleaned.length > 0 ? cleaned : null;
  }

  private asNumber(value: unknown): number | null {
    if (value === null || value === undefined || value === "") return null;
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }

  private positiveNumber(value: unknown, message: string): number {
    const parsed = this.asNumber(value);
    if (parsed === null || parsed <= 0) {
      throw new BadRequestException(message);
    }
    return parsed;
  }

  private nonNegativeNumber(value: unknown, message: string): number {
    const parsed = this.asNumber(value);
    if (parsed === null || parsed < 0) {
      throw new BadRequestException(message);
    }
    return parsed;
  }

  private calculateSaleCharges(data: Record<string, any>): { total: number; net: number } {
    const transport = this.nonNegativeNumber(data.cout_transport === "" ? 0 : (data.cout_transport ?? 0), "Le coût de transport ne peut pas être négatif.");
    const emballage = this.nonNegativeNumber(data.cout_emballage === "" ? 0 : (data.cout_emballage ?? 0), "Le coût d'emballage ne peut pas être négatif.");
    const commission = this.nonNegativeNumber(data.cout_commission === "" ? 0 : (data.cout_commission ?? 0), "Le coût de commission ne peut pas être négatif.");
    const manutention = this.nonNegativeNumber(data.cout_manutention === "" ? 0 : (data.cout_manutention ?? 0), "Le coût de manutention ne peut pas être négatif.");
    const autres = this.nonNegativeNumber(data.autres_charges_vente === "" ? 0 : (data.autres_charges_vente ?? 0), "Les autres charges de vente ne peuvent pas être négatives.");
    const total = Number((transport + emballage + commission + manutention + autres).toFixed(2));
    const montantTotal = this.asNumber(data.montant_total_recu_mad) ?? 0;
    const net = Number((montantTotal - total).toFixed(2));
    return { total, net };
  }

  private unitCost(value: unknown, quantity: number): number | null {
    const amount = this.asNumber(value) ?? 0;
    if (!Number.isFinite(quantity) || quantity <= 0) return null;
    return Number((amount / quantity).toFixed(4));
  }

  private round(value: number, decimals = 2): number {
    return Number(value.toFixed(decimals));
  }

  private dateOnly(value: unknown): string | null {
    if (!value) return null;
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
      const fallbackYear = this.yearFromDate(endText) ?? new Date().getFullYear();
      return [{ annee: fallbackYear, mois: 12 }];
    }
    const from = start <= end ? start : end;
    const to = start <= end ? end : start;
    const cursor = new Date(Date.UTC(from.getUTCFullYear(), from.getUTCMonth(), 1));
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

  private async storedPermanentLaborImputationForCampaign(
    context: {
      idExploitation: number | null;
      idParcelle: number | null;
    },
    months: { annee: number; mois: number }[],
  ): Promise<number | null> {
    if (!context.idExploitation || !context.idParcelle || months.length === 0) {
      return null;
    }

    const valuesSql = months
      .map((_, index) => `($${index * 2 + 3}::int, $${index * 2 + 4}::int)`)
      .join(", ");
    const monthParams = months.flatMap((month) => [month.annee, month.mois]);

    try {
      const rows = await this.dataSource.query(
        `SELECT COUNT(*)::int AS row_count,
                COALESCE(SUM(COALESCE(imp.cout_impute, imp.cout_impute_prevu, 0)), 0) AS total
         FROM imputation_main_oeuvre_permanente imp
         JOIN (VALUES ${valuesSql}) AS month_filter(annee, mois)
           ON month_filter.annee = imp.annee
          AND month_filter.mois = imp.mois
         WHERE imp.id_exploitation = $1
           AND imp.id_parcelle = $2`,
        [context.idExploitation, context.idParcelle, ...monthParams],
      );
      const row = this.firstRow(rows);
      const rowCount = Number(row?.row_count ?? 0);
      if (rowCount <= 0) return null;
      return this.round(this.asNumber(row?.total) ?? 0, 2);
    } catch (_) {
      return null;
    }
  }

  private async permanentLaborImputationForCampaign(context: {
    idExploitation: number | null;
    idParcelle: number | null;
    dateDebut: string | null;
    dateFin: string | null;
  }): Promise<number> {
    if (!context.idExploitation || !context.idParcelle) return 0;
    const months = this.monthWindow(context.dateDebut, context.dateFin);
    const storedImputation = await this.storedPermanentLaborImputationForCampaign(
      context,
      months,
    );
    return storedImputation ?? 0;
  }

  private async productionCostForLot(
    idLotRecolte: number | null,
    executor: { query: (sql: string, params?: any[]) => Promise<any> } = this.dataSource,
  ): Promise<{
    idProduit: number | null;
    coutProductionUnitaire: number | null;
    coutRevientUnitaire: number | null;
    quantiteReference: number;
    coutProductionTotal: number;
    coutOperationsTotal: number;
    coutMainOeuvrePermanenteImputee: number;
  }> {
    if (!idLotRecolte) {
      return {
        idProduit: null,
        coutProductionUnitaire: null,
        coutRevientUnitaire: null,
        quantiteReference: 0,
        coutProductionTotal: 0,
        coutOperationsTotal: 0,
        coutMainOeuvrePermanenteImputee: 0,
      };
    }

    const rows = await executor.query(
      `WITH lot AS (
         SELECT lr.id_lot_recolte,
                lr.quantite_initiale,
                lr.id_parcelle,
                lr.id_exploitation,
                r.id_parcelle_culture,
                r.date_recolte,
                pc.date_debut,
                COALESCE(pc.date_fin, pc.date_cloture::date, r.date_recolte, CURRENT_DATE) AS date_fin_effective
         FROM lot_recolte lr
         JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = r.id_parcelle_culture
         WHERE lr.id_lot_recolte = $1
       ),
       production_ref AS (
         SELECT pr.id_produit,
                pr.quantite_produite,
                pr.cout_production
         FROM production pr
         JOIN lot ON lot.id_parcelle_culture = pr.id_parcelle_culture
         ORDER BY pr.id_produit DESC
         LIMIT 1
       ),
       lots_campagne AS (
         SELECT COALESCE(SUM(COALESCE(lr.quantite_initiale, 0)), 0) AS quantite_recoltee
         FROM lot_recolte lr
         JOIN recolte r ON r.id_recolte = lr.id_recolte
         JOIN lot ON lot.id_parcelle_culture = r.id_parcelle_culture
       ),
       operation_cost AS (
         SELECT COALESCE(SUM(COALESCE(src.cout_operation, 0)), 0) AS cout_operations
         FROM (
           SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
           FROM plan_operatoire po
           LEFT JOIN operation_agricole oa ON oa.id_plan = po.id_plan
           JOIN lot ON lot.id_parcelle_culture = po.id_parcelle_culture
           WHERE oa.id_operation IS NOT NULL
           UNION
           SELECT oa.id_operation, COALESCE(oa.cout_operation, oa.cout_total_operation, 0) AS cout_operation
           FROM operation_agricole oa
           JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
           JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
           JOIN lot ON lot.id_parcelle_culture = pc.id_parcelle_culture
           WHERE oa.id_plan IS NULL
             AND COALESCE(oa.id_parcelle_culture, lot.id_parcelle_culture) = lot.id_parcelle_culture
         ) src
       )
       SELECT
         (SELECT id_produit FROM production_ref) AS id_produit,
         COALESCE(
           NULLIF((SELECT cout_production FROM production_ref), 0),
           (SELECT cout_operations FROM operation_cost),
           0
         ) AS cout_operations_total,
         COALESCE(
           NULLIF((SELECT quantite_produite FROM production_ref), 0),
           NULLIF((SELECT quantite_recoltee FROM lots_campagne), 0),
           NULLIF((SELECT quantite_initiale FROM lot), 0),
           0
         ) AS quantite_reference,
         (SELECT id_exploitation FROM lot) AS id_exploitation,
         (SELECT id_parcelle FROM lot) AS id_parcelle,
         (SELECT date_debut FROM lot) AS date_debut,
         (SELECT date_fin_effective FROM lot) AS date_fin`,
      [idLotRecolte],
    );
    const row = this.firstRow(rows);
    const coutOperationsTotal = this.asNumber(row?.cout_operations_total) ?? 0;
    const coutMainOeuvrePermanenteImputee =
      await this.permanentLaborImputationForCampaign({
        idExploitation: this.asNumber(row?.id_exploitation),
        idParcelle: this.asNumber(row?.id_parcelle),
        dateDebut: this.dateOnly(row?.date_debut),
        dateFin: this.dateOnly(row?.date_fin),
      });
    const coutProductionTotal = this.round(
      coutOperationsTotal + coutMainOeuvrePermanenteImputee,
      2,
    );
    const quantiteReference = this.asNumber(row?.quantite_reference) ?? 0;
    const coutProductionUnitaire =
      coutProductionTotal > 0 && quantiteReference > 0
        ? Number((coutProductionTotal / quantiteReference).toFixed(4))
        : null;
    return {
      idProduit: row?.id_produit ? Number(row.id_produit) : null,
      coutProductionUnitaire,
      coutRevientUnitaire: coutProductionUnitaire,
      quantiteReference,
      coutProductionTotal,
      coutOperationsTotal,
      coutMainOeuvrePermanenteImputee,
    };
  }

  private async buildUnitEconomics(
    data: Record<string, any>,
    quantity: number,
    saleUnitPrice: number,
    idLotRecolte: number | null,
    executor: { query: (sql: string, params?: any[]) => Promise<any> } = this.dataSource,
  ) {
    const totalChargesUnit = this.unitCost(data.total_charges_vente, quantity);
    const production = await this.productionCostForLot(idLotRecolte, executor);
    const coutProductionUnitaire = production.coutProductionUnitaire;
    const coutRevientUnitaire =
      coutProductionUnitaire === null || totalChargesUnit === null
        ? null
        : Number((coutProductionUnitaire + totalChargesUnit).toFixed(4));
    return {
      cout_transport_unitaire_mad: this.unitCost(data.cout_transport, quantity),
      cout_emballage_unitaire_mad: this.unitCost(data.cout_emballage, quantity),
      cout_commission_unitaire_mad: this.unitCost(data.cout_commission, quantity),
      cout_manutention_unitaire_mad: this.unitCost(data.cout_manutention, quantity),
      autres_charges_vente_unitaire_mad: this.unitCost(
        data.autres_charges_vente,
        quantity,
      ),
      total_charges_vente_unitaire_mad: totalChargesUnit,
      cout_production_unitaire_mad: coutProductionUnitaire,
      cout_revient_unitaire_mad: coutRevientUnitaire,
      cout_total_unitaire_mad: coutRevientUnitaire,
      marge_brute_unitaire_mad:
        coutProductionUnitaire === null
          ? null
          : Number((saleUnitPrice - coutProductionUnitaire).toFixed(4)),
      marge_nette_unitaire_mad:
        coutRevientUnitaire === null
          ? null
          : Number((saleUnitPrice - coutRevientUnitaire).toFixed(4)),
    };
  }

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  private saleProjectionSql() {
    return `
      SELECT
        v.*,
        COALESCE(v.id_parcelle, pc.id_parcelle, r.id_parcelle) AS id_parcelle_effective,
        p.id_exploitation,
        p.nom_parcelle,
        COALESCE(v.culture_snapshot, cu.nom_culture, r.culture_snapshot) AS culture_snapshot_effective,
        COALESCE(v.variete_snapshot, cu.variete, r.variete_snapshot) AS variete_snapshot_effective,
        -- Note : la table recolte ne possede pas de colonne produit_vendu_snapshot
        -- (seulement culture_snapshot et variete_snapshot). On retombe donc sur
        -- cu.nom_culture comme libelle de produit vendu si la vente ne porte
        -- pas son propre snapshot.
        COALESCE(v.produit_vendu_snapshot, cu.nom_culture, r.culture_snapshot) AS produit_vendu,
        COALESCE(v.montant_total_recu_mad, COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0)) AS montant_total_effectif,
        COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire) AS prix_unitaire_effectif,
        CASE
          WHEN v.unite_quantite = 'autre' AND COALESCE(v.unite_autre_libelle, '') <> '' THEN v.unite_autre_libelle
          ELSE COALESCE(v.unite_quantite, 'kg')
        END AS unite_effective,
        c.nom_client,
        lr.numero_lot,
        lr.quantite_restante AS lot_quantite_restante,
        lr.statut AS lot_statut,
        v.cout_transport,
        v.cout_emballage,
        v.cout_commission,
        v.cout_manutention,
        v.autres_charges_vente,
        v.total_charges_vente,
        v.montant_net_recu_mad
      FROM vente v
      LEFT JOIN production pr ON pr.id_produit = v.id_produit
      LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture)
      -- recolte doit etre joint AVANT d utiliser r.id_parcelle/r.culture_snapshot
      -- dans le COALESCE du JOIN sur parcelle. L ordre des JOIN est significatif
      -- en PostgreSQL : un alias n est resolu que s il a deja ete declare.
      LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
      LEFT JOIN recolte r ON r.id_recolte = COALESCE(v.id_recolte, lr.id_recolte)
      LEFT JOIN parcelle p ON p.id_parcelle = COALESCE(v.id_parcelle, pc.id_parcelle, r.id_parcelle)
      LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
      LEFT JOIN client c ON c.id_client = v.id_client
    `;
  }

  private async assertClientBelongsToProduction(
    idProduit: number | null,
    idClient: number | null,
  ) {
    if (!idProduit || !idClient) {
      return;
    }

    const rows = await this.dataSource.query(
      `SELECT e.id_exploitant AS production_exploitant, c.id_exploitant AS client_exploitant
       FROM production pr
       JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       JOIN client c ON c.id_client = $2
       WHERE pr.id_produit = $1`,
      [idProduit, idClient],
    );

    if (!rows.length) {
      throw new BadRequestException("Production ou client introuvable.");
    }
    if (
      Number(rows[0].production_exploitant) !==
      Number(rows[0].client_exploitant)
    ) {
      throw new BadRequestException(
        "Le client sélectionné n'appartient pas au même exploitant que la production.",
      );
    }
  }

  private async getParcelSaleContext(idParcelle: number) {
    const rows = await this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.nom_parcelle,
         pc.id_parcelle_culture,
         pc.nom_culture,
         pc.variete
       FROM parcelle p
       LEFT JOIN LATERAL (
         SELECT pc.id_parcelle_culture, cu.nom_culture, cu.variete
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY (pc.date_fin IS NULL) DESC, pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON TRUE
       WHERE p.id_parcelle = $1`,
      [idParcelle],
    );
    const row = this.firstRow(rows);
    if (!row) {
      throw new BadRequestException("Parcelle introuvable.");
    }
    if (!this.cleanText(row.nom_culture)) {
      throw new BadRequestException(
        "Aucune culture active n'est associée à cette parcelle. Il est impossible d'enregistrer une vente sans connaître le produit concerné.",
      );
    }
    return row;
  }

  private productFromCulture(culture: string, variety?: string | null) {
    const normalized = `${culture} ${variety ?? ""}`
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toLowerCase();
    if (normalized.includes("courge")) {
      if (normalized.includes("courgette")) return "Courgette";
      if (normalized.includes("potiron") || normalized.includes("citrouille")) {
        return "Potiron / citrouille";
      }
    }
    return culture;
  }

  async create(dto: CreateVenteDto) {
    await this.ensureSchema();
    const data = this.preparePayload(dto as Record<string, any>);
    if (data.id_lot_recolte !== undefined && data.id_lot_recolte !== null) {
      const created = await this.createLotSale(data);
      await flagClosedCampaign(this.dataSource, created.vente);
      return created;
    }
    if (data.id_parcelle !== undefined && data.id_parcelle !== null) {
      throw new BadRequestException(
        "Une vente doit sortir d'un lot de récolte en stock. Sélectionnez d'abord le lot de récolte produit par la parcelle.",
      );
    }
    throw new BadRequestException(
      "Lot de récolte obligatoire : enregistrez d'abord la récolte dans le stock, puis créez la vente depuis ce lot.",
    );
  }

  private async getLotSaleContext(
    idLotRecolte: number,
    executor: { query: (sql: string, params?: any[]) => Promise<any> } = this.dataSource,
    lockForUpdate = false,
  ) {
    const rows = await executor.query(
      `SELECT
         lr.id_lot_recolte,
         lr.id_recolte,
         lr.numero_lot,
         lr.quantite_restante,
         lr.quantite_initiale,
         lr.unite,
         lr.statut,
         r.id_parcelle,
         r.id_parcelle_culture,
         r.culture_snapshot,
         r.variete_snapshot,
         p.nom_parcelle,
         cu.nom_culture,
         cu.variete
       FROM lot_recolte lr
       JOIN recolte r ON r.id_recolte = lr.id_recolte
       LEFT JOIN parcelle p ON p.id_parcelle = r.id_parcelle
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = r.id_parcelle_culture
       LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
       WHERE lr.id_lot_recolte = $1
       ${lockForUpdate ? "FOR UPDATE OF lr" : ""}`,
      [idLotRecolte],
    );
    const row = this.firstRow(rows);
    if (!row) {
      throw new BadRequestException("Lot de récolte introuvable.");
    }
    return row;
  }

  private async createLotSale(data: Record<string, any>) {
    const idLotRecolte = this.positiveNumber(
      data.id_lot_recolte,
      "Lot de récolte obligatoire pour enregistrer une vente basée sur un lot.",
    );
    const dateVente = this.cleanText(data.date_vente);
    if (!dateVente) {
      throw new BadRequestException("Date de vente obligatoire.");
    }
    const quantiteVendue = this.positiveNumber(
      data.quantite_vendue,
      "La quantité vendue doit être supérieure à 0.",
    );
    if (data.montant_total_recu_mad === undefined || data.montant_total_recu_mad === null || data.montant_total_recu_mad === "") {
      throw new BadRequestException("Le montant total reçu est obligatoire.");
    }
    const montantTotal = this.nonNegativeNumber(
      data.montant_total_recu_mad,
      "Le montant total reçu ne peut pas être négatif.",
    );

    return this.dataSource.transaction(async (manager) => {
      const context = await this.getLotSaleContext(idLotRecolte, manager, true);
      const restante = Number(context.quantite_restante ?? 0);
      if (quantiteVendue > restante) {
        throw new BadRequestException(
          `Stock insuffisant dans le lot ${context.numero_lot}. Disponible : ${restante} ${context.unite ?? "kg"}, demandé : ${quantiteVendue}.`,
        );
      }

      const prixUnitaire = montantTotal / quantiteVendue;
      const lotUnit = this.cleanText(context.unite) ?? "kg";
      const standardUnits = new Set(["kg", "tonne", "caisse", "sac"]);
      const unit = standardUnits.has(lotUnit) ? lotUnit : "autre";
      const other = standardUnits.has(lotUnit) ? null : lotUnit;

      const charges = this.calculateSaleCharges(data);
      const saleDataForEconomics = {
        ...data,
        montant_total_recu_mad: montantTotal,
        cout_transport: this.asNumber(data.cout_transport) ?? 0,
        cout_emballage: this.asNumber(data.cout_emballage) ?? 0,
        cout_commission: this.asNumber(data.cout_commission) ?? 0,
        cout_manutention: this.asNumber(data.cout_manutention) ?? 0,
        autres_charges_vente: this.asNumber(data.autres_charges_vente) ?? 0,
        total_charges_vente: charges.total,
      };
      const unitEconomics = await this.buildUnitEconomics(
        saleDataForEconomics,
        quantiteVendue,
        prixUnitaire,
        idLotRecolte,
        manager,
      );

      // Une vente consomme toujours le stock d'un lot de recolte. La mise a
      // jour du lot et l'insertion de la vente restent dans la meme transaction.
      const nouvelleQuantite = restante - quantiteVendue;
      const nouveauStatut = nouvelleQuantite <= 0
        ? "epuise"
        : nouvelleQuantite < Number(context.quantite_initiale)
          ? "partiellement_vendu"
          : "disponible";

      await manager.query(
        `UPDATE lot_recolte
         SET quantite_restante = $1,
             statut = $2,
             updated_at = CURRENT_TIMESTAMP
         WHERE id_lot_recolte = $3`,
        [nouvelleQuantite, nouveauStatut, idLotRecolte],
      );

      const result = await manager.query(
        `INSERT INTO vente (
           id_produit,
           id_client,
           id_parcelle,
           id_parcelle_culture,
           id_lot_recolte,
           id_recolte,
           culture_snapshot,
           variete_snapshot,
           produit_vendu_snapshot,
           date_vente,
           quantite_vendue,
           unite_quantite,
           unite_autre_libelle,
           montant_total_recu_mad,
           prix_unitaire_calcule_mad,
           prix_unitaire,
           cout_transport,
           cout_emballage,
           cout_commission,
           cout_manutention,
           autres_charges_vente,
           total_charges_vente,
           cout_transport_unitaire_mad,
           cout_emballage_unitaire_mad,
           cout_commission_unitaire_mad,
           cout_manutention_unitaire_mad,
           autres_charges_vente_unitaire_mad,
           total_charges_vente_unitaire_mad,
           cout_production_unitaire_mad,
           cout_revient_unitaire_mad,
           cout_total_unitaire_mad,
           marge_brute_unitaire_mad,
           marge_nette_unitaire_mad,
           montant_net_recu_mad,
           acheteur,
           canal_vente,
           canal_vente_autre,
           remarque,
           updated_at
         )
         VALUES (NULL, NULL, $1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22, $23, $24, $25, $26, $27, $28, $29, $30, $31, $32, $33, $34, $35, CURRENT_TIMESTAMP)
         RETURNING *`,
        [
          context.id_parcelle ?? null,
          context.id_parcelle_culture ?? null,
          idLotRecolte,
          context.id_recolte ?? null,
          this.cleanText(context.culture_snapshot) ?? this.cleanText(context.nom_culture),
          this.cleanText(context.variete_snapshot) ?? this.cleanText(context.variete),
          this.productFromCulture(
            this.cleanText(context.culture_snapshot) ?? this.cleanText(context.nom_culture) ?? "Produit",
            this.cleanText(context.variete_snapshot) ?? this.cleanText(context.variete),
          ),
          dateVente,
          quantiteVendue,
          unit,
          other,
          montantTotal,
          prixUnitaire,
          saleDataForEconomics.cout_transport,
          saleDataForEconomics.cout_emballage,
          saleDataForEconomics.cout_commission,
          saleDataForEconomics.cout_manutention,
          saleDataForEconomics.autres_charges_vente,
          charges.total,
          unitEconomics.cout_transport_unitaire_mad,
          unitEconomics.cout_emballage_unitaire_mad,
          unitEconomics.cout_commission_unitaire_mad,
          unitEconomics.cout_manutention_unitaire_mad,
          unitEconomics.autres_charges_vente_unitaire_mad,
          unitEconomics.total_charges_vente_unitaire_mad,
          unitEconomics.cout_production_unitaire_mad,
          unitEconomics.cout_revient_unitaire_mad,
          unitEconomics.cout_total_unitaire_mad,
          unitEconomics.marge_brute_unitaire_mad,
          unitEconomics.marge_nette_unitaire_mad,
          charges.net,
          this.cleanText(data.acheteur),
          this.cleanText(data.canal_vente),
          this.cleanText(data.canal_vente_autre),
          this.cleanText(data.remarque),
        ],
      );
      return { vente: this.firstRow(result) };
    });
  }

  async findAll() {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.saleProjectionSql()}
       ORDER BY v.id_vente`,
    );
  }

  async findByProduction(idProduit: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.saleProjectionSql()}
       WHERE v.id_produit = $1
       ORDER BY v.date_vente DESC NULLS LAST`,
      [idProduit],
    );
  }

  async findByLotRecolte(idLotRecolte: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.saleProjectionSql()}
       WHERE v.id_lot_recolte = $1
       ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC`,
      [idLotRecolte],
    );
  }

  async resumeByLotRecolte(idLotRecolte: number) {
    const ventes = await this.findByLotRecolte(idLotRecolte);
    const totalAmount = ventes.reduce(
      (total: number, vente: any) =>
        total + (this.asNumber(vente.montant_total_effectif) ?? 0),
      0,
    );
    const totalQuantity = ventes.reduce(
      (total: number, vente: any) =>
        total + (this.asNumber(vente.quantite_vendue) ?? 0),
      0,
    );
    return {
      id_lot_recolte: idLotRecolte,
      nombre_ventes: ventes.length,
      montant_total_recu_mad: Number(totalAmount.toFixed(2)),
      quantite_totale_vendue: totalQuantity,
    };
  }

  async findByParcelle(idParcelle: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.saleProjectionSql()}
       WHERE COALESCE(v.id_parcelle, lr.id_parcelle, r.id_parcelle, pc.id_parcelle) = $1
       ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC`,
      [idParcelle],
    );
  }

  async findByExploitation(idExploitation: number) {
    await this.ensureSchema();
    return this.dataSource.query(
      `${this.saleProjectionSql()}
       WHERE p.id_exploitation = $1
       ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC`,
      [idExploitation],
    );
  }

  async resumeByExploitation(idExploitation: number) {
    const ventes = await this.findByExploitation(idExploitation);
    const totalAmount = ventes.reduce(
      (total: number, vente: any) =>
        total + (this.asNumber(vente.montant_total_effectif) ?? 0),
      0,
    );
    const units = new Set(
      ventes
        .map((vente: any) => this.cleanText(vente.unite_effective) ?? "kg")
        .filter(Boolean),
    );
    const singleUnit = units.size === 1 ? Array.from(units)[0] : null;
    const totalQuantity = singleUnit
      ? ventes.reduce(
          (total: number, vente: any) =>
            total + (this.asNumber(vente.quantite_vendue) ?? 0),
          0,
        )
      : null;
    return {
      id_exploitation: idExploitation,
      nombre_ventes: ventes.length,
      montant_total_recu_mad: Number(totalAmount.toFixed(2)),
      quantite_totale_vendue: totalQuantity,
      unite_quantite: singleUnit,
      quantite_totale_calculable: Boolean(singleUnit),
    };
  }

  async resumeByParcelle(idParcelle: number) {
    const ventes = await this.findByParcelle(idParcelle);
    const totalAmount = ventes.reduce(
      (total: number, vente: any) =>
        total + (this.asNumber(vente.montant_total_effectif) ?? 0),
      0,
    );
    const units = new Set(
      ventes
        .map((vente: any) => this.cleanText(vente.unite_effective) ?? "kg")
        .filter(Boolean),
    );
    const singleUnit = units.size === 1 ? Array.from(units)[0] : null;
    const totalQuantity = singleUnit
      ? ventes.reduce(
          (total: number, vente: any) =>
            total + (this.asNumber(vente.quantite_vendue) ?? 0),
          0,
        )
      : null;
    return {
      id_parcelle: idParcelle,
      nombre_ventes: ventes.length,
      montant_total_recu_mad: Number(totalAmount.toFixed(2)),
      quantite_totale_vendue: totalQuantity,
      unite_quantite: singleUnit,
      quantite_totale_calculable: Boolean(singleUnit),
    };
  }

  async chiffreAffairesVente(idVente: number) {
    await this.ensureSchema();
    const rows = await this.dataSource.query(
      `SELECT
         id_vente,
         quantite_vendue,
         COALESCE(prix_unitaire_calcule_mad, prix_unitaire) AS prix_unitaire,
         COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0)) AS chiffre_affaires
       FROM vente
       WHERE id_vente = $1`,
      [idVente],
    );
    if (!rows[0]) {
      throw new NotFoundException("Vente introuvable");
    }
    return rows[0];
  }

  async chiffreAffairesProduction(idProduit: number) {
    await this.ensureSchema();
    const rows = await this.dataSource.query(
      `SELECT $1::int AS id_produit,
         COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) AS chiffre_affaires
       FROM vente v
       WHERE v.id_produit = $1
          OR v.id_lot_recolte IN (
            SELECT lr.id_lot_recolte
            FROM lot_recolte lr
            JOIN recolte r ON r.id_recolte = lr.id_recolte
            JOIN production pr ON pr.id_parcelle_culture = r.id_parcelle_culture
            WHERE pr.id_produit = $1
          )`,
      [idProduit],
    );
    return rows[0] ?? { id_produit: idProduit, chiffre_affaires: 0 };
  }

  async findOne(id: number) {
    await this.ensureSchema();
    const result = await this.dataSource.query(
      `${this.saleProjectionSql()}
       WHERE v.id_vente = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Vente introuvable");
    }
    return result[0];
  }

  private async recalculateLotStatus(idLotRecolte: number) {
    const rows = await this.dataSource.query(
      `SELECT quantite_restante, quantite_initiale FROM lot_recolte WHERE id_lot_recolte = $1`,
      [idLotRecolte],
    );
    if (!rows.length) return;
    const restante = Number(rows[0].quantite_restante ?? 0);
    const initiale = Number(rows[0].quantite_initiale ?? 0);
    const statut = restante <= 0 ? 'epuise' : restante < initiale ? 'partiellement_vendu' : 'disponible';
    await this.dataSource.query(
      `UPDATE lot_recolte SET statut = $1, updated_at = CURRENT_TIMESTAMP WHERE id_lot_recolte = $2`,
      [statut, idLotRecolte],
    );
  }

  async update(id: number, dto: UpdateVenteDto) {
    await this.ensureSchema();
    const currentRows = await this.dataSource.query(
      "SELECT * FROM vente WHERE id_vente = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Vente introuvable");
    }

    const current = currentRows[0];
    const data = this.preparePayload(dto as Record<string, any>);

    // Gestion des ventes basees sur un lot
    const currentLot = current.id_lot_recolte ? Number(current.id_lot_recolte) : null;
    const newLot = data.id_lot_recolte !== undefined
      ? data.id_lot_recolte ? Number(data.id_lot_recolte) : null
      : currentLot;

    if (currentLot || newLot) {
      const oldQuantite = Number(current.quantite_vendue ?? 0);
      const newQuantite = data.quantite_vendue !== undefined
        ? this.positiveNumber(data.quantite_vendue, "La quantité vendue doit être supérieure à 0.")
        : oldQuantite;
      const montant = this.nonNegativeNumber(
        data.montant_total_recu_mad ?? current.montant_total_recu_mad,
        "Le montant total reçu ne peut pas être négatif.",
      );
      data.prix_unitaire_calcule_mad = montant / newQuantite;
      data.prix_unitaire = data.prix_unitaire_calcule_mad;

      const charges = this.calculateSaleCharges({
        ...current,
        ...data,
        montant_total_recu_mad: montant,
      });
      data.total_charges_vente = charges.total;
      data.montant_net_recu_mad = charges.net;

      if (newLot && newLot !== currentLot) {
        // Changement de lot : restaurer l'ancien, consommer le nouveau
        const context = await this.getLotSaleContext(newLot);
        const restante = Number(context.quantite_restante ?? 0);
        if (newQuantite > restante) {
          throw new BadRequestException(
            `Stock insuffisant dans le lot ${context.numero_lot}. Disponible : ${restante} ${context.unite ?? "kg"}, demandé : ${newQuantite}.`,
          );
        }
        if (currentLot) {
          await this.dataSource.query(
            `UPDATE lot_recolte SET quantite_restante = quantite_restante + $1, updated_at = CURRENT_TIMESTAMP WHERE id_lot_recolte = $2`,
            [oldQuantite, currentLot],
          );
          await this.recalculateLotStatus(currentLot);
        }
        await this.dataSource.query(
          `UPDATE lot_recolte SET quantite_restante = quantite_restante - $1, updated_at = CURRENT_TIMESTAMP WHERE id_lot_recolte = $2`,
          [newQuantite, newLot],
        );
        await this.recalculateLotStatus(newLot);
        data.id_recolte = context.id_recolte ?? null;
        data.id_parcelle = context.id_parcelle ?? null;
        data.id_parcelle_culture = context.id_parcelle_culture ?? null;
        data.culture_snapshot = this.cleanText(context.culture_snapshot) ?? this.cleanText(context.nom_culture);
        data.variete_snapshot = this.cleanText(context.variete_snapshot) ?? this.cleanText(context.variete);
        data.produit_vendu_snapshot = this.productFromCulture(
          this.cleanText(context.culture_snapshot) ?? this.cleanText(context.nom_culture) ?? "Produit",
          this.cleanText(context.variete_snapshot) ?? this.cleanText(context.variete),
        );
      } else if (currentLot && newQuantite !== oldQuantite) {
        // Meme lot, quantite modifiee
        const diff = newQuantite - oldQuantite;
        const lotRows = await this.dataSource.query(
          `SELECT quantite_restante FROM lot_recolte WHERE id_lot_recolte = $1`,
          [currentLot],
        );
        const restante = Number(lotRows[0]?.quantite_restante ?? 0);
        if (diff > 0 && diff > restante) {
          throw new BadRequestException(
            `Stock insuffisant dans le lot. Disponible : ${restante}, demandé en plus : ${diff}.`,
          );
        }
        await this.dataSource.query(
          `UPDATE lot_recolte SET quantite_restante = quantite_restante - $1, updated_at = CURRENT_TIMESTAMP WHERE id_lot_recolte = $2`,
          [diff, currentLot],
        );
        await this.recalculateLotStatus(currentLot);
      }
    } else {
      const finalIdParcelle = data.id_parcelle ?? current.id_parcelle;
      if (finalIdParcelle) {
        const quantite = this.positiveNumber(
          data.quantite_vendue ?? current.quantite_vendue,
          "La quantité vendue doit être supérieure à 0.",
        );
        const montant = this.nonNegativeNumber(
          data.montant_total_recu_mad ?? current.montant_total_recu_mad,
          "Le montant total reçu ne peut pas être négatif.",
        );
        data.prix_unitaire_calcule_mad = montant / quantite;
        data.prix_unitaire = data.prix_unitaire_calcule_mad;
        const charges = this.calculateSaleCharges({
          ...current,
          ...data,
          montant_total_recu_mad: montant,
        });
        data.total_charges_vente = charges.total;
        data.montant_net_recu_mad = charges.net;
        if (data.id_parcelle !== undefined) {
          const context = await this.getParcelSaleContext(
            Number(finalIdParcelle),
          );
          data.id_parcelle_culture = context.id_parcelle_culture ?? null;
          data.culture_snapshot = this.cleanText(context.nom_culture);
          data.variete_snapshot = this.cleanText(context.variete);
          data.produit_vendu_snapshot = this.productFromCulture(
            data.culture_snapshot,
            data.variete_snapshot,
          );
        }
      } else {
        const montant = this.nonNegativeNumber(
          data.montant_total_recu_mad ?? current.montant_total_recu_mad,
          "Le montant total reçu ne peut pas être négatif.",
        );
        const charges = this.calculateSaleCharges({
          ...current,
          ...data,
          montant_total_recu_mad: montant,
        });
        data.total_charges_vente = charges.total;
        data.montant_net_recu_mad = charges.net;

        await this.assertClientBelongsToProduction(
          Number(data.id_produit ?? current.id_produit),
          data.id_client !== undefined
            ? data.id_client
              ? Number(data.id_client)
              : null
            : current.id_client
              ? Number(current.id_client)
              : null,
        );
      }
    }

    // S'assurer que les colonnes de charges sont toujours incluses si l'une d'elles est modifiee
    const chargeColumns = ["cout_transport", "cout_emballage", "cout_commission", "cout_manutention", "autres_charges_vente"];
    const hasChargeUpdate = chargeColumns.some((c) => data[c] !== undefined);
    if (hasChargeUpdate) {
      for (const c of chargeColumns) {
        if (data[c] === undefined) data[c] = current[c] ?? 0;
      }
      const updatedCharges = this.calculateSaleCharges({
        ...current,
        ...data,
        montant_total_recu_mad: data.montant_total_recu_mad ?? current.montant_total_recu_mad,
      });
      if (data.total_charges_vente === undefined) data.total_charges_vente = updatedCharges.total;
      if (data.montant_net_recu_mad === undefined) data.montant_net_recu_mad = updatedCharges.net;
    }

    const finalQuantity = this.asNumber(data.quantite_vendue ?? current.quantite_vendue);
    const finalSaleUnitPrice =
      this.asNumber(
        data.prix_unitaire_calcule_mad ??
          data.prix_unitaire ??
          current.prix_unitaire_calcule_mad ??
          current.prix_unitaire,
      ) ?? null;
    const finalLotForUnitCosts =
      data.id_lot_recolte !== undefined
        ? data.id_lot_recolte
          ? Number(data.id_lot_recolte)
          : null
        : current.id_lot_recolte
          ? Number(current.id_lot_recolte)
          : null;
    if (finalQuantity !== null && finalQuantity > 0 && finalSaleUnitPrice !== null) {
      Object.assign(
        data,
        await this.buildUnitEconomics(
          {
            ...current,
            ...data,
            total_charges_vente:
              data.total_charges_vente ?? current.total_charges_vente ?? 0,
          },
          finalQuantity,
          finalSaleUnitPrice,
          finalLotForUnitCosts,
        ),
      );
    }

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
    const result = await this.dataSource.query(
      `UPDATE vente SET ${assignments}, updated_at = CURRENT_TIMESTAMP WHERE id_vente = $${fields.length + 1} RETURNING *`,
      [...values, id],
    );
    const updated = this.firstRow(result);
    await flagClosedCampaign(this.dataSource, current);
    await flagClosedCampaign(this.dataSource, updated);

    const analyses = [];
    const oldProduit = Number(current.id_produit);
    const newProduit = Number(updated.id_produit);
    if (oldProduit && oldProduit !== newProduit) {
      analyses.push(
        await calculateEconomicAnalysisForProductionWithDataSource(
          this.dataSource,
          oldProduit,
          true,
        ),
      );
    }
    if (newProduit) {
      analyses.push(
        await calculateEconomicAnalysisForProductionWithDataSource(
          this.dataSource,
          newProduit,
          true,
        ),
      );
    }

    return { vente: updated, analyses_economiques: analyses };
  }

  async remove(id: number) {
    await this.ensureSchema();
    const currentRows = await this.dataSource.query(
      "SELECT * FROM vente WHERE id_vente = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Vente introuvable");
    }

    const current = currentRows[0];

    // Restaurer le stock du lot si c'est une vente basee sur lot
    if (current.id_lot_recolte) {
      const quantite = Number(current.quantite_vendue ?? 0);
      await this.dataSource.query(
        `UPDATE lot_recolte SET quantite_restante = quantite_restante + $1, updated_at = CURRENT_TIMESTAMP WHERE id_lot_recolte = $2`,
        [quantite, current.id_lot_recolte],
      );
      await this.recalculateLotStatus(Number(current.id_lot_recolte));
    }

    const result = await this.dataSource.query(
      "DELETE FROM vente WHERE id_vente = $1 RETURNING *",
      [id],
    );
    await flagClosedCampaign(this.dataSource, current);
    const idProduit = Number(current.id_produit);
    if (!idProduit) {
      return { vente: this.firstRow(result) };
    }
    const analyse = await calculateEconomicAnalysisForProductionWithDataSource(
      this.dataSource,
      idProduit,
      true,
    );
    return { vente: this.firstRow(result), analyse_economique: analyse };
  }

  async coutRevientUnitaire(idLotRecolte: number) {
    await this.ensureSchema();
    const lotRows = await this.dataSource.query(
      `SELECT lr.id_lot_recolte, lr.id_recolte, lr.quantite_initiale, lr.unite,
              r.id_parcelle_culture, pc.id_parcelle, p.superficie_parcelle
       FROM lot_recolte lr
       JOIN recolte r ON r.id_recolte = lr.id_recolte
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = r.id_parcelle_culture
       LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE lr.id_lot_recolte = $1`,
      [idLotRecolte],
    );
    if (!lotRows.length) {
      throw new NotFoundException("Lot de récolte introuvable");
    }
    const lot = lotRows[0];
    const production = await this.productionCostForLot(idLotRecolte);
    const coutProduction = production.coutProductionTotal;
    const quantiteProduite = production.quantiteReference;
    const coutProductionUnitaire = production.coutProductionUnitaire;

    const venteStats = await this.dataSource.query(
      `SELECT
         COALESCE(AVG(prix_unitaire_calcule_mad), 0) AS prix_vente_moyen,
         COALESCE(SUM(quantite_vendue), 0) AS quantite_vendue_totale,
         COALESCE(SUM(total_charges_vente), 0) AS charges_vente_totales,
         COALESCE(SUM(cout_transport), 0) AS cout_transport_total,
         COALESCE(SUM(cout_emballage), 0) AS cout_emballage_total,
         COALESCE(SUM(cout_commission), 0) AS cout_commission_total,
         COALESCE(SUM(cout_manutention), 0) AS cout_manutention_total,
         COALESCE(SUM(autres_charges_vente), 0) AS autres_charges_total
       FROM vente
       WHERE id_lot_recolte = $1`,
      [idLotRecolte],
    );
    const quantiteVendueTotale = Number(venteStats[0]?.quantite_vendue_totale ?? 0);
    const prixVenteMoyen = Number(venteStats[0]?.prix_vente_moyen ?? 0);
    const chargesVenteUnitaireMoyenne = quantiteVendueTotale > 0
      ? Number((Number(venteStats[0]?.charges_vente_totales ?? 0) / quantiteVendueTotale).toFixed(4))
      : 0;
    const unitFromTotal = (value: unknown) =>
      quantiteVendueTotale > 0
        ? Number((Number(value ?? 0) / quantiteVendueTotale).toFixed(4))
        : 0;

    const coutRevientUnitaire =
      coutProductionUnitaire === null
        ? null
        : Number(
            (coutProductionUnitaire + chargesVenteUnitaireMoyenne).toFixed(4),
          );
    const margeNetteUnitaireSuggestion = (coutRevientUnitaire !== null && prixVenteMoyen > 0)
      ? Number((prixVenteMoyen - coutRevientUnitaire).toFixed(4))
      : null;

    return {
      id_lot_recolte: idLotRecolte,
      id_produit: production.idProduit,
      cout_production_unitaire: coutProductionUnitaire,
      cout_revient_unitaire: coutRevientUnitaire,
      quantite_produite: quantiteProduite,
      cout_production_total: coutProduction,
      cout_operations_total: production.coutOperationsTotal,
      cout_main_oeuvre_permanente_imputee:
        production.coutMainOeuvrePermanenteImputee,
      unite_production: lot.unite,
      prix_vente_moyen: prixVenteMoyen > 0 ? prixVenteMoyen : null,
      cout_transport_unitaire_moyen: unitFromTotal(venteStats[0]?.cout_transport_total),
      cout_emballage_unitaire_moyen: unitFromTotal(venteStats[0]?.cout_emballage_total),
      cout_commission_unitaire_moyen: unitFromTotal(venteStats[0]?.cout_commission_total),
      cout_manutention_unitaire_moyen: unitFromTotal(venteStats[0]?.cout_manutention_total),
      autres_charges_unitaire_moyen: unitFromTotal(venteStats[0]?.autres_charges_total),
      charges_vente_unitaire_moyenne: chargesVenteUnitaireMoyenne,
      marge_nette_unitaire_suggestion: margeNetteUnitaireSuggestion,
      superficie_parcelle_ha: lot.superficie_parcelle ? Number(lot.superficie_parcelle) : null,
    };
  }
}
