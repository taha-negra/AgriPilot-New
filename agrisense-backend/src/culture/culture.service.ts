import { Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";
import { CreateCultureDto } from "./dto/create-culture.dto";
import { UpdateCultureDto } from "./dto/update-culture.dto";

@Injectable()
export class CultureService {
  private readonly createColumns = ["nom_culture", "variete"];
  private readonly updateColumns = ["nom_culture", "variete"];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    return data;
  }

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  async create(dto: CreateCultureDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO culture (nom_culture, variete) VALUES ($1, $2) RETURNING *`,
      values,
    );
    return this.firstRow(result);
  }

  async findAll() {
    return this.dataSource.query(`SELECT * FROM culture ORDER BY id_culture`);
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT * FROM culture WHERE id_culture = $1`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Culture introuvable");
    }
    return row;
  }

  async update(id: number, dto: UpdateCultureDto) {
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
    const result = await this.dataSource.query(
      `UPDATE culture SET ${assignments} WHERE id_culture = $${fields.length + 1} RETURNING *`,
      [...values, id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Culture introuvable");
    }
    return row;
  }

  async remove(id: number) {
    const result = await this.dataSource.query(
      `DELETE FROM culture WHERE id_culture = $1 RETURNING *`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Culture introuvable");
    }
    return row;
  }
}
