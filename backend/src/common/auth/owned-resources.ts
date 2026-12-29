import { BadRequestException } from "@nestjs/common";
import { IntrantCategory, normalizeIntrantCategory } from "../intrant-stock";

interface OwnedResourceDefinition {
  label: string;
  /** Identifiant texte (ex. CIN) au lieu d'un entier. */
  textId?: boolean;
  /**
   * SELECT renvoyant `id` et `owner` (id_exploitant) pour les identifiants
   * demandes. Une ligne sans proprietaire n'est accessible a personne.
   */
  sql: (ids: string) => string;
}

// Jointures remontant jusqu'a l'exploitation `e`, qui porte l'id_exploitant.
const FROM_PARCELLE = `JOIN exploitation e ON e.id_exploitation = p.id_exploitation`;
const FROM_CULTURE = `JOIN parcelle p ON p.id_parcelle = pc.id_parcelle ${FROM_PARCELLE}`;

const byExploitant = (table: string, id: string) => (ids: string) =>
  `SELECT t.${id} AS id, t.id_exploitant AS owner
   FROM ${table} t WHERE t.${id} = ANY(${ids})`;

const byExploitation =
  (table: string, id: string, column = "id_exploitation") =>
  (ids: string) =>
    `SELECT t.${id} AS id, e.id_exploitant AS owner
     FROM ${table} t
     JOIN exploitation e ON e.id_exploitation = t.${column}
     WHERE t.${id} = ANY(${ids})`;

const byParcelle = (table: string, id: string) => (ids: string) =>
  `SELECT t.${id} AS id, e.id_exploitant AS owner
   FROM ${table} t
   JOIN parcelle p ON p.id_parcelle = t.id_parcelle ${FROM_PARCELLE}
   WHERE t.${id} = ANY(${ids})`;

const byParcelleCulture = (table: string, id: string) => (ids: string) =>
  `SELECT t.${id} AS id, e.id_exploitant AS owner
   FROM ${table} t
   JOIN parcelle_culture pc ON pc.id_parcelle_culture = t.id_parcelle_culture
   ${FROM_CULTURE}
   WHERE t.${id} = ANY(${ids})`;

const byOperation = (table: string, id: string) => (ids: string) =>
  `SELECT t.${id} AS id, e.id_exploitant AS owner
   FROM ${table} t
   JOIN operation_agricole oa ON oa.id_operation = t.id_operation
   JOIN parcelle p ON p.id_parcelle = oa.id_parcelle ${FROM_PARCELLE}
   WHERE t.${id} = ANY(${ids})`;

const byStock = (table: string, id: string) => (ids: string) =>
  `SELECT t.${id} AS id, e.id_exploitant AS owner
   FROM ${table} t
   JOIN stock s ON s.id_stock = t.id_stock
   JOIN exploitation e ON e.id_exploitation = s.id_exploitation
   WHERE t.${id} = ANY(${ids})`;

const venteOwner = (filter: string) =>
  `SELECT v.id_vente AS id, e.id_exploitant AS owner
   FROM vente v
   LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
   LEFT JOIN production pr ON pr.id_produit = v.id_produit
   LEFT JOIN parcelle_culture pc
     ON pc.id_parcelle_culture = COALESCE(v.id_parcelle_culture, pr.id_parcelle_culture)
   JOIN parcelle p
     ON p.id_parcelle = COALESCE(v.id_parcelle, lr.id_parcelle, pc.id_parcelle)
   ${FROM_PARCELLE}
   ${filter}`;

const planCultural = byParcelle("plan_cultural", "id_plan");
const planOperatoire = byParcelleCulture("plan_operatoire", "id_plan");

