import { Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";
import { CreateFournisseurDto } from "./dto/create-fournisseur.dto";
import { UpdateFournisseurDto } from "./dto/update-fournisseur.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class FournisseurService {
  private readonly createColumns = [
    "id_exploitant",
    "nom_fournisseur",
    "type_fournisseur",
    "contact",
    "adresse",
  ];
  private readonly updateColumns = [
    "id_exploitant",
    "nom_fournisseur",
    "type_fournisseur",
    "contact",
    "adresse",
  ];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    return data;
  }

  async create(dto: CreateFournisseurDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO fournisseur (id_exploitant, nom_fournisseur, type_fournisseur, contact, adresse) VALUES ($1, $2, $3, $4, $5) RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT f.*, ex.nom, ex.prenom
       FROM fournisseur f
       LEFT JOIN exploitant ex ON ex.id_exploitant = f.id_exploitant
       ORDER BY f.id_fournisseur`,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT f.*, ex.nom, ex.prenom
       FROM fournisseur f
       LEFT JOIN exploitant ex ON ex.id_exploitant = f.id_exploitant
       WHERE f.id_fournisseur = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Fournisseur introuvable");
    }
    return result[0];
  }

  async update(id: number, dto: UpdateFournisseurDto) {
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
        `UPDATE fournisseur SET ${assignments} WHERE id_fournisseur = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Fournisseur introuvable");
    }
    return result[0];
  }

  async remove(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM fournisseur WHERE id_fournisseur = $1 RETURNING *`,
        [id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Fournisseur introuvable");
    }
    return result[0];
  }
}
