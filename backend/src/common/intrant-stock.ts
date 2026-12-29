import { BadRequestException } from "@nestjs/common";

export type QueryExecutor = {
  query: (query: string, parameters?: any[]) => Promise<any>;
};

export type IntrantCategory =
  | "fertilisant"
  | "produit_phyto"
  | "semence"
  | "carburant"
  | "autre";

export type IntrantTableConfig = {
  table: string;
  idColumn: string;
  nameColumn: string;
  typeColumn: string;
  priceColumn: string;
  operationColumn: string;
  displayCategory: string;
  defaultUnit: string;
  defaultAlertLimit: number;
};

export const intrantConfigs: Record<IntrantCategory, IntrantTableConfig> = {
  fertilisant: {
    table: "fertilisant",
    idColumn: "id_fertilisant",
    nameColumn: "nom_fertilisant",
    typeColumn: "type_fertilisant",
    priceColumn: "prix_unitaire",
    operationColumn: "id_fertilisant",
    displayCategory: "Fertilisants",
    defaultUnit: "kg",
    defaultAlertLimit: 20,
  },
  produit_phyto: {
    table: "produit_phytosanitaire",
    idColumn: "id_produit_phyto",
    nameColumn: "nom_produit",
    typeColumn: "type_produit",
    priceColumn: "prix_unitaire",
    operationColumn: "id_produit_phyto",
    displayCategory: "Produits phytosanitaires",
    defaultUnit: "L",
    defaultAlertLimit: 5,
  },
  semence: {
    table: "semence",
    idColumn: "id_semence",
    nameColumn: "nom_semence",
    typeColumn: "type_semence",
    priceColumn: "prix_unitaire",
    operationColumn: "id_semence",
    displayCategory: "Semences",
    defaultUnit: "kg",
    defaultAlertLimit: 25,
  },
  carburant: {
    table: "carburant_stock",
    idColumn: "id_carburant",
    nameColumn: "type_carburant",
    typeColumn: "type_carburant",
    priceColumn: "prix_unitaire",
    operationColumn: "id_carburant",
    displayCategory: "Carburants",
    defaultUnit: "L",
    defaultAlertLimit: 0,
  },
  autre: {
    table: "autre_article_stock",
    idColumn: "id_article_autre",
    nameColumn: "nom_article",
    typeColumn: "sous_type",
    priceColumn: "prix_unitaire",
    operationColumn: "id_article_autre",
    displayCategory: "Autres articles",
    defaultUnit: "unite",
    defaultAlertLimit: 0,
  },
};

export function normalizeIntrantCategory(value: unknown): IntrantCategory {
  const text = String(value ?? "")
    .trim()
    .toLowerCase()
    .replace(/[\s-]+/g, "_");
  if (["fertilisant", "fertilisants", "engrais"].includes(text)) {
    return "fertilisant";
  }
  if (
    [
      "produit_phyto",
      "produits_phyto",
      "produit_phytosanitaire",
      "produits_phytosanitaires",
      "phyto",
    ].includes(text)
  ) {
    return "produit_phyto";
  }
  if (
    [
      "semence",
      "semences",
      "semence_plant",
      "semences_plants",
      "semences_et_plants",
      "plant",
      "plants",
      "tubercule_semence",
      "tubercules_semences",
    ].includes(text)
  ) {
    return "semence";
  }
  if (["carburant", "carburants", "fuel", "diesel", "gasoil"].includes(text)) {
    return "carburant";
  }
  if (["autre", "autres", "autre_article", "articles_autres"].includes(text)) {
    return "autre";
  }
  throw new BadRequestException(
    "Catégorie invalide. Utiliser fertilisant, produit_phyto, semence, carburant ou autre.",
  );
}

export function categoryFromIntrantRow(
  row: Record<string, any>,
): IntrantCategory {
  const rawType = String(row.type_intrant ?? "")
    .toLowerCase()
    .replace(/[\s-]+/g, "_");
  if (rawType) return normalizeIntrantCategory(rawType);
  if (row.id_semence) return "semence";
  if (row.id_fertilisant) return "fertilisant";
  if (row.id_produit_phyto) return "produit_phyto";
  if (row.id_carburant) return "carburant";
  if (row.id_article_autre) return "autre";
  throw new BadRequestException(
    "type_intrant invalide. Utiliser semence, fertilisant, produit_phyto, carburant ou autre.",
  );
}