const definitions = {
  // Compare directement au compte connecte : aucune requete necessaire.
  exploitant: { label: "Compte", sql: byExploitant("exploitant", "id_exploitant") },
  exploitation: {
    label: "Exploitation",
    sql: byExploitant("exploitation", "id_exploitation"),
  },
  client: { label: "Client", sql: byExploitant("client", "id_client") },
  fournisseur: {
    label: "Fournisseur",
    sql: byExploitant("fournisseur", "id_fournisseur"),
  },
  interactionChatbot: {
    label: "Interaction chatbot",
    sql: byExploitant("chatbot", "id_interaction"),
  },

  parcelle: {
    label: "Parcelle",
    sql: byExploitation("parcelle", "id_parcelle"),
  },
  equipement: {
    label: "Équipement",
    sql: byExploitation("equipement_materiel", "id_em"),
  },
  mainOeuvre: {
    label: "Main-d'oeuvre",
    textId: true,
    sql: byExploitation("main_oeuvre", "cin"),
  },
  mainOeuvreNumero: {
    label: "Main-d'oeuvre",
    sql: byExploitation("main_oeuvre", "id_main_oeuvre"),
  },
  recolte: { label: "Récolte", sql: byExploitation("recolte", "id_recolte") },
  lotRecolte: {
    label: "Lot de récolte",
    sql: byExploitation("lot_recolte", "id_lot_recolte"),
  },
  sourceCapteurs: {
    label: "Source API",
    sql: byExploitation("sensor_api_source", "id", "exploitation_id"),
  },

  stock: { label: "Stock", sql: byExploitation("stock", "id_stock") },
  semence: { label: "Semence", sql: byStock("semence", "id_semence") },
  fertilisant: {
    label: "Fertilisant",
    sql: byStock("fertilisant", "id_fertilisant"),
  },
  produitPhyto: {
    label: "Produit phytosanitaire",
    sql: byStock("produit_phytosanitaire", "id_produit_phyto"),
  },
  carburant: {
    label: "Carburant",
    sql: byStock("carburant_stock", "id_carburant"),
  },
  articleAutre: {
    label: "Article",
    sql: byStock("autre_article_stock", "id_article_autre"),
  },

  parcelleCulture: {
    label: "Culture de parcelle",
    sql: byParcelle("parcelle_culture", "id_parcelle_culture"),
  },
  production: {
    label: "Production",
    sql: byParcelleCulture("production", "id_produit"),
  },
  operation: {
    label: "Opération",
    sql: byParcelle("operation_agricole", "id_operation"),
  },
  operationIntrant: {
    label: "Intrant d'opération",
    sql: byOperation("operation_intrant", "id_operation_intrant"),
  },
  operationMainOeuvre: {
    label: "Affectation main-d'oeuvre",
    sql: byOperation("operation_main_oeuvre", "id_operation_main_oeuvre"),
  },

  // plan_cultural et plan_operatoire ont des identifiants qui se recoupent
  // tout en appartenant a des comptes differents : ne jamais les confondre.
  planCultural: { label: "Plan", sql: planCultural },
  planOperatoire: { label: "Plan", sql: planOperatoire },
  // GET et DELETE /plans/:id prennent le plan cultural s'il existe, sinon le
  // plan operatoire. Meme priorite ici.
  plan: {
    label: "Plan",
    sql: (ids: string) =>
      `${planCultural(ids)}
       UNION ALL
       SELECT po.id, po.owner FROM (${planOperatoire(ids)}) po
       WHERE NOT EXISTS (SELECT 1 FROM plan_cultural g WHERE g.id_plan = po.id)`,
  },
  operationPlanifiee: {
    label: "Opération planifiée",
    sql: (ids: string) =>
      `SELECT op.id_operation_planifiee AS id, e.id_exploitant AS owner
       FROM operation_planifiee op
       JOIN plan_cultural g ON g.id_plan = op.id_plan
       JOIN parcelle p ON p.id_parcelle = g.id_parcelle ${FROM_PARCELLE}
       WHERE op.id_operation_planifiee = ANY(${ids})`,
  },

  vente: {
    label: "Vente",
    sql: (ids: string) => venteOwner(`WHERE v.id_vente = ANY(${ids})`),
  },
  analyseEconomique: {
    label: "Analyse économique",
    sql: (ids: string) =>
      `SELECT ae.id_analyse_eco AS id, COALESCE(e.id_exploitant, vo.owner) AS owner
       FROM analyse_economique ae
       LEFT JOIN production pr ON pr.id_produit = ae.id_produit
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       LEFT JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT ${FROM_PARCELLE}
       LEFT JOIN (${venteOwner("")}) vo ON vo.id = ae.id_vente
       WHERE ae.id_analyse_eco = ANY(${ids})`,
  },
} satisfies Record<string, OwnedResourceDefinition>;

export type OwnedResource = keyof typeof definitions;

export const OWNED_RESOURCES: Record<OwnedResource, OwnedResourceDefinition> =
  definitions;

export interface OwnedReference {
  resource: OwnedResource;
  id: string;
}

const normalizeName = (name: string) =>
  name.toLowerCase().replace(/[^a-z0-9]/g, "");

/**
 * Champs qui designent une donnee privee, quelle que soit leur ecriture
 * (`id_parcelle`, `idParcelle`, `parcelleId`...). Les references communes
 * (id_culture, id_itineraire, id_materiel_reference...) n'y figurent pas.
 */
