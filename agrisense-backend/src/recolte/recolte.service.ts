import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { CreateRecolteDto } from "./dto/create-recolte.dto";
import { UpdateRecolteDto } from "./dto/update-recolte.dto";
import { campaignAt } from "../common/campaigns";

@Injectable()
export class RecolteService {
  constructor(private readonly dataSource: DataSource) {}

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  private cleanText(value: unknown): string | null {
    if (typeof value !== "string") return value == null ? null : String(value);
    const cleaned = value.trim();
    return cleaned.length > 0 ? cleaned : null;
  }

  private lotPrefixFromCulture(culture: string): string {
    const normalized = culture
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .toUpperCase()
      .replace(/[^A-Z]/g, "");
    return normalized.slice(0, 3).padEnd(3, "X");
  }

  private async generateLotNumber(
    culture: string,
    year: number,
    idExploitation: number,
    executor: { query: (sql: string, params?: any[]) => Promise<any> },
  ): Promise<string> {
    const prefix = this.lotPrefixFromCulture(culture);
    const exploitationPart = `E${String(idExploitation).padStart(4, "0")}`;
    const pattern = `${prefix}-${year}-${exploitationPart}-%`;
    const rows = await executor.query(
      `SELECT numero_lot FROM lot_recolte WHERE numero_lot LIKE $1`,
      [pattern],
    );
    let maxSeq = 0;
    for (const row of Array.isArray(rows) ? rows : []) {
      const lot = String(row?.numero_lot ?? "");
      const match = lot.match(/-(\d+)$/);
      if (!match) continue;
      const seq = parseInt(match[1], 10);
      if (!Number.isNaN(seq)) maxSeq = Math.max(maxSeq, seq);
    }
    return `${prefix}-${year}-${exploitationPart}-${String(maxSeq + 1).padStart(3, "0")}`;
  }

