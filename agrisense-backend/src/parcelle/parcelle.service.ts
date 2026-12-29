import {
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { prepareAtStart, runOnce } from "../common/utils/once";
import { CreateParcelleDto } from "./dto/create-parcelle.dto";
import { UpdateParcelleDto } from "./dto/update-parcelle.dto";

@Injectable()
export class ParcelleService implements OnModuleInit {
  private readonly logger = new Logger(ParcelleService.name);
  private readonly createColumns = [
    "id_exploitation",
    "nom_parcelle",
    "superficie_parcelle",
    "type_sol",
    "methode_irrigation",
    "coordonnees_polygone",
  ];
  private readonly updateColumns = [
    "id_exploitation",
    "nom_parcelle",
    "superficie_parcelle",
    "type_sol",
    "methode_irrigation",
    "coordonnees_polygone",
  ];

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureParcelleCultureSchema());
  }

  private readonly ensureParcelleCultureSchema = runOnce(() =>
    this.dataSource.query(
        `ALTER TABLE parcelle_culture
         ADD COLUMN IF NOT EXISTS precedent_cultural VARCHAR(120),
         ADD COLUMN IF NOT EXISTS campagne VARCHAR(120),
         ADD COLUMN IF NOT EXISTS statut_campagne VARCHAR(30) DEFAULT 'EN_COURS',
         ADD COLUMN IF NOT EXISTS date_cloture TIMESTAMP,
         ADD COLUMN IF NOT EXISTS cloturee_par VARCHAR(120),
         ADD COLUMN IF NOT EXISTS commentaire_cloture TEXT,
         ADD COLUMN IF NOT EXISTS statut_donnees_cloture VARCHAR(80),
         ADD COLUMN IF NOT EXISTS resultats_a_recalculer BOOLEAN DEFAULT FALSE`,
      ),
  );

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const data = { ...dto };
    if (
      Object.prototype.hasOwnProperty.call(data, "coordonnees_polygone") &&
      data.coordonnees_polygone !== undefined &&
      data.coordonnees_polygone !== null
    ) {
      data.coordonnees_polygone = JSON.stringify(data.coordonnees_polygone);
    }
    return data;
  }

  private firstRow(result: any): any {
    const first = Array.isArray(result) ? result[0] : result?.rows;
    return Array.isArray(first) ? first[0] : first;
  }

  async create(dto: CreateParcelleDto) {
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO parcelle (id_exploitation, nom_parcelle, superficie_parcelle, type_sol, methode_irrigation, coordonnees_polygone) VALUES ($1, $2, $3, $4, $5, $6) RETURNING *`,
      values,
    );
    const created = this.firstRow(result);
    this.logger.log(
      `Parcelle creee: id=${created?.id_parcelle} exploitation=${created?.id_exploitation}`,
    );
    return created;
  }

  async findAll() {
    await this.ensureParcelleCultureSchema();
    return this.dataSource.query(
      `SELECT p.*, e.nom_exploitation, c.id_parcelle_culture, c.nom_culture, c.variete,
              c.precedent_cultural, c.campagne, c.statut_campagne, c.date_cloture,
              c.statut_donnees_cloture, c.resultats_a_recalculer
       FROM parcelle p
       LEFT JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN LATERAL (
         SELECT pc.id_parcelle_culture, cu.nom_culture, cu.variete,
                pc.precedent_cultural, pc.campagne, pc.statut_campagne,
                pc.date_cloture, pc.statut_donnees_cloture,
                pc.resultats_a_recalculer
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) c ON TRUE
       ORDER BY p.id_parcelle`,
    );
  }

  async findByExploitation(idExploitation: number) {
    await this.ensureParcelleCultureSchema();
    return this.dataSource.query(
      `SELECT p.*, e.nom_exploitation, c.id_parcelle_culture, c.nom_culture, c.variete,
              c.precedent_cultural, c.campagne, c.statut_campagne, c.date_cloture,
              c.statut_donnees_cloture, c.resultats_a_recalculer
       FROM parcelle p
       LEFT JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       LEFT JOIN LATERAL (
         SELECT pc.id_parcelle_culture, cu.nom_culture, cu.variete,
                pc.precedent_cultural, pc.campagne, pc.statut_campagne,
                pc.date_cloture, pc.statut_donnees_cloture,
                pc.resultats_a_recalculer
         FROM parcelle_culture pc
         LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) c ON TRUE
       WHERE p.id_exploitation = $1
       ORDER BY p.id_parcelle`,
      [idExploitation],
    );
  }

  async findOne(id: number) {
    const result = await this.dataSource.query(
      `SELECT * FROM parcelle WHERE id_parcelle = $1`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle introuvable");
    }
    return row;
  }

  /**
   * Calcule la superficie exacte de la parcelle a partir de la colonne
   * geographique `geom` (peuplee automatiquement par le trigger PostGIS).
   * Retourne la superficie en metres carres et en hectares, plus la valeur
   * saisie manuellement par l'utilisateur, pour comparaison.
   */
  async computeSurfacePostgis(id: number) {
    const result = await this.dataSource.query(
      `SELECT
         p.id_parcelle,
         p.nom_parcelle,
         p.superficie_parcelle AS surface_saisie_ha,
         ST_Area(p.geom) AS surface_postgis_m2,
         ROUND((ST_Area(p.geom) / 10000)::numeric, 4) AS surface_postgis_ha,
         (p.geom IS NOT NULL) AS geom_set
       FROM parcelle p
       WHERE p.id_parcelle = $1`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle introuvable");
    }
    return row;
  }

  async update(id: number, dto: UpdateParcelleDto) {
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
      `UPDATE parcelle SET ${assignments} WHERE id_parcelle = $${fields.length + 1} RETURNING *`,
      [...values, id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle introuvable");
    }
    return row;
  }

  async remove(id: number) {
    const result = await this.dataSource.query(
      `DELETE FROM parcelle WHERE id_parcelle = $1 RETURNING *`,
      [id],
    );
    const row = this.firstRow(result);
    if (!row) {
      throw new NotFoundException("Parcelle introuvable");
    }
    return row;
  }
}
