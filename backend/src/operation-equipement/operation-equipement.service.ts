import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { calculateOperationCostWithDataSource } from "../common/costs";
import { CreateOperationEquipementDto } from "./dto/create-operation-equipement.dto";
import { UpdateOperationEquipementDto } from "./dto/update-operation-equipement.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class OperationEquipementService {
  constructor(private readonly dataSource: DataSource) {}

  private async assertSameExploitation(idOperation: number, idEm: number) {
    const rows = await this.dataSource.query(
      `SELECT p.id_exploitation AS operation_exploitation, em.id_exploitation AS equipement_exploitation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       JOIN equipement_materiel em ON em.id_em = $2
       WHERE oa.id_operation = $1`,
      [idOperation, idEm],
    );
    if (!rows.length) {
      throw new BadRequestException("Opération ou équipement introuvable.");
    }
    if (
      Number(rows[0].operation_exploitation) !==
      Number(rows[0].equipement_exploitation)
    ) {
      throw new BadRequestException(
        "L'équipement sélectionné n'appartient pas à l'exploitation de cette opération.",
      );
    }
  }

  async create(dto: CreateOperationEquipementDto) {
    await this.assertSameExploitation(dto.id_operation, dto.id_em);
    const result = await this.dataSource.query(
      `INSERT INTO operation_equipement (id_operation, id_em) VALUES ($1, $2) RETURNING *`,
      [dto.id_operation, dto.id_em],
    );
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      dto.id_operation,
    );
    return { operation_equipement: result[0], cout_operation: cout };
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT oe.id_operation, oe.id_em, em.id_exploitation, COALESCE(oa.duree_operation, 0) AS duree_utilisation, em.type_em, em.cout_utilisation, (COALESCE(oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)) AS cout_total_equipement FROM operation_equipement oe LEFT JOIN operation_agricole oa ON oa.id_operation = oe.id_operation LEFT JOIN equipement_materiel em ON em.id_em = oe.id_em ORDER BY oe.id_operation, oe.id_em`,
    );
  }

  async findByOperation(idOperation: number) {
    return this.dataSource.query(
      `SELECT oe.id_operation, oe.id_em, em.id_exploitation, COALESCE(oa.duree_operation, 0) AS duree_utilisation, em.type_em, em.cout_utilisation, (COALESCE(oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)) AS cout_total_equipement FROM operation_equipement oe LEFT JOIN operation_agricole oa ON oa.id_operation = oe.id_operation LEFT JOIN equipement_materiel em ON em.id_em = oe.id_em WHERE oe.id_operation = $1 ORDER BY oe.id_em`,
      [idOperation],
    );
  }

  async update(
    idOperation: number,
    idEm: number,
    dto: UpdateOperationEquipementDto,
  ) {
    await this.assertSameExploitation(idOperation, idEm);
    const result = await this.dataSource.query(
      `SELECT * FROM operation_equipement WHERE id_operation = $1 AND id_em = $2`,
      [idOperation, idEm],
    );
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      idOperation,
    );
    if (!result[0]) {
      throw new NotFoundException("Affectation équipement introuvable");
    }
    return { operation_equipement: result[0], cout_operation: cout };
  }

  async remove(idOperation: number, idEm: number) {
    const result = returnedRows(
      await this.dataSource.query(
        `DELETE FROM operation_equipement WHERE id_operation = $1 AND id_em = $2 RETURNING *`,
        [idOperation, idEm],
      ),
    );
    const cout = await calculateOperationCostWithDataSource(
      this.dataSource,
      idOperation,
    );
    if (!result[0]) {
      throw new NotFoundException("Affectation équipement introuvable");
    }
    return { operation_equipement: result[0], cout_operation: cout };
  }
}
