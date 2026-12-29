/**
 * Calculs faits par le serveur avant d'interroger l'IA. Elle se trompe dans les
 * soustractions et les comparaisons de dates : elle recoit donc les resultats.
 */
type Row = Record<string, any>;

const COST_FIELDS = [
  "cout_operations",
  "dont_main_oeuvre_occasionnelle",
  "dont_equipement",
  "dont_carburant",
  "dont_intrants",
  "dont_autres",
];
const SALE_FIELDS = ["chiffre_affaires", "charges_vente"];

const amount = (value: unknown) =>
  Math.round((Number(value) || 0) * 100) / 100;

function withMargin(row: Row): Row {
  return {
    ...row,
    marge_avant_charges_fixes: amount(
      row.chiffre_affaires - row.charges_vente - row.cout_operations,
    ),
  };
}

/** Couts, ventes et marge de chaque parcelle, puis de toute l'exploitation. */
export function economicBalance(costs: Row[], sales: Row[]) {
  const amounts = (row: Row | undefined, fields: string[]) =>
    Object.fromEntries(fields.map((field) => [field, amount(row?.[field])]));

  const parcelles: Row[] = costs.map((cost) => {
    const sale = sales.find((row) => row.id_parcelle === cost.id_parcelle);
    return withMargin({
      nom_parcelle: cost.nom_parcelle,
      nombre_operations: cost.nombre_operations,
      ...amounts(cost, COST_FIELDS),
      nombre_ventes: sale?.nombre_ventes ?? 0,
      ...amounts(sale, SALE_FIELDS),
      derniere_vente: sale?.derniere_vente ?? null,
    });
  });
  const total = Object.fromEntries(
    [...COST_FIELDS, ...SALE_FIELDS].map((field) => [
      field,
      amount(parcelles.reduce((sum, row) => sum + row[field], 0)),
    ]),
  );
  return { total_exploitation: withMargin(total), par_parcelle: parcelles };
}

/** Situation d'une tache prevue. Les dates sont au format AAAA-MM-JJ. */
export function taskStatus(task: Row, today: string): string {
  const day = (value: unknown) => (value ? `${value}`.slice(0, 10) : null);
  const planned = day(task.date_prevue);
  const start = day(task.periode_debut);
  const end = day(task.periode_fin);
  if (!planned) return "sans date";
  if (planned === today) return "a faire aujourd'hui";
  if (planned < today) {
    return end && end >= today
      ? "en retard, encore dans la periode conseillee"
      : "en retard, periode conseillee depassee";
  }
  return start && start <= today ? "peut deja etre faite" : "a venir";
}

/** Date locale du serveur au format AAAA-MM-JJ. */
export function localDay(date: Date): string {
  const two = (value: number) => `${value}`.padStart(2, "0");
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
}
