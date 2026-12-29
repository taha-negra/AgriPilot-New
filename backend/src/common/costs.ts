import { DataSource } from "typeorm";

function rowsFromQueryResult(result: any): any[] {
  if (Array.isArray(result) && Array.isArray(result[0])) {
    return result[0];
  }
  return Array.isArray(result) ? result : [];
}

async function ensureEconomicAnalysisSchema(dataSource: DataSource) {
  await dataSource.query(
    `ALTER TABLE analyse_economique
     ADD COLUMN IF NOT EXISTS charges_vente NUMERIC(14,2) DEFAULT 0`,
  );
  await dataSource.query(
    `UPDATE analyse_economique
     SET charges_vente = 0
     WHERE charges_vente IS NULL`,
  );
}

export async function calculateOperationCostWithDataSource(
  dataSource: DataSource,
  idOperation: number,
) {
  const operation = await dataSource.query(
    "SELECT id_operation FROM operation_agricole WHERE id_operation = $1",
    [idOperation],
  );
  if (!operation.length) {
    return {
      id_operation: idOperation,
      cout_main_oeuvre: 0,
      cout_equipement: 0,
      cout_intrants: 0,
      cout_total_operation: 0,
      production_recalculee: null,
      message: "Opération agricole introuvable",
    };
  }

  const mainOeuvreRows = await dataSource.query(
    `SELECT
       COALESCE(SUM(CASE WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
         THEN COALESCE(omo.cout_total, COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0))
         ELSE 0 END), 0) AS cout_main_oeuvre,
       0 AS cout_main_oeuvre_permanente,
       COALESCE(SUM(CASE WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
         THEN COALESCE(omo.cout_total, COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0))
         ELSE 0 END), 0) AS cout_main_oeuvre_occasionnelle
     FROM operation_main_oeuvre omo
     JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
     LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
     WHERE omo.id_operation = $1`,
    [idOperation],
  );

  const equipementRows = await dataSource.query(
    `SELECT
       COALESCE(SUM(
         CASE
           WHEN oe.cout_total_equipement_mad IS NOT NULL
             THEN COALESCE(oe.cout_total_equipement_mad, 0) - COALESCE(oe.cout_carburant_mad, 0)
           ELSE COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)
         END
       ), 0) AS cout_equipement,
       COALESCE(SUM(COALESCE(oe.cout_carburant_mad, 0)), 0) AS cout_carburant_mad
     FROM operation_equipement oe
     JOIN operation_agricole oa ON oa.id_operation = oe.id_operation
     LEFT JOIN equipement_materiel em ON em.id_em = COALESCE(oe.id_equipement_permanent, oe.id_em)
     WHERE oe.id_operation = $1`,
    [idOperation],
  );

  const intrantRows = await dataSource.query(
    `SELECT
       COALESCE(SUM(
         CASE
           WHEN oi.id_carburant IS NOT NULL THEN 0
           WHEN oi.cout_total IS NOT NULL THEN COALESCE(oi.cout_total, 0)
           WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
           WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
           WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
           WHEN oi.id_article_autre IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(aa.prix_unitaire, 0)
           ELSE 0
         END
       ), 0) AS cout_intrants,
       COALESCE(SUM(
         CASE
           WHEN oi.id_carburant IS NOT NULL
           THEN COALESCE(oi.cout_total, COALESCE(oi.quantite_utilisee, 0) * COALESCE(ca.prix_unitaire, 0))
           ELSE 0
         END
       ), 0) AS cout_carburant_intrants_mad
     FROM operation_intrant oi
     LEFT JOIN semence se ON se.id_semence = oi.id_semence
     LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
     LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
     LEFT JOIN carburant_stock ca ON ca.id_carburant = oi.id_carburant
     LEFT JOIN autre_article_stock aa ON aa.id_article_autre = oi.id_article_autre
     WHERE oi.id_operation = $1`,
    [idOperation],
  );

  const coutMainOeuvre = Number(mainOeuvreRows[0]?.cout_main_oeuvre ?? 0);
  const coutMainOeuvrePermanente = Number(
    mainOeuvreRows[0]?.cout_main_oeuvre_permanente ?? 0,
  );
  const coutMainOeuvreOccasionnelle = Number(
    mainOeuvreRows[0]?.cout_main_oeuvre_occasionnelle ?? 0,
  );
  const coutEquipement = Number(equipementRows[0]?.cout_equipement ?? 0);
  const coutCarburant =
    Number(equipementRows[0]?.cout_carburant_mad ?? 0) +
    Number(intrantRows[0]?.cout_carburant_intrants_mad ?? 0);
  const coutIntrants = Number(intrantRows[0]?.cout_intrants ?? 0);

  const existingCostRows = await dataSource.query(
    `SELECT COALESCE(cout_autres, 0) AS cout_autres
     FROM operation_agricole
     WHERE id_operation = $1`,
    [idOperation],
  );
  const coutAutres = Number(existingCostRows[0]?.cout_autres ?? 0);

  // Les couts directs d'operation restent separes pour les graphiques:
  // main-d'oeuvre occasionnelle, equipement hors carburant, carburant,
  // intrants et autres. La main-d'oeuvre permanente est gardee en snapshot
  // mais n'est pas imputee au cout direct de l'operation.
  const coutTotalOperation = Number(
    (
      coutMainOeuvre +
      coutEquipement +
      coutIntrants +
      coutCarburant +
      coutAutres
    ).toFixed(2),
  );

  await dataSource.query(
    `UPDATE operation_agricole
     SET cout_main_oeuvre = $1,
         cout_main_oeuvre_permanente = $2,
         cout_main_oeuvre_occasionnelle = $3,
         cout_equipement = $4,
         cout_carburant_mad = $5,
         cout_intrants = $6,
         cout_autres = $7,
         cout_operation = $8,
         cout_total_operation = $8
     WHERE id_operation = $9`,
    [
      coutMainOeuvre,
      coutMainOeuvrePermanente,
      coutMainOeuvreOccasionnelle,
      coutEquipement,
      coutCarburant,
      coutIntrants,
      coutAutres,
      coutTotalOperation,
      idOperation,
    ],
  );

  const affectedParcelleCulture = await dataSource.query(
    `SELECT COALESCE(
              oa.id_parcelle_culture,
              po.id_parcelle_culture,
              latest.id_parcelle_culture
            ) AS id_parcelle_culture
     FROM operation_agricole oa
     LEFT JOIN plan_operatoire po ON po.id_plan = oa.id_plan
     LEFT JOIN LATERAL (
       SELECT pc.id_parcelle_culture
       FROM parcelle_culture pc
       WHERE pc.id_parcelle = oa.id_parcelle
       ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
       LIMIT 1
     ) latest ON TRUE
     WHERE oa.id_operation = $1`,
    [idOperation],
  );

  if (affectedParcelleCulture[0]?.id_parcelle_culture) {
    await dataSource.query(
      `UPDATE parcelle_culture
       SET resultats_a_recalculer = TRUE
       WHERE id_parcelle_culture = $1
         AND statut_campagne = 'CLOTUREE'`,
      [Number(affectedParcelleCulture[0].id_parcelle_culture)],
    );
  }

  const productionRecalculee = affectedParcelleCulture[0]?.id_parcelle_culture
    ? await calculateProductionCostWithDataSource(
        dataSource,
        Number(affectedParcelleCulture[0].id_parcelle_culture),
        true,
      )
    : null;

  return {
    id_operation: idOperation,
    cout_main_oeuvre: coutMainOeuvre,
    cout_main_oeuvre_permanente: coutMainOeuvrePermanente,
    cout_main_oeuvre_occasionnelle: coutMainOeuvreOccasionnelle,
    cout_equipement: coutEquipement,
    cout_carburant_mad: coutCarburant,
    cout_intrants: coutIntrants,
    cout_autres: coutAutres,
    cout_total_operation: coutTotalOperation,
    production_recalculee: productionRecalculee,
    message: "Coût de l'opération calculé et mis à jour",
  };
}

