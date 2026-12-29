import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import { CreateSemenceDto } from "./dto/create-semence.dto";
import { UpdateSemenceDto } from "./dto/update-semence.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class SemenceService {
  private readonly createColumns = [
    "id_stock",
    "nom_semence",
    "type_semence",
    "prix_unitaire",
    "variete",
    "culture_associee",
  ];
  private readonly updateColumns = [
    "id_stock",
    "nom_semence",
    "type_semence",
    "prix_unitaire",
    "variete",
    "culture_associee",
  ];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  private async recalculateOperations(idSemence: number) {
    const operations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_semence = $1",
      [idSemence],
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

  async create(dto: CreateSemenceDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    if (!data.id_stock) {
      throw new BadRequestException(
        "Une semence doit être liée à un stock. La quantité disponible vient du stock.",
      );
    }
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO semence (
         id_stock, nom_semence, type_semence, prix_unitaire,
         variete, culture_associee
       ) VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT se.id_semence, se.id_stock, se.nom_semence, se.type_semence, se.prix_unitaire,
         se.variete, se.culture_associee,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM semence se
       LEFT JOIN stock s ON s.id_stock = se.id_stock
       LEFT JOIN (
         SELECT id_semence, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_semence IS NOT NULL
         GROUP BY id_semence
       ) used ON used.id_semence = se.id_semence
       ORDER BY se.id_semence`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT se.id_semence, se.id_stock, se.nom_semence, se.type_semence, se.prix_unitaire,
         se.variete, se.culture_associee,
         s.type_stock_intrant, s.quantite_stock, s.quantite_stock AS quantite,
         COALESCE(used.quantite_utilisee_operations, 0) AS quantite_utilisee_operations
       FROM semence se
       LEFT JOIN stock s ON s.id_stock = se.id_stock
       LEFT JOIN (
         SELECT id_semence, SUM(COALESCE(quantite_utilisee, 0)) AS quantite_utilisee_operations
         FROM operation_intrant
         WHERE id_semence IS NOT NULL
         GROUP BY id_semence
       ) used ON used.id_semence = se.id_semence
       WHERE se.id_semence = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Semence introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateSemenceDto) {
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
        `UPDATE semence SET ${assignments} WHERE id_semence = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Semence introuvable");
    }
    const recalculs = fields.includes("prix_unitaire")
      ? await this.recalculateOperations(id)
      : [];
    return { semence: result[0], operations_recalculees: recalculs };
  }

  async remove(id: number) {
    const affectedOperations = await this.dataSource.query(
      "SELECT id_operation FROM operation_intrant WHERE id_semence = $1",
      [id],
    );
    const result = returnedRows(
      await this.dataSource.query(
        "DELETE FROM semence WHERE id_semence = $1 RETURNING *",
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Semence introuvable");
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
    return { semence: result[0], operations_recalculees: recalculs };
  }
}
