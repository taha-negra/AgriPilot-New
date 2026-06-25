const { Client } = require("pg");

const apply = process.argv.includes("--apply");
const json = process.argv.includes("--json");
const tolerance = Number(process.env.COST_REPAIR_TOLERANCE || 0.05);

const client = new Client({
  host: process.env.DB_HOST || "localhost",
  port: Number(process.env.DB_PORT || 5432),
  user: process.env.DB_USERNAME || "postgres",
  password: process.env.DB_PASSWORD || "01102003",
  database: process.env.DB_DATABASE || "AgriSense",
});

const aggregateCte = `
WITH main_cost AS (
  SELECT
    omo.id_operation,
    ROUND(COALESCE(SUM(CASE
      WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
      THEN COALESCE(
        omo.cout_total,
        COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0)
      )
      ELSE 0
    END), 0)::numeric, 2) AS cout_main_oeuvre,
    ROUND(COALESCE(SUM(CASE
      WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') = 'permanent'
      THEN COALESCE(
        omo.cout_total,
        COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0)
      )
      ELSE 0
    END), 0)::numeric, 2) AS cout_main_oeuvre_permanente,
    ROUND(COALESCE(SUM(CASE
      WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
      THEN COALESCE(
        omo.cout_total,
        COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0)
      )
      ELSE 0
    END), 0)::numeric, 2) AS cout_main_oeuvre_occasionnelle
  FROM operation_main_oeuvre omo
  JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
  LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
  GROUP BY omo.id_operation
),
equipment_cost AS (
  SELECT
    oe.id_operation,
    ROUND(COALESCE(SUM(
      CASE
        WHEN oe.cout_total_equipement_mad IS NOT NULL
        THEN COALESCE(oe.cout_total_equipement_mad, 0) - COALESCE(oe.cout_carburant_mad, 0)
        ELSE COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)
      END
    ), 0)::numeric, 2) AS cout_equipement
    ,
    ROUND(COALESCE(SUM(COALESCE(oe.cout_carburant_mad, 0)), 0)::numeric, 2) AS cout_carburant_mad
  FROM operation_equipement oe
  JOIN operation_agricole oa ON oa.id_operation = oe.id_operation
  LEFT JOIN equipement_materiel em ON em.id_em = COALESCE(oe.id_equipement_permanent, oe.id_em)
  GROUP BY oe.id_operation
),
intrant_cost AS (
  SELECT
    oi.id_operation,
    ROUND(COALESCE(SUM(
      CASE
        WHEN oi.id_carburant IS NOT NULL THEN 0
        WHEN oi.cout_total IS NOT NULL THEN COALESCE(oi.cout_total, 0)
        WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
        WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
        WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
        WHEN oi.id_article_autre IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(aa.prix_unitaire, 0)
        ELSE 0
      END
    ), 0)::numeric, 2) AS cout_intrants,
    ROUND(COALESCE(SUM(
      CASE
        WHEN oi.id_carburant IS NOT NULL
        THEN COALESCE(oi.cout_total, COALESCE(oi.quantite_utilisee, 0) * COALESCE(ca.prix_unitaire, 0))
        ELSE 0
      END
    ), 0)::numeric, 2) AS cout_carburant_intrants_mad
  FROM operation_intrant oi
  LEFT JOIN semence se ON se.id_semence = oi.id_semence
  LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
  LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
  LEFT JOIN carburant_stock ca ON ca.id_carburant = oi.id_carburant
  LEFT JOIN autre_article_stock aa ON aa.id_article_autre = oi.id_article_autre
  GROUP BY oi.id_operation
),
aggregates AS (
  SELECT
    oa.id_operation,
    oa.id_parcelle,
    oa.categorie_operation,
    oa.type_operation,
    oa.date_operation,
    ROUND(COALESCE(mc.cout_main_oeuvre, 0)::numeric, 2) AS cout_main_oeuvre_calcule,
    ROUND(COALESCE(mc.cout_main_oeuvre_permanente, 0)::numeric, 2) AS cout_main_oeuvre_permanente_calcule,
    ROUND(COALESCE(mc.cout_main_oeuvre_occasionnelle, 0)::numeric, 2) AS cout_main_oeuvre_occasionnelle_calcule,
    ROUND(COALESCE(ec.cout_equipement, 0)::numeric, 2) AS cout_equipement_calcule,
    ROUND((COALESCE(ec.cout_carburant_mad, 0) + COALESCE(ic.cout_carburant_intrants_mad, 0))::numeric, 2) AS cout_carburant_mad_calcule,
    ROUND(COALESCE(ic.cout_intrants, 0)::numeric, 2) AS cout_intrants_calcule,
    ROUND(COALESCE(oa.cout_main_oeuvre, 0)::numeric, 2) AS cout_main_oeuvre_stocke,
    ROUND(COALESCE(oa.cout_main_oeuvre_permanente, 0)::numeric, 2) AS cout_main_oeuvre_permanente_stocke,
    ROUND(COALESCE(oa.cout_main_oeuvre_occasionnelle, 0)::numeric, 2) AS cout_main_oeuvre_occasionnelle_stocke,
    ROUND(COALESCE(oa.cout_equipement, 0)::numeric, 2) AS cout_equipement_stocke,
    ROUND(COALESCE(oa.cout_carburant_mad, 0)::numeric, 2) AS cout_carburant_mad_stocke,
    ROUND(COALESCE(oa.cout_intrants, 0)::numeric, 2) AS cout_intrants_stocke,
    ROUND(COALESCE(oa.cout_autres, 0)::numeric, 2) AS cout_autres_stocke,
    ROUND(COALESCE(oa.cout_operation, 0)::numeric, 2) AS cout_operation_stocke,
    ROUND(COALESCE(oa.cout_total_operation, oa.cout_operation, 0)::numeric, 2) AS cout_total_operation_stocke
  FROM operation_agricole oa
  LEFT JOIN main_cost mc ON mc.id_operation = oa.id_operation
  LEFT JOIN equipment_cost ec ON ec.id_operation = oa.id_operation
  LEFT JOIN intrant_cost ic ON ic.id_operation = oa.id_operation
),
computed AS (
  SELECT
    aggregates.*,
    ROUND((
      cout_main_oeuvre_calcule
      + cout_equipement_calcule
      + cout_carburant_mad_calcule
      + cout_intrants_calcule
      + cout_autres_stocke
    )::numeric, 2) AS cout_total_calcule
  FROM aggregates
)
`;

