import {
  BadRequestException,
  Injectable,
  NotFoundException,
  OnModuleInit,
  Logger,
} from "@nestjs/common";
import { DataSource } from "typeorm";
import { prepareAtStart } from "../common/utils/once";
import { CreateMainOeuvreDto } from "./dto/create-main-oeuvre.dto";
import { UpdateMainOeuvreDto } from "./dto/update-main-oeuvre.dto";
import { returnedRows } from "../common/utils/returned-rows";

@Injectable()
export class MainOeuvreService implements OnModuleInit {
  private readonly logger = new Logger(MainOeuvreService.name);
  private readonly createColumns = [
    "cin",
    "id_exploitation",
    "nom_mo",
    "type_mo",
    "poste",
    "cout",
    "type_main_oeuvre",
    "categorie_main_oeuvre",
    "nom",
    "prenom",
    "telephone",
    "fonction",
    "fonction_autre",
    "poste_ou_role",
    "date_debut",
    "date_entree",
    "salaire_mensuel",
    "salaire_mensuel_mad",
    "cotisations_sociales_mensuelles_mad",
    "heures_mensuelles_reference",
    "cout_horaire_direct",
    "cout_horaire_calcule",
    "mode_calcul_cout_horaire",
    "cout_horaire_calcule_mad_h",
    "cout_horaire_personnalise_mad_h",
    "cout_horaire_retenu_mad_h",
    "declare_cnss",
    "numero_cnss",
    "date_affiliation_cnss",
    "mode_remuneration_defaut",
    "tarif_defaut",
    "tache_habituelle",
    "actif",
    "remarque",
    "photo_url",
  ];
  private readonly updateColumns = [
    "id_exploitation",
    "nom_mo",
    "type_mo",
    "poste",
    "cout",
    "type_main_oeuvre",
    "categorie_main_oeuvre",
    "nom",
    "prenom",
    "telephone",
    "fonction",
    "fonction_autre",
    "poste_ou_role",
    "date_debut",
    "date_entree",
    "salaire_mensuel",
    "salaire_mensuel_mad",
    "cotisations_sociales_mensuelles_mad",
    "heures_mensuelles_reference",
    "cout_horaire_direct",
    "cout_horaire_calcule",
    "mode_calcul_cout_horaire",
    "cout_horaire_calcule_mad_h",
    "cout_horaire_personnalise_mad_h",
    "cout_horaire_retenu_mad_h",
    "declare_cnss",
    "numero_cnss",
    "date_affiliation_cnss",
    "mode_remuneration_defaut",
    "tarif_defaut",
    "tache_habituelle",
    "actif",
    "remarque",
    "photo_url",
    "updated_at",
  ];
  private schemaReady?: Promise<void>;

  constructor(private readonly dataSource: DataSource) {}

  onModuleInit() {
    prepareAtStart(this.logger, () => this.ensureSchema());
  }

