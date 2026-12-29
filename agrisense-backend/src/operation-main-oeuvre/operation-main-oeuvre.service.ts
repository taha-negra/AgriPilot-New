import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import { CreateOperationMainOeuvreDto } from "./dto/create-operation-main-oeuvre.dto";
import { UpdateOperationMainOeuvreDto } from "./dto/update-operation-main-oeuvre.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class OperationMainOeuvreService {
  constructor(private readonly dataSource: DataSource) {}

  private numberOrNull(value: unknown): number | null {
    if (value === undefined || value === null || value === "") return null;
    const number = Number(value);
    return Number.isFinite(number) ? number : null;
  }

  private text(value: unknown): string | null {
    const text = String(value ?? "").trim();
    return text.length ? text : null;
  }

  private async assertSameExploitation(
    idOperation: number,
    cin?: string | null,
  ) {
    if (!cin) return null;
    const rows = await this.dataSource.query(
      `SELECT p.id_exploitation AS operation_exploitation,
              mo.id_exploitation AS main_exploitation,
              mo.id_main_oeuvre,
              mo.nom_mo,
              mo.type_main_oeuvre,
              mo.poste_ou_role,
              mo.cout
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       JOIN main_oeuvre mo ON mo.cin = $2
       WHERE oa.id_operation = $1`,
      [idOperation, cin],
    );
    if (!rows.length) {
      throw new BadRequestException("Opération ou main-d'œuvre introuvable.");
    }
    if (
      Number(rows[0].operation_exploitation) !==
      Number(rows[0].main_exploitation)
    ) {
      throw new BadRequestException(
        "La main-d'œuvre sélectionnée n'appartient pas à l'exploitation de cette opération.",
      );
    }
    return rows[0];
  }

  private prepare(
    dto: CreateOperationMainOeuvreDto | UpdateOperationMainOeuvreDto,
  ) {
    const type = this.text(dto.type_intervenant_snapshot) ?? "permanent";
    if (type === "permanent") {
      throw new BadRequestException(
        "La main-d'œuvre permanente n'est pas imputée dans les opérations. Elle sera traitée comme coût fixe de campagne.",
      );
    }
    const mode = this.text(dto.mode_remuneration) ?? "horaire";
    const tarif = this.numberOrNull(dto.tarif_snapshot) ?? 0;
    const cout = this.numberOrNull(dto.cout_total) ?? 0;
    if (tarif < 0 || cout < 0) {
      throw new BadRequestException(
        "Les tarifs et les coûts de main-d'œuvre ne peuvent pas être négatifs.",
      );
    }
    return {
      id_operation: Number(dto.id_operation),
      cin: this.text(dto.cin),
      id_main_oeuvre: this.numberOrNull(dto.id_main_oeuvre),
      type_intervenant_snapshot: type,
      nom_snapshot: this.text(dto.nom_snapshot),
      tache: this.text(dto.tache) ?? "Autre",
      mode_remuneration: mode,
      tarif_snapshot: tarif,
      duree_heures_imputee: this.numberOrNull(dto.duree_heures_imputee),
      nombre_jours_imputes: this.numberOrNull(dto.nombre_jours_imputes),
      nombre_ouvriers: this.numberOrNull(dto.nombre_ouvriers),
      quantite_facturee: this.numberOrNull(dto.quantite_facturee),
      cout_total: cout,
      remarque: this.text(dto.remarque),
    };
  }

  async create(dto: CreateOperationMainOeuvreDto) {
    const data = this.prepare(dto);
    const worker = await this.assertSameExploitation(
      data.id_operation,
      data.cin,
    );
    const result = await this.dataSource.query(
      `INSERT INTO operation_main_oeuvre
       (id_operation, cin, id_main_oeuvre, type_intervenant_snapshot, nom_snapshot, tache, mode_remuneration, tarif_snapshot, duree_heures_imputee, nombre_jours_imputes, nombre_ouvriers, quantite_facturee, cout_total, remarque)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14)
       RETURNING *`,
      [
        data.id_operation,
        data.cin,
        data.id_main_oeuvre ?? worker?.id_main_oeuvre ?? null,
        data.type_intervenant_snapshot,
        data.nom_snapshot ?? worker?.nom_mo ?? null,
        data.tache,
        data.mode_remuneration,
        data.tarif_snapshot,
        data.duree_heures_imputee,
        data.nombre_jours_imputes,
        data.nombre_ouvriers,
        data.quantite_facturee,
        data.cout_total,
        data.remarque,
      ],
    );
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      data.id_operation,
    );
    return { operation_main_oeuvre: result[0], cout_operation: cout };
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT omo.*, p.id_exploitation, oa.type_operation, mo.nom_mo, mo.poste_ou_role
       FROM operation_main_oeuvre omo
       LEFT JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
       ORDER BY omo.id_operation DESC, omo.id_operation_main_oeuvre`,
    );
  }

  async findByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT omo.*, p.id_exploitation, oa.type_operation, mo.nom_mo, mo.poste_ou_role
       FROM operation_main_oeuvre omo
       LEFT JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
       LEFT JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
       WHERE omo.id_operation = $1
       ORDER BY omo.id_operation_main_oeuvre`,
      [idOperation],
    );
  }

  async updateLine(id: number, dto: UpdateOperationMainOeuvreDto) {
    const existing = await this.dataSource.query(
      "SELECT * FROM operation_main_oeuvre WHERE id_operation_main_oeuvre = $1",
      [id],
    );
    if (!existing.length) {
      throw new NotFoundException("Affectation main-d'œuvre introuvable");
    }
    const data = this.prepare({
      ...existing[0],
      ...dto,
      id_operation: existing[0].id_operation,
    });
    const worker = await this.assertSameExploitation(
      data.id_operation,
      data.cin,
    );
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE operation_main_oeuvre
       SET cin = $1,
           id_main_oeuvre = $2,
           type_intervenant_snapshot = $3,
           nom_snapshot = $4,
           tache = $5,
           mode_remuneration = $6,
           tarif_snapshot = $7,
           duree_heures_imputee = $8,
           nombre_jours_imputes = $9,
           nombre_ouvriers = $10,
           quantite_facturee = $11,
           cout_total = $12,
           remarque = $13
       WHERE id_operation_main_oeuvre = $14
       RETURNING *`,
        [
          data.cin,
          data.id_main_oeuvre ?? worker?.id_main_oeuvre ?? null,
          data.type_intervenant_snapshot,
          data.nom_snapshot ?? worker?.nom_mo ?? null,
          data.tache,
          data.mode_remuneration,
          data.tarif_snapshot,
          data.duree_heures_imputee,
          data.nombre_jours_imputes,
          data.nombre_ouvriers,
          data.quantite_facturee,
          data.cout_total,
          data.remarque,
          id,
        ],
      ),
    );
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      data.id_operation,
    );
    return { operation_main_oeuvre: result[0], cout_operation: cout };
  }

  async update(
    idOperation: number,
    cin: string,
    dto: UpdateOperationMainOeuvreDto,
  ) {
    const rows = await this.dataSource.query(
      `SELECT id_operation_main_oeuvre
       FROM operation_main_oeuvre
       WHERE id_operation = $1 AND cin = $2
       ORDER BY id_operation_main_oeuvre
       LIMIT 1`,
      [idOperation, cin],
    );
    if (!rows.length) {
      throw new NotFoundException("Affectation main-d'œuvre introuvable");
    }
    return this.updateLine(Number(rows[0].id_operation_main_oeuvre), dto);
  }

  async removeLine(id: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM operation_main_oeuvre
       WHERE id_operation_main_oeuvre = $1
       RETURNING *`,
        [id],
      ),
    );
    const row = result[0];
    if (!row) {
      throw new NotFoundException("Affectation main-d'œuvre introuvable");
    }
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      Number(row.id_operation),
    );
    return { operation_main_oeuvre: row, cout_operation: cout };
  }

  async remove(idOperation: number, cin: string) {
    const rows = await this.dataSource.query(
      `SELECT id_operation_main_oeuvre
       FROM operation_main_oeuvre
       WHERE id_operation = $1 AND cin = $2
       ORDER BY id_operation_main_oeuvre
       LIMIT 1`,
      [idOperation, cin],
    );
    if (!rows.length) {
      throw new NotFoundException("Affectation main-d'œuvre introuvable");
    }
    return this.removeLine(Number(rows[0].id_operation_main_oeuvre));
  }
}
