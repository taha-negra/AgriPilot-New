import { runOnce } from "../common/utils/once";
import { Injectable } from "@nestjs/common";
import { DataSource } from "typeorm";

/**
 * Culture en place à cette date. L'application n'envoie pas de date de début :
 * une culture sans date compte donc tant que sa campagne n'est pas clôturée.
 */
const cropInProgress = (today: string) =>
  `(pc.date_debut IS NULL OR pc.date_debut <= ${today})
          AND (pc.date_fin IS NULL OR pc.date_fin >= ${today})
          AND COALESCE(pc.statut_campagne, '') <> 'CLOTUREE'`;

@Injectable()
export class DashboardService {
  constructor(private readonly dataSource: DataSource) {}

  async summary(idExploitation: number) {
    await this.ensureDashboardSummarySchema();

    const [
      exploitations,
      kpiRows,
      plannedOperations,
      parcelRows,
      parcelEconomyRows,
      stockSummaryRows,
      stockCriticalRows,
      equipmentRows,
      workforceRows,
      salesRows,
      meteoRows,
    ] = await Promise.all([
      this.dataSource.query(
        `SELECT e.id_exploitation, e.nom_exploitation, e.nombre_parcelle,
                ex.id_exploitant, ex.nom, ex.prenom, ex.email
         FROM exploitation e
         LEFT JOIN exploitant ex ON ex.id_exploitant = e.id_exploitant
         WHERE e.id_exploitation = $1`,
        [idExploitation],
      ),
      this.dataSource.query(this.dashboardKpiSql(), [idExploitation]),
      this.dataSource.query(this.dashboardPlannedOperationsSql(), [
        idExploitation,
      ]),
      this.dataSource.query(this.dashboardParcelsSql(), [idExploitation]),
      this.dataSource.query(this.dashboardParcelEconomySql(), [
        idExploitation,
      ]),
      this.dataSource.query(this.dashboardStockSummarySql(), [idExploitation]),
      this.dataSource.query(this.dashboardCriticalStocksSql(), [
        idExploitation,
      ]),
      this.dataSource.query(
        `SELECT
           COUNT(*)::int AS total,
           COUNT(*) FILTER (WHERE COALESCE(actif, TRUE) = TRUE)::int AS actifs,
           COUNT(*) FILTER (
             WHERE LOWER(COALESCE(etat_actuel, etat, '')) LIKE '%panne%'
                OR LOWER(COALESCE(etat_actuel, etat, '')) LIKE '%hors%'
           )::int AS en_panne
         FROM equipement_materiel
         WHERE id_exploitation = $1`,
        [idExploitation],
      ),
      this.dataSource.query(
        `SELECT
           COUNT(*)::int AS total,
           COUNT(*) FILTER (WHERE COALESCE(actif, TRUE) = TRUE)::int AS actifs,
           COUNT(*) FILTER (
             WHERE COALESCE(actif, TRUE) = TRUE
               AND COALESCE(type_main_oeuvre, type_mo, '') = 'permanent'
           )::int AS permanents
         FROM main_oeuvre
         WHERE id_exploitation = $1`,
        [idExploitation],
      ),
      this.dataSource.query(this.dashboardRecentSalesSql(), [idExploitation]),
      this.dataSource.query(
        `SELECT *
         FROM meteo
         WHERE id_exploitation = $1
         ORDER BY date_mesure DESC NULLS LAST, created_at DESC
         LIMIT 1`,
        [idExploitation],
      ),
    ]);

    if (!exploitations.length) {
      return { message: "Exploitation introuvable" };
    }

    const kpis = kpiRows[0] ?? {};
    const stockSummary = stockSummaryRows[0] ?? {};
    const equipment = equipmentRows[0] ?? {};
    const workforce = workforceRows[0] ?? {};
    const parcelEconomy = parcelEconomyRows ?? [];
    // Sans vente ni dépense dans le mois, aucune parcelle n'est « la plus
    // rentable » ni « la plus coûteuse ».
    const bestParcel =
      parcelEconomy.find((row) => Number(row.recettes_mois ?? 0) > 0) ?? null;
    const mostExpensiveParcel =
      parcelEconomy
        .filter((row) => Number(row.couts_mois ?? 0) > 0)
        .sort((a, b) => Number(b.couts_mois) - Number(a.couts_mois))[0] ?? null;

    const alerts = this.buildDashboardAlerts({
      kpis,
      plannedOperations,
      stockCriticalRows,
      parcelRows,
      equipment,
      parcelEconomy,
    });

    return {
      generated_at: new Date().toISOString(),
      exploitation: {
        ...exploitations[0],
        campagne_active: kpis.campagne_active ?? null,
      },
      kpis: {
        parcelles_total: Number(kpis.parcelles_total ?? 0),
        parcelles_actives: Number(kpis.parcelles_actives ?? 0),
        cultures_en_cours: Number(kpis.cultures_en_cours ?? 0),
        operations_prevues_aujourdhui: Number(
          kpis.operations_prevues_aujourdhui ?? 0,
        ),
        operations_en_retard: Number(kpis.operations_en_retard ?? 0),
        operations_prevues_semaine: Number(
          kpis.operations_prevues_semaine ?? 0,
        ),
        operations_realisees_mois: Number(
          kpis.operations_realisees_mois ?? 0,
        ),
        couts_mois: Number(kpis.couts_mois ?? 0),
        recettes_mois: Number(kpis.recettes_mois ?? 0),
        marge_provisoire: Number(kpis.marge_provisoire ?? 0),
        alertes_actives: alerts.length,
      },
      operations: {
        prevues: plannedOperations,
        message:
          plannedOperations.length === 0
            ? "Aucune opération prévue pour aujourd'hui."
            : null,
      },
      economique: {
        couts_mois: Number(kpis.couts_mois ?? 0),
        recettes_mois: Number(kpis.recettes_mois ?? 0),
        marge_brute_provisoire: Number(kpis.marge_provisoire ?? 0),
        marge_complete: null,
        statut: "PROVISOIRE",
        parcelle_plus_rentable: bestParcel,
        parcelle_plus_couteuse: mostExpensiveParcel,
        culture_plus_rentable: bestParcel?.culture_actuelle
          ? {
              nom_culture: bestParcel.culture_actuelle,
              marge_mois: Number(bestParcel.marge_mois ?? 0),
            }
          : null,
      },
      parcelles: {
        total: Number(kpis.parcelles_total ?? 0),
        actives: Number(kpis.parcelles_actives ?? 0),
        items: parcelRows,
      },
      stocks: {
        articles: Number(stockSummary.articles ?? 0),
        stock_faible: Number(stockSummary.stock_faible ?? 0),
        rupture: Number(stockSummary.rupture ?? 0),
        carburant_disponible: Number(stockSummary.carburant_disponible ?? 0),
        intrants_critiques: stockCriticalRows,
      },
      equipements: {
        total: Number(equipment.total ?? 0),
        actifs: Number(equipment.actifs ?? 0),
        en_panne: Number(equipment.en_panne ?? 0),
      },
      main_oeuvre: {
        total: Number(workforce.total ?? 0),
        actifs: Number(workforce.actifs ?? 0),
        permanents: Number(workforce.permanents ?? 0),
      },
      ventes: {
        recentes: salesRows,
        total_mois: Number(kpis.recettes_mois ?? 0),
        derniere_vente: salesRows[0] ?? null,
      },
      meteo: {
        latest: meteoRows[0] ?? null,
      },
      alertes: alerts,
    };
  }