export function configForIntrant(
  category: IntrantCategory,
): IntrantTableConfig {
  return intrantConfigs[category];
}

export function intrantIdForCategory(
  row: Record<string, any>,
  category: IntrantCategory,
) {
  const value =
    category === "semence"
      ? row.id_semence
      : category === "fertilisant"
        ? row.id_fertilisant
        : category === "produit_phyto"
          ? row.id_produit_phyto
          : category === "carburant"
            ? row.id_carburant
            : row.id_article_autre;
  const id = Number(value ?? 0);
  if (!Number.isFinite(id) || id <= 0) {
    throw new BadRequestException("Identifiant intrant invalide.");
  }
  return id;
}

export function intrantIdColumns(category: IntrantCategory, idIntrant: number) {
  return {
    id_semence: category === "semence" ? idIntrant : null,
    id_fertilisant: category === "fertilisant" ? idIntrant : null,
    id_produit_phyto: category === "produit_phyto" ? idIntrant : null,
    id_carburant: category === "carburant" ? idIntrant : null,
    id_article_autre: category === "autre" ? idIntrant : null,
  };
}

let intrantStockReady: Promise<void> | undefined;

/**
 * Met a niveau les tables de stock, une seule fois par demarrage du serveur.
 *
 * A appeler AVANT d'ouvrir une transaction, jamais dedans : chaque `ALTER TABLE`
 * verrouille toute la table jusqu'a la fin de la transaction, et deux achats
 * simultanes se bloquaient alors l'un l'autre (« deadlock detected »).
 */
export function prepareIntrantStock(executor: QueryExecutor): Promise<void> {
  intrantStockReady ??= ensureIntrantStockArchitecture(executor).catch(
    (error) => {
      // Une coupure passagere ne doit pas bloquer les achats jusqu'au redemarrage.
      intrantStockReady = undefined;
      throw error;
    },
  );
  return intrantStockReady;
}

/** Premier nombre des verrous de stock, le second est l'id de l'exploitation. */
const STOCK_LOCK_NAMESPACE = 7301;

/**
 * Fait passer l'un apres l'autre les mouvements de stock d'une exploitation,
 * jusqu'a la fin de la transaction en cours. Sans cela, deux achats simultanes
 * creeraient deux fois le meme article, et deux operations pourraient consommer
 * le meme reste de stock. Les autres exploitations ne sont pas ralenties.
 */
export async function lockExploitationStock(
  executor: QueryExecutor,
  idExploitation: number,
) {
  await executor.query(`SELECT pg_advisory_xact_lock($1::int, $2::int)`, [
    STOCK_LOCK_NAMESPACE,
    idExploitation,
  ]);
}