  private async ensureSchema() {
    this.schemaReady ??= this.dataSource
      .query(
        `ALTER TABLE main_oeuvre
         ADD COLUMN IF NOT EXISTS id_main_oeuvre SERIAL,
         ADD COLUMN IF NOT EXISTS type_main_oeuvre VARCHAR(40) DEFAULT 'permanent',
         ADD COLUMN IF NOT EXISTS categorie_main_oeuvre VARCHAR(80),
         ADD COLUMN IF NOT EXISTS nom VARCHAR(120),
         ADD COLUMN IF NOT EXISTS prenom VARCHAR(120),
         ADD COLUMN IF NOT EXISTS telephone VARCHAR(40),
         ADD COLUMN IF NOT EXISTS fonction VARCHAR(160),
         ADD COLUMN IF NOT EXISTS fonction_autre VARCHAR(160),
         ADD COLUMN IF NOT EXISTS poste_ou_role VARCHAR(160),
         ADD COLUMN IF NOT EXISTS date_debut DATE,
         ADD COLUMN IF NOT EXISTS date_entree DATE,
         ADD COLUMN IF NOT EXISTS salaire_mensuel NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS salaire_mensuel_mad NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS cotisations_sociales_mensuelles_mad NUMERIC(12,2) DEFAULT 0,
         ADD COLUMN IF NOT EXISTS heures_mensuelles_reference NUMERIC(8,2),
         ADD COLUMN IF NOT EXISTS cout_horaire_direct NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS cout_horaire_calcule NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS mode_calcul_cout_horaire VARCHAR(40) DEFAULT 'automatique',
         ADD COLUMN IF NOT EXISTS cout_horaire_calcule_mad_h NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS cout_horaire_personnalise_mad_h NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS cout_horaire_retenu_mad_h NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS declare_cnss BOOLEAN,
         ADD COLUMN IF NOT EXISTS numero_cnss VARCHAR(80),
         ADD COLUMN IF NOT EXISTS date_affiliation_cnss DATE,
         ADD COLUMN IF NOT EXISTS mode_remuneration_defaut VARCHAR(60),
         ADD COLUMN IF NOT EXISTS tarif_defaut NUMERIC(12,2),
         ADD COLUMN IF NOT EXISTS tache_habituelle VARCHAR(160),
         ADD COLUMN IF NOT EXISTS actif BOOLEAN DEFAULT TRUE,
         ADD COLUMN IF NOT EXISTS remarque TEXT,
         ADD COLUMN IF NOT EXISTS photo_url TEXT,
         ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
         ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
         ALTER COLUMN photo_url TYPE TEXT`,
      )
      .then(async () => {
        await this.dataSource.query(
          `UPDATE main_oeuvre
           SET
             type_main_oeuvre = COALESCE(type_main_oeuvre, 'permanent'),
             nom = COALESCE(nom, nom_mo),
             fonction = COALESCE(fonction, poste_ou_role, poste),
             poste_ou_role = COALESCE(poste_ou_role, poste),
             date_debut = COALESCE(date_debut, date_entree),
             salaire_mensuel_mad = COALESCE(salaire_mensuel_mad, salaire_mensuel),
             cotisations_sociales_mensuelles_mad = COALESCE(cotisations_sociales_mensuelles_mad, 0),
             cout_horaire_direct = COALESCE(cout_horaire_direct, cout),
             mode_calcul_cout_horaire = COALESCE(mode_calcul_cout_horaire, CASE WHEN cout_horaire_direct IS NOT NULL OR cout IS NOT NULL THEN 'personnalise' ELSE 'automatique' END),
             cout_horaire_calcule_mad_h = COALESCE(cout_horaire_calcule_mad_h, cout_horaire_calcule),
             cout_horaire_personnalise_mad_h = COALESCE(cout_horaire_personnalise_mad_h, cout_horaire_direct, cout),
             cout_horaire_retenu_mad_h = COALESCE(cout_horaire_retenu_mad_h, cout_horaire_direct, cout_horaire_calcule, cout),
             mode_remuneration_defaut = COALESCE(mode_remuneration_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN 'horaire' ELSE type_mo END),
             tarif_defaut = COALESCE(tarif_defaut, CASE WHEN COALESCE(type_main_oeuvre, 'permanent') = 'permanent' THEN NULL ELSE cout END),
             tache_habituelle = COALESCE(tache_habituelle, poste),
             actif = COALESCE(actif, TRUE)
           WHERE nom IS NULL
              OR poste_ou_role IS NULL
              OR fonction IS NULL
              OR cotisations_sociales_mensuelles_mad IS NULL
              OR mode_calcul_cout_horaire IS NULL
              OR mode_remuneration_defaut IS NULL
              OR tarif_defaut IS NULL
              OR tache_habituelle IS NULL
              OR cout_horaire_direct IS NULL
              OR actif IS NULL`,
        );
      })
      .then(() => undefined);
    return this.schemaReady;
  }

  private text(value: unknown): string | null {
    const text = String(value ?? "").trim();
    return text.length ? text : null;
  }

  private number(value: unknown): number | null {
    if (value === undefined || value === null || value === "") return null;
    const number = Number(value);
    return Number.isFinite(number) ? number : null;
  }

