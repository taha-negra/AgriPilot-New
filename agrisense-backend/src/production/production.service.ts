import { Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateProductionCostWithDataSource } from "../common/costs";
import { CreateProductionDto } from "./dto/create-production.dto";
import { UpdateProductionDto } from "./dto/update-production.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class ProductionService {
  private readonly createColumns = ["id_parcelle_culture", "quantite_produite"];
  private readonly updateColumns = ["id_parcelle_culture", "quantite_produite"];

  constructor(private readonly dataSource: DataSource) {}

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    return { ...dto };
  }

  async create(dto: CreateProductionDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
       VALUES ($1, $2, 0, 0)
       RETURNING *`,
      values,
    );
    const inserted = result[0];
    await calculateProductionCostWithDataSource(
      this.dataSource,
      Number(inserted.id_parcelle_culture),
      true,
    );
    return this.findOne(Number(inserted.id_produit));
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT pr.*, p.nom_parcelle, p.superficie_parcelle, c.nom_culture
       FROM production pr
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       ORDER BY pr.id_produit`,
    );
  }

  async findByParcelleCulture(idParcelleCulture: number) {
    return this.dataSource.query(
      `SELECT pr.*, p.nom_parcelle, p.superficie_parcelle, c.nom_culture
       FROM production pr
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       WHERE pr.id_parcelle_culture = $1
       ORDER BY pr.id_produit`,
      [idParcelleCulture],
    );
  }

  async calculateCost(idParcelleCulture: number) {
    return calculateProductionCostWithDataSource(
      this.dataSource,
      idParcelleCulture,
      true,
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT pr.*, p.nom_parcelle, p.superficie_parcelle, c.nom_culture
       FROM production pr
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       WHERE pr.id_produit = $1`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Production introuvable");
    }
    return result[0];
  }

  async calculateRendement(idProduit: number) {
    const updated = returnedRows(
      await this.dataSource.query(
        `UPDATE production pr
       SET rendement_hectare = CASE
         WHEN COALESCE(p.superficie_parcelle, 0) > 0
         THEN ROUND((COALESCE(pr.quantite_produite, 0) / p.superficie_parcelle)::numeric, 2)
         ELSE 0
       END
       FROM parcelle_culture pc
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       WHERE pr.id_parcelle_culture = pc.id_parcelle_culture
         AND pr.id_produit = $1
       RETURNING pr.id_produit, pr.quantite_produite, p.superficie_parcelle, pr.rendement_hectare`,
        [idProduit],
      ),
    );

    if (!updated.length) {
      throw new NotFoundException("Production introuvable");
    }

    return {
      ...updated[0],
      message:
        "Rendement par hectare recalculé depuis la quantité produite et la superficie",
    };
  }

  async update(id: number, dto: UpdateProductionDto) {
    const currentRows = await this.dataSource.query(
      "SELECT * FROM production WHERE id_produit = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Production introuvable");
    }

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
        `UPDATE production SET ${assignments} WHERE id_produit = $${fields.length + 1} RETURNING *`,
        [...values, id],
      ),
    );
    const updated = result[0];

    const oldParcelleCulture = Number(currentRows[0].id_parcelle_culture);
    const newParcelleCulture = Number(updated.id_parcelle_culture);
    if (oldParcelleCulture && oldParcelleCulture !== newParcelleCulture) {
      await calculateProductionCostWithDataSource(
        this.dataSource,
        oldParcelleCulture,
        true,
      );
    }
    if (newParcelleCulture) {
      await calculateProductionCostWithDataSource(
        this.dataSource,
        newParcelleCulture,
        true,
      );
    }

    return this.findOne(id);
  }

  async remove(id: number) {
    const currentRows = await this.dataSource.query(
      "SELECT * FROM production WHERE id_produit = $1",
      [id],
    );
    if (!currentRows.length) {
      throw new NotFoundException("Production introuvable");
    }

    const result = returnedRows(
      await this.dataSource.query(
        "DELETE FROM production WHERE id_produit = $1 RETURNING *",
        [id],
      ),
    );
    await calculateProductionCostWithDataSource(
      this.dataSource,
      Number(currentRows[0].id_parcelle_culture),
      true,
    );
    return result[0];
  }
}
