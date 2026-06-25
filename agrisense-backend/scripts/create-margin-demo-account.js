const { randomBytes, scryptSync } = require("node:crypto");
const { Client } = require("pg");

try {
  require("dotenv").config();
} catch (_) {
  // dotenv is optional for direct script execution.
}

const EMAIL = "demo.marges@agrisense.test";
const PASSWORD = "Demo1234!";
const CAMPAIGN = "Campagne 2026";

function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  const hash = scryptSync(password, salt, 64).toString("hex");
  return `scrypt$${salt}$${hash}`;
}

function dbConfig() {
  return {
    host: process.env.DB_HOST || "localhost",
    port: Number(process.env.DB_PORT || 5432),
    user: process.env.DB_USERNAME || process.env.DB_USER || "postgres",
    password: process.env.DB_PASSWORD || "01102003",
    database: process.env.DB_DATABASE || "AgriSense",
  };
}

function polygonAround(lat, lon, sideMeters) {
  const dLat = sideMeters / 2 / 111000;
  const dLon = sideMeters / 2 / (111000 * Math.cos((lat * Math.PI) / 180));
  return {
    type: "Polygon",
    coordinates: [
      [
        [lon - dLon, lat - dLat],
        [lon + dLon, lat - dLat],
        [lon + dLon, lat + dLat],
        [lon - dLon, lat + dLat],
        [lon - dLon, lat - dLat],
      ],
    ],
  };
}

