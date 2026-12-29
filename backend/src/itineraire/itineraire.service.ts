import { Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";
import { CreateItineraireDto } from "./dto/create-itineraire.dto";
import { UpdateItineraireDto } from "./dto/update-itineraire.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class ItineraireService {
  private readonly createColumns = ["nom_itineraire", "duree_totale"];
  private readonly updateColumns = ["nom_itineraire", "duree_totale"];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    return data;
  }

  async create(dto: CreateItineraireDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO itineraire_cultural (nom_itineraire, duree_totale) VALUES ($1, $2) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT * FROM itineraire_cultural ORDER BY id_itineraire`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT * FROM itineraire_cultural WHERE id_itineraire = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Itinéraire cultural introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateItineraireDto) {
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
        `UPDATE itineraire_cultural SET ${assignments} WHERE id_itineraire = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Itinéraire cultural introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM itineraire_cultural WHERE id_itineraire = $1 RETURNING *`,
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Itinéraire cultural introuvable");
    }
    return result[0];
  }
}