/**
 * Une vente ou une operation a change : si la campagne etait deja cloturee, son
 * bilan final previendra que les chiffres ont bouge depuis.
 */
export async function flagClosedCampaign(
  dataSource: DataSource,
  row: { id_parcelle?: unknown; id_parcelle_culture?: unknown } | undefined,
) {
  const campaign = Number(row?.id_parcelle_culture) || null;
  const parcel = Number(row?.id_parcelle) || null;
  if (!campaign && !parcel) return;
  await dataSource.query(
    `UPDATE parcelle_culture
     SET resultats_a_recalculer = TRUE
     WHERE statut_campagne = 'CLOTUREE'
       AND id_parcelle_culture = COALESCE($1::int, (
         SELECT latest.id_parcelle_culture
         FROM parcelle_culture latest
         WHERE latest.id_parcelle = $2::int
         ORDER BY latest.date_debut DESC NULLS LAST,
                  latest.id_parcelle_culture DESC
         LIMIT 1
       ))`,
    [campaign, parcel],
  );
}

export async function calculateProductionCostWithDataSource(
  dataSource: DataSource,
  idParcelleCulture: number,
  recalculateAnalyses = true,
) {
  const parcelleCulture = await dataSource.query(
    "SELECT id_parcelle_culture FROM parcelle_culture WHERE id_parcelle_culture = $1",
    [idParcelleCulture],
  );
  if (!parcelleCulture.length) {
    return {
      id_parcelle_culture: idParcelleCulture,
      cout_production: 0,
      operations_mises_a_jour: [],
      productions_mises_a_jour: [],
      analyses_mises_a_jour: [],
      message: "Parcelle-culture introuvable",
    };
  }

  const updatedOperations = rowsFromQueryResult(
    await dataSource.query(
      `WITH operations AS (
       SELECT oa.id_operation
       FROM operation_agricole oa
       JOIN plan_operatoire po ON po.id_plan = oa.id_plan
       WHERE po.id_parcelle_culture = $1
       UNION
       SELECT oa.id_operation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       WHERE pc.id_parcelle_culture = $1
         AND oa.id_plan IS NULL
         AND COALESCE(oa.id_parcelle_culture, $1) = $1
     ),
     main_cost AS (
       SELECT omo.id_operation,
              SUM(
                CASE
                  WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
                  THEN COALESCE(
                    omo.cout_total,
                    COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0)
                  )
                  ELSE 0
                END
              ) AS cout_main_oeuvre,
              0 AS cout_main_oeuvre_permanente,
              SUM(
                CASE
                  WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
                  THEN COALESCE(
                    omo.cout_total,
                    COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0)
                  )
                  ELSE 0
                END
              ) AS cout_main_oeuvre_occasionnelle
       FROM operation_main_oeuvre omo
       JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
       LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
       WHERE omo.id_operation IN (SELECT id_operation FROM operations)
       GROUP BY omo.id_operation
     ),
     equipment_cost AS (
       SELECT oe.id_operation,
              SUM(
                CASE
                  WHEN oe.cout_total_equipement_mad IS NOT NULL
                    THEN COALESCE(oe.cout_total_equipement_mad, 0) - COALESCE(oe.cout_carburant_mad, 0)
                  ELSE COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(em.cout_utilisation, 0)
                END
              ) AS cout_equipement,
              SUM(COALESCE(oe.cout_carburant_mad, 0)) AS cout_carburant_mad
       FROM operation_equipement oe
       JOIN operation_agricole oa ON oa.id_operation = oe.id_operation
       LEFT JOIN equipement_materiel em ON em.id_em = COALESCE(oe.id_equipement_permanent, oe.id_em)
       WHERE oe.id_operation IN (SELECT id_operation FROM operations)
       GROUP BY oe.id_operation
     ),
     intrant_cost AS (
       SELECT
         oi.id_operation,
         SUM(
           CASE
             WHEN oi.id_carburant IS NOT NULL THEN 0
             WHEN oi.cout_total IS NOT NULL THEN COALESCE(oi.cout_total, 0)
             WHEN oi.id_semence IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(se.prix_unitaire, 0)
             WHEN oi.id_fertilisant IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(fe.prix_unitaire, 0)
             WHEN oi.id_produit_phyto IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(pp.prix_unitaire, 0)
             WHEN oi.id_article_autre IS NOT NULL THEN COALESCE(oi.quantite_utilisee, 0) * COALESCE(aa.prix_unitaire, 0)
             ELSE 0
           END
         ) AS cout_intrants,
         SUM(
           CASE
             WHEN oi.id_carburant IS NOT NULL
             THEN COALESCE(oi.cout_total, COALESCE(oi.quantite_utilisee, 0) * COALESCE(ca.prix_unitaire, 0))
             ELSE 0
           END
         ) AS cout_carburant_intrants_mad
       FROM operation_intrant oi
       LEFT JOIN semence se ON se.id_semence = oi.id_semence
       LEFT JOIN fertilisant fe ON fe.id_fertilisant = oi.id_fertilisant
       LEFT JOIN produit_phytosanitaire pp ON pp.id_produit_phyto = oi.id_produit_phyto
       LEFT JOIN carburant_stock ca ON ca.id_carburant = oi.id_carburant
       LEFT JOIN autre_article_stock aa ON aa.id_article_autre = oi.id_article_autre
       WHERE oi.id_operation IN (SELECT id_operation FROM operations)
       GROUP BY oi.id_operation
     ),
     total_cost AS (
       SELECT
         operations.id_operation,
         COALESCE(main_cost.cout_main_oeuvre, 0)
           + COALESCE(equipment_cost.cout_equipement, 0)
           + COALESCE(equipment_cost.cout_carburant_mad, 0)
           + COALESCE(intrant_cost.cout_carburant_intrants_mad, 0)
           + COALESCE(intrant_cost.cout_intrants, 0)
           + COALESCE(oa.cout_autres, 0) AS cout_total
       FROM operations
       JOIN operation_agricole oa ON oa.id_operation = operations.id_operation
       LEFT JOIN main_cost ON main_cost.id_operation = operations.id_operation
       LEFT JOIN equipment_cost ON equipment_cost.id_operation = operations.id_operation
       LEFT JOIN intrant_cost ON intrant_cost.id_operation = operations.id_operation
     )
     UPDATE operation_agricole oa
     SET cout_main_oeuvre = ROUND(COALESCE(main_cost.cout_main_oeuvre, 0)::numeric, 2),
         cout_main_oeuvre_permanente = ROUND(COALESCE(main_cost.cout_main_oeuvre_permanente, 0)::numeric, 2),
         cout_main_oeuvre_occasionnelle = ROUND(COALESCE(main_cost.cout_main_oeuvre_occasionnelle, 0)::numeric, 2),
         cout_equipement = ROUND(COALESCE(equipment_cost.cout_equipement, 0)::numeric, 2),
         cout_carburant_mad = ROUND((COALESCE(equipment_cost.cout_carburant_mad, 0) + COALESCE(intrant_cost.cout_carburant_intrants_mad, 0))::numeric, 2),
         cout_intrants = ROUND(COALESCE(intrant_cost.cout_intrants, 0)::numeric, 2),
         cout_operation = ROUND(total_cost.cout_total::numeric, 2),
         cout_total_operation = ROUND(total_cost.cout_total::numeric, 2)
     FROM total_cost
     LEFT JOIN main_cost ON main_cost.id_operation = total_cost.id_operation
     LEFT JOIN equipment_cost ON equipment_cost.id_operation = total_cost.id_operation
     LEFT JOIN intrant_cost ON intrant_cost.id_operation = total_cost.id_operation
     WHERE oa.id_operation = total_cost.id_operation
     RETURNING oa.id_operation, oa.cout_operation`,
      [idParcelleCulture],
    ),
  );

  const costRows = await dataSource.query(
    `SELECT COALESCE(SUM(COALESCE(oa.cout_operation, 0)), 0) AS cout_production
     FROM (
       SELECT oa.id_operation, oa.cout_operation
       FROM plan_operatoire po
       LEFT JOIN operation_agricole oa ON oa.id_plan = po.id_plan
       WHERE po.id_parcelle_culture = $1
       UNION
       SELECT oa.id_operation, oa.cout_operation
       FROM operation_agricole oa
       JOIN parcelle p ON p.id_parcelle = oa.id_parcelle
       JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       WHERE pc.id_parcelle_culture = $1
         AND oa.id_plan IS NULL
         AND COALESCE(oa.id_parcelle_culture, $1) = $1
     ) oa`,
    [idParcelleCulture],
  );
  const coutProduction = Number(costRows[0]?.cout_production ?? 0);

  const updatedProductions = rowsFromQueryResult(
    await dataSource.query(
      `UPDATE production pr
     SET
       cout_production = $1,
       rendement_hectare = CASE
         WHEN COALESCE(p.superficie_parcelle, 0) > 0
         THEN ROUND((COALESCE(pr.quantite_produite, 0) / p.superficie_parcelle)::numeric, 2)
         ELSE 0
       END
     FROM parcelle_culture pc
     JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
     WHERE pr.id_parcelle_culture = pc.id_parcelle_culture
       AND pr.id_parcelle_culture = $2
     RETURNING pr.*`,
      [coutProduction, idParcelleCulture],
    ),
  );

  const updatedAnalyses = [];
  if (recalculateAnalyses) {
    for (const production of updatedProductions) {
      updatedAnalyses.push(
        await calculateEconomicAnalysisForProductionWithDataSource(
          dataSource,
          Number(production.id_produit),
          false,
        ),
      );
    }
  }

  return {
    id_parcelle_culture: idParcelleCulture,
    cout_production: coutProduction,
    operations_mises_a_jour: updatedOperations,
    productions_mises_a_jour: updatedProductions,
    analyses_mises_a_jour: updatedAnalyses,
    message: updatedProductions.length
      ? "Coût de production recalculé depuis les coûts réels des opérations"
      : "Aucune production trouvée pour cette parcelle-culture",
  };
}