  async exploitationResume(idExploitation: number) {
    const readingExploitation = this.dataSource.query(
      `SELECT e.*, ex.nom, ex.prenom, ex.email, ex.telephone
       FROM exploitation e
       LEFT JOIN exploitant ex ON ex.id_exploitant = e.id_exploitant
       WHERE e.id_exploitation = $1`,
      [idExploitation],
    );

    const readingIndicators = this.dataSource.query(
      `WITH parcelles AS (
         SELECT id_parcelle, superficie_parcelle
         FROM parcelle
         WHERE id_exploitation = $1
       ),
       operations AS (
         SELECT COUNT(*) AS nombre_operations, COALESCE(SUM(COALESCE(oa.cout_operation, 0)), 0) AS cout_total_operations
         FROM operation_agricole oa
         JOIN parcelles p ON p.id_parcelle = oa.id_parcelle
       ),
       productions AS (
         SELECT pr.*
         FROM production pr
         JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
         JOIN parcelles p ON p.id_parcelle = pc.id_parcelle
       ),
       ventes AS (
         SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
         WHERE v.id_produit IN (SELECT id_produit FROM productions)
            OR pr2.id_produit IN (SELECT id_produit FROM productions)
       )
       SELECT
         (SELECT COUNT(*) FROM parcelles) AS nombre_parcelles,
         (SELECT COALESCE(SUM(COALESCE(superficie_parcelle, 0)), 0) FROM parcelles) AS superficie_totale_parcelles,
         (SELECT COUNT(*) FROM productions) AS nombre_productions,
         (SELECT COALESCE(SUM(COALESCE(quantite_produite, 0)), 0) FROM productions) AS quantite_produite_totale,
         (SELECT COALESCE(SUM(COALESCE(cout_production, 0)), 0) FROM productions) AS cout_production_total,
         (SELECT COALESCE(AVG(rendement_hectare), 0) FROM productions WHERE rendement_hectare IS NOT NULL) AS rendement_moyen,
         (SELECT nombre_operations FROM operations) AS nombre_operations,
         (SELECT cout_total_operations FROM operations) AS cout_total_operations,
         (SELECT COUNT(*) FROM ventes) AS nombre_ventes,
         (SELECT COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) FROM ventes) AS chiffre_affaires,
         (SELECT COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) FROM ventes) AS charges_vente,
         (SELECT COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) FROM ventes)
           - (SELECT COALESCE(SUM(COALESCE(cout_production, 0)), 0) FROM productions)
           - (SELECT COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) FROM ventes) AS marge_nette`,
      [idExploitation],
    );

    const readingParcels = this.dataSource.query(
      `WITH op AS (
         SELECT id_parcelle, COUNT(*) AS nombre_operations, COALESCE(SUM(COALESCE(cout_operation, 0)), 0) AS cout_operations
         FROM operation_agricole
         GROUP BY id_parcelle
       ),
       prod AS (
         SELECT pc.id_parcelle, COALESCE(SUM(COALESCE(pr.quantite_produite, 0)), 0) AS quantite_produite,
                COALESCE(SUM(COALESCE(pr.cout_production, 0)), 0) AS cout_production,
                COALESCE(AVG(pr.rendement_hectare), 0) AS rendement_hectare
         FROM parcelle_culture pc
         LEFT JOIN production pr ON pr.id_parcelle_culture = pc.id_parcelle_culture
         GROUP BY pc.id_parcelle
       ),
       ca AS (
         SELECT pc.id_parcelle,
                COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) AS chiffre_affaires,
                COALESCE(SUM(COALESCE(vc.total_charges_vente, 0)), 0) AS charges_vente
         FROM parcelle_culture pc
         JOIN production pr ON pr.id_parcelle_culture = pc.id_parcelle_culture
         LEFT JOIN (
           SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
           FROM vente v
           LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
           LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
           LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
         ) vc ON vc.id_produit_effectif = pr.id_produit
         GROUP BY pc.id_parcelle
       )
       SELECT
         p.id_parcelle,
         p.nom_parcelle,
         p.superficie_parcelle,
         p.type_sol,
         p.methode_irrigation,
         c.nom_culture AS cultures,
         COALESCE(op.nombre_operations, 0) AS nombre_operations,
         COALESCE(op.cout_operations, 0) AS cout_operations,
         COALESCE(prod.quantite_produite, 0) AS quantite_produite,
         COALESCE(prod.cout_production, 0) AS cout_production,
         COALESCE(prod.rendement_hectare, 0) AS rendement_hectare,
         COALESCE(ca.chiffre_affaires, 0) AS chiffre_affaires,
         COALESCE(ca.charges_vente, 0) AS charges_vente,
         COALESCE(ca.chiffre_affaires, 0) - COALESCE(prod.cout_production, 0) - COALESCE(ca.charges_vente, 0) AS marge_nette
       FROM parcelle p
       LEFT JOIN LATERAL (
         SELECT cu.nom_culture
         FROM parcelle_culture pc
         JOIN culture cu ON cu.id_culture = pc.id_culture
         WHERE pc.id_parcelle = p.id_parcelle
         ORDER BY pc.date_debut DESC NULLS LAST, pc.id_parcelle_culture DESC
         LIMIT 1
       ) c ON TRUE
       LEFT JOIN op ON op.id_parcelle = p.id_parcelle
       LEFT JOIN prod ON prod.id_parcelle = p.id_parcelle
       LEFT JOIN ca ON ca.id_parcelle = p.id_parcelle
       WHERE p.id_exploitation = $1
       ORDER BY p.id_parcelle`,
      [idExploitation],
    );

    const readingWeather = this.dataSource.query(
      `SELECT *
       FROM meteo
       WHERE id_exploitation = $1
       ORDER BY date_mesure DESC NULLS LAST, created_at DESC
       LIMIT 1`,
      [idExploitation],
    );

    const readingStockAlerts = this.dataSource.query(
      `SELECT *
       FROM stock
       WHERE id_exploitation = $1
         AND COALESCE(quantite_stock, 0) <= COALESCE(seuil_alerte, 0)
       ORDER BY id_stock`,
      [idExploitation],
    );

    const [exploitations, indicateurs, parcelles, meteoLatest, stockAlertes] =
      await Promise.all([
        readingExploitation,
        readingIndicators,
        readingParcels,
        readingWeather,
        readingStockAlerts,
      ]);
    if (!exploitations.length) {
      return { message: "Exploitation introuvable" };
    }

    return {
      exploitation: exploitations[0],
      indicateurs: indicateurs[0],
      meteo_latest: meteoLatest[0] ?? null,
      stock_alertes: stockAlertes,
      parcelles,
    };
  }

