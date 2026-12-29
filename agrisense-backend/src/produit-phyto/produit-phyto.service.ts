import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import { CreateProduitPhytoDto } from "./dto/create-produit-phyto.dto";
import { UpdateProduitPhytoDto } from "./dto/update-produit-phyto.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class ProduitPhytoService {
  private readonly createColumns = [
    "id_stock",
    "nom_produit",
    "type_produit",
    "dose_conseillee",
    "prix_unitaire",
  ];
  private readonly updateColumns = [
    "id_stock",
    "nom_produit",
    "type_produit",
    "dose_conseillee",
    "prix_unitaire",
  ];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private async recalculateOperations(idProduitPhyto: number) {
    const operations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_produit_phyto = $1",
      [idProduitPhyto],
    );
    const recalculs = [];
    for (const operation of operations) {
      recalculs.push(
        await calculateOperationCostWithDataSource(
          this.dataSource,
          Number(operation.id_operation),
        ),
      );
    }
    return recalculs;
  }

  async create(dto: CreateProduitPhytoDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    if (!data.id_stock) {
      throw new BadRequestException(
        "Un produit phytosanitaire doit être lié à un stock. La quantité disponible vient du stock.",
      );
    }
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO produit_phytosanitaire (id_stock, nom_produit, type_produit, dose_conseillee, prix_unitaire)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT pp.id_produit_phyto, pp.id_stock, pp.nom_produit, pp.type_produit, pp.dose_conseillee, pp.prix_unitaire,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM produit_phytosanitaire pp
       LEFT JOIN stock s ON s.id_stock = pp.id_stock
       LEFT JOIN (
         SELECT id_produit_phyto, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_produit_phyto IS NOT NULL
         GROUP BY id_produit_phyto
       ) used ON used.id_produit_phyto = pp.id_produit_phyto
       ORDER BY pp.id_produit_phyto`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT pp.id_produit_phyto, pp.id_stock, pp.nom_produit, pp.type_produit, pp.dose_conseillee, pp.prix_unitaire,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM produit_phytosanitaire pp
       LEFT JOIN stock s ON s.id_stock = pp.id_stock
       LEFT JOIN (
         SELECT id_produit_phyto, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_produit_phyto IS NOT NULL
         GROUP BY id_produit_phyto
       ) used ON used.id_produit_phyto = pp.id_produit_phyto
       WHERE pp.id_produit_phyto = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Produit phytosanitaire introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateProduitPhytoDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    if (data.id_stock === null) {
      throw new BadRequestException(
        "id_stock ne peut pas etre null: la quantite disponible vient du stock.",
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
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE produit_phytosanitaire SET ${assignments} WHERE id_produit_phyto = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Produit phytosanitaire introuvable");
    }
    const recalculs = fields.includes("prix_unitaire")
      ? await this.recalculateOperations(id)
      : [];
    return { produit_phyto: result[0], operations_recalculees: recalculs };
  }

  async remove(id: number) {
    const affectedOperations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_produit_phyto = $1",
      [id],
    );
    const result = returnedRows(
      await this.dataSource.query(
        "DELETE FROM produit_phytosanitaire WHERE id_produit_phyto = $1 RETURNING *",
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Produit phytosanitaire introuvable");
    }
    const recalculs = [];
    for (const operation of affectedOperations) {
      recalculs.push(
        await calculateOperationCostWithDataSource(
          this.dataSource,
          Number(operation.id_operation),
        ),
      );
    }
    return { produit_phyto: result[0], operations_recalculees: recalculs };
  }
}
