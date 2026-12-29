import { Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";
import { CreateClientDto } from "./dto/create-client.dto";
import { UpdateClientDto } from "./dto/update-client.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class ClientService {
  private readonly createColumns = [
    "id_exploitant",
    "nom_client",
    "type_client",
    "contact",
  ];
  private readonly updateColumns = [
    "id_exploitant",
    "nom_client",
    "type_client",
    "contact",
  ];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    return data;
  }

  async create(dto: CreateClientDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO client (id_exploitant, nom_client, type_client, contact) VALUES ($1, $2, $3, $4) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT c.*, ex.nom, ex.prenom
       FROM client c
       LEFT JOIN exploitant ex ON ex.id_exploitant = c.id_exploitant
       ORDER BY c.id_client`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT c.*, ex.nom, ex.prenom
       FROM client c
       LEFT JOIN exploitant ex ON ex.id_exploitant = c.id_exploitant
       WHERE c.id_client = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Client introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateClientDto) {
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
        `UPDATE client SET ${assignments} WHERE id_client = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Client introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM client WHERE id_client = $1 RETURNING *`,
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Client introuvable");
    }
    return result[0];
  }
}