  async comparaisonParcelles(idExploitation: number) {
    return this.dataSource.query(
      `WITH prod AS (
         SELECT pc.id_parcelle_culture, pr.id_produit, pr.quantite_produite, pr.cout_production, pr.rendement_hectare
         FROM parcelle_culture pc
         LEFT JOIN production pr ON pr.id_parcelle_culture = pc.id_parcelle_culture
       ),
       ca AS (
         SELECT pr.id_produit,
                COALESCE(SUM(COALESCE(vc.montant_total_recu_mad, COALESCE(vc.quantite_vendue, 0) * COALESCE(vc.prix_unitaire_calcule_mad, vc.prix_unitaire, 0))), 0) AS chiffre_affaires,
                COALESCE(SUM(COALESCE(vc.total_charges_vente, 0)), 0) AS charges_vente
         FROM production pr
         LEFT JOIN (
           SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
           FROM vente v
           LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
           LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
           LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
         ) vc ON vc.id_produit_effectif = pr.id_produit
         GROUP BY pr.id_produit
       )
       SELECT
         p.id_parcelle,
         p.nom_parcelle,
         c.nom_culture,
         p.superficie_parcelle,
         COALESCE(SUM(COALESCE(prod.quantite_produite, 0)), 0) AS quantite_produite,
         COALESCE(SUM(COALESCE(prod.cout_production, 0)), 0) AS cout_production,
         COALESCE(SUM(COALESCE(ca.chiffre_affaires, 0)), 0) AS chiffre_affaires,
         COALESCE(SUM(COALESCE(ca.charges_vente, 0)), 0) AS charges_vente,
         COALESCE(SUM(COALESCE(ca.chiffre_affaires, 0)), 0) - COALESCE(SUM(COALESCE(prod.cout_production, 0)), 0) - COALESCE(SUM(COALESCE(ca.charges_vente, 0)), 0) AS marge_nette,
         COALESCE(AVG(prod.rendement_hectare), 0) AS rendement_hectare,
         CASE
           WHEN COALESCE(p.superficie_parcelle, 0) > 0
           THEN ROUND(((COALESCE(SUM(COALESCE(ca.chiffre_affaires, 0)), 0) - COALESCE(SUM(COALESCE(prod.cout_production, 0)), 0) - COALESCE(SUM(COALESCE(ca.charges_vente, 0)), 0)) / p.superficie_parcelle)::numeric, 2)
           ELSE 0
         END AS marge_hectare
       FROM parcelle p
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle = p.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       LEFT JOIN prod ON prod.id_parcelle_culture = pc.id_parcelle_culture
       LEFT JOIN ca ON ca.id_produit = prod.id_produit
       WHERE p.id_exploitation = $1
       GROUP BY p.id_parcelle, c.nom_culture
       ORDER BY marge_nette DESC`,
      [idExploitation],
    );
  }

  async stocksResume(idExploitation: number) {
    const stocks = await this.dataSource.query(
      `SELECT
         s.*,
         CASE WHEN COALESCE(s.quantite_stock, 0) <= COALESCE(s.seuil_alerte, 0) THEN true ELSE false END AS en_alerte
       FROM stock s
       WHERE s.id_exploitation = $1
       ORDER BY s.type_stock_intrant, s.id_stock`,
      [idExploitation],
    );

    const details = await this.dataSource.query(
      `SELECT 'semence' AS categorie, se.id_semence AS id_intrant, se.nom_semence AS nom_intrant, se.type_semence AS type_intrant, s.quantite_stock AS quantite, se.prix_unitaire, se.id_stock
       FROM semence se
       JOIN stock s ON s.id_stock = se.id_stock
       WHERE s.id_exploitation = $1
       UNION ALL
       SELECT 'fertilisant', fe.id_fertilisant, fe.nom_fertilisant, fe.type_fertilisant, s.quantite_stock, fe.prix_unitaire, fe.id_stock
       FROM fertilisant fe
       JOIN stock s ON s.id_stock = fe.id_stock
       WHERE s.id_exploitation = $1
       UNION ALL
       SELECT 'produit_phyto', pp.id_produit_phyto, pp.nom_produit, pp.type_produit, s.quantite_stock, pp.prix_unitaire, pp.id_stock
       FROM produit_phytosanitaire pp
       JOIN stock s ON s.id_stock = pp.id_stock
       WHERE s.id_exploitation = $1
       ORDER BY categorie, nom_intrant`,
      [idExploitation],
    );

    return {
      stocks,
      intrants: details,
      alertes: stocks.filter((stock) => stock.en_alerte),
    };
  }

