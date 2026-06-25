// Helpers de construction de fragments SQL a partir d'une liste de colonnes
// declarees par chaque service. Mutualise la logique INSERT / UPDATE auparavant
// dupliquee dans chaque service (exploitant, exploitation, parcelle, etc.).

export interface InsertFragments {
  columns: string;
  placeholders: string;
  values: any[];
}

export interface UpdateFragments {
  assignments: string;
  values: any[];
  /** Liste des colonnes effectivement modifiees (utile pour les services qui veulent loguer). */
  fields: string[];
}

/**
 * Construit le fragment SQL pour un INSERT a partir des colonnes definies par le service.
 * Les colonnes manquantes dans le DTO recoivent la valeur `null`.
 */
export function buildInsertFragments(
  columns: readonly string[],
  data: Record<string, any>,
): InsertFragments {
  const values = columns.map((column) => data[column] ?? null);
  return {
    columns: columns.join(", "),
    placeholders: columns.map((_, index) => `$${index + 1}`).join(", "),
    values,
  };
}

/**
 * Construit le fragment SQL pour un UPDATE en ne gardant que les colonnes presentes
 * dans le DTO (i.e. !== undefined). Renvoie une chaine d'assignments parametrises
 * et la liste des valeurs dans l'ordre correspondant.
 *
 * Le `placeholderOffset` decale les $1, $2, ... pour pouvoir reserver les premiers
 * placeholders a une clause WHERE (ex: `WHERE id = $1` + UPDATE colonnes a partir de $2).
 */
export function buildUpdateFragments(
  columns: readonly string[],
  data: Record<string, any>,
  placeholderOffset = 0,
): UpdateFragments {
  const fields = columns.filter((column) => data[column] !== undefined);
  const assignments = fields
    .map((column, index) => `${column} = $${index + 1 + placeholderOffset}`)
    .join(", ");
  const values = fields.map((column) => data[column]);
  return { assignments, values, fields };
}