const FIELD_RESOURCES = new Map<string, OwnedResource>(
  (
    [
      ["id_exploitant", "exploitant"],
      ["exploitant_id", "exploitant"],
      ["user_id", "exploitant"],
      ["id_exploitation", "exploitation"],
      ["exploitation_id", "exploitation"],
      ["id_parcelle", "parcelle"],
      ["parcelle_id", "parcelle"],
      ["id_parcelle_culture", "parcelleCulture"],
      ["parcelle_culture_id", "parcelleCulture"],
      ["id_plan", "planOperatoire"],
      ["id_operation", "operation"],
      ["id_operation_reelle", "operation"],
      ["id_operation_planifiee", "operationPlanifiee"],
      ["id_produit", "production"],
      ["id_vente", "vente"],
      ["id_client", "client"],
      ["id_fournisseur", "fournisseur"],
      ["id_recolte", "recolte"],
      ["id_lot_recolte", "lotRecolte"],
      ["id_stock", "stock"],
      ["id_semence", "semence"],
      ["id_fertilisant", "fertilisant"],
      ["id_produit_phyto", "produitPhyto"],
      ["id_carburant", "carburant"],
      ["id_article_stock_carburant", "carburant"],
      ["id_article_autre", "articleAutre"],
      ["id_em", "equipement"],
      ["id_equipement_permanent", "equipement"],
      ["equipements_ids", "equipement"],
      ["cin", "mainOeuvre"],
      ["main_oeuvre_cins", "mainOeuvre"],
      ["id_main_oeuvre", "mainOeuvreNumero"],
      ["source_id", "sourceCapteurs"],
    ] as Array<[string, OwnedResource]>
  ).map(([name, resource]) => [normalizeName(name), resource]),
);

const INTRANT_RESOURCES: Record<IntrantCategory, OwnedResource> = {
  fertilisant: "fertilisant",
  produit_phyto: "produitPhyto",
  semence: "semence",
  carburant: "carburant",
  autre: "articleAutre",
};

/** Parametres de chemin qui ne sont pas des identifiants. */
const DESCRIPTIVE_PARAMS = new Set(["categorie", "categorieOperation"]);

/**
 * Ressource designee par un parametre de chemin. `null` : simple libelle.
 * `undefined` : parametre inconnu, la route doit etre refusee.
 */
export function resourceForParam(
  name: string,
  params: Record<string, unknown>,
  overrides: Record<string, OwnedResource>,
): OwnedResource | null | undefined {
  if (overrides[name]) return overrides[name];
  if (DESCRIPTIVE_PARAMS.has(name)) return null;
  if (name === "idIntrant") {
    return INTRANT_RESOURCES[normalizeIntrantCategory(params.categorie)];
  }
  return FIELD_RESOURCES.get(normalizeName(name));
}

/** Identifiants contenus dans une valeur. Vide, null et 0 valent « absent ». */
export function readIds(resource: OwnedResource, value: unknown): string[] {
  if (Array.isArray(value)) {
    return value.flatMap((item) => readIds(resource, item));
  }
  if (value === undefined || value === null) return [];
  if (typeof value !== "string" && typeof value !== "number") {
    throw new BadRequestException("Identifiant invalide.");
  }
  if (OWNED_RESOURCES[resource].textId) {
    const text = String(value).trim();
    return text ? [text] : [];
  }
  // Meme conversion que les services (`Number(...)`), pour controler
  // exactement l'identifiant qui sera utilise ensuite.
  const id = Number(value);
  if (id === 0) return [];
  if (!Number.isSafeInteger(id) || id < 0) {
    throw new BadRequestException("Identifiant invalide.");
  }
  return [String(id)];
}

/** Releve tous les identifiants prives d'un body ou d'une query, imbriques compris. */
export function collectOwnedReferences(
  source: unknown,
  ignoredFields: string[] = [],
): OwnedReference[] {
  const ignored = new Set(ignoredFields.map(normalizeName));
  const references: OwnedReference[] = [];
  const pending: unknown[] = [source];
  while (pending.length > 0) {
    const current = pending.pop();
    if (!current || typeof current !== "object") continue;
    if (Array.isArray(current)) {
      for (const item of current) pending.push(item);
      continue;
    }
    for (const [key, value] of Object.entries(current)) {
      const name = normalizeName(key);
      if (ignored.has(name)) continue;
      const resource = FIELD_RESOURCES.get(name);
      if (!resource) {
        pending.push(value);
        continue;
      }
      for (const id of readIds(resource, value)) {
        references.push({ resource, id });
      }
    }
  }
  return references;
}