  async parcelleResume(idParcelle: number) {
    const parcelles = await this.dataSource.query(
      `SELECT p.*, e.id_exploitation, e.nom_exploitation, e.latitude, e.longitude
       FROM parcelle p
       LEFT JOIN exploitation e ON e.id_exploitation = p.id_exploitation
       WHERE p.id_parcelle = $1`,
      [idParcelle],
    );

    if (!parcelles.length) {
      return { message: "Parcelle introuvable" };
    }

    const cultures = await this.dataSource.query(
      `SELECT pc.*, c.nom_culture, c.variete, i.nom_itineraire
       FROM parcelle_culture pc
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       LEFT JOIN itineraire_cultural i ON i.id_itineraire = pc.id_itineraire
       WHERE pc.id_parcelle = $1
       ORDER BY pc.date_debut DESC NULLS LAST`,
      [idParcelle],
    );

    const indicateurs = await this.dataSource.query(
      `WITH operations AS (
         SELECT *
         FROM operation_agricole
         WHERE id_parcelle = $1
       ),
       productions AS (
         SELECT pr.*
         FROM production pr
         JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
         WHERE pc.id_parcelle = $1
       ),
       ventes AS (
         SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
         WHERE v.id_produit IN (SELECT id_produit FROM productions)
            OR pr2.id_produit IN (SELECT id_produit FROM productions)
       )
       SELECT
         (SELECT COUNT(*) FROM operations) AS nombre_operations,
         (SELECT COALESCE(SUM(COALESCE(cout_operation, 0)), 0) FROM operations) AS cout_operations,
         (SELECT COUNT(*) FROM productions) AS nombre_productions,
         (SELECT COALESCE(SUM(COALESCE(quantite_produite, 0)), 0) FROM productions) AS quantite_produite,
         (SELECT COALESCE(SUM(COALESCE(cout_production, 0)), 0) FROM productions) AS cout_production,
         (SELECT COALESCE(AVG(rendement_hectare), 0) FROM productions WHERE rendement_hectare IS NOT NULL) AS rendement_hectare,
         (SELECT COUNT(*) FROM ventes) AS nombre_ventes,
         (SELECT COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) FROM ventes) AS chiffre_affaires,
         (SELECT COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) FROM ventes) AS charges_vente,
         (SELECT COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) FROM ventes)
           - (SELECT COALESCE(SUM(COALESCE(cout_production, 0)), 0) FROM productions)
           - (SELECT COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) FROM ventes) AS marge_nette`,
      [idParcelle],
    );

    const dernieresOperations = await this.dataSource.query(
      `SELECT *
       FROM operation_agricole
       WHERE id_parcelle = $1
       ORDER BY date_operation DESC NULLS LAST, id_operation DESC
       LIMIT 8`,
      [idParcelle],
    );

    const meteoLatest = await this.dataSource.query(
      `SELECT m.*
       FROM meteo m
       JOIN exploitation e ON e.id_exploitation = m.id_exploitation
       JOIN parcelle p ON p.id_exploitation = e.id_exploitation
       WHERE p.id_parcelle = $1
       ORDER BY m.date_mesure DESC NULLS LAST, m.created_at DESC
       LIMIT 1`,
      [idParcelle],
    );

    return {
      parcelle: parcelles[0],
      cultures,
      indicateurs: indicateurs[0],
      operations_recentes: dernieresOperations,
      meteo_latest: meteoLatest[0] ?? null,
    };
  }

  async coutsDetailParcelle(idParcelle: number) {
    return this.dataSource.query(
      `WITH main_cost AS (
         SELECT omo.id_operation,
                SUM(CASE
                  WHEN COALESCE(omo.type_intervenant_snapshot, mo.type_main_oeuvre, 'permanent') <> 'permanent'
                  THEN COALESCE(omo.cout_total, COALESCE(oa.duree_heures, oa.duree_operation, 0) * COALESCE(omo.tarif_snapshot, mo.cout, 0))
                  ELSE 0
                END) AS cout_main_oeuvre
         FROM operation_main_oeuvre omo
         JOIN operation_agricole oa ON oa.id_operation = omo.id_operation
         LEFT JOIN main_oeuvre mo ON mo.cin = omo.cin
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
         GROUP BY oi.id_operation
       )
       SELECT
         oa.id_operation,
         oa.type_operation,
         oa.date_operation,
         oa.duree_operation,
         COALESCE(main_cost.cout_main_oeuvre, 0) AS cout_main_oeuvre,
         COALESCE(equipment_cost.cout_equipement, 0) AS cout_equipement,
         COALESCE(equipment_cost.cout_carburant_mad, 0)
           + COALESCE(intrant_cost.cout_carburant_intrants_mad, 0) AS cout_carburant_mad,
         COALESCE(intrant_cost.cout_intrants, 0) AS cout_intrants,
         COALESCE(oa.cout_autres, 0) AS cout_autres,
         COALESCE(main_cost.cout_main_oeuvre, 0)
           + COALESCE(equipment_cost.cout_equipement, 0)
           + COALESCE(equipment_cost.cout_carburant_mad, 0)
           + COALESCE(intrant_cost.cout_carburant_intrants_mad, 0)
           + COALESCE(intrant_cost.cout_intrants, 0)
           + COALESCE(oa.cout_autres, 0) AS cout_total_calcule,
         COALESCE(oa.cout_operation, 0) AS cout_operation_enregistre
       FROM operation_agricole oa
       LEFT JOIN main_cost ON main_cost.id_operation = oa.id_operation
       LEFT JOIN equipment_cost ON equipment_cost.id_operation = oa.id_operation
       LEFT JOIN intrant_cost ON intrant_cost.id_operation = oa.id_operation
       WHERE oa.id_parcelle = $1
       ORDER BY oa.date_operation DESC NULLS LAST, oa.id_operation DESC`,
      [idParcelle],
    );
  }

