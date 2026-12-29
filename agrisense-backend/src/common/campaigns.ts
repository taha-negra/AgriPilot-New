type Executor = {
  query: (sql: string, params?: any[]) => Promise<any>;
};

/**
 * Colonne qui rattache une operation a sa campagne. Une operation qui n'en a
 * pas vient d'une parcelle qui n'a connu qu'une campagne : la suivante remplit
 * la colonne avant de commencer.
 */
export const operationCampaignColumn = `ADD COLUMN IF NOT EXISTS id_parcelle_culture INT
  REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL`;

/**
 * Campagne de la parcelle a cette date : celle qui la contient, sinon la
 * prochaine a commencer, sinon la derniere.
 */
export async function campaignAt(
  executor: Executor,
  idParcelle: unknown,
  date: unknown,
): Promise<number | null> {
  const parcel = Number(idParcelle);
  if (!Number.isInteger(parcel) || parcel <= 0) return null;
  const rows = await executor.query(
    `SELECT pc.id_parcelle_culture
     FROM parcelle_culture pc
     CROSS JOIN (SELECT COALESCE($2::date, CURRENT_DATE) AS jour) d
     WHERE pc.id_parcelle = $1
     ORDER BY (COALESCE(pc.date_debut <= d.jour, TRUE)
                AND COALESCE(pc.date_fin >= d.jour, TRUE)) DESC,
              CASE WHEN pc.date_debut > d.jour THEN pc.date_debut END ASC NULLS LAST,
              pc.date_debut DESC NULLS LAST,
              pc.id_parcelle_culture DESC
     LIMIT 1`,
    [parcel, date || null],
  );
  return rows[0] ? Number(rows[0].id_parcelle_culture) : null;
}