  private optionalBoolean(value: unknown): boolean | null {
    if (value === undefined || value === null || value === "") return null;
    if (typeof value === "boolean") return value;
    const normalized = String(value)
      .trim()
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "");
    if (["true", "1", "oui", "yes", "y"].includes(normalized)) return true;
    if (["false", "0", "non", "no", "n"].includes(normalized)) return false;
    return null;
  }

  private requiredText(value: unknown, message: string): string {
    const text = this.text(value);
    if (!text) throw new BadRequestException(message);
    return text;
  }

  private requiredBoolean(value: unknown, message: string): boolean {
    const parsed = this.optionalBoolean(value);
    if (parsed === null) throw new BadRequestException(message);
    return parsed;
  }

  private normalizeType(value: unknown): string {
    const raw = this.text(value) ?? "permanent";
    const normalized = raw
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[\s-]+/g, "_");
    if (normalized.includes("equipe")) return "equipe_saisonniere";
    if (normalized.includes("prestataire") || normalized.includes("tacheron")) {
      return "prestataire";
    }
    if (normalized.includes("occasionnel")) return "occasionnel_individuel";
    return "permanent";
  }

  private normalizeRemunerationMode(
    value: unknown,
    type: string,
  ): string | null {
    const raw = this.text(value);
    if (!raw) return type === "permanent" ? "horaire" : null;
    const normalized = raw
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[&/]+/g, " ")
      .replace(/[\s-]+/g, "_");
    if (normalized.includes("personne") && normalized.includes("heure")) {
      return "personne_heure";
    }
    if (normalized.includes("personne") && normalized.includes("jour")) {
      return "personne_jour";
    }
    if (normalized.includes("global")) return "forfait_global";
    if (normalized.includes("forfait")) return "forfaitaire";
    if (normalized.includes("hectare")) return "hectare";
    if (normalized.includes("tonne")) return "tonne";
    if (normalized.includes("jour")) return "journalier";
    return "horaire";
  }

  private normalizeHourlyCostMode(
    value: unknown,
  ): "automatique" | "personnalise" {
    const raw = this.text(value) ?? "automatique";
    const normalized = raw
      .toLowerCase()
      .normalize("NFD")
      .replace(/[\u0300-\u036f]/g, "")
      .replace(/[\s-]+/g, "_");
    if (
      normalized.includes("personnalise") ||
      normalized.includes("custom") ||
      normalized.includes("direct")
    ) {
      return "personnalise";
    }
    return "automatique";
  }

  private generateCin(type: string) {
    const prefix = type === "permanent" ? "PERM" : "MO";
    const stamp = Date.now().toString(36).toUpperCase();
    const random = Math.random().toString(36).slice(2, 6).toUpperCase();
    return `${prefix}-${stamp}-${random}`;
  }

  private preparePayload(dto: Record<string, any>): Record<string, any> {
    const type = this.normalizeType(dto.type_main_oeuvre ?? dto.type_mo);
    const category = this.text(dto.categorie_main_oeuvre);
    const nom = this.text(dto.nom) ?? this.text(dto.nom_mo);
    const prenom = this.text(dto.prenom);
    const fonction =
      this.text(dto.fonction) ??
      this.text(dto.poste_ou_role) ??
      this.text(dto.poste);
    const fonctionAutre = this.text(dto.fonction_autre);
    const poste = fonction;
    const dateDebut = this.text(dto.date_debut) ?? this.text(dto.date_entree);
    const salaire =
      this.number(dto.salaire_mensuel_mad) ?? this.number(dto.salaire_mensuel);
    const cotisations =
      this.number(dto.cotisations_sociales_mensuelles_mad) ?? 0;
    // 208 h par mois au Maroc, 151,67 h en France : l'application l'indique.
    const heures = this.number(dto.heures_mensuelles_reference) || 208;
    const direct =
      this.number(dto.cout_horaire_personnalise_mad_h) ??
      this.number(dto.cout_horaire_direct);
    const legacyCost = this.number(dto.cout);
    const hourlyCostMode = this.normalizeHourlyCostMode(
      dto.mode_calcul_cout_horaire ??
        (direct !== null || legacyCost !== null
          ? "personnalise"
          : "automatique"),
    );
    const calculated = Number(
      (((salaire ?? 0) + cotisations) / heures).toFixed(2),
    );
    const retainedHourly =
      type === "permanent"
        ? hourlyCostMode === "personnalise"
          ? (direct ?? legacyCost ?? null)
          : calculated
        : null;
    const displayName = [nom, prenom].filter(Boolean).join(" ").trim();
    const defaultMode = this.normalizeRemunerationMode(
      dto.mode_remuneration_defaut ?? dto.mode_remuneration ?? dto.type_mo,
      type,
    );
    const defaultTariff =
      type === "permanent"
        ? null
        : (this.number(dto.tarif_defaut) ?? legacyCost ?? null);
    const usualTask = this.text(dto.tache_habituelle) ?? poste;

    const data: Record<string, any> = {
      ...dto,
      cin: this.text(dto.cin) ?? this.generateCin(type),
      type_main_oeuvre: type,
      categorie_main_oeuvre: category,
      type_mo: type,
      nom,
      prenom,
      nom_mo: this.text(dto.nom_mo) ?? (displayName || nom),
      telephone: this.text(dto.telephone),
      fonction,
      fonction_autre: fonctionAutre,
      poste_ou_role: poste,
      poste,
      date_debut: dateDebut,
      date_entree: dateDebut,
      salaire_mensuel: salaire,
      salaire_mensuel_mad: salaire,
      cotisations_sociales_mensuelles_mad: cotisations,
      heures_mensuelles_reference: heures,
      cout_horaire_direct: type === "permanent" ? direct : null,
      cout_horaire_calcule: calculated,
      mode_calcul_cout_horaire: hourlyCostMode,
      cout_horaire_calcule_mad_h: calculated,
      cout_horaire_personnalise_mad_h: type === "permanent" ? direct : null,
      cout_horaire_retenu_mad_h: retainedHourly,
      declare_cnss:
        type === "permanent"
          ? this.requiredBoolean(
              dto.declare_cnss,
              "Indiquez si le salarie est declare.",
            )
          : this.optionalBoolean(dto.declare_cnss),
      numero_cnss: this.text(dto.numero_cnss),
      date_affiliation_cnss: this.text(dto.date_affiliation_cnss),
      mode_remuneration_defaut: defaultMode,
      tarif_defaut: defaultTariff,
      tache_habituelle: usualTask,
      cout: type === "permanent" ? retainedHourly : defaultTariff,
      actif: dto.actif === undefined || dto.actif === null ? true : !!dto.actif,
      remarque: this.text(dto.remarque),
      photo_url: this.normalizePhotoUrl(dto.photo_url),
      updated_at: new Date(),
    };

    this.requiredText(data.id_exploitation, "L'exploitation est obligatoire.");
    this.requiredText(data.nom_mo, "Le nom est obligatoire.");

    if (type === "permanent") {
      this.requiredText(data.prenom, "Le prenom du permanent est obligatoire.");
      this.requiredText(data.poste, "Le poste du permanent est obligatoire.");
      if ((salaire ?? 0) < 0) {
        throw new BadRequestException(
          "Le salaire mensuel doit être positif ou nul.",
        );
      }
      if (cotisations < 0) {
        throw new BadRequestException(
          "Les cotisations sociales mensuelles doivent être positives ou nulles.",
        );
      }
      if (
        hourlyCostMode === "personnalise" &&
        (direct === null || direct <= 0)
      ) {
        throw new BadRequestException(
          "Le coût horaire personnalisé doit être supérieur à 0.",
        );
      }
      if (data.actif && (retainedHourly === null || retainedHourly <= 0)) {
        throw new BadRequestException(
          "Le coût horaire retenu du permanent doit être supérieur à 0.",
        );
      }
    } else {
      this.requiredText(
        data.mode_remuneration_defaut,
        "Le mode de remuneration habituel est obligatoire.",
      );
      if (defaultTariff === null || defaultTariff < 0) {
        throw new BadRequestException(
          "Le tarif habituel doit être positif ou nul.",
        );
      }
    }

    return data;
  }

  private normalizePhotoUrl(value: unknown): string | null {
    const photoUrl = this.text(value);
    if (!photoUrl) return null;
    if (photoUrl.length > 4_000_000) {
      throw new BadRequestException(
        "La photo est trop volumineuse. Choisissez une image plus legere.",
      );
    }
    if (photoUrl.startsWith("data:image/")) return photoUrl;
    if (/^https?:\/\//i.test(photoUrl)) return photoUrl;
    throw new BadRequestException(
      "Format de photo invalide. Utilisez une image JPG, PNG ou WebP.",
    );
  }

  async create(dto: CreateMainOeuvreDto) {
    await this.ensureSchema();
    const data = this.preparePayload(dto as Record<string, any>);
    const values = this.createColumns.map((column) => data[column] ?? null);
    const result = await this.dataSource.query(
      `INSERT INTO main_oeuvre (${this.createColumns.join(", ")})
       VALUES (${this.createColumns.map((_, index) => `$${index + 1}`).join(", ")})
       RETURNING *`,
      values,
    );
    return result[0];
  }

  async findAll(type?: string, idExploitation?: number, active?: string) {
    await this.ensureSchema();
    const filters: string[] = [];
    const params: any[] = [];
    if (type) {
      params.push(this.normalizeType(type));
      filters.push(`mo.type_main_oeuvre = $${params.length}`);
    }
    if (idExploitation) {
      params.push(idExploitation);
      filters.push(`mo.id_exploitation = $${params.length}`);
    }
    if (active !== undefined && active !== "") {
      params.push(active === "true" || active === "1");
      filters.push(`COALESCE(mo.actif, TRUE) = $${params.length}`);
    }
    const where = filters.length ? `WHERE ${filters.join(" AND ")}` : "";
    return this.dataSource.query(
      `SELECT mo.*,
         e.nom_exploitation,
         e.id_exploitant,
         COALESCE(SUM(COALESCE(omo.duree_heures_imputee, 0)), 0) AS nombre_heures_total,
         COALESCE(SUM(COALESCE(omo.cout_total, 0)), 0) AS cout_total_main_oeuvre
       FROM main_oeuvre mo
       LEFT JOIN exploitation e ON e.id_exploitation = mo.id_exploitation
       LEFT JOIN operation_main_oeuvre omo ON omo.cin = mo.cin
       ${where}
       GROUP BY mo.cin, e.nom_exploitation, e.id_exploitant
       ORDER BY COALESCE(mo.actif, TRUE) DESC, mo.type_main_oeuvre, mo.nom_mo`,
      params,
    );
  }

  async findByExploitation(idExploitation: number, type?: string) {
    return this.findAll(type, idExploitation);
  }

  async findOne(id: string) {
    await this.ensureSchema();
    const result = await this.dataSource.query(
      `SELECT mo.*,
         e.nom_exploitation,
         e.id_exploitant,
         COALESCE(SUM(COALESCE(omo.duree_heures_imputee, 0)), 0) AS nombre_heures_total,
         COALESCE(SUM(COALESCE(omo.cout_total, 0)), 0) AS cout_total_main_oeuvre
       FROM main_oeuvre mo
       LEFT JOIN exploitation e ON e.id_exploitation = mo.id_exploitation
       LEFT JOIN operation_main_oeuvre omo ON omo.cin = mo.cin
       WHERE mo.cin = $1
       GROUP BY mo.cin, e.nom_exploitation, e.id_exploitant`,
      [id],
    );
    if (!result[0]) {
      throw new NotFoundException("Main-d'œuvre introuvable");
    }
    return result[0];
  }

  async update(id: string, dto: UpdateMainOeuvreDto) {
    await this.ensureSchema();
    const existing = await this.dataSource.query(
      "SELECT * FROM main_oeuvre WHERE cin = $1",
      [id],
    );
    if (!existing.length) {
      throw new NotFoundException("Main-d'œuvre introuvable");
    }
    const data = this.preparePayload({ ...existing[0], ...dto, cin: id });
    const fields = this.updateColumns.filter(
      (column) => data[column] !== undefined,
    );
    const assignments = fields
      .map((column, index) => `${column} = $${index + 1}`)
      .join(", ");
    const values = fields.map((column) => data[column] ?? null);
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE main_oeuvre
       SET ${assignments}
       WHERE cin = $${fields.length + 1}
       RETURNING *`,
        [...values, id],
      ),
    );
    return { main_oeuvre: result[0] };
  }

  async setActive(id: string, actif: boolean) {
    await this.ensureSchema();
    const result = returnedRows(
      await this.dataSource.query(
        `UPDATE main_oeuvre
       SET actif = $1, updated_at = CURRENT_TIMESTAMP
       WHERE cin = $2
       RETURNING *`,
        [actif, id],
      ),
    );
    if (!result[0]) {
      throw new NotFoundException("Main-d'œuvre introuvable");
    }
    return result[0];
  }

  async remove(id: string) {
    return this.setActive(id, false);
  }
}