  async repartitionCoutsParcelle(idParcelle: number) {
    const detail = await this.coutsDetailParcelle(idParcelle);

    const totals = detail.reduce(
      (acc, row) => {
        acc.main_oeuvre += Number(row.cout_main_oeuvre ?? 0);
        acc.equipement += Number(row.cout_equipement ?? 0);
        acc.carburant += Number(row.cout_carburant_mad ?? 0);
        acc.intrants += Number(row.cout_intrants ?? 0);
        acc.autres += Number(row.cout_autres ?? 0);
        acc.total += Number(row.cout_total_calcule ?? 0);
        return acc;
      },
      {
        main_oeuvre: 0,
        equipement: 0,
        carburant: 0,
        intrants: 0,
        autres: 0,
        total: 0,
      },
    );

    const parTypeOperation = await this.dataSource.query(
      `SELECT type_operation, COUNT(*) AS nombre_operations, COALESCE(SUM(COALESCE(cout_operation, 0)), 0) AS cout_total
       FROM operation_agricole
       WHERE id_parcelle = $1
       GROUP BY type_operation
       ORDER BY cout_total DESC`,
      [idParcelle],
    );

    return {
      totaux: totals,
      repartition_postes: [
        { poste: "main_oeuvre", cout: totals.main_oeuvre },
        { poste: "equipement", cout: totals.equipement },
        { poste: "carburant", cout: totals.carburant },
        { poste: "intrants", cout: totals.intrants },
        { poste: "autres", cout: totals.autres },
      ],
      repartition_operations: parTypeOperation,
    };
  }

  async ventesParcelle(idParcelle: number) {
    return this.dataSource.query(
      `SELECT
         v.*,
         c.nom_client,
         c.type_client,
         COALESCE(pr.id_parcelle_culture, pc2.id_parcelle_culture) AS id_parcelle_culture,
         COALESCE(cu.nom_culture, cu2.nom_culture) AS nom_culture,
         COALESCE(v.montant_total_recu_mad, COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0)) AS montant_total
       FROM vente v
       LEFT JOIN production pr ON pr.id_produit = v.id_produit
       LEFT JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       LEFT JOIN culture cu ON cu.id_culture = pc.id_culture
       LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
       LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
       LEFT JOIN parcelle_culture pc2 ON pc2.id_parcelle_culture = r.id_parcelle_culture
       LEFT JOIN culture cu2 ON cu2.id_culture = pc2.id_culture
       LEFT JOIN client c ON c.id_client = v.id_client
       WHERE pc.id_parcelle = $1
          OR pc2.id_parcelle = $1
       ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC`,
      [idParcelle],
    );
  }

  async margesParcelle(idParcelle: number) {
    return this.dataSource.query(
      `WITH ventes_completes AS (
         SELECT v.*, COALESCE(v.id_produit, pr2.id_produit) AS id_produit_effectif
         FROM vente v
         LEFT JOIN lot_recolte lr ON lr.id_lot_recolte = v.id_lot_recolte
         LEFT JOIN recolte r ON r.id_recolte = lr.id_recolte
         LEFT JOIN production pr2 ON pr2.id_parcelle_culture = r.id_parcelle_culture
       ),
       ca AS (
         SELECT id_produit_effectif AS id_produit,
                COALESCE(SUM(COALESCE(montant_total_recu_mad, COALESCE(quantite_vendue, 0) * COALESCE(prix_unitaire_calcule_mad, prix_unitaire, 0))), 0) AS chiffre_affaires,
                COALESCE(SUM(COALESCE(total_charges_vente, 0)), 0) AS charges_vente
         FROM ventes_completes
         GROUP BY id_produit_effectif
       )
       SELECT
         pr.id_produit,
         pc.id_parcelle_culture,
         c.nom_culture,
         c.variete,
         pr.quantite_produite,
         pr.cout_production AS charges,
         COALESCE(ca.chiffre_affaires, 0) AS chiffre_affaires,
         COALESCE(ca.charges_vente, 0) AS charges_vente,
         COALESCE(ca.chiffre_affaires, 0) - COALESCE(pr.cout_production, 0) - COALESCE(ca.charges_vente, 0) AS marge_nette,
         pr.rendement_hectare,
         CASE
           WHEN COALESCE(p.superficie_parcelle, 0) > 0
           THEN ROUND(((COALESCE(ca.chiffre_affaires, 0) - COALESCE(pr.cout_production, 0) - COALESCE(ca.charges_vente, 0)) / p.superficie_parcelle)::numeric, 2)
           ELSE 0
         END AS marge_hectare,
         'charges_fixes_non_modelisees_pour_l_instant' AS remarque
       FROM production pr
       JOIN parcelle_culture pc ON pc.id_parcelle_culture = pr.id_parcelle_culture
       JOIN parcelle p ON p.id_parcelle = pc.id_parcelle
       LEFT JOIN culture c ON c.id_culture = pc.id_culture
       LEFT JOIN ca ON ca.id_produit = pr.id_produit
       WHERE pc.id_parcelle = $1
       ORDER BY pr.id_produit DESC`,
      [idParcelle],
    );
  }

  private readonly ensureDashboardSummarySchema = runOnce(() =>
    this.dataSource.query(
      `ALTER TABLE operation_planifiee
       ADD COLUMN IF NOT EXISTS statut_execution VARCHAR(40) DEFAULT 'non_executee',
       ADD COLUMN IF NOT EXISTS id_operation_reelle INT,
       ADD COLUMN IF NOT EXISTS date_execution_reelle DATE`,
    ),
  );

