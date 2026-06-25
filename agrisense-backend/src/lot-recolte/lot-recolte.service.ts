import { BadRequestException, Injectable, NotFoundException } from "@nestjs/common";
import { DataSource } from "typeorm";

@Injectable()
export class LotRecolteService {
  constructor(private readonly dataSource: DataSource) {}

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  async findAll(filters?: { statut?: string; id_exploitation?: number }) {
    const conditions: string[] = [];
    const values: any[] = [];
    let idx = 1;

    if (filters?.statut) {
      conditions.push(`statut = $${idx++}`);
      values.push(filters.statut);
    }
    if (filters?.id_exploitation) {
      conditions.push(`id_exploitation = $${idx++}`);
      values.push(filters.id_exploitation);
    }

    const where = conditions.length > 0 ? `WHERE ${conditions.join(" AND ")}` : "";

    return this.dataSource.query(
      `SELECT l.*, r.date_recolte AS recolte_date, p.nom_parcelle
       FROM lot_recolte l
       LEFT JOIN recolte r ON r.id_recolte = l.id_recolte
       LEFT JOIN parcelle p ON p.id_parcelle = l.id_parcelle
       ${where}
       ORDER BY l.date_recolte DESC, l.id_lot_recolte DESC`,
      values,
    );
  }

  async findOne(id: number) {
    const rows = await this.dataSource.query(
      `SELECT l.*, r.date_recolte AS recolte_date, p.nom_parcelle
       FROM lot_recolte l
       LEFT JOIN recolte r ON r.id_recolte = l.id_recolte
       LEFT JOIN parcelle p ON p.id_parcelle = l.id_parcelle
       WHERE l.id_lot_recolte = $1`,
      [id],
    );
    const row = this.firstRow(rows);
    if (!row) throw new NotFoundException("Lot de recolte introuvable.");
    return row;
  }

  async findByParcelle(idParcelle: number) {
    return this.dataSource.query(
      `SELECT l.*, r.date_recolte AS recolte_date, p.nom_parcelle
       FROM lot_recolte l
       LEFT JOIN recolte r ON r.id_recolte = l.id_recolte
       LEFT JOIN parcelle p ON p.id_parcelle = l.id_parcelle
       WHERE l.id_parcelle = $1
       ORDER BY l.date_recolte DESC, l.id_lot_recolte DESC`,
      [idParcelle],
    );
  }

  async findByExploitation(idExploitation: number) {
    return this.dataSource.query(
      `SELECT l.*, r.date_recolte AS recolte_date, p.nom_parcelle
       FROM lot_recolte l
       LEFT JOIN recolte r ON r.id_recolte = l.id_recolte
       LEFT JOIN parcelle p ON p.id_parcelle = l.id_parcelle
       WHERE l.id_exploitation = $1
       ORDER BY l.date_recolte DESC, l.id_lot_recolte DESC`,
      [idExploitation],
    );
  }

  async findVentesByLot(idLot: number) {
    return this.dataSource.query(
      `SELECT v.*,
        COALESCE(v.montant_total_recu_mad, COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0)) AS montant_total_effectif,
        COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire) AS prix_unitaire_effectif
       FROM vente v
       WHERE v.id_lot_recolte = $1
       ORDER BY v.date_vente DESC`,
      [idLot],
    );
  }

  async canSell(idLot: number, quantite: number): Promise<boolean> {
    const rows = await this.dataSource.query(
      `SELECT quantite_restante FROM lot_recolte WHERE id_lot_recolte = $1`,
      [idLot],
    );
    const row = this.firstRow(rows);
    if (!row) return false;
    return parseFloat(row.quantite_restante) >= quantite;
  }

  async consume(idLot: number, quantite: number) {
    const lot = await this.findOne(idLot);
    const restante = parseFloat(lot.quantite_restante);
    if (restante < quantite) {
      throw new BadRequestException(
        `Stock insuffisant pour cette vente. Restant : ${restante} ${lot.unite}`,
      );
    }

    const nouvelleRestante = restante - quantite;
    let statut: string;
    if (nouvelleRestante <= 0) {
      statut = "epuise";
    } else if (nouvelleRestante < parseFloat(lot.quantite_initiale)) {
      statut = "partiellement_vendu";
    } else {
      statut = "disponible";
    }

    await this.dataSource.query(
      `UPDATE lot_recolte
       SET quantite_restante = $1, statut = $2, updated_at = CURRENT_TIMESTAMP
       WHERE id_lot_recolte = $3`,
      [nouvelleRestante, statut, idLot],
    );

    return { quantite_restante: nouvelleRestante, statut };
  }

  async restore(idLot: number, quantite: number) {
    const lot = await this.findOne(idLot);
    const initiale = parseFloat(lot.quantite_initiale);
    const restante = parseFloat(lot.quantite_restante);
    const nouvelleRestante = Math.min(restante + quantite, initiale);

    let statut: string;
    if (nouvelleRestante >= initiale) {
      statut = "disponible";
    } else if (nouvelleRestante > 0) {
      statut = "partiellement_vendu";
    } else {
      statut = "epuise";
    }

    await this.dataSource.query(
      `UPDATE lot_recolte
       SET quantite_restante = $1, statut = $2, updated_at = CURRENT_TIMESTAMP
       WHERE id_lot_recolte = $3`,
      [nouvelleRestante, statut, idLot],
    );

    return { quantite_restante: nouvelleRestante, statut };
  }

  async getResume(idLot: number) {
    const lot = await this.findOne(idLot);
    const venteRows = await this.dataSource.query(
      `SELECT
         COALESCE(SUM(quantite_vendue), 0) AS quantite_vendue_totale,
         COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) AS chiffre_affaires
       FROM vente
       WHERE id_lot_recolte = $1`,
      [idLot],
    );
    const vente = venteRows[0];
    return {
      lot,
      quantite_vendue_totale: parseFloat(vente.quantite_vendue_totale),
      quantite_restante: parseFloat(lot.quantite_restante),
      chiffre_affaires: parseFloat(vente.chiffre_affaires),
    };
  }
}