const mismatchPredicate = `
ABS(cout_main_oeuvre_calcule - cout_main_oeuvre_stocke) > $1
OR ABS(cout_main_oeuvre_permanente_calcule - cout_main_oeuvre_permanente_stocke) > $1
OR ABS(cout_main_oeuvre_occasionnelle_calcule - cout_main_oeuvre_occasionnelle_stocke) > $1
OR ABS(cout_equipement_calcule - cout_equipement_stocke) > $1
OR ABS(cout_carburant_mad_calcule - cout_carburant_mad_stocke) > $1
OR ABS(cout_intrants_calcule - cout_intrants_stocke) > $1
OR ABS(cout_total_calcule - cout_operation_stocke) > $1
OR ABS(cout_total_calcule - cout_total_operation_stocke) > $1
`;

async function loadMismatches() {
  const result = await client.query(
    `${aggregateCte}
     SELECT
       id_operation,
       id_parcelle,
       categorie_operation,
       type_operation,
       date_operation,
       cout_main_oeuvre_calcule,
       cout_main_oeuvre_stocke,
       cout_main_oeuvre_permanente_calcule,
       cout_main_oeuvre_permanente_stocke,
       cout_main_oeuvre_occasionnelle_calcule,
       cout_main_oeuvre_occasionnelle_stocke,
       cout_equipement_calcule,
       cout_equipement_stocke,
       cout_carburant_mad_calcule,
       cout_carburant_mad_stocke,
       cout_intrants_calcule,
       cout_intrants_stocke,
       cout_total_calcule,
       cout_operation_stocke,
       cout_total_operation_stocke,
       ROUND((cout_total_calcule - cout_total_operation_stocke)::numeric, 2) AS ecart_total
     FROM computed
     WHERE ${mismatchPredicate}
     ORDER BY id_operation`,
    [tolerance],
  );

  return result.rows;
}

async function applyRepair() {
  const result = await client.query(
    `${aggregateCte}
     UPDATE operation_agricole oa
     SET
       cout_main_oeuvre = computed.cout_main_oeuvre_calcule,
       cout_main_oeuvre_permanente = computed.cout_main_oeuvre_permanente_calcule,
       cout_main_oeuvre_occasionnelle = computed.cout_main_oeuvre_occasionnelle_calcule,
       cout_equipement = computed.cout_equipement_calcule,
       cout_carburant_mad = computed.cout_carburant_mad_calcule,
       cout_intrants = computed.cout_intrants_calcule,
       cout_operation = computed.cout_total_calcule,
       cout_total_operation = computed.cout_total_calcule
     FROM computed
     WHERE oa.id_operation = computed.id_operation
       AND (${mismatchPredicate})
     RETURNING
       oa.id_operation,
       oa.cout_main_oeuvre,
       oa.cout_main_oeuvre_permanente,
       oa.cout_main_oeuvre_occasionnelle,
       oa.cout_equipement,
       oa.cout_carburant_mad,
       oa.cout_intrants,
       oa.cout_operation,
       oa.cout_total_operation`,
    [tolerance],
  );

  return result.rows;
}

function printSummary(before, repaired, after) {
  const payload = {
    mode: apply ? "apply" : "dry-run",
    tolerance,
    mismatches_before: before.length,
    repaired: repaired.length,
    mismatches_after: after.length,
    operations_before: before,
    operations_repaired: repaired,
  };

  if (json) {
    console.log(JSON.stringify(payload, null, 2));
    return;
  }

  console.log(`Mode: ${payload.mode}`);
  console.log(`Tolerance: ${tolerance}`);
  console.log(`Operations incoherentes avant: ${before.length}`);

  if (before.length) {
    for (const row of before) {
      console.log(
        [
          `- operation ${row.id_operation}`,
          `parcelle ${row.id_parcelle}`,
          row.categorie_operation || row.type_operation || "categorie inconnue",
          `total stocke=${row.cout_total_operation_stocke}`,
          `total calcule=${row.cout_total_calcule}`,
          `ecart=${row.ecart_total}`,
        ].join(" | "),
      );
    }
  }

  if (!apply) {
    console.log(
      "Aucune modification appliquee. Relancer avec --apply pour corriger.",
    );
    return;
  }

  console.log(`Operations corrigees: ${repaired.length}`);
  console.log(`Operations incoherentes apres: ${after.length}`);
}

async function main() {
  await client.connect();

  const before = await loadMismatches();
  let repaired = [];
  let after = before;

  if (apply) {
    try {
      await client.query("BEGIN");
      repaired = await applyRepair();
      await client.query("COMMIT");
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    }

    after = await loadMismatches();
  }

  printSummary(before, repaired, after);
}

main()
  .catch((error) => {
    console.error("Erreur pendant la reparation des agregats de couts:", error);
    process.exitCode = 1;
  })
  .finally(async () => {
    await client.end().catch(() => undefined);
  });