  private dashboardKpiSql() {
    return `
      WITH bounds AS (
        SELECT
          CURRENT_DATE AS today,
          (CURRENT_DATE + INTERVAL '7 days')::date AS week_end,
          date_trunc('month', CURRENT_DATE)::date AS month_start,
          (date_trunc('month', CURRENT_DATE) + INTERVAL '1 month')::date AS month_end
      ),
      parcelles AS (
        SELECT id_parcelle
        FROM parcelle
        WHERE id_exploitation = $1
      ),
      active_cultures AS (
        SELECT pc.id_parcelle, pc.id_culture
        FROM parcelle_culture pc
        JOIN parcelles p ON p.id_parcelle = pc.id_parcelle
        WHERE ${cropInProgress("(SELECT today FROM bounds)")}
      ),
      planned AS (
        SELECT
          op.id_operation_planifiee,
          COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) AS planned_date
        FROM operation_planifiee op
        JOIN plan_cultural pl ON pl.id_plan = op.id_plan
        JOIN parcelles p ON p.id_parcelle = pl.id_parcelle
        WHERE COALESCE(pl.actif, TRUE) = TRUE
          AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
          AND COALESCE(op.visible_accueil, TRUE) = TRUE
          AND COALESCE(op.statut_execution, 'non_executee') <> 'executee'
      ),
      realized_month AS (
        SELECT COUNT(*)::int AS count,
               COALESCE(SUM(COALESCE(NULLIF(oa.cout_operation, 0), oa.cout_total_operation, 0)), 0) AS total_cost
        FROM operation_agricole oa
        JOIN parcelles p ON p.id_parcelle = oa.id_parcelle
        WHERE oa.date_operation >= (SELECT month_start FROM bounds)
          AND oa.date_operation < (SELECT month_end FROM bounds)
      ),
      sales_month AS (
        SELECT COALESCE(SUM(
                 COALESCE(
                   NULLIF(v.montant_total_recu_mad, 0),
                   COALESCE(v.quantite_vendue, 0)
                     * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0),
                   0
                 )
               ), 0) AS total_revenue
        FROM vente v
        LEFT JOIN parcelle p_direct ON p_direct.id_parcelle = v.id_parcelle
        LEFT JOIN parcelle_culture pc_sale ON pc_sale.id_parcelle_culture = v.id_parcelle_culture
        LEFT JOIN parcelle p_sale ON p_sale.id_parcelle = pc_sale.id_parcelle
        LEFT JOIN production pr ON pr.id_produit = v.id_produit
        LEFT JOIN parcelle_culture pc_prod ON pc_prod.id_parcelle_culture = pr.id_parcelle_culture
        LEFT JOIN parcelle p_prod ON p_prod.id_parcelle = pc_prod.id_parcelle
        WHERE COALESCE(p_direct.id_exploitation, p_sale.id_exploitation, p_prod.id_exploitation) = $1
          AND v.date_vente >= (SELECT month_start FROM bounds)
          AND v.date_vente < (SELECT month_end FROM bounds)
      ),
      campaign AS (
        SELECT campagne
        FROM plan_cultural pl
        JOIN parcelles p ON p.id_parcelle = pl.id_parcelle
        WHERE COALESCE(pl.actif, TRUE) = TRUE
          AND NULLIF(TRIM(COALESCE(pl.campagne, '')), '') IS NOT NULL
        ORDER BY pl.updated_at DESC NULLS LAST, pl.created_at DESC NULLS LAST
        LIMIT 1
      )
      SELECT
        (SELECT COUNT(*) FROM parcelles)::int AS parcelles_total,
        (SELECT COUNT(DISTINCT id_parcelle) FROM active_cultures)::int AS parcelles_actives,
        (SELECT COUNT(DISTINCT id_culture) FROM active_cultures)::int AS cultures_en_cours,
        (SELECT COUNT(*) FROM planned WHERE planned_date = (SELECT today FROM bounds))::int AS operations_prevues_aujourdhui,
        (SELECT COUNT(*) FROM planned WHERE planned_date < (SELECT today FROM bounds))::int AS operations_en_retard,
        (SELECT COUNT(*) FROM planned WHERE planned_date BETWEEN (SELECT today FROM bounds) AND (SELECT week_end FROM bounds))::int AS operations_prevues_semaine,
        (SELECT count FROM realized_month)::int AS operations_realisees_mois,
        (SELECT total_cost FROM realized_month) AS couts_mois,
        (SELECT total_revenue FROM sales_month) AS recettes_mois,
        (SELECT total_revenue FROM sales_month) - (SELECT total_cost FROM realized_month) AS marge_provisoire,
        (SELECT campagne FROM campaign) AS campagne_active`;
  }

  private dashboardPlannedOperationsSql() {
    return `
      SELECT
        op.id_operation_planifiee,
        pl.id_parcelle,
        p.nom_parcelle,
        op.culture,
        op.nom_operation,
        op.categorie_operation,
        COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) AS date_prevue,
        CASE
          WHEN COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) < CURRENT_DATE THEN 'EN_RETARD'
          WHEN COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) = CURRENT_DATE THEN 'AUJOURD_HUI'
          ELSE 'A_VENIR'
        END AS statut_dashboard,
        op.instruction_courte,
        op.importance
      FROM operation_planifiee op
      JOIN plan_cultural pl ON pl.id_plan = op.id_plan
      JOIN parcelle p ON p.id_parcelle = pl.id_parcelle
      WHERE p.id_exploitation = $1
        AND COALESCE(pl.actif, TRUE) = TRUE
        AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
        AND COALESCE(op.visible_accueil, TRUE) = TRUE
        AND COALESCE(op.statut_execution, 'non_executee') <> 'executee'
        AND COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) <= (CURRENT_DATE + INTERVAL '7 days')::date
      ORDER BY
        CASE
          WHEN COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) < CURRENT_DATE THEN 0
          WHEN COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) = CURRENT_DATE THEN 1
          ELSE 2
        END,
        COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee),
        op.ordre_affichage NULLS LAST
      LIMIT 8`;
  }