  private async getParcelCultureContext(
    idParcelle: number,
    idParcelleCulture: number | null,
  ) {
    const rows = await this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.nom_parcelle,
         p.id_exploitation,
         pc.id_parcelle_culture,
         pc.nom_culture,
         pc.variete
       FROM parcelle p
       LEFT JOIN LATERAL (
         SELECT pc.id_parcelle_culture, cu.nom_culture, cu.variete
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
           AND pc.id_parcelle_culture = COALESCE($2::int, pc.id_parcelle_culture)
         ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) pc ON TRUE
       WHERE p.id_parcelle = $1`,
      [idParcelle, idParcelleCulture],
    );
    const row = this.firstRow(rows);
    if (!row) {
      throw new NotFoundException("Parcelle introuvable.");
    }
    if (!this.cleanText(row.nom_culture)) {
      throw new BadRequestException(
        "Aucune culture active n'est associée à cette parcelle. Il est impossible d'enregistrer une récolte sans connaître le produit concerné.",
      );
    }
    return row;
  }

  async create(dto: CreateRecolteDto) {
    const dateRecolte =
      dto.date_recolte ?? new Date().toISOString().split("T")[0];
    const context = await this.getParcelCultureContext(
      dto.id_parcelle,
      await campaignAt(this.dataSource, dto.id_parcelle, dateRecolte),
    );
    const culture = this.cleanText(context.nom_culture)!;
    const variete = this.cleanText(context.variete);

    return this.dataSource.transaction(async (manager) => {
      // Insert recolte
      const recolteResult = await manager.query(
        `INSERT INTO recolte (
           id_exploitation, id_parcelle, id_parcelle_culture,
           culture_snapshot, variete_snapshot,
           quantite_recoltee, unite_recolte, mode_recolte, qualite,
           date_recolte, remarque
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
         RETURNING *`,
        [
          context.id_exploitation,
          dto.id_parcelle,
          context.id_parcelle_culture ?? null,
          culture,
          variete,
          dto.quantite_recoltee,
          dto.unite_recolte,
          this.cleanText(dto.mode_recolte),
          this.cleanText(dto.qualite),
          dateRecolte,
          this.cleanText(dto.remarque),
        ],
      );
      const recolte = this.firstRow(recolteResult);
      const idRecolte = recolte.id_recolte;

      // Lock to prevent concurrent lot number generation
      await manager.query(
        `LOCK TABLE lot_recolte IN SHARE ROW EXCLUSIVE MODE`,
      );

      // Generate lot number
      const year = new Date(dateRecolte).getFullYear();
      const lotNumber = await this.generateLotNumber(
        culture,
        year,
        Number(context.id_exploitation),
        manager,
      );

      // Insert lot_recolte
      const lotResult = await manager.query(
        `INSERT INTO lot_recolte (
           id_recolte, id_parcelle, id_exploitation, numero_lot,
           culture_snapshot, variete_snapshot,
           quantite_initiale, quantite_restante, unite, qualite,
           date_recolte, remarque
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, $7, $8, $9, $10, $11)
         RETURNING *`,
        [
          idRecolte,
          dto.id_parcelle,
          context.id_exploitation,
          lotNumber,
          culture,
          variete,
          dto.quantite_recoltee,
          dto.unite_recolte,
          this.cleanText(dto.qualite),
          dateRecolte,
          this.cleanText(dto.remarque),
        ],
      );
      const lot = this.firstRow(lotResult);

      return { recolte, lot };
    });
  }

  async createFromOperation(
    idOperation: number,
    details: {
      quantite_recoltee: number;
      unite_recolte: string;
      mode_recolte?: string;
    },
    executor?: { query: (sql: string, params?: any[]) => Promise<any> },
  ) {
    // If no transaction executor provided, wrap in a transaction
    if (!executor) {
      return this.dataSource.transaction(async (manager) => {
        return this.createFromOperation(idOperation, details, manager);
      });
    }

    const exec = executor;
    const opRows = await exec.query(
      `SELECT o.id_operation,
              o.id_parcelle,
              o.id_parcelle_culture,
              p.id_exploitation,
              o.surface_concernee,
              o.date_operation,
              o.categorie_operation
       FROM operation_agricole o
       LEFT JOIN parcelle p ON p.id_parcelle = o.id_parcelle
       WHERE o.id_operation = $1`,
      [idOperation],
    );
    const op = this.firstRow(opRows);
    if (!op || this.normalizeCategory(op.categorie_operation) !== "recolte") {
      throw new NotFoundException("Opération de récolte introuvable.");
    }

    const context = await this.getParcelCultureContext(
      op.id_parcelle,
      op.id_parcelle_culture ?? null,
    );
    const dateRecolte =
      op.date_operation ?? new Date().toISOString().split("T")[0];
    const culture = this.cleanText(context.nom_culture)!;
    const variete = this.cleanText(context.variete);

    // Lock to prevent concurrent lot number generation
    await exec.query(
      `LOCK TABLE lot_recolte IN SHARE ROW EXCLUSIVE MODE`,
    );

    const recolteResult = await exec.query(
      `INSERT INTO recolte (
         id_exploitation, id_parcelle, id_parcelle_culture, id_operation,
         culture_snapshot, variete_snapshot,
         quantite_recoltee, unite_recolte, mode_recolte,
         date_recolte
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       RETURNING *`,
      [
        context.id_exploitation,
        op.id_parcelle,
        context.id_parcelle_culture ?? null,
        idOperation,
        culture,
        variete,
        details.quantite_recoltee,
        details.unite_recolte,
        this.cleanText(details.mode_recolte),
        dateRecolte,
      ],
    );
    const recolte = this.firstRow(recolteResult);

    const year = new Date(dateRecolte).getFullYear();
    const lotNumber = await this.generateLotNumber(
      culture,
      year,
      Number(context.id_exploitation),
      exec,
    );

    const lotResult = await exec.query(
      `INSERT INTO lot_recolte (
         id_recolte, id_parcelle, id_exploitation, numero_lot,
         culture_snapshot, variete_snapshot,
         quantite_initiale, quantite_restante, unite,
         date_recolte
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $7, $8, $9)
       RETURNING *`,
      [
        recolte.id_recolte,
        op.id_parcelle,
        context.id_exploitation,
        lotNumber,
        culture,
        variete,
        details.quantite_recoltee,
        details.unite_recolte,
        dateRecolte,
      ],
    );
    const lot = this.firstRow(lotResult);

    return { recolte, lot };
  }

  private normalizeCategory(value: unknown): string {
    return String(value ?? "")
      .trim()
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "");
  }

  private async findByOperation(
    idOperation: number,
    executor: { query: (sql: string, params?: any[]) => Promise<any> },
  ) {
    const rows = await executor.query(
      `SELECT r.*, l.id_lot_recolte, l.quantite_initiale, l.quantite_restante, l.unite AS unite_lot
       FROM recolte r
       LEFT JOIN lot_recolte l ON l.id_recolte = r.id_recolte
       WHERE r.id_operation = $1
       ORDER BY r.id_recolte DESC
       LIMIT 1`,
      [idOperation],
    );
    return this.firstRow(rows);
  }

  private async assertNoSalesOnRecolte(
    idRecolte: number,
    executor: { query: (sql: string, params?: any[]) => Promise<any> },
  ) {
    const salesCheck = await executor.query(
      `SELECT COUNT(*) AS count
       FROM vente
       WHERE id_recolte = $1
          OR id_lot_recolte IN (
            SELECT id_lot_recolte FROM lot_recolte WHERE id_recolte = $1
          )`,
      [idRecolte],
    );
    if (parseInt(this.firstRow(salesCheck)?.count ?? "0", 10) > 0) {
      throw new BadRequestException(
        "Impossible de modifier le stock de récolte : des ventes y sont associées.",
      );
    }
  }

  async syncFromOperation(
    idOperation: number,
    details: {
      quantite_recoltee: number;
      unite_recolte: string;
      mode_recolte?: string;
    },
    executor?: { query: (sql: string, params?: any[]) => Promise<any> },
  ) {
    const exec = executor ?? this.dataSource;
    const existing = await this.findByOperation(idOperation, exec);
    if (!existing) {
      return this.createFromOperation(idOperation, details, exec);
    }

    await this.assertNoSalesOnRecolte(Number(existing.id_recolte), exec);

    const quantity = Number(details.quantite_recoltee);
    if (!Number.isFinite(quantity) || quantity <= 0) {
      throw new BadRequestException(
        "La quantité récoltée doit être supérieure à 0 pour alimenter le stock de production.",
      );
    }
    const unit = this.cleanText(details.unite_recolte) ?? "kg";
    const remaining = Number(
      existing.quantite_restante ?? existing.quantite_initiale ?? 0,
    );
    const initial = Number(existing.quantite_initiale ?? remaining);
    const alreadySold = Math.max(0, initial - remaining);
    const newRemaining = quantity - alreadySold;
    if (newRemaining < 0) {
      throw new BadRequestException(
        "Impossible de réduire la quantité récoltée sous la quantité déjà vendue.",
      );
    }

    const recolteRows = await exec.query(
      `UPDATE recolte
       SET quantite_recoltee = $1,
           unite_recolte = $2,
           mode_recolte = $3,
           id_parcelle_culture = COALESCE(
             (SELECT oa.id_parcelle_culture FROM operation_agricole oa
              WHERE oa.id_operation = recolte.id_operation),
             id_parcelle_culture
           ),
           updated_at = CURRENT_TIMESTAMP
       WHERE id_recolte = $4
       RETURNING *`,
      [
        quantity,
        unit,
        this.cleanText(details.mode_recolte),
        existing.id_recolte,
      ],
    );
    await exec.query(
      `UPDATE lot_recolte
       SET quantite_initiale = $1,
           quantite_restante = $2,
           unite = $3,
           updated_at = CURRENT_TIMESTAMP
       WHERE id_recolte = $4`,
      [quantity, newRemaining, unit, existing.id_recolte],
    );
    return { recolte: this.firstRow(recolteRows) };
  }

  async removeByOperation(
    idOperation: number,
    executor?: { query: (sql: string, params?: any[]) => Promise<any> },
  ) {
    const exec = executor ?? this.dataSource;
    const existing = await this.findByOperation(idOperation, exec);
    if (!existing) return { removed: false };
    await this.assertNoSalesOnRecolte(Number(existing.id_recolte), exec);
    await exec.query(`DELETE FROM lot_recolte WHERE id_recolte = $1`, [
      existing.id_recolte,
    ]);
    await exec.query(`DELETE FROM recolte WHERE id_recolte = $1`, [
      existing.id_recolte,
    ]);
    return { removed: true };
  }

  async findAll() {
    return this.dataSource.query(
      `SELECT r.*, l.id_lot_recolte, l.numero_lot, l.quantite_restante, l.statut
       FROM recolte r
       LEFT JOIN lot_recolte l ON l.id_recolte = r.id_recolte
       ORDER BY r.date_recolte DESC, r.id_recolte DESC`,
    );
  }

  async findOne(id: number) {
    const rows = await this.dataSource.query(
      `SELECT r.*, l.id_lot_recolte, l.numero_lot, l.quantite_restante, l.statut
       FROM recolte r
       LEFT JOIN lot_recolte l ON l.id_recolte = r.id_recolte
       WHERE r.id_recolte = $1`,
      [id],
    );
    const row = this.firstRow(rows);
    if (!row) throw new NotFoundException("Récolte introuvable.");
    return row;
  }

  async findByParcelle(idParcelle: number) {
    return this.dataSource.query(
      `SELECT r.*, l.id_lot_recolte, l.numero_lot, l.quantite_restante, l.statut
       FROM recolte r
       LEFT JOIN lot_recolte l ON l.id_recolte = r.id_recolte
       WHERE r.id_parcelle = $1
       ORDER BY r.date_recolte DESC, r.id_recolte DESC`,
      [idParcelle],
    );
  }

  async findByExploitation(idExploitation: number) {
    return this.dataSource.query(
      `SELECT r.*, l.id_lot_recolte, l.numero_lot, l.quantite_restante, l.statut
       FROM recolte r
       LEFT JOIN lot_recolte l ON l.id_recolte = r.id_recolte
       WHERE r.id_exploitation = $1
       ORDER BY r.date_recolte DESC, r.id_recolte DESC`,
      [idExploitation],
    );
  }

  async update(id: number, dto: UpdateRecolteDto) {
    const existing = await this.findOne(id);
    if (!existing) throw new NotFoundException("Récolte introuvable.");

    // Une recolte vendue via son lot ne doit plus changer retroactivement.
    await this.assertNoSalesOnRecolte(id, this.dataSource);

    const fields: string[] = [];
    const values: any[] = [];
    let idx = 1;

    if (dto.quantite_recoltee !== undefined) {
      fields.push(`quantite_recoltee = $${idx++}`);
      values.push(dto.quantite_recoltee);
    }
    if (dto.unite_recolte !== undefined) {
      fields.push(`unite_recolte = $${idx++}`);
      values.push(dto.unite_recolte);
    }
    if (dto.mode_recolte !== undefined) {
      fields.push(`mode_recolte = $${idx++}`);
      values.push(this.cleanText(dto.mode_recolte));
    }
    if (dto.qualite !== undefined) {
      fields.push(`qualite = $${idx++}`);
      values.push(this.cleanText(dto.qualite));
    }
    if (dto.date_recolte !== undefined) {
      fields.push(`date_recolte = $${idx++}`);
      values.push(dto.date_recolte);
    }
    if (dto.remarque !== undefined) {
      fields.push(`remarque = $${idx++}`);
      values.push(this.cleanText(dto.remarque));
    }

    if (fields.length === 0) {
      return { recolte: existing };
    }

    fields.push(`updated_at = CURRENT_TIMESTAMP`);
    values.push(id);

    const result = await this.dataSource.query(
      `UPDATE recolte SET ${fields.join(", ")} WHERE id_recolte = $${idx} RETURNING *`,
      values,
    );
    const recolte = this.firstRow(result);

    // Also update lot_recolte quantities if changed
    if (dto.quantite_recoltee !== undefined) {
      await this.dataSource.query(
        `UPDATE lot_recolte SET quantite_initiale = $1, quantite_restante = $1 WHERE id_recolte = $2`,
        [dto.quantite_recoltee, id],
      );
    }

    return { recolte };
  }

  async remove(id: number) {
    const existing = await this.findOne(id);
    if (!existing) throw new NotFoundException("Récolte introuvable.");

    await this.assertNoSalesOnRecolte(id, this.dataSource);

    await this.dataSource.query(
      `DELETE FROM lot_recolte WHERE id_recolte = $1`,
      [id],
    );
    await this.dataSource.query(`DELETE FROM recolte WHERE id_recolte = $1`, [
      id,
    ]);
    return { message: "Récolte supprimée." };
  }
}
