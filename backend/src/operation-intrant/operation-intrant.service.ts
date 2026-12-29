import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import {
  prepareIntrantStock,
  recordIntrantStockMovement,
} from "../common/intrant-stock";
import { CreateOperationIntrantDto } from "./dto/create-operation-intrant.dto";
import { UpdateOperationIntrantDto } from "./dto/update-operation-intrant.dto";
import { returnedRows } from "../common/utils/returned-rows";

type QueryExecutor = {
  query: (query: string, parameters?: any[]) => Promise<any>;
};

@Injectable()
export class OperationIntrantService {
  constructor(private readonly dataSource: DataSource) {}

  private normalizeType(row: Record<string, any>) {
    const rawType = String(row.type_intrant ?? "")
      .toLowerCase()
      .replace(/[\s-]/g, "_");
    if (rawType.includes("semence")) {
      return "semence";
    }
    if (rawType.includes("fertilisant")) {
      return "fertilisant";
    }
    if (rawType.includes("phyto") || rawType.includes("produit")) {
      return "produit_phyto";
    }
    if (row.id_semence) {
      return "semence";
    }
    if (row.id_fertilisant) {
      return "fertilisant";
    }
    if (row.id_produit_phyto) {
      return "produit_phyto";
    }
    throw new BadRequestException(
      "type_intrant invalide. Utiliser semence, fertilisant ou produit_phyto.",
    );
  }

  private normalizeIntrant(row: Record<string, any>) {
    const normalizedType = this.normalizeType(row);
    const normalized = {
      id_operation: row.id_operation,
      type_intrant: normalizedType,
      id_semence: normalizedType === "semence" ? row.id_semence : null,
      id_fertilisant:
        normalizedType === "fertilisant" ? row.id_fertilisant : null,
      id_produit_phyto:
        normalizedType === "produit_phyto" ? row.id_produit_phyto : null,
      quantite_utilisee: row.quantite_utilisee,
    };

    const selectedIds = [
      normalized.id_semence,
      normalized.id_fertilisant,
      normalized.id_produit_phyto,
    ].filter((value) => value !== null && value !== undefined);
    if (selectedIds.length !== 1) {
      throw new BadRequestException(
        "Un operation_intrant doit pointer vers un seul intrant: semence OU fertilisant OU produit phyto.",
      );
    }

    const quantity = Number(normalized.quantite_utilisee ?? 0);
    if (!Number.isFinite(quantity) || quantity <= 0) {
      throw new BadRequestException(
        "quantite_utilisee doit etre un nombre strictement positif.",
      );
    }

    return normalized;
  }