function round(value) {
  return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

function daysBetween(a, b) {
  const start = Date.parse(a);
  const end = Date.parse(b);
  if (!Number.isFinite(start) || !Number.isFinite(end)) return 0;
  return Math.round((end - start) / 86400000);
}

async function ensureCulture(client, nomCulture, variete) {
  const existing = await client.query(
    `SELECT id_culture
       FROM culture
      WHERE LOWER(nom_culture) = LOWER($1)
        AND COALESCE(variete, '') = COALESCE($2, '')
      ORDER BY id_culture
      LIMIT 1`,
    [nomCulture, variete],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_culture);

  const created = await client.query(
    `INSERT INTO culture (nom_culture, variete)
     VALUES ($1, $2)
     RETURNING id_culture`,
    [nomCulture, variete],
  );
  return Number(created.rows[0].id_culture);
}

async function insertPlannedOperation(client, planId, parcel, spec, index) {
  const hoursPerHa = round(spec.plannedHours / parcel.surface);
  const result = await client.query(
    `INSERT INTO operation_planifiee (
       id_plan, culture, variete, categorie_operation, nom_operation,
       operation_code, date_debut_calculee, date_cible_calculee,
       date_fin_calculee, date_planifiee_utilisateur, statut_execution,
       visible_accueil, actif_dans_plan, ordre_affichage,
       heures_estimees_utilisateur_par_ha, heures_utilisees_par_ha,
       source_heures, surface_concernee, heures_prevues_totales,
       statut_heures, importance, source_operation
     )
     VALUES (
       $1, $2, $3, $4, $5,
       $6, $7, $7, $7, $7, $8,
       TRUE, TRUE, $9,
       $10, $10, 'UTILISATEUR', $11, $12,
       'OK', $13, 'demo_marges'
     )
     RETURNING id_operation_planifiee`,
    [
      planId,
      parcel.culture,
      parcel.variete,
      spec.category,
      spec.name,
      spec.code,
      spec.plannedDate,
      spec.realized ? "executee" : "non_executee",
      index + 1,
      hoursPerHa,
      parcel.surface,
      spec.plannedHours,
      spec.importance || "normale",
    ],
  );
  return Number(result.rows[0].id_operation_planifiee);
}

async function insertRealOperation(client, parcel, spec, plannedOperationId) {
  const occasional = Number(spec.costs.occasionnel || 0);
  const directTotal =
    Number(spec.costs.intrants || 0) +
    Number(spec.costs.equipement || 0) +
    Number(spec.costs.carburant || 0) +
    occasional +
    Number(spec.costs.autres || 0);

  const result = await client.query(
    `INSERT INTO operation_agricole (
       id_parcelle, type_operation, date_operation, duree_operation,
       duree_heures, origine_operation, categorie_operation, type_detaille,
       surface_concernee, remarques, operation_code,
       id_operation_planifiee, cout_intrants, cout_equipement,
       cout_carburant_mad, cout_main_oeuvre, cout_main_oeuvre_permanente,
       cout_main_oeuvre_occasionnelle, cout_autres, cout_operation,
       cout_total_operation, nombre_personnes_permanentes,
       heures_reelles_main_oeuvre_permanente, heures_reelles_disponibles
     )
     VALUES (
       $1, $2, $3, $4,
       $5, 'realisation', $6, $2,
       $7, $8, $9,
       $10, $11, $12,
       $13, $14, 0,
       $14, $15, $16,
       $16, $17,
       $18, TRUE
     )
     RETURNING id_operation`,
    [
      parcel.idParcelle,
      spec.name,
      spec.realizedDate,
      Math.max(1, Math.ceil(Number(spec.clockHours || spec.realHours || 1))),
      Number(spec.clockHours || spec.realHours || 1),
      spec.category,
      parcel.surface,
      "Operation demo pour marges et couts fixes imputes.",
      spec.code,
      plannedOperationId,
      Number(spec.costs.intrants || 0),
      Number(spec.costs.equipement || 0),
      Number(spec.costs.carburant || 0),
      occasional,
      Number(spec.costs.autres || 0),
      round(directTotal),
      Number(spec.permanentWorkers || 1),
      Number(spec.realHours || 0),
    ],
  );

  const operationId = Number(result.rows[0].id_operation);
  await client.query(
    `UPDATE operation_planifiee
        SET statut_execution = 'executee',
            id_operation_reelle = $1,
            date_execution_reelle = $2,
            ecart_jours_execution = $3
      WHERE id_operation_planifiee = $4`,
    [
      operationId,
      spec.realizedDate,
      daysBetween(spec.plannedDate, spec.realizedDate),
      plannedOperationId,
    ],
  );
  return operationId;
}

async function insertSale(client, parcel, clientId) {
  if (!parcel.sale) return null;
  const production = await client.query(
    `INSERT INTO production (
       id_parcelle_culture, quantite_produite, cout_production, rendement_hectare
     )
     VALUES ($1, $2, $3, $4)
     RETURNING id_produit`,
    [
      parcel.idParcelleCulture,
      parcel.sale.productionKg,
      parcel.sale.productionCost || 0,
      round(parcel.sale.productionKg / parcel.surface),
    ],
  );
  const productId = Number(production.rows[0].id_produit);
  const amount = round(parcel.sale.quantityKg * parcel.sale.unitPrice);
  const vente = await client.query(
    `INSERT INTO vente (
       id_produit, id_client, id_parcelle, id_parcelle_culture,
       date_vente, quantite_vendue, prix_unitaire,
       culture_snapshot, variete_snapshot, produit_vendu_snapshot,
       unite_quantite, montant_total_recu_mad, prix_unitaire_calcule_mad,
       acheteur, canal_vente, remarque
     )
     VALUES (
       $1, $2, $3, $4,
       $5, $6, $7,
       $8, $9, $10,
       'kg', $11, $7,
       $12, $13, $14
     )
     RETURNING id_vente`,
    [
      productId,
      clientId,
      parcel.idParcelle,
      parcel.idParcelleCulture,
      parcel.sale.date,
      parcel.sale.quantityKg,
      parcel.sale.unitPrice,
      parcel.culture,
      parcel.variete,
      parcel.culture,
      amount,
      parcel.sale.buyer,
      parcel.sale.channel,
      parcel.closed
        ? "Vente finale de campagne demo."
        : "Vente partielle de campagne encore ouverte.",
    ],
  );
  const venteId = Number(vente.rows[0].id_vente);
  await client.query(
    `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
     VALUES ($1, $2, $3, $4, $5)`,
    [
      productId,
      venteId,
      amount,
      parcel.directCosts,
      round(amount - parcel.directCosts),
    ],
  );
  return venteId;
}

const parcelsSeed = [
  {
    name: "Demo Nord - Oignon",
    surface: 1.8,
    soil: "limono-sableux",
    irrigation: "goutte-a-goutte",
    lat: 31.6248,
    lon: -7.9866,
    side: 135,
    culture: "Oignon",
    variete: "Rouge local",
    start: "2026-01-05",
    end: "2026-04-30",
    closed: true,
    closureDate: "2026-05-04 10:30:00",
    sale: {
      date: "2026-05-08",
      productionKg: 58000,
      quantityKg: 56000,
      unitPrice: 4.4,
      productionCost: 60000,
      buyer: "Cooperative Demo Marrakech",
      channel: "cooperative",
    },
    operations: [
      {
        name: "Preparation du sol",
        category: "Travail du sol",
        code: "PREP_SOL",
        plannedDate: "2026-01-10",
        plannedHours: 16,
        realized: true,
        realizedDate: "2026-01-11",
        realHours: 16,
        permanentWorkers: 2,
        costs: {
          intrants: 0,
          equipement: 4300,
          carburant: 1700,
          occasionnel: 0,
          autres: 500,
        },
      },
      {
        name: "Plantation",
        category: "Plantation",
        code: "PLANTATION",
        plannedDate: "2026-01-24",
        plannedHours: 24,
        realized: true,
        realizedDate: "2026-01-25",
        realHours: 24,
        permanentWorkers: 3,
        costs: {
          intrants: 14500,
          equipement: 1000,
          carburant: 450,
          occasionnel: 3500,
          autres: 800,
        },
      },
      {
        name: "Fertilisation",
        category: "Fertilisation",
        code: "FERTILISATION",
        plannedDate: "2026-02-15",
        plannedHours: 12,
        realized: true,
        realizedDate: "2026-02-16",
        realHours: 12,
        permanentWorkers: 2,
        costs: {
          intrants: 9400,
          equipement: 700,
          carburant: 380,
          occasionnel: 900,
          autres: 300,
        },
      },
      {
        name: "Traitement phytosanitaire",
        category: "Protection",
        code: "TRAITEMENT_PHYTO",
        plannedDate: "2026-03-08",
        plannedHours: 10,
        realized: true,
        realizedDate: "2026-03-08",
        realHours: 10,
        permanentWorkers: 2,
        costs: {
          intrants: 5200,
          equipement: 600,
          carburant: 300,
          occasionnel: 600,
          autres: 250,
        },
      },
      {
        name: "Recolte",
        category: "Recolte",
        code: "RECOLTE",
        plannedDate: "2026-04-24",
        plannedHours: 28,
        realized: true,
        realizedDate: "2026-04-26",
        realHours: 28,
        permanentWorkers: 4,
        costs: {
          intrants: 0,
          equipement: 4200,
          carburant: 1700,
          occasionnel: 11500,
          autres: 1500,
        },
      },
    ],
  },
  {
    name: "Demo Est - Pomme de terre",
    surface: 1.6,
    soil: "argilo-limoneux",
    irrigation: "goutte-a-goutte",
    lat: 31.6246,
    lon: -7.9848,
    side: 127,
    culture: "Pomme de terre",
    variete: "Spunta",
    start: "2026-01-12",
    end: "2026-05-22",
    closed: true,
    closureDate: "2026-05-28 16:00:00",
    sale: {
      date: "2026-05-30",
      productionKg: 50000,
      quantityKg: 48000,
      unitPrice: 3.2,
      productionCost: 70000,
      buyer: "Grossiste Demo Casablanca",
      channel: "grossiste",
    },
    operations: [
      {
        name: "Preparation du sol",
        category: "Travail du sol",
        code: "PREP_SOL",
        plannedDate: "2026-01-18",
        plannedHours: 14,
        realized: true,
        realizedDate: "2026-01-19",
        realHours: 14,
        permanentWorkers: 2,
        costs: {
          intrants: 0,
          equipement: 3800,
          carburant: 1500,
          occasionnel: 0,
          autres: 400,
        },
      },
      {
        name: "Plantation",
        category: "Plantation",
        code: "PLANTATION",
        plannedDate: "2026-02-04",
        plannedHours: 18,
        realized: true,
        realizedDate: "2026-02-05",
        realHours: 18,
        permanentWorkers: 3,
        costs: {
          intrants: 22000,
          equipement: 1200,
          carburant: 500,
          occasionnel: 4200,
          autres: 700,
        },
      },
      {
        name: "Buttage",
        category: "Entretien",
        code: "BUTTAGE",
        plannedDate: "2026-03-02",
        plannedHours: 12,
        realized: true,
        realizedDate: "2026-03-04",
        realHours: 12,
        permanentWorkers: 2,
        costs: {
          intrants: 0,
          equipement: 2300,
          carburant: 900,
          occasionnel: 1300,
          autres: 300,
        },
      },
      {
        name: "Traitement phytosanitaire",
        category: "Protection",
        code: "TRAITEMENT_PHYTO",
        plannedDate: "2026-03-25",
        plannedHours: 10,
        realized: true,
        realizedDate: "2026-03-25",
        realHours: 10,
        permanentWorkers: 2,
        costs: {
          intrants: 6800,
          equipement: 650,
          carburant: 250,
          occasionnel: 800,
          autres: 250,
        },
      },
      {
        name: "Recolte",
        category: "Recolte",
        code: "RECOLTE",
        plannedDate: "2026-05-17",
        plannedHours: 28,
        realized: true,
        realizedDate: "2026-05-19",
        realHours: 28,
        permanentWorkers: 4,
        costs: {
          intrants: 0,
          equipement: 5200,
          carburant: 2200,
          occasionnel: 16500,
          autres: 1800,
        },
      },
    ],
  },
  {
    name: "Demo Sud - Tomate",
    surface: 1.1,
    soil: "sablo-limoneux",
    irrigation: "goutte-a-goutte",
    lat: 31.6232,
    lon: -7.9862,
    side: 105,
    culture: "Tomate",
    variete: "Ronde plein champ",
    start: "2026-02-01",
    end: null,
    closed: false,
    sale: {
      date: "2026-06-02",
      productionKg: 32000,
      quantityKg: 28000,
      unitPrice: 5.2,
      productionCost: 52000,
      buyer: "Marche de gros Demo",
      channel: "marche_gros",
    },
    operations: [
      {
        name: "Preparation du sol",
        category: "Travail du sol",
        code: "PREP_SOL",
        plannedDate: "2026-02-06",
        plannedHours: 16,
        realized: true,
        realizedDate: "2026-02-07",
        realHours: 16,
        permanentWorkers: 2,
        costs: {
          intrants: 0,
          equipement: 2800,
          carburant: 1100,
          occasionnel: 0,
          autres: 400,
        },
      },
      {
        name: "Plantation",
        category: "Plantation",
        code: "PLANTATION",
        plannedDate: "2026-02-20",
        plannedHours: 28,
        realized: true,
        realizedDate: "2026-02-21",
        realHours: 28,
        permanentWorkers: 3,
        costs: {
          intrants: 18500,
          equipement: 900,
          carburant: 300,
          occasionnel: 3900,
          autres: 800,
        },
      },
      {
        name: "Fertilisation",
        category: "Fertilisation",
        code: "FERTILISATION",
        plannedDate: "2026-03-18",
        plannedHours: 12,
        realized: true,
        realizedDate: "2026-03-19",
        realHours: 12,
        permanentWorkers: 2,
        costs: {
          intrants: 8300,
          equipement: 600,
          carburant: 200,
          occasionnel: 700,
          autres: 200,
        },
      },
      {
        name: "Palissage",
        category: "Entretien",
        code: "PALISSAGE",
        plannedDate: "2026-04-10",
        plannedHours: 14,
        realized: true,
        realizedDate: "2026-04-11",
        realHours: 14,
        permanentWorkers: 2,
        costs: {
          intrants: 2100,
          equipement: 300,
          carburant: 0,
          occasionnel: 2600,
          autres: 300,
        },
      },
      {
        name: "Recolte",
        category: "Recolte",
        code: "RECOLTE",
        plannedDate: "2026-06-20",
        plannedHours: 80,
        realized: false,
        costs: {
          intrants: 0,
          equipement: 0,
          carburant: 0,
          occasionnel: 0,
          autres: 0,
        },
      },
    ],
  },
  {
    name: "Demo Ouest - Courgette",
    surface: 0.9,
    soil: "limoneux",
    irrigation: "aspersion",
    lat: 31.623,
    lon: -7.9848,
    side: 95,
    culture: "Courge",
    variete: "Courgette verte",
    start: "2026-03-01",
    end: null,
    closed: false,
    sale: {
      date: "2026-06-05",
      productionKg: 24000,
      quantityKg: 22000,
      unitPrice: 3.3,
      productionCost: 25000,
      buyer: "Restaurant et primeur Demo",
      channel: "vente_locale",
    },
    operations: [
      {
        name: "Preparation du sol",
        category: "Travail du sol",
        code: "PREP_SOL",
        plannedDate: "2026-03-04",
        plannedHours: 12,
        realized: true,
        realizedDate: "2026-03-05",
        realHours: 12,
        permanentWorkers: 2,
        costs: {
          intrants: 0,
          equipement: 1900,
          carburant: 850,
          occasionnel: 0,
          autres: 250,
        },
      },
      {
        name: "Semis",
        category: "Semis",
        code: "SEMIS",
        plannedDate: "2026-03-16",
        plannedHours: 14,
        realized: true,
        realizedDate: "2026-03-16",
        realHours: 14,
        permanentWorkers: 2,
        costs: {
          intrants: 7800,
          equipement: 400,
          carburant: 150,
          occasionnel: 900,
          autres: 250,
        },
      },
      {
        name: "Fertilisation",
        category: "Fertilisation",
        code: "FERTILISATION",
        plannedDate: "2026-04-08",
        plannedHours: 10,
        realized: true,
        realizedDate: "2026-04-09",
        realHours: 10,
        permanentWorkers: 2,
        costs: {
          intrants: 5400,
          equipement: 350,
          carburant: 150,
          occasionnel: 600,
          autres: 200,
        },
      },
      {
        name: "Irrigation",
        category: "Irrigation",
        code: "IRRIGATION",
        plannedDate: "2026-05-05",
        plannedHours: 14,
        realized: false,
        costs: {
          intrants: 0,
          equipement: 0,
          carburant: 0,
          occasionnel: 0,
          autres: 0,
        },
      },
      {
        name: "Recolte",
        category: "Recolte",
        code: "RECOLTE",
        plannedDate: "2026-06-18",
        plannedHours: 35,
        realized: false,
        costs: {
          intrants: 0,
          equipement: 0,
          carburant: 0,
          occasionnel: 0,
          autres: 0,
        },
      },
    ],
  },
];

async function main() {
  const client = new Client(dbConfig());
  await client.connect();

  try {
    await client.query("BEGIN");

    const oldAccounts = await client.query(
      `SELECT id_exploitant FROM exploitant WHERE LOWER(email) = LOWER($1)`,
      [EMAIL],
    );
    for (const account of oldAccounts.rows) {
      await client.query(`DELETE FROM exploitant WHERE id_exploitant = $1`, [
        account.id_exploitant,
      ]);
    }

    const exploitant = await client.query(
      `INSERT INTO exploitant (nom, prenom, email, mot_de_passe, telephone, adresse)
       VALUES ('Marges', 'Demo', $1, $2, '0600002026', 'Marrakech, Maroc')
       RETURNING id_exploitant`,
      [EMAIL, hashPassword(PASSWORD)],
    );
    const idExploitant = Number(exploitant.rows[0].id_exploitant);

    const exploitation = await client.query(
      `INSERT INTO exploitation (
         id_exploitant, nom_exploitation, superficie_exp,
         longitude, latitude, nombre_parcelle
       )
       VALUES ($1, 'Exploitation Demo Marges Fixes', 5.4, -7.9857, 31.6240, 4)
       RETURNING id_exploitation`,
      [idExploitant],
    );
    const idExploitation = Number(exploitation.rows[0].id_exploitation);

    const clientRow = await client.query(
      `INSERT INTO client (id_exploitant, nom_client, type_client, contact)
       VALUES ($1, 'Clients demo marges', 'acheteur', '0600003030')
       RETURNING id_client`,
      [idExploitant],
    );
    const idClient = Number(clientRow.rows[0].id_client);

    const workers = [
      {
        cin: "DMF202601",
        nom: "Ait Haddou",
        prenom: "Youssef",
        poste: "Chef de culture",
        salaire: 5200,
        cotisations: 900,
        coutHoraire: 38.13,
      },
      {
        cin: "DMF202602",
        nom: "El Idrissi",
        prenom: "Samira",
        poste: "Responsable irrigation",
        salaire: 4300,
        cotisations: 700,
        coutHoraire: 31.25,
      },
      {
        cin: "DMF202603",
        nom: "Ouahbi",
        prenom: "Rachid",
        poste: "Ouvrier qualifie",
        salaire: 3500,
        cotisations: 500,
        coutHoraire: 25.0,
      },
    ];
    for (const worker of workers) {
      await client.query(
        `INSERT INTO main_oeuvre (
           cin, id_exploitation, nom_mo, type_mo, poste, cout,
           type_main_oeuvre, categorie_main_oeuvre, nom, prenom,
           poste_ou_role, date_entree, date_debut, salaire_mensuel,
           salaire_mensuel_mad, cotisations_sociales_mensuelles_mad,
           heures_mensuelles_reference, mode_calcul_cout_horaire,
           cout_horaire_calcule_mad_h, cout_horaire_retenu_mad_h,
           declare_cnss, actif
         )
         VALUES (
           $1, $2, $3, 'permanent', $4, $5,
           'permanent', 'ouvriers_qualifies', $6, $7,
           $4, '2025-01-01', '2025-01-01', $8,
           $8, $9, 160, 'automatique',
           $5, $5, TRUE, TRUE
         )`,
        [
          worker.cin,
          idExploitation,
          `${worker.prenom} ${worker.nom}`,
          worker.poste,
          worker.coutHoraire,
          worker.nom,
          worker.prenom,
          worker.salaire,
          worker.cotisations,
        ],
      );
    }

    const summary = [];
    for (const seed of parcelsSeed) {
      const idCulture = await ensureCulture(client, seed.culture, seed.variete);
      const directCosts = round(
        seed.operations
          .filter((operation) => operation.realized)
          .reduce((sum, operation) => {
            const costs = operation.costs || {};
            return (
              sum +
              Number(costs.intrants || 0) +
              Number(costs.equipement || 0) +
              Number(costs.carburant || 0) +
              Number(costs.occasionnel || 0) +
              Number(costs.autres || 0)
            );
          }, 0),
      );

      const parcel = await client.query(
        `INSERT INTO parcelle (
           id_exploitation, nom_parcelle, superficie_parcelle,
           type_sol, methode_irrigation, coordonnees_polygone
         )
         VALUES ($1, $2, $3, $4, $5, $6::jsonb)
         RETURNING id_parcelle`,
        [
          idExploitation,
          seed.name,
          seed.surface,
          seed.soil,
          seed.irrigation,
          JSON.stringify(polygonAround(seed.lat, seed.lon, seed.side)),
        ],
      );
      const idParcelle = Number(parcel.rows[0].id_parcelle);

      const parcelleCulture = await client.query(
        `INSERT INTO parcelle_culture (
           id_parcelle, id_culture, date_debut, date_fin, campagne,
           precedent_cultural, statut_campagne, date_cloture,
           cloturee_par, commentaire_cloture, statut_donnees_cloture,
           resultats_a_recalculer
         )
         VALUES ($1, $2, $3, $4, $5, 'Demo', $6, $7, $8, $9, $10, FALSE)
         RETURNING id_parcelle_culture`,
        [
          idParcelle,
          idCulture,
          seed.start,
          seed.end,
          CAMPAIGN,
          seed.closed ? "CLOTUREE" : "EN_COURS",
          seed.closed ? seed.closureDate : null,
          seed.closed ? "demo-seed" : null,
          seed.closed ? "Campagne cloturee pour le compte demo marges." : null,
          seed.closed ? "DONNEES_COMPLETES" : null,
        ],
      );
      const idParcelleCulture = Number(
        parcelleCulture.rows[0].id_parcelle_culture,
      );

      const plan = await client.query(
        `INSERT INTO plan_cultural (
           id_parcelle, id_parcelle_culture, culture, variete,
           date_j0_choisie, situation_culture, campagne,
           actif, type_plan, origine_plan, message_validation
         )
         VALUES ($1, $2, $3, $4, $5, $6, $7, TRUE, 'demo', 'demo_marges', $8)
         RETURNING id_plan`,
        [
          idParcelle,
          idParcelleCulture,
          seed.culture,
          seed.variete,
          seed.start,
          seed.closed ? "terminee" : "en_cours",
          CAMPAIGN,
          "Plan de demonstration avec heures prevues pour imputation.",
        ],
      );
      const idPlan = Number(plan.rows[0].id_plan);

      const parcelRuntime = {
        ...seed,
        idParcelle,
        idParcelleCulture,
        idPlan,
        directCosts,
      };

      for (let index = 0; index < seed.operations.length; index += 1) {
        const operation = seed.operations[index];
        const plannedId = await insertPlannedOperation(
          client,
          idPlan,
          parcelRuntime,
          operation,
          index,
        );
        if (operation.realized) {
          await insertRealOperation(
            client,
            parcelRuntime,
            operation,
            plannedId,
          );
        }
      }

      await insertSale(client, parcelRuntime, idClient);

      const revenue = seed.sale
        ? round(seed.sale.quantityKg * seed.sale.unitPrice)
        : 0;
      summary.push({
        idParcelle,
        parcelle: seed.name,
        culture: seed.culture,
        statut: seed.closed ? "CLOTUREE" : "EN_COURS",
        recettes: revenue,
        coutsDirects: directCosts,
        heuresPermanentes: seed.operations
          .filter((operation) => operation.realized)
          .reduce(
            (sum, operation) => sum + Number(operation.realHours || 0),
            0,
          ),
        heuresPrevues: seed.operations.reduce(
          (sum, operation) => sum + Number(operation.plannedHours || 0),
          0,
        ),
      });
    }

    await client.query("COMMIT");

    console.log("Compte demo marges cree.");
    console.log(`Email: ${EMAIL}`);
    console.log(`Mot de passe: ${PASSWORD}`);
    console.log(`id_exploitant: ${idExploitant}`);
    console.log(`id_exploitation: ${idExploitation}`);
    console.table(summary);
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    await client.end();
  }
}

main().catch((error) => {
  console.error("Echec creation compte demo marges:", error);
  process.exit(1);
});