export async function calculateEconomicAnalysisForProductionWithDataSource(
  dataSource: DataSource,
  idProduit: number,
  recalculateProductionCost = true,
) {
  await ensureEconomicAnalysisSchema(dataSource);

  const productionRows = await dataSource.query(
    "SELECT * FROM production WHERE id_produit = $1",
    [idProduit],
  );
  if (!productionRows.length) {
    return { message: "Production introuvable" };
  }

  if (recalculateProductionCost && productionRows[0].id_parcelle_culture) {
    await calculateProductionCostWithDataSource(
      dataSource,
      Number(productionRows[0].id_parcelle_culture),
      false,
    );
  }

  const refreshedProductionRows = await dataSource.query(
    "SELECT * FROM production WHERE id_produit = $1",
    [idProduit],
  );
  const production = refreshedProductionRows[0];
  const caRows = await dataSource.query(
    `SELECT
       COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) AS chiffre_affaires,
       MIN(id_vente) AS id_vente
     FROM vente
     WHERE id_produit = $1
        OR id_parcelle_culture = $2
        OR id_lot_recolte IN (
          SELECT lr.id_lot_recolte
          FROM lot_recolte lr
          JOIN recolte r ON r.id_recolte = lr.id_recolte
          WHERE r.id_parcelle_culture = $2
        )`,
    [idProduit, productionRows[0].id_parcelle_culture],
  );
  const chiffreAffaires = Number(caRows[0]?.chiffre_affaires ?? 0);
  const chargesVenteRows = await dataSource.query(
    `SELECT COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) AS charges_vente
     FROM vente
     WHERE id_produit = $1
        OR id_parcelle_culture = $2
        OR id_lot_recolte IN (
          SELECT lr.id_lot_recolte
          FROM lot_recolte lr
          JOIN recolte r ON r.id_recolte = lr.id_recolte
          WHERE r.id_parcelle_culture = $2
        )`,
    [idProduit, productionRows[0].id_parcelle_culture],
  );
  const chargesVente = Number(chargesVenteRows[0]?.charges_vente ?? 0);
  const charges = Number(production.cout_production ?? 0);
  const marges = Number((chiffreAffaires - charges - chargesVente).toFixed(2));
  const idVente = caRows[0]?.id_vente ?? null;

  const existing = await dataSource.query(
    "SELECT id_analyse_eco FROM analyse_economique WHERE id_produit = $1 ORDER BY id_analyse_eco LIMIT 1",
    [idProduit],
  );

  if (existing.length) {
    const updated = rowsFromQueryResult(
      await dataSource.query(
        `UPDATE analyse_economique
       SET id_vente = $1, chiffre_affaires = $2, charges = $3, marges = $4, charges_vente = $5
       WHERE id_analyse_eco = $6
       RETURNING *`,
        [
          idVente,
          chiffreAffaires,
          charges,
          marges,
          chargesVente,
          existing[0].id_analyse_eco,
        ],
      ),
    );
    return {
      ...updated[0],
      message: "Analyse économique mise à jour depuis production et ventes",
    };
  }

  const inserted = await dataSource.query(
    `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges, charges_vente)
     VALUES ($1, $2, $3, $4, $5, $6)
     RETURNING *`,
    [idProduit, idVente, chiffreAffaires, charges, marges, chargesVente],
  );

  return {
    ...inserted[0],
    message: "Analyse économique créée depuis production et ventes",
  };
}

/**
 * SQL : cout direct d'une operation, somme de ses postes. Les anciennes
 * operations n'ont que leur total.
 */
export function operationDirectCost(alias = "oa") {
  const components =
    `COALESCE(${alias}.cout_intrants, 0)` +
    ` + COALESCE(${alias}.cout_carburant_mad, 0)` +
    ` + COALESCE(${alias}.cout_equipement, 0)` +
    ` + COALESCE(${alias}.cout_main_oeuvre_occasionnelle, ${alias}.cout_main_oeuvre, 0)` +
    ` + COALESCE(${alias}.cout_autres, 0)`;
  return `CASE WHEN (${components}) > 0 THEN (${components}) ELSE COALESCE(${alias}.cout_total_operation, ${alias}.cout_operation, 0) END`;
}