  private async assertAvailable(
    executor: QueryExecutor,
    row: Record<string, any>,
  ) {
    const quantity = Number(row.quantite_utilisee ?? 0);
    let rows: any[] = [];
    let label = "";

    if (row.id_semence) {
      label = "semence";
      rows = await executor.query(
        `SELECT se.id_stock, s.id_exploitation, s.quantite_stock
         FROM semence se
         LEFT JOIN stock s ON s.id_stock = se.id_stock
         WHERE se.id_semence = $1`,
        [row.id_semence],
      );
    } else if (row.id_fertilisant) {
      label = "fertilisant";
      rows = await executor.query(
        `SELECT fe.id_stock, s.id_exploitation, s.quantite_stock
         FROM fertilisant fe
         LEFT JOIN stock s ON s.id_stock = fe.id_stock
         WHERE fe.id_fertilisant = $1`,
        [row.id_fertilisant],
      );
    } else if (row.id_produit_phyto) {
      label = "produit phytosanitaire";
      rows = await executor.query(
        `SELECT pp.id_stock, s.id_exploitation, s.quantite_stock
         FROM produit_phytosanitaire pp
         LEFT JOIN stock s ON s.id_stock = pp.id_stock
         WHERE pp.id_produit_phyto = $1`,
        [row.id_produit_phyto],
      );
    }

    if (!rows.length) {
      throw new BadRequestException(`Intrant ${label} introuvable.`);
    }

    if (!rows[0].id_stock) {
      throw new BadRequestException(
        `Intrant ${label} non lié à un stock. La quantité disponible doit venir du stock.`,
      );
    }

    const operationExploitation = await this.findOperationExploitation(
      executor,
      Number(row.id_operation),
    );
    if (Number(rows[0].id_exploitation) !== operationExploitation) {
      throw new BadRequestException(
        `Intrant ${label} non lié à l'exploitation de cette opération.`,
      );
    }

    const stockQuantity = Number(rows[0].quantite_stock ?? 0);
    if (stockQuantity < quantity) {
      throw new BadRequestException(
        `Stock ${label} insuffisant. Disponible : ${stockQuantity}, demandé : ${quantity}.`,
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
      typeMouvement: quantityDelta < 0 ? "utilisation_operation" : "ajustement",
      sourceModule: "operations",
      referenceType: "operation_intrant",
      referenceId: Number(row.id_operation_intrant ?? 0) || null,
      note:
        quantityDelta < 0
          ? "Utilisation automatique dans une operation agricole"
          : "Restitution automatique apres modification d'une operation",
    });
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

  private mergeDto(
    oldRow: Record<string, any>,
    dto: UpdateOperationIntrantDto,
  ) {
    return {
      id_operation: dto.id_operation ?? oldRow.id_operation,
      type_intrant: dto.type_intrant ?? oldRow.type_intrant,
      id_semence:
        dto.id_semence !== undefined ? dto.id_semence : oldRow.id_semence,
      id_fertilisant:
        dto.id_fertilisant !== undefined
          ? dto.id_fertilisant
          : oldRow.id_fertilisant,
      id_produit_phyto:
        dto.id_produit_phyto !== undefined
          ? dto.id_produit_phyto
          : oldRow.id_produit_phyto,
      quantite_utilisee:
        dto.quantite_utilisee !== undefined
          ? dto.quantite_utilisee
          : oldRow.quantite_utilisee,
    };
  }

  async create(dto: CreateOperationIntrantDto) {
    const normalized = this.normalizeIntrant(dto as Record<string, any>);
    await prepareIntrantStock(this.dataSource);
    const inserted = await this.dataSource.transaction(async (manager) => {
      await this.assertAvailable(manager, normalized);
      const result = await manager.query(
        `INSERT INTO operation_intrant (id_operation, type_intrant, id_semence, id_fertilisant, id_produit_phyto, quantite_utilisee)
         VALUES ($1, $2, $3, $4, $5, $6)
         RETURNING *`,
        [
          normalized.id_operation,
          normalized.type_intrant,
          normalized.id_semence,
          normalized.id_fertilisant,
          normalized.id_produit_phyto,
          normalized.quantite_utilisee,
        ],
      );
      await this.applyStockMovement(
        manager,
        result[0],
        -Number(result[0].quantite_utilisee ?? 0),
      );
      return result[0];
    });

    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      Number(inserted.id_operation),
    );
    return {
      operation_intrant: inserted,
      cout_operation: cout,
      message: "Intrant affecté, stock diminué et coût recalculé",
    };
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT oi.*,
         CASE
           WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
           WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
           WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
           ELSE 0
         END AS cout_total_intrant,
         se.nom_semence, fe.nom_fertilisant, pp.nom_produit
       FROM operation_intrant oi
       LEFT JOIN semence se ON se.id_semence = oi.id_semence
       LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
       LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
       ORDER BY oi.id_operation_intrant`,
    );
  }

  async findByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT oi.*,
         CASE
           WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
           WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
           WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
           ELSE 0
         END AS cout_total_intrant,
         se.nom_semence, fe.nom_fertilisant, pp.nom_produit
       FROM operation_intrant oi
       LEFT JOIN semence se ON se.id_semence = oi.id_semence
       LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
       LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
       WHERE oi.id_operation = $1
       ORDER BY oi.id_operation_intrant`,
      [idOperation],
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT oi.*,
         CASE
           WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
           WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
           WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
           ELSE 0
         END AS cout_total_intrant,
         se.nom_semence, fe.nom_fertilisant, pp.nom_produit
       FROM operation_intrant oi
       LEFT JOIN semence se ON se.id_semence = oi.id_semence
       LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
       LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
       WHERE oi.id_operation_intrant = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Opération intrant introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateOperationIntrantDto) {
    await prepareIntrantStock(this.dataSource);
    const transactionResult = await this.dataSource.transaction(
      async (manager) => {
        const oldRows = await manager.query(
          "SELECT * FROM operation_intrant WHERE id_operation_intrant = $1",
          [id],
        );
        if (!oldRows.length) {
          return { oldRow: null, updated: null };
        }

        const oldRow = oldRows[0];
        const normalized = this.normalizeIntrant(this.mergeDto(oldRow, dto));
        await this.applyStockMovement(
          manager,
          oldRow,
          Number(oldRow.quantite_utilisee ?? 0),
        );
        await this.assertAvailable(manager, normalized);

        const result = returnedRows(
          await manager.query(
            `UPDATE operation_intrant
         SET id_operation = $1, type_intrant = $2, id_semence = $3, id_fertilisant = $4, id_produit_phyto = $5, quantite_utilisee = $6
         WHERE id_operation_intrant = $7
         RETURNING *`,
            [
              normalized.id_operation,
              normalized.type_intrant,
              normalized.id_semence,
              normalized.id_fertilisant,
              normalized.id_produit_phyto,
              normalized.quantite_utilisee,
              id,
            ],
          ),
        );

        await this.applyStockMovement(
          manager,
          result[0],
          -Number(result[0].quantite_utilisee ?? 0),
        );
        return { oldRow, updated: result[0] };
      },
    );

    if (!transactionResult.updated) {
      throw new NotFoundException("Opération intrant introuvable");
    }

    const coutOld =
      transactionResult.oldRow.id_operation !==
      transactionResult.updated.id_operation
        ? await calculateOperationCostWithDataSource(
            this.dataSource,
            Number(transactionResult.oldRow.id_operation),
          )
        : null;
    const coutNew = await calculateOperationCostWithDataSource(
      this.dataSource,
      Number(transactionResult.updated.id_operation),
    );

    return {
      operation_intrant: transactionResult.updated,
      cout_operation: coutNew,
      cout_operation_precedente: coutOld,
      message:
        "Intrant mis à jour, ancien mouvement annulé, nouveau mouvement appliqué et coût recalculé",
    };
  }

  async remove(id: number) {
    await prepareIntrantStock(this.dataSource);
    const transactionResult = await this.dataSource.transaction(
      async (manager) => {
        const oldRows = await manager.query(
          "SELECT * FROM operation_intrant WHERE id_operation_intrant = $1",
          [id],
        );
        if (!oldRows.length) {
          return null;
        }
        const oldRow = oldRows[0];
        await this.applyStockMovement(
          manager,
          oldRow,
          Number(oldRow.quantite_utilisee ?? 0),
        );
        const result = returnedRows(
          await manager.query(
            "DELETE FROM operation_intrant WHERE id_operation_intrant = $1 RETURNING *",
            [id],
          ),
        );
        return { oldRow, deleted: result[0] };
      },
    );

    if (!transactionResult) {
      throw new NotFoundException("Opération intrant introuvable");
    }

    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      Number(transactionResult.oldRow.id_operation),
    );
    return {
      operation_intrant: transactionResult.deleted,
      cout_operation: cout,
      message:
        "Intrant supprimé, quantité restituée au stock et coût recalculé",
    };
  }
}
