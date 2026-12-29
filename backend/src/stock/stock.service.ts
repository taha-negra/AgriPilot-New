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
  backfillOperationStockMovements,
  configForIntrant,
  IntrantCategory,
  intrantIdColumns,
  lockExploitationStock,
  normalizeIntrantCategory,
  prepareIntrantStock,
  QueryExecutor,
  recordIntrantStockMovement,
} from "../common/intrant-stock";
import { CreateIntrantPurchaseDto } from "./dto/create-intrant-purchase.dto";
import { CreateStockDto } from "./dto/create-stock.dto";
import { UpdateStockDto } from "./dto/update-stock.dto";
import { returnedRows } from "../common/utils/returned-rows";

type FertilizerReferenceSeed = {
  group: string;
  order: number;
  name: string;
  n?: number;
  p2o5?: number;
  k2o?: number;
  s?: number;
  so3?: number;
  b2o3?: number;
  zn?: number;
  composition?: string | null;
  aliases?: string[];
};

const fertilizerReferenceSeeds: FertilizerReferenceSeed[] = [
  {
    group: "Engrais azotes (N)",
    order: 1,
    name: "Ammonitrate 33,5%",
    n: 33.5,
    composition: "N 33,5 %",
    aliases: ["Nitrate d'ammonium", "AN 33,5", "Ammonitrate 33,5 %"],
  },
  {
    group: "Engrais azotes (N)",
    order: 2,
    name: "Ammonitrate 27%",
    n: 27,
    composition: "N 27 %",
    aliases: ["AN 27", "Ammonitrate 27 %"],
  },
  {
    group: "Engrais azotes (N)",
    order: 3,
    name: "Uree 46%",
    n: 46,
    composition: "N 46 %",
    aliases: ["Uree 46 %", "Urée 46%", "46-0-0"],
  },
  {
    group: "Engrais azotes (N)",
    order: 4,
    name: "Sulfate d'ammoniaque 21%",
    n: 21,
    s: 24,
    composition: "N 21 % - S 24 % (indicatif)",
    aliases: ["Sulfate d'ammonium", "SA 21"],
  },
  {
    group: "Engrais azotes (N)",
    order: 5,
    name: "Nitrate de calcium",
    n: 15.5,
    composition: "N 15,5 % - calcium (indicatif)",
    aliases: ["Calcium nitrate", "Nitrate de calcium fertigation"],
  },
  {
    group: "Engrais azotes (N)",
    order: 6,
    name: "Cyanamide calcique",
    n: 19.8,
    composition: "N 19,8 % (indicatif)",
  },
  {
    group: "Engrais azotes (N)",
    order: 7,
    name: "Ammoniac anhydre",
    n: 82,
    composition: "N 82 % (indicatif)",
  },
  {
    group: "Engrais azotes (N)",
    order: 8,
    name: "Thiosulfate d'ammonium",
    n: 12,
    s: 26,
    composition: "N 12 % - S 26 % (liquide, indicatif)",
    aliases: ["ATS"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 20,
    name: "Superphosphate simple (SSP) 18%",
    p2o5: 18,
    composition: "P2O5 18 %",
    aliases: ["SSP 18"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 21,
    name: "Superphosphate triple (TSP) 45-46%",
    p2o5: 46,
    composition: "P2O5 45-46 %",
    aliases: ["TSP", "TSP 0-46-0"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 22,
    name: "Phosphate Monoammonique (MAP) 11-52-0",
    n: 11,
    p2o5: 52,
    composition: "N 11 % - P2O5 52 %",
    aliases: ["MAP", "MAP 11-52"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 23,
    name: "Phosphate Diammonique (DAP) 18-46-0",
    n: 18,
    p2o5: 46,
    composition: "N 18 % - P2O5 46 %",
    aliases: ["DAP", "DAP 18-46"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 24,
    name: "Ammonium Sulfo-Phosphate (ASP) 19-38-0",
    n: 19,
    p2o5: 38,
    s: 7,
    composition: "N 19 % - P2O5 38 % - S indicatif",
    aliases: ["ASP 19-38-0"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 25,
    name: "Acide phosphorique agricole 54%",
    p2o5: 54,
    composition: "P2O5 54 % (fertigation)",
  },
  {
    group: "Engrais phosphates (P)",
    order: 26,
    name: "MAP soluble 12-61-0",
    n: 12,
    p2o5: 61,
    composition: "N 12 % - P2O5 61 %",
    aliases: ["MAP soluble 12-61"],
  },
  {
    group: "Engrais phosphates (P)",
    order: 27,
    name: "Roche phosphatee",
    p2o5: 30,
    composition: "Roche phosphatee broyee - P2O5 variable",
    aliases: ["Roche phosphatée", "Phosphate naturel"],
  },
  {
    group: "Engrais potassiques (K)",
    order: 40,
    name: "Chlorure de potassium (KCl) 60%",
    k2o: 60,
    composition: "K2O 60 %",
    aliases: ["Muriate de potasse", "KCl", "MOP 60"],
  },
  {
    group: "Engrais potassiques (K)",
    order: 41,
    name: "Sulfate de potassium (SOP) 50%",
    k2o: 50,
    composition: "K2O 50 % - sulfate",
    aliases: ["SOP 50", "Sulfate de potasse"],
  },
  {
    group: "Engrais potassiques (K)",
    order: 42,
    name: "Nitrate de potassium 13-0-46",
    n: 13,
    k2o: 46,
    composition: "N 13 % - K2O 46 %",
    aliases: ["KNO3", "Nitrate de potasse"],
  },
  {
    group: "Engrais potassiques (K)",
    order: 43,
    name: "Patentkali",
    k2o: 30,
    s: 17,
    composition: "Sulfate de potassium et magnesium - K2O 30 % indicatif",
  },
  {
    group: "Engrais potassiques (K)",
    order: 44,
    name: "Thiosulfate de potassium",
    k2o: 25,
    s: 17,
    composition: "Engrais liquide potassique et soufre (indicatif)",
    aliases: ["KTS"],
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 60,
    name: "NPK 15-15-15",
    n: 15,
    p2o5: 15,
    k2o: 15,
    composition: "N 15 % - P2O5 15 % - K2O 15 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 61,
    name: "NPK 14-28-14",
    n: 14,
    p2o5: 28,
    k2o: 14,
    composition: "N 14 % - P2O5 28 % - K2O 14 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 62,
    name: "NPK 15-15-15 + SO3",
    n: 15,
    p2o5: 15,
    k2o: 15,
    so3: 10,
    composition: "NPK 15-15-15 enrichi en SO3",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 63,
    name: "NPK 10-20-20",
    n: 10,
    p2o5: 20,
    k2o: 20,
    composition: "N 10 % - P2O5 20 % - K2O 20 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 64,
    name: "NPK 12-12-17 + 2MgO",
    n: 12,
    p2o5: 12,
    k2o: 17,
    composition: "N 12 % - P2O5 12 % - K2O 17 % - MgO 2 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 65,
    name: "NPK 9-23-30",
    n: 9,
    p2o5: 23,
    k2o: 30,
    composition: "N 9 % - P2O5 23 % - K2O 30 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 66,
    name: "NPK 15-10-20",
    n: 15,
    p2o5: 10,
    k2o: 20,
    composition: "N 15 % - P2O5 10 % - K2O 20 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 67,
    name: "NPK 11-22-16",
    n: 11,
    p2o5: 22,
    k2o: 16,
    composition: "N 11 % - P2O5 22 % - K2O 16 %",
  },
  {
    group: "Engrais composes & melanges (NPK granules)",
    order: 68,
    name: "NP 20-20-0",
    n: 20,
    p2o5: 20,
    composition: "N 20 % - P2O5 20 %",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 80,
    name: "NPK 20-20-20 + OE",
    n: 20,
    p2o5: 20,
    k2o: 20,
    composition: "NPK 20-20-20 avec oligo-elements",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 81,
    name: "NPK 19-19-19 + OE",
    n: 19,
    p2o5: 19,
    k2o: 19,
    composition: "NPK 19-19-19 avec oligo-elements",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 82,
    name: "NPK 14-7-28 + OE",
    n: 14,
    p2o5: 7,
    k2o: 28,
    composition: "N 14 % - P2O5 7 % - K2O 28 % + OE",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 83,
    name: "NPK 13-40-13",
    n: 13,
    p2o5: 40,
    k2o: 13,
    composition: "N 13 % - P2O5 40 % - K2O 13 %",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 84,
    name: "NPK 10-52-10",
    n: 10,
    p2o5: 52,
    k2o: 10,
    composition: "N 10 % - P2O5 52 % - K2O 10 %",
  },
  {
    group: "Engrais solubles et foliaires NPK",
    order: 85,
    name: "NPK 15-5-30 + MgO",
    n: 15,
    p2o5: 5,
    k2o: 30,
    composition: "N 15 % - P2O5 5 % - K2O 30 % + MgO",
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 100,
    name: "Sulfate de magnesium",
    s: 13,
    composition: "Correcteur magnesium et soufre",
    aliases: ["Sel d'Epsom", "Sulfate de magnésium"],
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 101,
    name: "Nitrate de magnesium",
    n: 11,
    composition: "Correcteur magnesium avec azote nitrique",
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 102,
    name: "Chelate de fer (Fe-EDDHA / Fe-EDTA)",
    composition: "Correcteur de chlorose ferrique",
    aliases: ["Chélate de fer", "Fe-EDDHA", "Fe-EDTA"],
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 103,
    name: "Chelate de zinc (Zn-EDTA)",
    zn: 14,
    composition: "Correcteur zinc chelate",
    aliases: ["Chélate de zinc", "Zn-EDTA"],
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 104,
    name: "Chelate de manganese (Mn-EDTA)",
    composition: "Correcteur manganese chelate",
    aliases: ["Chélate de manganèse", "Mn-EDTA"],
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 105,
    name: "Bore ethanolamine / Acide borique",
    b2o3: 17,
    composition: "Correcteur bore - teneur variable selon produit",
    aliases: ["Bore éthanolamine", "Acide borique"],
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 106,
    name: "Molybdate de sodium",
    composition: "Correcteur molybdene",
  },
  {
    group: "Correcteurs de carences & oligo-elements",
    order: 107,
    name: "Phosphite de potassium",
    p2o5: 30,
    k2o: 20,
    composition: "Nutrition phosphite et stimulation des defenses (indicatif)",
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 120,
    name: "Acides humiques et fulviques",
    composition: "Biostimulant issu souvent de leonardite",
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 121,
    name: "Acides amines d'origine vegetale",
    composition: "Biostimulant anti-stress thermique et hydrique",
    aliases: ["Acides aminés d'origine végétale"],
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 122,
    name: "Extraits d'algues",
    composition: "Biostimulant type Ascophyllum nodosum",
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 123,
    name: "Fumier composte granule",
    composition: "Amendement organique granule",
    aliases: ["Fumier composté granulé"],
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 124,
    name: "Guano / Fientes de volailles compostees",
    composition: "Bouchons organiques",
    aliases: ["Fientes de volailles compostées"],
  },
  {
    group: "Amendements organiques & biostimulants",
    order: 125,
    name: "Engrais de fond organo-mineral",
    composition: "Matiere organique + mineraux NPK",
    aliases: ["Engrais de fond organo-minéral"],
  },
  {
    group: "Autre",
    order: 999,
    name: "Autre fertilisant",
    composition: null,
  },
];

@Injectable()
export class StockService implements OnModuleInit {
  private readonly logger = new Logger(StockService.name);
  private readonly createColumns = [
    "id_exploitation",
    "type_stock_intrant",
    "quantite_stock",
    "mouvement_stock",
    "seuil_alerte",
  ];
  private readonly updateColumns = [
    "id_exploitation",
    "type_stock_intrant",
    "quantite_stock",
    "mouvement_stock",
    "seuil_alerte",
  ];

  private architectureReady?: Promise<void>;
  private operationBackfillReady?: Promise<void>;

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureOperationBackfill());
  }

  private ensureArchitecture() {
    this.architectureReady ??= (async () => {
      await prepareIntrantStock(this.dataSource);
      await this.seedFertilizerReferences();
    })().catch((error) => {
      this.architectureReady = undefined;
      throw error;
    });
    return this.architectureReady;
  }

  private ensureOperationBackfill() {
    this.operationBackfillReady ??= (async () => {
      await this.ensureArchitecture();
      await backfillOperationStockMovements(this.dataSource);
    })().catch((error) => {
      this.operationBackfillReady = undefined;
      throw error;
    });
    return this.operationBackfillReady;
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private normalizeDate(value: unknown, label: string) {
    const text = String(value ?? "").trim();
    if (!text) return null;
    const parsed = new Date(text);
    if (Number.isNaN(parsed.getTime())) {
      throw new BadRequestException(`${label} invalide`);
    }
    return parsed.toISOString().slice(0, 10);
  }

  private normalizePositiveNumber(value: unknown, label: string) {
    const numberValue = Number(value);
    if (!Number.isFinite(numberValue) || numberValue <= 0) {
      throw new BadRequestException(`${label} doit être strictement positif`);
    }
    return numberValue;
  }

  private normalizeOptionalPositiveNumber(value: unknown, label: string) {
    if (value === null || value === undefined || value === "") return null;
    return this.normalizePositiveNumber(value, label);
  }

  private cleanText(value: unknown, fallback = "") {
    const text = String(value ?? "").trim();
    return text === "null" ? fallback : text;
  }

  private optionalText(value: unknown) {
    const text = this.cleanText(value);
    return text.length ? text : null;
  }

  private normalizeKey(value: unknown) {
    return String(value ?? "")
      .trim()
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[^a-z0-9]+/g, " ")
      .trim()
      .replace(/\s+/g, "_");
  }

  private async seedFertilizerReferences() {
    const activeReferenceKeys = fertilizerReferenceSeeds.map((item) =>
      this.normalizeKey(item.name),
    );

    for (const item of fertilizerReferenceSeeds) {
      const normalized = this.normalizeKey(item.name);
      await this.dataSource.query(
        `INSERT INTO fertilisant_reference (
           nom_normalise,
           nom_affiche,
           groupe_affichage,
           ordre_affichage,
           n_pct,
           p2o5_pct,
           k2o_pct,
           s_pct,
           so3_pct,
           b2o3_pct,
           zn_pct,
           composition_affichable,
           aliases,
           actif,
           updated_at
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, TRUE, CURRENT_TIMESTAMP)
         ON CONFLICT (nom_normalise) DO UPDATE SET
           nom_affiche = EXCLUDED.nom_affiche,
           groupe_affichage = EXCLUDED.groupe_affichage,
           ordre_affichage = EXCLUDED.ordre_affichage,
           n_pct = EXCLUDED.n_pct,
           p2o5_pct = EXCLUDED.p2o5_pct,
           k2o_pct = EXCLUDED.k2o_pct,
           s_pct = EXCLUDED.s_pct,
           so3_pct = EXCLUDED.so3_pct,
           b2o3_pct = EXCLUDED.b2o3_pct,
           zn_pct = EXCLUDED.zn_pct,
           composition_affichable = EXCLUDED.composition_affichable,
           aliases = EXCLUDED.aliases,
           actif = TRUE,
           updated_at = CURRENT_TIMESTAMP`,
        [
          normalized,
          item.name,
          item.group,
          item.order,
          item.n ?? null,
          item.p2o5 ?? null,
          item.k2o ?? null,
          item.s ?? null,
          item.so3 ?? null,
          item.b2o3 ?? null,
          item.zn ?? null,
          item.composition ?? null,
          item.aliases?.join(", ") ?? null,
        ],
      );
    }

    await this.dataSource.query(
      `UPDATE fertilisant_reference
       SET actif = FALSE,
           updated_at = CURRENT_TIMESTAMP
       WHERE NOT (nom_normalise = ANY($1::text[]))`,
      [activeReferenceKeys],
    );
  }

  private async resolveFertilizerReference(id: unknown) {
    const referenceId = Number(id ?? 0);
    if (!Number.isInteger(referenceId) || referenceId <= 0) return null;
    const rows = await this.dataSource.query(
      `SELECT *
       FROM fertilisant_reference
       WHERE id_fertilisant_reference = $1
         AND actif = TRUE`,
      [referenceId],
    );
    return rows[0] ?? null;
  }

  private normalizeQuantity(
    dto: CreateIntrantPurchaseDto,
    category: IntrantCategory,
  ) {
    const mode = this.cleanText(dto.mode_quantite).toLowerCase();
    if (category === "fertilisant" && mode.includes("sac")) {
      const bagCount = this.normalizePositiveNumber(
        dto.nombre_sacs,
        "Le nombre de sacs",
      );
      const bagWeight = this.normalizePositiveNumber(
        dto.poids_sac_kg,
        "Le poids du sac",
      );
      return Number((bagCount * bagWeight).toFixed(3));
    }
    return this.normalizePositiveNumber(dto.quantite, "La quantite");
  }

  private normalizePurchasePrice(
    dto: CreateIntrantPurchaseDto,
    quantity: number,
  ) {
    const totalPaid = this.normalizeOptionalPositiveNumber(
      dto.prix_total_paye,
      "Le prix total paye",
    );
    if (totalPaid !== null) {
      return {
        totalPaid,
        unitPrice: Number((totalPaid / quantity).toFixed(3)),
      };
    }
    const legacyUnitPrice = this.normalizeOptionalPositiveNumber(
      dto.prix_unitaire,
      "Le prix unitaire",
    );
    if (legacyUnitPrice !== null) {
      return {
        totalPaid: Number((legacyUnitPrice * quantity).toFixed(3)),
        unitPrice: Number(legacyUnitPrice.toFixed(3)),
      };
    }
    throw new BadRequestException("Le prix total payé est obligatoire");
  }

  private defaultUnitForPurchase(
    category: IntrantCategory,
    dto: CreateIntrantPurchaseDto,
  ) {
    const explicit = this.optionalText(dto.unite);
    if (explicit) return explicit;
    if (category === "produit_phyto") {
      const form = this.cleanText(dto.forme_produit).toLowerCase();
      if (form.includes("poudre") || form.includes("granule")) return "kg";
      return "L";
    }
    return configForIntrant(category).defaultUnit;
  }

  private async findExistingIntrant(
    executor: QueryExecutor,
    idExploitation: number,
    category: IntrantCategory,
    name: string,
    dto?: CreateIntrantPurchaseDto,
  ) {
    const config = configForIntrant(category);
    if (category === "fertilisant" && dto?.id_fertilisant_reference) {
      const rows = await executor.query(
        `SELECT i.${config.idColumn} AS id_intrant, i.id_stock
         FROM ${config.table} i
         JOIN stock s ON s.id_stock = i.id_stock
         WHERE s.id_exploitation = $1
           AND i.id_fertilisant_reference = $2
         ORDER BY i.${config.idColumn}
         LIMIT 1`,
        [idExploitation, dto.id_fertilisant_reference],
      );
      if (rows[0]) {
        return rows[0] as { id_intrant: number; id_stock: number };
      }
    }

    const rows = await executor.query(
      `SELECT i.${config.idColumn} AS id_intrant, i.id_stock
       FROM ${config.table} i
       JOIN stock s ON s.id_stock = i.id_stock
       WHERE s.id_exploitation = $1
         AND LOWER(i.${config.nameColumn}) = LOWER($2)
       ORDER BY i.${config.idColumn}
       LIMIT 1`,
      [idExploitation, name],
    );
    return rows[0] as { id_intrant: number; id_stock: number } | undefined;
  }

  private async createIntrantRecord(
    executor: QueryExecutor,
    category: IntrantCategory,
    idStock: number,
    name: string,
    dto: CreateIntrantPurchaseDto,
    unit: string,
    unitPrice: number,
  ) {
    const typeDetail =
      this.optionalText(dto.type_detail) ??
      (category === "semence"
        ? "Semence"
        : configForIntrant(category).displayCategory);

    if (category === "fertilisant") {
      const result = await executor.query(
        `INSERT INTO fertilisant (
           id_stock,
           id_fertilisant_reference,
           nom_fertilisant,
           type_fertilisant,
           prix_unitaire,
           composition,
           marque,
           unite
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         RETURNING id_fertilisant AS id_intrant, id_stock`,
        [
          idStock,
          dto.id_fertilisant_reference ?? null,
          name,
          typeDetail,
          unitPrice,
          this.optionalText(dto.composition),
          this.optionalText(dto.marque),
          unit,
        ],
      );
      return result[0];
    }

    if (category === "produit_phyto") {
      const result = await executor.query(
        `INSERT INTO produit_phytosanitaire (
           id_stock,
           nom_produit,
           type_produit,
           dose_conseillee,
           prix_unitaire,
           matiere_active,
           marque,
           unite,
           forme_produit
         )
         VALUES ($1, $2, $3, NULL, $4, $5, $6, $7, $8)
         RETURNING id_produit_phyto AS id_intrant, id_stock`,
        [
          idStock,
          name,
          typeDetail,
          unitPrice,
          this.optionalText(dto.matiere_active),
          this.optionalText(dto.marque),
          unit,
          this.optionalText(dto.forme_produit),
        ],
      );
      return result[0];
    }

    if (category === "carburant") {
      const result = await executor.query(
        `INSERT INTO carburant_stock (
           id_stock,
           type_carburant,
           prix_unitaire,
           unite,
           marque
         )
         VALUES ($1, $2, $3, $4, $5)
         RETURNING id_carburant AS id_intrant, id_stock`,
        [idStock, name, unitPrice, unit, this.optionalText(dto.marque)],
      );
      return result[0];
    }

    if (category === "autre") {
      const result = await executor.query(
        `INSERT INTO autre_article_stock (
           id_stock,
           nom_article,
           sous_type,
           prix_unitaire,
           unite,
           marque
         )
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING id_article_autre AS id_intrant, id_stock`,
        [
          idStock,
          name,
          this.optionalText(dto.sous_type) ?? typeDetail,
          unitPrice,
          unit,
          this.optionalText(dto.marque),
        ],
      );
      return result[0];
    }

    const result = await executor.query(
      `INSERT INTO semence (
         id_stock,
         nom_semence,
         type_semence,
         prix_unitaire,
         variete,
         culture_associee,
         unite
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id_semence AS id_intrant, id_stock`,
      [
        idStock,
        name,
        this.optionalText(dto.type_materiel_vegetal) ?? typeDetail,
        unitPrice,
        this.optionalText(dto.variete),
        this.optionalText(dto.culture_associee),
        unit,
      ],
    );
    return result[0];
  }

  private async updateIntrantMetadata(
    executor: QueryExecutor,
    category: IntrantCategory,
    idIntrant: number,
    dto: CreateIntrantPurchaseDto,
    unit: string,
  ) {
    const config = configForIntrant(category);
    const fields: Record<string, unknown> = { unite: unit };

    if (this.optionalText(dto.type_detail)) {
      fields[config.typeColumn] = this.optionalText(dto.type_detail);
    }
    if (category === "fertilisant") {
      if (this.optionalText(dto.composition)) {
        fields.composition = this.optionalText(dto.composition);
      }
      if (this.optionalText(dto.marque))
        fields.marque = this.optionalText(dto.marque);
    } else if (category === "produit_phyto") {
      if (this.optionalText(dto.matiere_active)) {
        fields.matiere_active = this.optionalText(dto.matiere_active);
      }
      if (this.optionalText(dto.marque))
        fields.marque = this.optionalText(dto.marque);
      if (this.optionalText(dto.forme_produit)) {
        fields.forme_produit = this.optionalText(dto.forme_produit);
      }
    } else if (category === "carburant") {
      if (this.optionalText(dto.marque))
        fields.marque = this.optionalText(dto.marque);
    } else if (category === "autre") {
      if (this.optionalText(dto.sous_type)) {
        fields[config.typeColumn] = this.optionalText(dto.sous_type);
      }
      if (this.optionalText(dto.marque))
        fields.marque = this.optionalText(dto.marque);
    } else {
      if (this.optionalText(dto.variete))
        fields.variete = this.optionalText(dto.variete);
      if (this.optionalText(dto.culture_associee)) {
        fields.culture_associee = this.optionalText(dto.culture_associee);
      }
    }

    const names = Object.keys(fields);
    const assignments = names.map((name, index) => `${name} = $${index + 1}`);
    await executor.query(
      `UPDATE ${config.table}
       SET ${assignments.join(", ")}
       WHERE ${config.idColumn} = $${names.length + 1}`,
      [...names.map((name) => fields[name]), idIntrant],
    );
  }

  private async updateWeightedUnitPrice(
    executor: QueryExecutor,
    category: IntrantCategory,
    idIntrant: number,
  ) {
    const config = configForIntrant(category);
    const rows = await executor.query(
      `SELECT
         COALESCE(SUM(quantite), 0) AS total_quantite,
         COALESCE(SUM(quantite * COALESCE(prix_unitaire, 0)), 0) AS total_montant
       FROM mouvement_stock_intrant
       WHERE type_intrant = $1
         AND ${config.operationColumn} = $2
         AND type_mouvement = 'entree'`,
      [category, idIntrant],
    );
    const totalQuantity = Number(rows[0]?.total_quantite ?? 0);
    const totalAmount = Number(rows[0]?.total_montant ?? 0);
    if (totalQuantity <= 0) return null;

    const weightedPrice = Number((totalAmount / totalQuantity).toFixed(3));
    await executor.query(
      `UPDATE ${config.table}
       SET ${config.priceColumn} = $1
       WHERE ${config.idColumn} = $2`,
      [weightedPrice, idIntrant],
    );
    return weightedPrice;
  }

  async create(dto: CreateStockDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO stock (id_exploitation, type_stock_intrant, quantite_stock, mouvement_stock, seuil_alerte) VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT s.*, e.nom_exploitation FROM stock s LEFT JOIN exploitation e ON e.id_exploitation = s.id_exploitation ORDER BY s.id_stock`,
    );
  }

  async findByExploitation(idExploitation: number) {
    return this.dataSource.query(
      `SELECT s.*, e.nom_exploitation FROM stock s LEFT JOIN exploitation e ON e.id_exploitation = s.id_exploitation WHERE s.id_exploitation = $1 ORDER BY s.id_stock`,
      [idExploitation],
    );
  }

  async findAlertes() {
    await this.ensureArchitecture();
    return this.dataSource.query(
      `SELECT s.*, e.nom_exploitation
       FROM stock s
       LEFT JOIN exploitation e ON e.id_exploitation = s.id_exploitation
       WHERE COALESCE(s.quantite_stock, 0) <= COALESCE(s.seuil_alerte, 0)
       ORDER BY s.id_stock`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT s.*, e.nom_exploitation FROM stock s LEFT JOIN exploitation e ON e.id_exploitation = s.id_exploitation WHERE s.id_stock = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Stock introuvable");
    }
    return result[0];
  }

  async findFertilizerReferences() {
    await this.ensureArchitecture();
    return this.dataSource.query(
      `SELECT *
       FROM fertilisant_reference
       WHERE actif = TRUE
       ORDER BY groupe_affichage, ordre_affichage, nom_affiche`,
    );
  }

  async findFertilizerReferencesGrouped() {
    const references = await this.findFertilizerReferences();
    const groups = new Map<string, any[]>();
    for (const reference of references) {
      const group = reference.groupe_affichage ?? "Autre";
      if (!groups.has(group)) groups.set(group, []);
      groups.get(group)!.push(reference);
    }
    return [...groups.entries()].map(([groupe, items]) => ({
      groupe,
      items,
    }));
  }

  async findIntrantsByCategory(idExploitation: number, rawCategory: string) {
    const category = normalizeIntrantCategory(rawCategory);
    const summary = await this.findIntrantsSummary(idExploitation);
    return {
      id_exploitation: idExploitation,
      categorie: category,
      intrants: summary.intrants.filter(
        (row: any) => row.type_intrant === category,
      ),
    };
  }

  async findIntrantsSummary(idExploitation: number) {
    await this.ensureOperationBackfill();
    const result = await this.dataSource.query(
      `WITH entry_costs AS (
         SELECT
           type_intrant,
           COALESCE(
             id_semence,
             id_fertilisant,
             id_produit_phyto,
             id_carburant,
             id_article_autre
           ) AS id_intrant,
           SUM(COALESCE(quantite, 0)) AS total_entrees,
           SUM(COALESCE(quantite, 0) * COALESCE(prix_unitaire, 0)) AS total_montant,
           MAX(date_mouvement) AS dernier_achat,
           MIN(date_expiration) FILTER (
             WHERE date_expiration IS NOT NULL AND date_expiration >= CURRENT_DATE
           ) AS prochaine_expiration
         FROM mouvement_stock_intrant
         WHERE type_mouvement = 'entree'
         GROUP BY type_intrant, COALESCE(id_semence, id_fertilisant, id_produit_phyto, id_carburant, id_article_autre)
       ),
       intrants AS (
         SELECT
           1 AS categorie_ordre,
           'fertilisant' AS type_intrant,
           'Fertilisants' AS categorie_label,
           fe.id_fertilisant AS id_intrant,
           fe.id_stock,
           fe.nom_fertilisant AS nom_intrant,
           fe.type_fertilisant AS sous_type,
           fe.composition,
           NULL::varchar AS matiere_active,
           NULL::varchar AS forme_produit,
           NULL::varchar AS variete,
           NULL::varchar AS culture_associee,
           NULL::varchar AS type_materiel_vegetal,
           fe.marque,
           COALESCE(fe.unite, s.unite, 'kg') AS unite,
           s.quantite_stock,
           s.type_stock_intrant,
           s.conditionnement,
           fe.prix_unitaire AS prix_unitaire_table,
           ec.total_entrees,
           ec.total_montant,
           ec.dernier_achat,
           ec.prochaine_expiration,
           s.seuil_alerte,
           fr.id_fertilisant_reference,
           fr.groupe_affichage,
           NULL::varchar AS classe_article
         FROM fertilisant fe
         JOIN stock s ON s.id_stock = fe.id_stock
         LEFT JOIN fertilisant_reference fr ON fr.id_fertilisant_reference = fe.id_fertilisant_reference
         LEFT JOIN entry_costs ec ON ec.type_intrant = 'fertilisant'
          AND ec.id_intrant = fe.id_fertilisant
         WHERE s.id_exploitation = $1
         UNION ALL
         SELECT
           2,
           'produit_phyto',
           'Produits phytosanitaires',
           pp.id_produit_phyto,
           pp.id_stock,
           pp.nom_produit,
           pp.type_produit,
           NULL::varchar,
           pp.matiere_active,
           pp.forme_produit,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           pp.marque,
           COALESCE(pp.unite, s.unite, 'L'),
           s.quantite_stock,
           s.type_stock_intrant,
           s.conditionnement,
           pp.prix_unitaire,
           ec.total_entrees,
           ec.total_montant,
           ec.dernier_achat,
           ec.prochaine_expiration,
           s.seuil_alerte,
           NULL::integer,
           NULL::varchar,
           pp.type_produit
         FROM produit_phytosanitaire pp
         JOIN stock s ON s.id_stock = pp.id_stock
         LEFT JOIN entry_costs ec ON ec.type_intrant = 'produit_phyto'
          AND ec.id_intrant = pp.id_produit_phyto
         WHERE s.id_exploitation = $1
         UNION ALL
         SELECT
           3,
           'semence',
           'Semences',
           se.id_semence,
           se.id_stock,
           se.nom_semence,
           se.type_semence,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           se.variete,
           se.culture_associee,
           se.type_semence,
           NULL::varchar,
           COALESCE(se.unite, s.unite, 'kg'),
           s.quantite_stock,
           s.type_stock_intrant,
           s.conditionnement,
           se.prix_unitaire,
           ec.total_entrees,
           ec.total_montant,
           ec.dernier_achat,
           ec.prochaine_expiration,
           s.seuil_alerte,
           NULL::integer,
           NULL::varchar,
           se.type_semence
         FROM semence se
         JOIN stock s ON s.id_stock = se.id_stock
         LEFT JOIN entry_costs ec ON ec.type_intrant = 'semence'
          AND ec.id_intrant = se.id_semence
         WHERE s.id_exploitation = $1
         UNION ALL
         SELECT
           4,
           'carburant',
           'Carburants',
           ca.id_carburant,
           ca.id_stock,
           ca.type_carburant,
           ca.type_carburant,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           ca.marque,
           COALESCE(ca.unite, s.unite, 'L'),
           s.quantite_stock,
           s.type_stock_intrant,
           s.conditionnement,
           ca.prix_unitaire,
           ec.total_entrees,
           ec.total_montant,
           ec.dernier_achat,
           ec.prochaine_expiration,
           s.seuil_alerte,
           NULL::integer,
           NULL::varchar,
           ca.type_carburant
         FROM carburant_stock ca
         JOIN stock s ON s.id_stock = ca.id_stock
         LEFT JOIN entry_costs ec ON ec.type_intrant = 'carburant'
          AND ec.id_intrant = ca.id_carburant
         WHERE s.id_exploitation = $1
         UNION ALL
         SELECT
           5,
           'autre',
           'Autres articles',
           aa.id_article_autre,
           aa.id_stock,
           aa.nom_article,
           aa.sous_type,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           NULL::varchar,
           aa.marque,
           COALESCE(aa.unite, s.unite, 'unite'),
           s.quantite_stock,
           s.type_stock_intrant,
           s.conditionnement,
           aa.prix_unitaire,
           ec.total_entrees,
           ec.total_montant,
           ec.dernier_achat,
           ec.prochaine_expiration,
           s.seuil_alerte,
           NULL::integer,
           NULL::varchar,
           aa.sous_type
         FROM autre_article_stock aa
         JOIN stock s ON s.id_stock = aa.id_stock
         LEFT JOIN entry_costs ec ON ec.type_intrant = 'autre'
          AND ec.id_intrant = aa.id_article_autre
         WHERE s.id_exploitation = $1
       )
       SELECT
         *,
         COALESCE(total_montant / NULLIF(total_entrees, 0), prix_unitaire_table, 0) AS prix_unitaire_pondere,
         CASE
           WHEN seuil_alerte IS NOT NULL AND COALESCE(quantite_stock, 0) <= seuil_alerte THEN true
           ELSE false
         END AS en_alerte
       FROM intrants
       ORDER BY categorie_ordre, LOWER(nom_intrant)`,
      [idExploitation],
    );

    return {
      id_exploitation: idExploitation,
      intrants: result,
      alertes: result.filter((row: any) => row.en_alerte),
    };
  }

  async findIntrantMovements(rawCategory: string, idIntrant: number) {
    await this.ensureOperationBackfill();
    const category = normalizeIntrantCategory(rawCategory);
    const config = configForIntrant(category);
    const intrants = await this.dataSource.query(
      `SELECT
         i.${config.idColumn} AS id_intrant,
         i.id_stock,
         i.${config.nameColumn} AS nom_intrant,
         i.${config.typeColumn} AS sous_type,
         i.${config.priceColumn} AS prix_unitaire_pondere,
         COALESCE(i.unite, s.unite, $3) AS unite,
         s.id_exploitation,
         s.quantite_stock,
         s.seuil_alerte,
         s.conditionnement,
         s.type_stock_intrant,
         $2 AS type_intrant,
         $4 AS categorie_label
       FROM ${config.table} i
       JOIN stock s ON s.id_stock = i.id_stock
       WHERE i.${config.idColumn} = $1`,
      [idIntrant, category, config.defaultUnit, config.displayCategory],
    );
    const intrant = intrants[0];
    if (!intrant) {
      throw new NotFoundException("Intrant introuvable");
    }

    const mouvements = await this.movementsWhere(
      `m.type_intrant = $1 AND m.${config.operationColumn} = $2`,
      [category, idIntrant],
    );

    return { intrant, mouvements };
  }

  /** Du plus recent au plus ancien, avec le travail qui a cause chacun. */
  private movementsWhere(condition: string, parameters: any[]) {
    return this.dataSource.query(
      `SELECT
         m.id_mouvement::text AS id_mouvement,
         m.date_mouvement,
         m.type_mouvement,
         m.quantite,
         m.unite,
         m.prix_unitaire,
         m.fournisseur,
         m.source_module,
         m.reference_type,
         m.reference_id,
         m.note,
         m.lot,
         m.date_expiration,
         m.conditionnement,
         oa.type_operation AS nom_operation,
         p.nom_parcelle
       FROM mouvement_stock_intrant m
       LEFT JOIN operation_intrant oi
         ON m.reference_type = 'operation_intrant'
        AND oi.id_operation_intrant = m.reference_id
       LEFT JOIN operation_equipement oe
         ON m.reference_type = 'operation_equipement'
        AND oe.id_operation_equipement = m.reference_id
       LEFT JOIN operation_agricole oa
         ON oa.id_operation = COALESCE(oi.id_operation, oe.id_operation)
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       WHERE ${condition}
       ORDER BY m.date_mouvement DESC, m.created_at DESC, m.id_mouvement DESC`,
      parameters,
    );
  }

  async findArticleMovements(idStock: number) {
    await this.ensureOperationBackfill();
    const articleRows = await this.dataSource.query(
      `SELECT s.*, e.nom_exploitation
       FROM stock s
       LEFT JOIN exploitation e ON e.id_exploitation = s.id_exploitation
       WHERE s.id_stock = $1`,
      [idStock],
    );
    if (!articleRows.length) {
      throw new NotFoundException("Article de stock introuvable");
    }
    const mouvements = await this.movementsWhere("m.id_stock = $1", [idStock]);
    return { article: articleRows[0], mouvements };
  }

  async createIntrantPurchase(dto: CreateIntrantPurchaseDto) {
    await this.ensureArchitecture();
    const category = normalizeIntrantCategory(dto.categorie);
    const idExploitation = Number(dto.id_exploitation);
    const reference =
      category === "fertilisant"
        ? await this.resolveFertilizerReference(dto.id_fertilisant_reference)
        : null;
    if (
      category === "fertilisant" &&
      dto.id_fertilisant_reference &&
      !reference
    ) {
      throw new BadRequestException("Fertilisant de référence introuvable");
    }
    const nomIntrant =
      category === "fertilisant" && reference
        ? this.cleanText(reference.nom_affiche)
        : category === "carburant"
          ? this.cleanText(dto.type_carburant || dto.nom_intrant)
          : this.cleanText(dto.nom_intrant);
    const dateAchat =
      this.normalizeDate(dto.date_achat, "Date d'achat") ??
      new Date().toISOString().slice(0, 10);
    const dateExpiration = this.normalizeDate(
      dto.date_expiration,
      "Date d'expiration",
    );
    const quantite = this.normalizeQuantity(dto, category);
    const { unitPrice: prixUnitaire } = this.normalizePurchasePrice(
      dto,
      quantite,
    );
    const seuilAlerte = this.normalizeOptionalPositiveNumber(
      dto.seuil_alerte,
      "Le seuil d'alerte",
    );
    const fournisseur = this.optionalText(dto.fournisseur);
    const unite = this.defaultUnitForPurchase(category, dto);
    const lot = this.optionalText(dto.lot);
    const conditionnement =
      this.optionalText(dto.conditionnement) ??
      (category === "fertilisant" &&
      this.cleanText(dto.mode_quantite).toLowerCase().includes("sac")
        ? `${dto.nombre_sacs} sacs x ${dto.poids_sac_kg} kg`
        : null);

    if (!Number.isInteger(idExploitation) || idExploitation <= 0) {
      throw new BadRequestException("Exploitation invalide");
    }
    if (nomIntrant.length < 2) {
      throw new BadRequestException("Le nom de l'intrant est obligatoire");
    }

    const saved = await this.dataSource.transaction(async (manager) => {
      // Avant la recherche, pour ne pas creer deux fois le meme article.
      await lockExploitationStock(manager, idExploitation);
      let intrant = await this.findExistingIntrant(
        manager,
        idExploitation,
        category,
        nomIntrant,
        dto,
      );

      if (!intrant) {
        const stockRows = await manager.query(
          `INSERT INTO stock (
             id_exploitation,
             type_stock_intrant,
             quantite_stock,
             mouvement_stock,
             seuil_alerte,
             unite,
             lot,
             date_expiration,
             conditionnement
           )
           VALUES ($1, $2, 0, 'creation_stock', $3, $4, $5, $6, $7)
           RETURNING id_stock`,
          [
            idExploitation,
            category,
            seuilAlerte,
            unite,
            lot,
            dateExpiration,
            conditionnement,
          ],
        );
        const idStock = Number(stockRows[0].id_stock);
        if (reference) {
          dto.id_fertilisant_reference = Number(
            reference.id_fertilisant_reference,
          );
          dto.type_detail = reference.groupe_affichage;
          dto.composition =
            this.optionalText(dto.composition) ??
            this.optionalText(reference.composition_affichable);
        }
        intrant = await this.createIntrantRecord(
          manager,
          category,
          idStock,
          nomIntrant,
          dto,
          unite,
          prixUnitaire,
        );
      } else {
        await manager.query(
          `UPDATE stock
           SET seuil_alerte = COALESCE($1, seuil_alerte),
               unite = $2,
               lot = COALESCE($3, lot),
               date_expiration = COALESCE($4, date_expiration),
               conditionnement = COALESCE($5, conditionnement)
           WHERE id_stock = $6`,
          [
            seuilAlerte,
            unite,
            lot,
            dateExpiration,
            conditionnement,
            intrant.id_stock,
          ],
        );
        await this.updateIntrantMetadata(
          manager,
          category,
          Number(intrant.id_intrant),
          dto,
          unite,
        );
      }

      const ids = intrantIdColumns(category, Number(intrant.id_intrant));
      const movement = await recordIntrantStockMovement(
        manager,
        { type_intrant: category, ...ids },
        {
          stockDelta: quantite,
          typeMouvement: "entree",
          dateMouvement: dateAchat,
          unite,
          prixUnitaire,
          fournisseur,
          sourceModule: "stocks",
          referenceType: "achat_intrant",
          referenceId: null,
          note: this.optionalText(dto.note),
          lot,
          dateExpiration,
          conditionnement,
        },
      );
      const prixUnitairePondere = await this.updateWeightedUnitPrice(
        manager,
        category,
        Number(intrant.id_intrant),
      );
      return {
        id_intrant: Number(intrant.id_intrant),
        type_intrant: category,
        mouvement: movement,
        prix_unitaire_pondere: prixUnitairePondere ?? prixUnitaire,
      };
    });

    const detail = await this.findIntrantMovements(
      saved.type_intrant,
      saved.id_intrant,
    );
    return { ...saved, detail };
  }

  async createPurchaseForCategory(
    rawCategory: string,
    dto: CreateIntrantPurchaseDto,
  ) {
    return this.createIntrantPurchase({
      ...dto,
      categorie: normalizeIntrantCategory(rawCategory),
    });
  }

  async seedDemoData(idExploitation: number, compact = false) {
    await this.ensureArchitecture();
    if (!Number.isInteger(idExploitation) || idExploitation <= 0) {
      throw new BadRequestException("Exploitation invalide");
    }

    const marker = "DEMO-STOCK-2026";
    const existing = await this.dataSource.query(
      `SELECT COUNT(*)::int AS count
       FROM mouvement_stock_intrant
       WHERE id_exploitation = $1
         AND note LIKE $2`,
      [idExploitation, `${marker}%`],
    );
    if (Number(existing[0]?.count ?? 0) > 0) {
      const summary = await this.findIntrantsSummary(idExploitation);
      if (compact) {
        return {
          message: "Données de test déjà présentes",
          id_exploitation: idExploitation,
          intrants: summary.intrants.length,
          alertes: summary.alertes.length,
        };
      }
      return {
        message: "Données de test déjà présentes",
        ...summary,
      };
    }

    const purchases: CreateIntrantPurchaseDto[] = [
      {
        id_exploitation: idExploitation,
        nom_intrant: "Ammonitrate 33.5",
        categorie: "fertilisant",
        type_detail: "Azote",
        composition: "N 33.5%",
        marque: "FertiMaroc",
        date_achat: "2026-01-12",
        fournisseur: "Cooperative Agricole Meknes",
        quantite: 450,
        unite: "kg",
        seuil_alerte: 80,
        prix_unitaire: 4.65,
        lot: "AMMO-2601",
        date_expiration: "2028-01-12",
        note: `${marker} achat ammonitrate`,
      },
      {
        id_exploitation: idExploitation,
        nom_intrant: "NPK 15-15-15",
        categorie: "fertilisant",
        type_detail: "NPK",
        composition: "15-15-15",
        marque: "AgriFert",
        date_achat: "2026-02-03",
        fournisseur: "Agro Distribution Fes",
        quantite: 300,
        unite: "kg",
        seuil_alerte: 60,
        prix_unitaire: 6.2,
        lot: "NPK-2602",
        date_expiration: "2028-02-03",
        note: `${marker} achat NPK`,
      },
      {
        id_exploitation: idExploitation,
        nom_intrant: "Ridomil Gold MZ",
        categorie: "produit_phyto",
        type_detail: "Fongicide",
        matiere_active: "Metalaxyl-M + Mancozebe",
        marque: "Syngenta",
        date_achat: "2026-03-04",
        fournisseur: "Phyto Conseil Meknes",
        quantite: 18,
        unite: "kg",
        seuil_alerte: 4,
        prix_unitaire: 152,
        lot: "RID-2603",
        date_expiration: "2027-09-30",
        note: `${marker} achat fongicide`,
      },
      {
        id_exploitation: idExploitation,
        nom_intrant: "Semence Spunta certifiee",
        categorie: "semence",
        type_detail: "Tubercules semences",
        variete: "Spunta",
        culture_associee: "Pomme de terre",
        date_achat: "2026-01-28",
        fournisseur: "Semences Atlas",
        quantite: 60,
        unite: "kg",
        seuil_alerte: 25,
        prix_unitaire: 9.8,
        lot: "SPU-2601",
        date_expiration: "2026-11-30",
        note: `${marker} achat semence`,
      },
    ];

    for (const purchase of purchases) {
      await this.createIntrantPurchase(purchase);
    }

    const scenarios = [
      {
        category: "fertilisant" as IntrantCategory,
        name: "Ammonitrate 33.5",
        quantity: 120,
        date: "2026-02-20",
        unit: "kg",
        referenceId: 26001,
        note: `${marker} utilisation operation fertilisation Parcelle 1`,
      },
      {
        category: "fertilisant" as IntrantCategory,
        name: "NPK 15-15-15",
        quantity: 95,
        date: "2026-02-18",
        unit: "kg",
        referenceId: 26002,
        note: `${marker} utilisation operation fumure de fond`,
      },
      {
        category: "produit_phyto" as IntrantCategory,
        name: "Ridomil Gold MZ",
        quantity: 6,
        date: "2026-04-08",
        unit: "kg",
        referenceId: 26003,
        note: `${marker} utilisation operation traitement mildiou`,
      },
      {
        category: "semence" as IntrantCategory,
        name: "Semence Spunta certifiee",
        quantity: 45,
        date: "2026-02-15",
        unit: "kg",
        referenceId: 26004,
        note: `${marker} utilisation operation plantation`,
      },
      {
        category: "produit_phyto" as IntrantCategory,
        name: "Ridomil Gold MZ",
        quantity: 0.5,
        date: "2026-04-12",
        unit: "kg",
        referenceId: 26005,
        note: `${marker} perte pendant preparation bouillie`,
        typeMouvement: "perte",
      },
    ];

    for (const scenario of scenarios) {
      const intrant = await this.findExistingIntrant(
        this.dataSource,
        idExploitation,
        scenario.category,
        scenario.name,
      );
      if (!intrant) continue;
      const ids = intrantIdColumns(
        scenario.category,
        Number(intrant.id_intrant),
      );
      await recordIntrantStockMovement(
        this.dataSource,
        { type_intrant: scenario.category, ...ids },
        {
          stockDelta: -scenario.quantity,
          typeMouvement: scenario.typeMouvement ?? "utilisation_operation",
          dateMouvement: scenario.date,
          unite: scenario.unit,
          sourceModule: "operations_demo",
          referenceType: "operation_simulee",
          referenceId: scenario.referenceId,
          note: scenario.note,
        },
      );
    }

    const summary = await this.findIntrantsSummary(idExploitation);
    if (compact) {
      return {
        message: "Données de test stock ajoutées",
        id_exploitation: idExploitation,
        intrants: summary.intrants.length,
        alertes: summary.alertes.length,
      };
    }

    return {
      message: "Données de test stock ajoutées",
      ...summary,
    };
  }

  async seedDemoDataForAllExploitations() {
    await this.ensureArchitecture();
    const exploitations = await this.dataSource.query(
      `SELECT id_exploitation, nom_exploitation
       FROM exploitation
       ORDER BY id_exploitation`,
    );

    const results = [];
    for (const exploitation of exploitations) {
      const idExploitation = Number(exploitation.id_exploitation);
      results.push({
        id_exploitation: idExploitation,
        nom_exploitation: exploitation.nom_exploitation,
        result: await this.seedDemoData(idExploitation, true),
      });
    }

    return {
      message: "Données de test stock préparées pour toutes les exploitations",
      total_exploitations: results.length,
      total_intrants: results.reduce(
        (total, item) => total + Number(item.result.intrants ?? 0),
        0,
      ),
      total_alertes: results.reduce(
        (total, item) => total + Number(item.result.alertes ?? 0),
        0,
      ),
      exploitations: results,
    };
  }

  async update(id: number, dto: UpdateStockDto) {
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
        `UPDATE stock SET ${assignments} WHERE id_stock = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Stock introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM stock WHERE id_stock = $1 RETURNING *`,
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Stock introuvable");
    }
    return result[0];
  }
}
