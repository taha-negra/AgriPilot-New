/**
 * Lignes rendues par une requete SQL ecrite a la main.
 *
 * Pour un UPDATE ou un DELETE, TypeORM rend `[lignes, nombre]` et non les
 * lignes seules : `result[0]` y est donc une liste, jamais vide de sens.
 */
export function returnedRows<T = any>(result: any): T[] {
  if (!Array.isArray(result)) return [];
  const isUpdate =
    result.length === 2 &&
    Array.isArray(result[0]) &&
    typeof result[1] === "number";
  return isUpdate ? result[0] : result;
}