async function ensureIntrantStockArchitecture(executor: QueryExecutor) {
  await executor.query(`
    CREATE TABLE IF NOT EXISTS mouvement_stock_intrant (
      id_mouvement SERIAL PRIMARY KEY,
      id_exploitation INTEGER NOT NULL,
      id_stock INTEGER,
      type_intrant VARCHAR(40) NOT NULL,
      id_semence INTEGER,
      id_fertilisant INTEGER,
      id_produit_phyto INTEGER,
      id_carburant INTEGER,
      id_article_autre INTEGER,
      nom_intrant VARCHAR(160) NOT NULL,
      type_mouvement VARCHAR(40) NOT NULL,
      date_mouvement DATE NOT NULL,
      quantite NUMERIC(14, 3) NOT NULL,
      unite VARCHAR(20),
      prix_unitaire NUMERIC(14, 3),
      fournisseur VARCHAR(160),
      source_module VARCHAR(60),
      reference_type VARCHAR(60),
      reference_id INTEGER,
      note TEXT,
      lot VARCHAR(80),
      date_expiration DATE,
      conditionnement VARCHAR(120),
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  `);
  await executor.query(`
    CREATE TABLE IF NOT EXISTS fertilisant_reference (
      id_fertilisant_reference SERIAL PRIMARY KEY,
      nom_normalise VARCHAR(160) UNIQUE NOT NULL,
      nom_affiche VARCHAR(160) NOT NULL,
      groupe_affichage VARCHAR(120) NOT NULL,
      ordre_affichage INTEGER DEFAULT 0,
      n_pct NUMERIC(8, 3),
      p2o5_pct NUMERIC(8, 3),
      k2o_pct NUMERIC(8, 3),
      s_pct NUMERIC(8, 3),
      so3_pct NUMERIC(8, 3),
      b2o3_pct NUMERIC(8, 3),
      zn_pct NUMERIC(8, 3),
      composition_affichable TEXT,
      aliases TEXT,
      actif BOOLEAN DEFAULT TRUE,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
  `);
  await executor.query(`
    CREATE TABLE IF NOT EXISTS carburant_stock (
      id_carburant SERIAL PRIMARY KEY,
      id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
      type_carburant VARCHAR(60) NOT NULL,
      prix_unitaire NUMERIC(10, 3),
      unite VARCHAR(20) DEFAULT 'L',
      marque VARCHAR(120)
    )
  `);
  await executor.query(`
    CREATE TABLE IF NOT EXISTS autre_article_stock (
      id_article_autre SERIAL PRIMARY KEY,
      id_stock INTEGER REFERENCES stock(id_stock) ON DELETE SET NULL,
      nom_article VARCHAR(160) NOT NULL,
      sous_type VARCHAR(100),
      prix_unitaire NUMERIC(10, 3),
      unite VARCHAR(20),
      marque VARCHAR(120)
    )
  `);
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS id_carburant INTEGER`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS id_article_autre INTEGER`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS source_module VARCHAR(60)`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS reference_type VARCHAR(60)`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS reference_id INTEGER`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS note TEXT`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS lot VARCHAR(80)`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS date_expiration DATE`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ADD COLUMN IF NOT EXISTS conditionnement VARCHAR(120)`,
  );
  await executor.query(
    `ALTER TABLE mouvement_stock_intrant ALTER COLUMN type_mouvement TYPE VARCHAR(40)`,
  );

  await executor.query(
    `ALTER TABLE stock ADD COLUMN IF NOT EXISTS unite VARCHAR(20)`,
  );
  await executor.query(
    `ALTER TABLE stock ADD COLUMN IF NOT EXISTS lot VARCHAR(80)`,
  );
  await executor.query(
    `ALTER TABLE stock ADD COLUMN IF NOT EXISTS date_expiration DATE`,
  );
  await executor.query(
    `ALTER TABLE stock ADD COLUMN IF NOT EXISTS conditionnement VARCHAR(120)`,
  );

  await executor.query(
    `ALTER TABLE fertilisant ADD COLUMN IF NOT EXISTS id_fertilisant_reference INTEGER`,
  );
  await executor.query(
    `ALTER TABLE fertilisant ADD COLUMN IF NOT EXISTS composition VARCHAR(160)`,
  );
  await executor.query(
    `ALTER TABLE fertilisant ADD COLUMN IF NOT EXISTS marque VARCHAR(120)`,
  );
  await executor.query(
    `ALTER TABLE fertilisant ADD COLUMN IF NOT EXISTS unite VARCHAR(20)`,
  );

  await executor.query(
    `ALTER TABLE produit_phytosanitaire ADD COLUMN IF NOT EXISTS matiere_active VARCHAR(160)`,
  );
  await executor.query(
    `ALTER TABLE produit_phytosanitaire ADD COLUMN IF NOT EXISTS marque VARCHAR(120)`,
  );
  await executor.query(
    `ALTER TABLE produit_phytosanitaire ADD COLUMN IF NOT EXISTS unite VARCHAR(20)`,
  );
  await executor.query(
    `ALTER TABLE produit_phytosanitaire ADD COLUMN IF NOT EXISTS forme_produit VARCHAR(60)`,
  );

  await executor.query(
    `ALTER TABLE semence ADD COLUMN IF NOT EXISTS variete VARCHAR(120)`,
  );
  await executor.query(
    `ALTER TABLE semence ADD COLUMN IF NOT EXISTS culture_associee VARCHAR(120)`,
  );
  await executor.query(
    `ALTER TABLE semence ADD COLUMN IF NOT EXISTS unite VARCHAR(20)`,
  );

  await executor.query(
    `CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_lookup
     ON mouvement_stock_intrant (id_exploitation, type_intrant, id_stock)`,
  );
  await executor.query(
    `CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_reference
     ON mouvement_stock_intrant (reference_type, reference_id)`,
  );
  await executor.query(
    `CREATE INDEX IF NOT EXISTS idx_fertilisant_reference_group
     ON fertilisant_reference (groupe_affichage, ordre_affichage)`,
  );
  await executor.query(
    `CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_carburant
     ON mouvement_stock_intrant (id_carburant)`,
  );
  await executor.query(
    `CREATE INDEX IF NOT EXISTS idx_mouvement_stock_intrant_article_autre
     ON mouvement_stock_intrant (id_article_autre)`,
  );
}

/**
 * Reconstruit les sorties de stock des anciennes operations qui n'en ont aucune.
 * Une sortie peut s'appeler `sortie_operation`, `utilisation_operation` ou
 * `sortie` selon son origine : toutes comptent, seul un `ajustement` n'en est pas une.
 */
export async function backfillOperationStockMovements(executor: QueryExecutor) {
  await executor.query(`
    INSERT INTO mouvement_stock_intrant (
      id_exploitation,
      id_stock,
      type_intrant,
      id_semence,
      id_fertilisant,
      id_produit_phyto,
      id_carburant,
      id_article_autre,
      nom_intrant,
      type_mouvement,
      date_mouvement,
      quantite,
      unite,
      prix_unitaire,
      source_module,
      reference_type,
      reference_id,
      note
    )
    SELECT
      p.id_exploitation,
      COALESCE(se.id_stock, fe.id_stock, pp.id_stock) AS id_stock,
      CASE
        WHEN oi.id_semence IS NOT NULL THEN 'semence'
        WHEN oi.id_fertilisant IS NOT NULL THEN 'fertilisant'
        ELSE 'produit_phyto'
      END AS type_intrant,
      oi.id_semence,
      oi.id_fertilisant,
      oi.id_produit_phyto,
      NULL::integer AS id_carburant,
      NULL::integer AS id_article_autre,
      COALESCE(se.nom_semence, fe.nom_fertilisant, pp.nom_produit, 'Intrant') AS nom_intrant,
      'utilisation_operation',
      COALESCE(oa.date_operation, CURRENT_DATE) AS date_mouvement,
      ABS(COALESCE(oi.quantite_utilisee, 0)) AS quantite,
      COALESCE(se.unite, fe.unite, pp.unite, s.unite, 'kg') AS unite,
      COALESCE(se.prix_unitaire, fe.prix_unitaire, pp.prix_unitaire, 0) AS prix_unitaire,
      'operations',
      'operation_intrant',
      oi.id_operation_intrant,
      'Mouvement reconstruit depuis les operations existantes'
    FROM operation_intrant oi
    JOIN operation_agricole oa ON oa.id_operation = oi.id_operation
    JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
    LEFT JOIN semence se ON se.id_semence = oi.id_semence
    LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
    LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
    LEFT JOIN stock s ON s.id_stock = COALESCE(se.id_stock, fe.id_stock, pp.id_stock)
    WHERE COALESCE(oi.quantite_utilisee, 0) > 0
      AND NOT EXISTS (
        SELECT 1
        FROM mouvement_stock_intrant m
        WHERE m.reference_type = 'operation_intrant'
          AND m.reference_id = oi.id_operation_intrant
          AND m.type_mouvement <> 'ajustement'
      )
  `);
}

export async function resolveIntrantForMovement(
  executor: QueryExecutor,
  row: Record<string, any>,
) {
  const category = categoryFromIntrantRow(row);
  const config = configForIntrant(category);
  const idIntrant = intrantIdForCategory(row, category);
  const rows = await executor.query(
    `SELECT
       i.${config.idColumn} AS id_intrant,
       i.id_stock,
       i.${config.nameColumn} AS nom_intrant,
       i.${config.priceColumn} AS prix_unitaire,
       COALESCE(i.unite, s.unite, $2) AS unite,
       s.id_exploitation,
       s.quantite_stock
     FROM ${config.table} i
     LEFT JOIN stock s ON s.id_stock = i.id_stock
     WHERE i.${config.idColumn} = $1`,
    [idIntrant, config.defaultUnit],
  );
  const intrant = rows[0];
  if (!intrant) {
    throw new BadRequestException("Intrant introuvable.");
  }
  if (!intrant.id_stock) {
    throw new BadRequestException(
      "Intrant non lié à un stock. La quantité disponible doit venir du stock.",
    );
  }
  return {
    ...intrant,
    category,
    id_intrant: idIntrant,
    config,
  };
}

function formatLocalDate(date: Date) {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, "0");
  const day = String(date.getDate()).padStart(2, "0");
  return `${year}-${month}-${day}`;
}

function normalizeMovementDate(value: unknown) {
  if (value === null || value === undefined) return null;
  if (value instanceof Date) {
    if (Number.isNaN(value.getTime())) return null;
    return formatLocalDate(value);
  }
  const text = String(value).trim();
  if (!text) return null;
  const isoDate = text.match(/^(\d{4}-\d{2}-\d{2})/);
  if (isoDate) return isoDate[1];
  const parsed = new Date(text);
  if (!Number.isNaN(parsed.getTime())) return formatLocalDate(parsed);
  throw new BadRequestException("Date de mouvement de stock invalide.");
}

async function operationDateForReference(
  executor: QueryExecutor,
  referenceType?: string,
  referenceId?: number | null,
) {
  if (referenceType !== "operation_intrant" || !referenceId) return null;
  const rows = await executor.query(
    `SELECT oa.date_operation
     FROM operation_intrant oi
     JOIN operation_agricole oa ON oa.id_operation = oi.id_operation
     WHERE oi.id_operation_intrant = $1`,
    [referenceId],
  );
  const value = rows[0]?.date_operation;
  return normalizeMovementDate(value);
}

/** Appeler `prepareIntrantStock` avant d'ouvrir la transaction de `executor`. */
export async function recordIntrantStockMovement(
  executor: QueryExecutor,
  row: Record<string, any>,
  options: {
    stockDelta: number;
    typeMouvement: string;
    dateMouvement?: string | Date | null;
    unite?: string | null;
    prixUnitaire?: number | null;
    fournisseur?: string | null;
    sourceModule?: string | null;
    referenceType?: string | null;
    referenceId?: number | null;
    note?: string | null;
    lot?: string | null;
    dateExpiration?: string | null;
    conditionnement?: string | null;
  },
) {
  if (!options.stockDelta) return null;
  const intrant = await resolveIntrantForMovement(executor, row);
  // Avant de lire la quantite disponible, plus bas.
  await lockExploitationStock(executor, Number(intrant.id_exploitation));
  const movementDate =
    normalizeMovementDate(options.dateMouvement) ??
    (await operationDateForReference(
      executor,
      options.referenceType ?? undefined,
      options.referenceId,
    )) ??
    new Date().toISOString().slice(0, 10);
  const quantity = Math.abs(Number(options.stockDelta));
  const ids = intrantIdColumns(intrant.category, intrant.id_intrant);

  if (options.stockDelta < 0) {
    const stockCheck = await executor.query(
      `SELECT COALESCE(quantite_stock, 0) AS quantite_stock FROM stock WHERE id_stock = $1`,
      [intrant.id_stock],
    );
    const currentStock = Number(stockCheck[0]?.quantite_stock ?? 0);
    if (currentStock + Number(options.stockDelta) < 0) {
      throw new BadRequestException(
        `Stock insuffisant. Disponible : ${currentStock}, demandé : ${Math.abs(Number(options.stockDelta))}.`,
      );
    }
  }

  await executor.query(
    `UPDATE stock
     SET quantite_stock = COALESCE(quantite_stock, 0) + $1,
         mouvement_stock = $2
     WHERE id_stock = $3`,
    [options.stockDelta, options.typeMouvement, intrant.id_stock],
  );

  const inserted = await executor.query(
    `INSERT INTO mouvement_stock_intrant (
       id_exploitation,
       id_stock,
       type_intrant,
       id_semence,
       id_fertilisant,
       id_produit_phyto,
       id_carburant,
       id_article_autre,
       nom_intrant,
       type_mouvement,
       date_mouvement,
       quantite,
       unite,
       prix_unitaire,
       fournisseur,
       source_module,
       reference_type,
       reference_id,
       note,
      lot,
      date_expiration,
      conditionnement
     )
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18, $19, $20, $21, $22)
     RETURNING *`,
    [
      intrant.id_exploitation,
      intrant.id_stock,
      intrant.category,
      ids.id_semence,
      ids.id_fertilisant,
      ids.id_produit_phyto,
      ids.id_carburant,
      ids.id_article_autre,
      intrant.nom_intrant,
      options.typeMouvement,
      movementDate,
      quantity,
      options.unite ?? intrant.unite,
      options.prixUnitaire ?? Number(intrant.prix_unitaire ?? 0),
      options.fournisseur ?? null,
      options.sourceModule ?? null,
      options.referenceType ?? null,
      options.referenceId ?? null,
      options.note ?? null,
      options.lot ?? null,
      options.dateExpiration ?? null,
      options.conditionnement ?? null,
    ],
  );
  return inserted[0];
}
