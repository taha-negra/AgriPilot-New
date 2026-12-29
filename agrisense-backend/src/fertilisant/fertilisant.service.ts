import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import { CreateFertilisantDto } from "./dto/create-fertilisant.dto";
import { UpdateFertilisantDto } from "./dto/update-fertilisant.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class FertilisantService {
  private readonly createColumns = [
    "id_stock",
    "nom_fertilisant",
    "type_fertilisant",
    "prix_unitaire",
  ];
  private readonly updateColumns = [
    "id_stock",
    "nom_fertilisant",
    "type_fertilisant",
    "prix_unitaire",
  ];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private async recalculateOperations(idFertilisant: number) {
    const operations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_fertilisant = $1",
      [idFertilisant],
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

  async create(dto: CreateFertilisantDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    if (!data.id_stock) {
      throw new BadRequestException(
        "Un fertilisant doit être lié à un stock. La quantité disponible vient du stock.",
      );
    }
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      "INSERT INTO fertilisant (id_stock, nom_fertilisant, type_fertilisant, prix_unitaire) VALUES ($1, $2, $3, $4) RETURNING *",
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT fe.id_fertilisant, fe.id_stock, fe.nom_fertilisant, fe.type_fertilisant, fe.prix_unitaire,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM fertilisant fe
       LEFT JOIN stock s ON s.id_stock = fe.id_stock
       LEFT JOIN (
         SELECT id_fertilisant, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_fertilisant IS NOT NULL
         GROUP BY id_fertilisant
       ) used ON used.id_fertilisant = fe.id_fertilisant
       ORDER BY fe.id_fertilisant`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT fe.id_fertilisant, fe.id_stock, fe.nom_fertilisant, fe.type_fertilisant, fe.prix_unitaire,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM fertilisant fe
       LEFT JOIN stock s ON s.id_stock = fe.id_stock
       LEFT JOIN (
         SELECT id_fertilisant, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_fertilisant IS NOT NULL
         GROUP BY id_fertilisant
       ) used ON used.id_fertilisant = fe.id_fertilisant
       WHERE fe.id_fertilisant = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Fertilisant introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateFertilisantDto) {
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
        `UPDATE fertilisant SET ${assignments} WHERE id_fertilisant = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Fertilisant introuvable");
    }
    const recalculs = fields.includes("prix_unitaire")
      ? await this.recalculateOperations(id)
      : [];
    return { fertilisant: result[0], operations_recalculees: recalculs };
  }

  async remove(id: number) {
    const affectedOperations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_fertilisant = $1",
      [id],
    );
    const result = returnedRows(
      await this.dataSource.query(
        "DELETE FROM fertilisant WHERE id_fertilisant = $1 RETURNING *",
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Fertilisant introuvable");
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
    return { fertilisant: result[0], operations_recalculees: recalculs };
  }
}