  private dashboardParcelsSql() {
    return `
      WITH active_culture AS (
        SELECT DISTINCT ON (pc.id_parcelle)
          pc.id_parcelle,
          c.nom_culture,
          c.variete,
          pc.date_debut,
          pc.date_fin
        FROM parcelle_culture pc
        LEFT JOIN culture c ON c.id_culture = pc.id_culture
        WHERE ${cropInProgress("CURRENT_DATE")}
        ORDER BY pc.id_parcelle, pc.date_debut DESC NULLS LAST
      ),
      last_operation AS (
        SELECT DISTINCT ON (oa.id_parcelle)
          oa.id_parcelle,
          oa.type_operation,
          oa.date_operation
        FROM operation_agricole oa
        ORDER BY oa.id_parcelle, oa.date_operation DESC NULLS LAST, oa.id_operation DESC
      ),
      next_operation AS (
        SELECT DISTINCT ON (pl.id_parcelle)
          pl.id_parcelle,
          op.nom_operation,
          COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) AS date_prevue
        FROM operation_planifiee op
        JOIN plan_cultural pl ON pl.id_plan = op.id_plan
        WHERE COALESCE(pl.actif, TRUE) = TRUE
          AND COALESCE(op.actif_dans_plan, TRUE) = TRUE
          AND COALESCE(op.statut_execution, 'non_executee') <> 'executee'
          AND COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee) >= CURRENT_DATE
        ORDER BY pl.id_parcelle, COALESCE(op.date_planifiee_utilisateur, op.date_cible_calculee, op.fenetre_planifiee_debut, op.date_debut_calculee)
      )
      SELECT
        p.id_parcelle,
        p.nom_parcelle,
        p.superficie_parcelle,
        COALESCE(active_culture.nom_culture, 'Culture non définie') AS culture_actuelle,
        active_culture.variete,
        CASE WHEN active_culture.id_parcelle IS NULL THEN 'Sans culture active' ELSE 'Active' END AS statut,
        last_operation.type_operation AS derniere_operation,
        last_operation.date_operation AS derniere_operation_date,
        next_operation.nom_operation AS prochaine_operation,
        next_operation.date_prevue AS prochaine_operation_date
      FROM parcelle p
      LEFT JOIN active_culture ON active_culture.id_parcelle = p.id_parcelle
      LEFT JOIN last_operation ON last_operation.id_parcelle = p.id_parcelle
      LEFT JOIN next_operation ON next_operation.id_parcelle = p.id_parcelle
      WHERE p.id_exploitation = $1
      ORDER BY CASE WHEN active_culture.id_parcelle IS NULL THEN 1 ELSE 0 END, p.id_parcelle
      LIMIT 6`;
  }

  private dashboardParcelEconomySql() {
    return `
      WITH bounds AS (
        SELECT
          date_trunc('month', CURRENT_DATE)::date AS month_start,
          (date_trunc('month', CURRENT_DATE) + INTERVAL '1 month')::date AS month_end
      ),
      costs AS (
        SELECT
          oa.id_parcelle,
          COALESCE(SUM(COALESCE(NULLIF(oa.cout_operation, 0), oa.cout_total_operation, 0)), 0) AS couts_mois
        FROM operation_agricole oa
        WHERE oa.date_operation >= (SELECT month_start FROM bounds)
          AND oa.date_operation < (SELECT month_end FROM bounds)
        GROUP BY oa.id_parcelle
      ),
      revenues AS (
        SELECT
          COALESCE(v.id_parcelle, pc_sale.id_parcelle, pc_prod.id_parcelle) AS id_parcelle,
          COALESCE(SUM(
            COALESCE(
              NULLIF(v.montant_total_recu_mad, 0),
              COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0),
              0
            )
          ), 0) AS recettes_mois
        FROM vente v
        LEFT JOIN parcelle_culture pc_sale ON pc_sale.id_parcelle_culture = v.id_parcelle_culture
        LEFT JOIN production pr ON pr.id_produit = v.id_produit
        LEFT JOIN parcelle_culture pc_prod ON pc_prod.id_parcelle_culture = pr.id_parcelle_culture
        WHERE v.date_vente >= (SELECT month_start FROM bounds)
          AND v.date_vente < (SELECT month_end FROM bounds)
        GROUP BY COALESCE(v.id_parcelle, pc_sale.id_parcelle, pc_prod.id_parcelle)
      ),
      active_culture AS (
        SELECT DISTINCT ON (pc.id_parcelle)
          pc.id_parcelle,
          c.nom_culture
        FROM parcelle_culture pc
        LEFT JOIN culture c ON c.id_culture = pc.id_culture
        WHERE ${cropInProgress("CURRENT_DATE")}
        ORDER BY pc.id_parcelle, pc.date_debut DESC NULLS LAST
      )
      SELECT
        p.id_parcelle,
        p.nom_parcelle,
        COALESCE(active_culture.nom_culture, 'Culture non définie') AS culture_actuelle,
        COALESCE(costs.couts_mois, 0) AS couts_mois,
        COALESCE(revenues.recettes_mois, 0) AS recettes_mois,
        COALESCE(revenues.recettes_mois, 0) - COALESCE(costs.couts_mois, 0) AS marge_mois
      FROM parcelle p
      LEFT JOIN costs ON costs.id_parcelle = p.id_parcelle
      LEFT JOIN revenues ON revenues.id_parcelle = p.id_parcelle
      LEFT JOIN active_culture ON active_culture.id_parcelle = p.id_parcelle
      WHERE p.id_exploitation = $1
      ORDER BY marge_mois DESC, p.id_parcelle`;
  }

  private dashboardStockSummarySql() {
    return `
      SELECT
        COUNT(*)::int AS articles,
        COUNT(*) FILTER (
          WHERE seuil_alerte IS NOT NULL
            AND COALESCE(quantite_stock, 0) > 0
            AND COALESCE(quantite_stock, 0) <= seuil_alerte
        )::int AS stock_faible,
        COUNT(*) FILTER (WHERE COALESCE(quantite_stock, 0) <= 0)::int AS rupture,
        COALESCE(SUM(
          CASE
            WHEN LOWER(COALESCE(type_stock_intrant, '')) LIKE '%carburant%'
              THEN COALESCE(quantite_stock, 0)
            ELSE 0
          END
        ), 0) AS carburant_disponible
      FROM stock
      WHERE id_exploitation = $1`;
  }

  private dashboardCriticalStocksSql() {
    return `
      WITH stock_details AS (
        SELECT
          s.id_stock,
          s.type_stock_intrant,
          s.quantite_stock,
          s.seuil_alerte,
          s.unite,
          COALESCE(
            se.nom_semence,
            fe.nom_fertilisant,
            pp.nom_produit,
            ca.type_carburant,
            aa.nom_article,
            s.type_stock_intrant,
            'Article stock'
          ) AS nom_article
        FROM stock s
        LEFT JOIN semence se ON se.id_stock = s.id_stock
        LEFT JOIN fertilisant fe ON fe.id_stock = s.id_stock
        LEFT JOIN produit_phytosanitaire pp ON pp.id_stock = s.id_stock
        LEFT JOIN carburant_stock ca ON ca.id_stock = s.id_stock
        LEFT JOIN autre_article_stock aa ON aa.id_stock = s.id_stock
        WHERE s.id_exploitation = $1
      )
      SELECT *,
        CASE
          WHEN COALESCE(quantite_stock, 0) <= 0 THEN 'RUPTURE'
          WHEN seuil_alerte IS NOT NULL AND COALESCE(quantite_stock, 0) <= seuil_alerte THEN 'STOCK_FAIBLE'
          ELSE 'OK'
        END AS statut_stock
      FROM stock_details
      WHERE COALESCE(quantite_stock, 0) <= 0
         OR (seuil_alerte IS NOT NULL AND COALESCE(quantite_stock, 0) <= seuil_alerte)
      ORDER BY CASE WHEN COALESCE(quantite_stock, 0) <= 0 THEN 0 ELSE 1 END, nom_article
      LIMIT 8`;
  }

  private dashboardRecentSalesSql() {
    return `
      SELECT
        v.id_vente,
        v.date_vente,
        COALESCE(v.produit_vendu_snapshot, v.culture_snapshot, c.nom_culture, 'Produit vendu') AS produit,
        COALESCE(p_direct.nom_parcelle, p_sale.nom_parcelle, p_prod.nom_parcelle, 'Parcelle non précisée') AS parcelle,
        COALESCE(v.quantite_vendue, 0) AS quantite_vendue,
        COALESCE(v.unite_quantite, '') AS unite_quantite,
        COALESCE(
          NULLIF(v.montant_total_recu_mad, 0),
          COALESCE(v.quantite_vendue, 0) * COALESCE(v.prix_unitaire_calcule_mad, v.prix_unitaire, 0),
          0
        ) AS montant_total,
        COALESCE(cl.nom_client, v.acheteur) AS client
      FROM vente v
      LEFT JOIN client cl ON cl.id_client = v.id_client
      LEFT JOIN parcelle p_direct ON p_direct.id_parcelle = v.id_parcelle
      LEFT JOIN parcelle_culture pc_sale ON pc_sale.id_parcelle_culture = v.id_parcelle_culture
      LEFT JOIN parcelle p_sale ON p_sale.id_parcelle = pc_sale.id_parcelle
      LEFT JOIN production pr ON pr.id_produit = v.id_produit
      LEFT JOIN parcelle_culture pc_prod ON pc_prod.id_parcelle_culture = pr.id_parcelle_culture
      LEFT JOIN parcelle p_prod ON p_prod.id_parcelle = pc_prod.id_parcelle
      LEFT JOIN culture c ON c.id_culture = COALESCE(pc_sale.id_culture, pc_prod.id_culture)
      WHERE COALESCE(p_direct.id_exploitation, p_sale.id_exploitation, p_prod.id_exploitation) = $1
      ORDER BY v.date_vente DESC NULLS LAST, v.id_vente DESC
      LIMIT 5`;
  }

  private buildDashboardAlerts(input: {
    kpis: any;
    plannedOperations: any[];
    stockCriticalRows: any[];
    parcelRows: any[];
    equipment: any;
    parcelEconomy: any[];
  }) {
    const alerts: Array<{
      type: string;
      message: string;
      module: string;
      severity: string;
    }> = [];

    for (const operation of input.plannedOperations) {
      if (operation.statut_dashboard === "EN_RETARD") {
        alerts.push({
          type: "OPERATION_EN_RETARD",
          message: `Opération en retard : ${operation.nom_operation} sur ${operation.nom_parcelle}`,
          module: "planification",
          severity: "warning",
        });
      }
    }

    for (const stock of input.stockCriticalRows) {
      alerts.push({
        type: stock.statut_stock ?? "STOCK",
        message:
          stock.statut_stock === "RUPTURE"
            ? `Stock nul : ${stock.nom_article}`
            : `Stock faible : ${stock.nom_article} — ${Number(stock.quantite_stock ?? 0)} ${stock.unite ?? ""}`.trim(),
        module: "stocks",
        severity: stock.statut_stock === "RUPTURE" ? "danger" : "warning",
      });
    }

    if (Number(input.equipment?.en_panne ?? 0) > 0) {
      alerts.push({
        type: "EQUIPEMENT_EN_PANNE",
        message: `${Number(input.equipment.en_panne)} équipement(s) signalé(s) en panne ou hors service`,
        module: "equipements",
        severity: "danger",
      });
    }

    if (Number(input.kpis?.marge_provisoire ?? 0) < 0) {
      alerts.push({
        type: "MARGE_NEGATIVE",
        message: "Marge provisoire négative sur le mois en cours",
        module: "economie",
        severity: "warning",
      });
    }

    for (const parcel of input.parcelRows) {
      if (parcel.statut === "Sans culture active") {
        alerts.push({
          type: "PARCELLE_SANS_CULTURE",
          message: `Parcelle sans culture active : ${parcel.nom_parcelle}`,
          module: "parcelles",
          severity: "info",
        });
      }
    }

    if (
      Number(input.kpis?.parcelles_total ?? 0) > 0 &&
      Number(input.kpis?.operations_prevues_semaine ?? 0) === 0
    ) {
      alerts.push({
        type: "AUCUNE_OPERATION_PLANIFIEE",
        message: "Aucune opération planifiée dans les 7 prochains jours",
        module: "planification",
        severity: "info",
      });
    }

    return alerts.slice(0, 12);
  }
}
