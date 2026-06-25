const { randomBytes, scryptSync } = require("node:crypto");
const { Client } = require("pg");

const client = new Client({
  host: process.env.DB_HOST || "localhost",
  port: Number(process.env.DB_PORT || 5432),
  user: process.env.DB_USERNAME || "postgres",
  password: process.env.DB_PASSWORD || "01102003",
  database: process.env.DB_DATABASE || "AgriSense",
});

const DEMO = {
  email: process.env.DEMO_EMAIL || "demo.riche@agrisense.test",
  password: process.env.DEMO_PASSWORD || "Demo1234!",
  nom: "Demo",
  prenom: "AgriSense",
  telephone: "+212612345678",
};

const TODAY = "2026-05-15";

function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  const hash = scryptSync(password, salt, 64).toString("hex");
  return `scrypt$${salt}$${hash}`;
}

function pgDate(value) {
  return value.toISOString().slice(0, 10);
}

function date(value) {
  const [year, month, day] = value.split("-").map(Number);
  return new Date(Date.UTC(year, month - 1, day));
}

function addDays(value, days) {
  const next = date(value);
  next.setUTCDate(next.getUTCDate() + days);
  return pgDate(next);
}

function sameDate(a, b) {
  return pgDate(date(a)) === pgDate(date(b));
}

function diffDays(a, b) {
  return Math.round((date(a).getTime() - date(b).getTime()) / 86400000);
}

function statusFor({ start, target, end, trigger }) {
  if (trigger === "avant_j0" && diffDays(end, TODAY) < 0) {
    return "À vérifier avant J0";
  }
  if (diffDays(start, TODAY) > 0) return "À venir";
  if (sameDate(target, TODAY)) return "Recommandée aujourd'hui";
  if (diffDays(end, TODAY) >= 0) {
    return diffDays(end, TODAY) <= 2
      ? "À réaliser rapidement"
      : "Peut être réalisée";
  }
  return "Hors période recommandée";
}

function normalized(value) {
  return String(value || "")
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase();
}

function defaultPlannedHoursPerHa(category, name) {
  const text = `${normalized(category)} ${normalized(name)}`;
  if (text.includes("recolte")) return 18;
  if (text.includes("plantation") || text.includes("repiquage") || text.includes("semis")) return 10;
  if (text.includes("preparation") || text.includes("labour")) return 8;
  if (text.includes("desherbage") || text.includes("binage") || text.includes("buttage")) return 7;
  if (text.includes("fertilisation") || text.includes("fumure")) return 4;
  if (text.includes("traitement")) return 3;
  if (text.includes("irrigation")) return 2;
  if (text.includes("surveillance")) return 1.2;
  return 5;
}

function productFromCulture(culture, variety) {
  const value = normalized(`${culture} ${variety || ""}`);
  if (value.includes("courge") && value.includes("courgette")) return "Courgette";
  if (value.includes("courge") && (value.includes("potiron") || value.includes("citrouille"))) {
    return "Potiron / citrouille";
  }
  return culture;
}

function polygon(points) {
  return JSON.stringify({ type: "Polygon", coordinates: [points] });
}

async function ids(query, params = []) {
  const { rows } = await client.query(query, params);
  return rows.map((row) => Number(Object.values(row)[0]));
}

async function getOrCreateCulture(nom, variete) {
  const existing = await client.query(
    `SELECT id_culture
     FROM culture
     WHERE LOWER(nom_culture) = LOWER($1)
       AND LOWER(COALESCE(variete, '')) = LOWER($2)
     LIMIT 1`,
    [nom, variete || ""],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_culture);
  const created = await client.query(
    "INSERT INTO culture (nom_culture, variete) VALUES ($1, $2) RETURNING id_culture",
    [nom, variete],
  );
  return Number(created.rows[0].id_culture);
}

async function getOrCreateItineraire(nom, duree) {
  const existing = await client.query(
    "SELECT id_itineraire FROM itineraire_cultural WHERE LOWER(nom_itineraire) = LOWER($1) LIMIT 1",
    [nom],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_itineraire);
  const created = await client.query(
    "INSERT INTO itineraire_cultural (nom_itineraire, duree_totale) VALUES ($1, $2) RETURNING id_itineraire",
    [nom, duree],
  );
  return Number(created.rows[0].id_itineraire);
}

async function materialRef(pattern) {
  const { rows } = await client.query(
    `SELECT *
     FROM materiel_reference
     WHERE LOWER(nom) LIKE LOWER($1)
     ORDER BY ordre_affichage, id_materiel_reference
     LIMIT 1`,
    [`%${pattern}%`],
  );
  if (!rows[0]) throw new Error(`Materiel reference introuvable: ${pattern}`);
  return rows[0];
}

async function ensureDemoEconomicSchema() {
  await client.query(
    `ALTER TABLE IF EXISTS operation_planifiee
     ADD COLUMN IF NOT EXISTS heures_travail_par_ha NUMERIC(10,2),
     ADD COLUMN IF NOT EXISTS heures_main_oeuvre_par_ha NUMERIC(10,2)`,
  );
  await client.query(
    `CREATE TABLE IF NOT EXISTS recolte (
      id_recolte SERIAL PRIMARY KEY,
      id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
      id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
      id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
      id_operation INT REFERENCES operation_agricole(id_operation) ON DELETE SET NULL,
      culture_snapshot VARCHAR(150) NOT NULL,
      variete_snapshot VARCHAR(150),
      quantite_recoltee NUMERIC(12,3) NOT NULL,
      unite_recolte VARCHAR(40) NOT NULL,
      mode_recolte VARCHAR(40),
      qualite VARCHAR(40),
      date_recolte DATE NOT NULL DEFAULT CURRENT_DATE,
      remarque TEXT,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
  );
  await client.query(
    `CREATE TABLE IF NOT EXISTS lot_recolte (
      id_lot_recolte SERIAL PRIMARY KEY,
      id_recolte INT NOT NULL REFERENCES recolte(id_recolte) ON DELETE CASCADE,
      id_parcelle INT NOT NULL REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
      id_exploitation INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
      numero_lot VARCHAR(30) NOT NULL UNIQUE,
      culture_snapshot VARCHAR(150) NOT NULL,
      variete_snapshot VARCHAR(150),
      quantite_initiale NUMERIC(12,3) NOT NULL,
      quantite_restante NUMERIC(12,3) NOT NULL,
      unite VARCHAR(40) NOT NULL,
      qualite VARCHAR(40),
      statut VARCHAR(20) DEFAULT 'disponible',
      emplacement_stockage VARCHAR(150),
      remarque TEXT,
      date_recolte DATE,
      created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )`,
  );
  await client.query(
    `ALTER TABLE IF EXISTS vente
      ADD COLUMN IF NOT EXISTS id_parcelle INT REFERENCES parcelle(id_parcelle) ON DELETE CASCADE,
      ADD COLUMN IF NOT EXISTS id_parcelle_culture INT REFERENCES parcelle_culture(id_parcelle_culture) ON DELETE SET NULL,
      ADD COLUMN IF NOT EXISTS id_lot_recolte INT REFERENCES lot_recolte(id_lot_recolte) ON DELETE SET NULL,
      ADD COLUMN IF NOT EXISTS id_recolte INT REFERENCES recolte(id_recolte) ON DELETE SET NULL,
      ADD COLUMN IF NOT EXISTS culture_snapshot VARCHAR(150),
      ADD COLUMN IF NOT EXISTS variete_snapshot VARCHAR(150),
      ADD COLUMN IF NOT EXISTS produit_vendu_snapshot VARCHAR(150),
      ADD COLUMN IF NOT EXISTS unite_quantite VARCHAR(40),
      ADD COLUMN IF NOT EXISTS unite_autre_libelle VARCHAR(80),
      ADD COLUMN IF NOT EXISTS montant_total_recu_mad NUMERIC(14,2),
      ADD COLUMN IF NOT EXISTS prix_unitaire_calcule_mad NUMERIC(14,4),
      ADD COLUMN IF NOT EXISTS acheteur VARCHAR(180),
      ADD COLUMN IF NOT EXISTS canal_vente VARCHAR(80),
      ADD COLUMN IF NOT EXISTS canal_vente_autre VARCHAR(120),
      ADD COLUMN IF NOT EXISTS remarque TEXT,
      ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
      ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP`,
  );
}

async function cleanupDemoUser(idExploitant) {
  const exploitationIds = await ids(
    "SELECT id_exploitation FROM exploitation WHERE id_exploitant = $1",
    [idExploitant],
  );
  if (!exploitationIds.length) return;

  const parcelIds = await ids(
    "SELECT id_parcelle FROM parcelle WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  const operationIds = parcelIds.length
    ? await ids(
        "SELECT id_operation FROM operation_agricole WHERE id_parcelle = ANY($1::int[])",
        [parcelIds],
      )
    : [];
  const planIds = parcelIds.length
    ? await ids(
        "SELECT id_plan FROM plan_cultural WHERE id_parcelle = ANY($1::int[])",
        [parcelIds],
      )
    : [];
  const parcelleCultureIds = parcelIds.length
    ? await ids(
        "SELECT id_parcelle_culture FROM parcelle_culture WHERE id_parcelle = ANY($1::int[])",
        [parcelIds],
      )
    : [];
  const stockIds = await ids(
    "SELECT id_stock FROM stock WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );

  if (parcelIds.length) {
    await client.query(
      `DELETE FROM vente
       WHERE id_parcelle = ANY($1::int[])
          OR id_lot_recolte IN (
            SELECT id_lot_recolte FROM lot_recolte WHERE id_parcelle = ANY($1::int[])
          )
          OR id_recolte IN (
            SELECT id_recolte FROM recolte WHERE id_parcelle = ANY($1::int[])
          )`,
      [parcelIds],
    );
    await client.query(
      "DELETE FROM lot_recolte WHERE id_parcelle = ANY($1::int[])",
      [parcelIds],
    );
    await client.query(
      "DELETE FROM recolte WHERE id_parcelle = ANY($1::int[])",
      [parcelIds],
    );
  }

  await client.query(
    "DELETE FROM mouvement_stock_intrant WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );

  if (operationIds.length) {
    await client.query(
      "DELETE FROM operation_main_oeuvre WHERE id_operation = ANY($1::int[])",
      [operationIds],
    );
    await client.query(
      "DELETE FROM operation_intrant WHERE id_operation = ANY($1::int[])",
      [operationIds],
    );
    await client.query(
      "DELETE FROM operation_equipement WHERE id_operation = ANY($1::int[])",
      [operationIds],
    );
    await client.query(
      "DELETE FROM operation_agricole WHERE id_operation = ANY($1::int[])",
      [operationIds],
    );
  }

  if (planIds.length) {
    await client.query(
      "DELETE FROM stade_planifie WHERE id_plan = ANY($1::int[])",
      [planIds],
    );
    await client.query(
      "DELETE FROM operation_planifiee WHERE id_plan = ANY($1::int[])",
      [planIds],
    );
    await client.query("DELETE FROM plan_cultural WHERE id_plan = ANY($1::int[])", [
      planIds,
    ]);
  }
  if (parcelleCultureIds.length) {
    await client.query(
      "DELETE FROM plan_operatoire WHERE id_parcelle_culture = ANY($1::int[])",
      [parcelleCultureIds],
    );
  }
  if (stockIds.length) {
    await client.query(
      "DELETE FROM mouvement_stock_intrant WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query("DELETE FROM fertilisant WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
    await client.query(
      "DELETE FROM produit_phytosanitaire WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query("DELETE FROM semence WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
    await client.query(
      "DELETE FROM carburant_stock WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query(
      "DELETE FROM autre_article_stock WHERE id_stock = ANY($1::int[])",
      [stockIds],
    );
    await client.query("DELETE FROM stock WHERE id_stock = ANY($1::int[])", [
      stockIds,
    ]);
  }

  if (parcelIds.length) {
    await client.query(
      "DELETE FROM parcelle_culture WHERE id_parcelle = ANY($1::int[])",
      [parcelIds],
    );
    await client.query("DELETE FROM parcelle WHERE id_parcelle = ANY($1::int[])", [
      parcelIds,
    ]);
  }

  await client.query(
    "DELETE FROM main_oeuvre WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  await client.query(
    "DELETE FROM equipement_materiel WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  await client.query("DELETE FROM fournisseur WHERE id_exploitant = $1", [
    idExploitant,
  ]);
  await client.query("DELETE FROM client WHERE id_exploitant = $1", [
    idExploitant,
  ]);
  await client.query(
    "DELETE FROM meteo_prevision WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
  await client.query("DELETE FROM meteo WHERE id_exploitation = ANY($1::int[])", [
    exploitationIds,
  ]);
  await client.query(
    "DELETE FROM exploitation WHERE id_exploitation = ANY($1::int[])",
    [exploitationIds],
  );
}

async function upsertDemoUser() {
  const existing = await client.query(
    "SELECT id_exploitant FROM exploitant WHERE LOWER(email) = LOWER($1)",
    [DEMO.email],
  );
  if (existing.rows[0]) {
    const id = Number(existing.rows[0].id_exploitant);
    await client.query(
      `UPDATE exploitant
       SET nom = $1, prenom = $2, mot_de_passe = $3, telephone = $4, adresse = $5
       WHERE id_exploitant = $6`,
      [
        DEMO.nom,
        DEMO.prenom,
        hashPassword(DEMO.password),
        DEMO.telephone,
        "Sidi Slimane Moul Al Kifane, Maroc",
        id,
      ],
    );
    return id;
  }
  const created = await client.query(
    `INSERT INTO exploitant (nom, prenom, email, mot_de_passe, telephone, adresse)
     VALUES ($1, $2, $3, $4, $5, $6)
     RETURNING id_exploitant`,
    [
      DEMO.nom,
      DEMO.prenom,
      DEMO.email,
      hashPassword(DEMO.password),
      DEMO.telephone,
      "Sidi Slimane Moul Al Kifane, Maroc",
    ],
  );
  return Number(created.rows[0].id_exploitant);
}

async function createStock({
  idExploitation,
  category,
  name,
  type,
  quantity,
  unit,
  price,
  threshold,
  supplier,
  conditionnement,
  lot,
  extra = {},
}) {
  const stockRow = await client.query(
    `INSERT INTO stock
     (id_exploitation, type_stock_intrant, quantite_stock, mouvement_stock,
      seuil_alerte, unite, lot, conditionnement)
     VALUES ($1, $2, $3, 'entree', $4, $5, $6, $7)
     RETURNING id_stock`,
    [idExploitation, category, quantity, threshold, unit, lot, conditionnement],
  );
  const idStock = Number(stockRow.rows[0].id_stock);
  const stock = {
    idStock,
    category,
    name,
    quantity,
    unit,
    price,
    intrantId: null,
  };

  if (category === "fertilisant") {
    const row = await client.query(
      `INSERT INTO fertilisant
       (id_stock, nom_fertilisant, type_fertilisant, prix_unitaire,
        composition, marque, unite, id_fertilisant_reference)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       RETURNING id_fertilisant`,
      [
        idStock,
        name,
        type,
        price,
        extra.composition || null,
        extra.marque || null,
        unit,
        extra.id_fertilisant_reference || null,
      ],
    );
    stock.intrantId = Number(row.rows[0].id_fertilisant);
  } else if (category === "produit_phyto") {
    const row = await client.query(
      `INSERT INTO produit_phytosanitaire
       (id_stock, nom_produit, type_produit, dose_conseillee, prix_unitaire,
        matiere_active, marque, unite, forme_produit)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9)
       RETURNING id_produit_phyto`,
      [
        idStock,
        name,
        type,
        extra.dose || null,
        price,
        extra.matiere_active || null,
        extra.marque || null,
        unit,
        extra.forme || null,
      ],
    );
    stock.intrantId = Number(row.rows[0].id_produit_phyto);
  } else if (category === "semence") {
    const row = await client.query(
      `INSERT INTO semence
       (id_stock, nom_semence, type_semence, prix_unitaire, variete,
        culture_associee, unite)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       RETURNING id_semence`,
      [
        idStock,
        name,
        type,
        price,
        extra.variete || null,
        extra.culture || null,
        unit,
      ],
    );
    stock.intrantId = Number(row.rows[0].id_semence);
  } else if (category === "carburant") {
    const row = await client.query(
      `INSERT INTO carburant_stock
       (id_stock, type_carburant, prix_unitaire, unite, marque)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING id_carburant`,
      [idStock, name, price, unit, extra.marque || null],
    );
    stock.intrantId = Number(row.rows[0].id_carburant);
  } else {
    const row = await client.query(
      `INSERT INTO autre_article_stock
       (id_stock, nom_article, sous_type, prix_unitaire, unite, marque)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING id_article_autre`,
      [idStock, name, type, price, unit, extra.marque || null],
    );
    stock.intrantId = Number(row.rows[0].id_article_autre);
  }

  await client.query(
    `INSERT INTO mouvement_stock_intrant
     (id_exploitation, id_stock, type_intrant, id_semence, id_fertilisant,
      id_produit_phyto, id_carburant, id_article_autre, nom_intrant,
      type_mouvement, date_mouvement, quantite, unite, prix_unitaire,
      fournisseur, source_module, note, lot, conditionnement)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'entree', CURRENT_DATE,
      $10, $11, $12, $13, 'seed_demo', 'Stock initial demo riche', $14, $15)`,
    [
      idExploitation,
      idStock,
      category,
      category === "semence" ? stock.intrantId : null,
      category === "fertilisant" ? stock.intrantId : null,
      category === "produit_phyto" ? stock.intrantId : null,
      category === "carburant" ? stock.intrantId : null,
      category === "autre" ? stock.intrantId : null,
      name,
      quantity,
      unit,
      price,
      supplier,
      lot,
      conditionnement,
    ],
  );
  return stock;
}

async function consumeStock(stock, idExploitation, idOperation, idReference, qty) {
  const cost = Number((qty * stock.price).toFixed(2));
  stock.quantity = Number((stock.quantity - qty).toFixed(3));
  await client.query("UPDATE stock SET quantite_stock = $1 WHERE id_stock = $2", [
    stock.quantity,
    stock.idStock,
  ]);
  await client.query(
    `INSERT INTO mouvement_stock_intrant
     (id_exploitation, id_stock, type_intrant, id_semence, id_fertilisant,
      id_produit_phyto, id_carburant, id_article_autre, nom_intrant,
      type_mouvement, date_mouvement, quantite, unite, prix_unitaire,
      source_module, reference_type, reference_id, note)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, 'sortie_operation',
      CURRENT_DATE, $10, $11, $12, 'operations', $13, $14,
      'Consommation operation demo')`,
    [
      idExploitation,
      stock.idStock,
      stock.category,
      stock.category === "semence" ? stock.intrantId : null,
      stock.category === "fertilisant" ? stock.intrantId : null,
      stock.category === "produit_phyto" ? stock.intrantId : null,
      stock.category === "carburant" ? stock.intrantId : null,
      stock.category === "autre" ? stock.intrantId : null,
      stock.name,
      qty,
      stock.unit,
      stock.price,
      idReference.type,
      idReference.id,
    ],
  );
  return cost;
}

async function createEquipment(idExploitation, ref, data) {
  const price = data.price || 0;
  const life = data.life || Number(ref.duree_vie_defaut_ans || 10);
  const hours = data.hours || Number(ref.heures_annuelles_suggerees || 150);
  const rate = data.residualRate ?? Number(ref.taux_valeur_residuelle_defaut || 0.33);
  const residual = Number((price * rate).toFixed(2));
  const annualDep = Number(((price - residual) / life).toFixed(2));
  const hourlyDep = Number((annualDep / hours).toFixed(4));
  const hourlyMaintenance = Number(((data.maintenance || 0) / hours).toFixed(4));
  const hourly = Number((hourlyDep + hourlyMaintenance).toFixed(4));
  const row = await client.query(
    `INSERT INTO equipement_materiel
     (id_exploitation, id_materiel_reference, nom_interne, marque, modele,
      etat_acquisition, annee_acquisition, etat_actuel, actif, prix_achat_mad,
      cout_annuel_entretien_mad, duree_vie_retenue_ans, heures_annuelles_retenues,
      taux_valeur_residuelle_applique, valeur_residuelle_estimee_mad,
      type_carburant, puissance_ch, consommation_moyenne_l_h,
      amortissement_annuel_mad, amortissement_horaire_mad_h,
      entretien_horaire_mad_h, cout_horaire_hors_carburant_mad_h,
      type_em, date_acquisition, cout_utilisation, etat, remarque)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE, $9, $10, $11, $12, $13,
      $14, $15, $16, $17, $18, $19, $20, $21, $22, $23, $24, $25, $26)
     RETURNING *`,
    [
      idExploitation,
      ref.id_materiel_reference,
      data.name,
      data.brand || null,
      data.model || null,
      data.acquisitionState || "neuf",
      data.year || 2025,
      data.state || "bon",
      price,
      data.maintenance || 0,
      life,
      hours,
      rate,
      residual,
      data.fuelType || ref.type_energie_possible || null,
      data.power || null,
      data.consumption ?? ref.consommation_reference_l_h ?? null,
      annualDep,
      hourlyDep,
      hourlyMaintenance,
      hourly,
      ref.nom,
      `${data.year || 2025}-01-01`,
      hourly,
      data.state || "bon",
      data.remark || null,
    ],
  );
  return row.rows[0];
}

async function createPlan({ parcel, culture, variete, j0, origin = "genere_par_suggestion" }) {
  const manual = origin === "cree_manuellement";
  const row = await client.query(
    `INSERT INTO plan_cultural
     (id_parcelle, id_parcelle_culture, culture, variete, type_plan, origine_plan,
      date_j0_choisie, date_optimale_suggeree, j0_dans_fenetre_optimale,
      situation_culture, zone_agronomique_estimee, sous_type_courge, campagne,
      message_validation, note_localisation, actif)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, TRUE, $9, $10, $11, $12, $13, $14, TRUE)
     RETURNING id_plan`,
    [
      parcel.id,
      parcel.pcId,
      culture,
      variete,
      manual ? "planning_manuel" : "itineraire_suggere",
      origin,
      manual ? null : j0,
      manual ? null : j0,
      manual ? null : "a_planifier",
      parcel.zone || "zone_interieure",
      parcel.subtype || null,
      parcel.campaign || null,
      manual
        ? "Planning manuel cree par l'utilisateur."
        : "Cette date se situe dans une periode generalement recommandee pour cette culture.",
      parcel.locationNote || null,
    ],
  );
  return Number(row.rows[0].id_plan);
}

async function addPlannedOperation(planId, culture, variete, j0, op, index) {
  const start = op.start ?? addDays(j0, op.startOffset ?? op.targetOffset ?? 0);
  const target = op.target ?? addDays(j0, op.targetOffset ?? 0);
  const end = op.end ?? addDays(j0, op.endOffset ?? op.targetOffset ?? 0);
  const trigger = op.trigger || "apres_j0";
  const status = op.status || statusFor({ start, target, end, trigger });
  const hoursPerHa = op.hoursPerHa ?? defaultPlannedHoursPerHa(op.category, op.name);
  await client.query(
    `INSERT INTO operation_planifiee
     (id_plan, culture, variete, categorie_operation, nom_operation, operation_code,
      source_operation, type_declenchement, stade_associe, offset_jours_debut,
      offset_jours_cible, offset_jours_fin, date_debut_calculee,
      date_cible_calculee, date_fin_calculee, date_cible_suggeree,
      fenetre_recommandee_debut, fenetre_recommandee_fin,
      date_planifiee_utilisateur, fenetre_planifiee_debut,
      fenetre_planifiee_fin, est_modifiee_par_utilisateur,
      date_modifiee_par_utilisateur, est_hors_fenetre_recommandee,
      date_hors_fenetre_recommandee, statut_temporel_dynamique, objectif,
      instruction_courte, instruction_detaillee, signes_a_verifier,
      avertissement_eventuel, note_utilisateur, importance,
      heures_travail_par_ha, heures_main_oeuvre_par_ha, multi_jours_possible,
      actif_dans_plan, visible_accueil, ordre_affichage)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$14,$13,$15,
      $14,$13,$15,$16,$16,$17,$17,$18,$19,$20,$21,$22,$23,$24,$25,$26,$27,$28,TRUE,TRUE,$29)`,
    [
      planId,
      culture,
      variete,
      op.category,
      op.name,
      op.code || `${culture}_${index}`.replace(/\s+/g, "_").toUpperCase(),
      op.source || "suggeree_modele",
      trigger,
      op.stage || null,
      op.startOffset ?? null,
      op.targetOffset ?? null,
      op.endOffset ?? null,
      start,
      target,
      end,
      !!op.modified,
      !!op.outside,
      status,
      op.objective || `Objectif: ${op.name}.`,
      op.short || op.instruction || "Realiser l'operation selon l'etat de la parcelle.",
      op.detail || op.short || op.instruction || null,
      JSON.stringify(op.checks || ["Conditions meteo favorables", "Materiel et ressources disponibles"]),
      op.warning || null,
      op.note || null,
      op.importance || "moyenne",
      hoursPerHa,
      hoursPerHa,
      !!op.multi,
      index,
    ],
  );
}

async function addStage(planId, culture, name, start, end, order) {
  await client.query(
    `INSERT INTO stade_planifie
     (id_plan, culture, nom_stade, date_debut_estimee, date_fin_estimee,
      description_simple, ordre_affichage, importance_informative)
     VALUES ($1, $2, $3, $4, $5, $6, $7, 'informative')`,
    [planId, culture, name, start, end, `Stade indicatif: ${name}.`, order],
  );
}

async function findPlannedOperationId(planId, name) {
  const { rows } = await client.query(
    `SELECT id_operation_planifiee
     FROM operation_planifiee
     WHERE id_plan = $1
       AND LOWER(nom_operation) = LOWER($2)
     ORDER BY id_operation_planifiee
     LIMIT 1`,
    [planId, name],
  );
  return rows[0] ? Number(rows[0].id_operation_planifiee) : null;
}

async function createRichPlan(parcel, culture, variete, j0, operations, stages, origin) {
  const planId = await createPlan({ parcel, culture, variete, j0, origin });
  for (let i = 0; i < operations.length; i += 1) {
    await addPlannedOperation(planId, culture, variete, j0, operations[i], i + 1);
  }
  if (origin !== "cree_manuellement") {
    for (let i = 0; i < stages.length; i += 1) {
      const [name, startOffset, endOffset] = stages[i];
      await addStage(planId, culture, name, addDays(j0, startOffset), addDays(j0, endOffset), i + 1);
    }
  }
  return planId;
}

async function createRealOperation({
  idParcelle,
  category,
  name,
  detail,
  startDate,
  endDate,
  duration,
  area,
  notes,
  details = {},
  labor = [],
  intrants = [],
  equipments = [],
  idExploitation,
  plannedOperationId = null,
}) {
  let laborPermanent = 0;
  let laborOccasional = 0;
  let intrantTotal = 0;
  let equipmentTotal = 0;
  let fuelTotal = 0;
  const opRow = await client.query(
    `INSERT INTO operation_agricole
     (id_parcelle, categorie_operation, type_operation, type_detaille,
      date_operation, date_fin_reelle, duree_operation, duree_heures,
      multi_jours, nombre_jours, surface_concernee, remarques,
      details_techniques, origine_operation, id_operation_planifiee)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15)
     RETURNING id_operation`,
    [
      idParcelle,
      category,
      name,
      detail,
      startDate,
      endDate || null,
      duration,
      duration,
      !!endDate,
      endDate ? Math.max(1, diffDays(endDate, startDate) + 1) : 1,
      area,
      notes,
      JSON.stringify(details),
      plannedOperationId ? "issue_planification" : "realisation",
      plannedOperationId,
    ],
  );
  const idOperation = Number(opRow.rows[0].id_operation);

  for (const line of labor) {
    if (line.cin) {
      const worker = await client.query(
        "SELECT * FROM main_oeuvre WHERE cin = $1",
        [line.cin],
      );
      const row = worker.rows[0];
      const rate = Number(row.cout_horaire_retenu_mad_h || row.cout || line.rate || 0);
      const hours = Number(line.hours || 0);
      const cost = Number((rate * hours).toFixed(2));
      laborPermanent += cost;
      await client.query(
        `INSERT INTO operation_main_oeuvre
         (id_operation, cin, id_main_oeuvre, type_intervenant_snapshot,
          nom_snapshot, tache, mode_remuneration, tarif_snapshot,
          duree_heures_imputee, cout_total, remarque)
         VALUES ($1,$2,$3,'permanent',$4,$5,'horaire',$6,$7,$8,$9)`,
        [
          idOperation,
          line.cin,
          row.id_main_oeuvre,
          row.nom_mo || `${row.prenom || ""} ${row.nom || ""}`.trim(),
          line.task,
          rate,
          hours,
          cost,
          line.note || null,
        ],
      );
    } else {
      const cost = Number(line.amount || 0);
      laborOccasional += cost;
      await client.query(
        `INSERT INTO operation_main_oeuvre
         (id_operation, type_intervenant_snapshot, nom_snapshot, tache,
          mode_remuneration, tarif_snapshot, duree_heures_imputee,
          nombre_ouvriers, cout_total, remarque)
         VALUES ($1,'occasionnel',$2,$3,'global',$4,$5,$6,$4,$7)`,
        [
          idOperation,
          line.name || "Main-d'oeuvre occasionnelle",
          line.task || "Travail occasionnel",
          cost,
          line.hours || null,
          line.people || null,
          line.note || null,
        ],
      );
    }
  }

  for (const item of intrants) {
    const stock = item.stock;
    const qty = Number(item.qty || 0);
    const cost = Number((qty * stock.price).toFixed(2));
    const dose = Number((qty / area).toFixed(3));
    const row = await client.query(
      `INSERT INTO operation_intrant
       (id_operation, type_intrant, id_semence, id_fertilisant,
        id_produit_phyto, id_carburant, id_article_autre, quantite_utilisee,
        nom_intrant_snapshot, unite, prix_unitaire_pondere_snapshot,
        cout_total, dose_par_ha_calculee, unite_dose)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
       RETURNING id_operation_intrant`,
      [
        idOperation,
        stock.category,
        stock.category === "semence" ? stock.intrantId : null,
        stock.category === "fertilisant" ? stock.intrantId : null,
        stock.category === "produit_phyto" ? stock.intrantId : null,
        stock.category === "carburant" ? stock.intrantId : null,
        stock.category === "autre" ? stock.intrantId : null,
        qty,
        stock.name,
        stock.unit,
        stock.price,
        cost,
        dose,
        `${stock.unit}/ha`,
      ],
    );
    await consumeStock(stock, idExploitation, idOperation, {
      type: "operation_intrant",
      id: Number(row.rows[0].id_operation_intrant),
    }, qty);
    intrantTotal += cost;
  }

  for (const item of equipments) {
    let cost = 0;
    let fuelCost = 0;
    let fuelQty = null;
    let fuelStockId = null;
    let fuelPrice = null;
    if (item.fuelStock && item.fuelQty) {
      fuelQty = Number(item.fuelQty);
      fuelPrice = item.fuelStock.price;
      fuelCost = await consumeStock(item.fuelStock, idExploitation, idOperation, {
        type: "operation_equipement",
        id: idOperation,
      }, fuelQty);
      fuelStockId = item.fuelStock.intrantId;
    }
    if (item.equipment) {
      const hours = Number(item.hours || 0);
      const hourlyDep = Number(item.equipment.amortissement_horaire_mad_h || 0);
      const hourlyMaint = Number(item.equipment.entretien_horaire_mad_h || 0);
      const horsFuel = Number(((hourlyDep + hourlyMaint) * hours).toFixed(2));
      cost = horsFuel + fuelCost;
      await client.query(
        `INSERT INTO operation_equipement
         (id_operation, id_em, type_usage, id_equipement_permanent,
          id_materiel_reference, nom_materiel_snapshot, duree_utilisation_heures,
          amortissement_horaire_snapshot, entretien_horaire_snapshot,
          cout_hors_carburant, quantite_carburant_mode, quantite_carburant_l,
          consommation_l_h_utilisee, origine_carburant, id_article_stock_carburant,
          prix_pondere_stock_snapshot_mad_l, cout_carburant_mad,
          cout_total_equipement_mad, cout_equipement_par_ha_mad,
          niveau_precision_cout)
         VALUES ($1,$2,'permanent',$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)`,
        [
          idOperation,
          item.equipment.id_em,
          item.equipment.id_materiel_reference,
          item.equipment.nom_interne,
          hours,
          hourlyDep,
          hourlyMaint,
          horsFuel,
          item.fuelStock ? "reelle" : "non_integree",
          fuelQty,
          item.equipment.consommation_moyenne_l_h || null,
          item.fuelStock ? "stock" : null,
          fuelStockId,
          fuelPrice,
          fuelCost,
          cost,
          Number((cost / area).toFixed(2)),
          item.fuelStock ? "complet" : "hors_carburant",
        ],
      );
    } else {
      const rent = Number((Number(item.rate || 0) * Number(item.qty || 1)).toFixed(2));
      cost = rent + fuelCost;
      await client.query(
        `INSERT INTO operation_equipement
         (id_operation, type_usage, id_materiel_reference, nom_materiel_snapshot,
          mode_facturation, tarif_unitaire_mad, quantite_facturee,
          cout_location_mad, operateur_inclus, carburant_inclus_location,
          quantite_carburant_mode, quantite_carburant_l, origine_carburant,
          id_article_stock_carburant, prix_pondere_stock_snapshot_mad_l,
          cout_carburant_mad, cout_total_equipement_mad,
          cout_equipement_par_ha_mad, niveau_precision_cout)
         VALUES ($1,'loue',$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18)`,
        [
          idOperation,
          item.ref.id_materiel_reference,
          item.name || item.ref.nom,
          item.billing || "forfait",
          item.rate || rent,
          item.qty || 1,
          rent,
          !!item.operatorIncluded,
          item.fuelIncluded !== false,
          item.fuelStock ? "reelle" : null,
          fuelQty,
          item.fuelStock ? "stock" : null,
          fuelStockId,
          fuelPrice,
          fuelCost,
          cost,
          Number((cost / area).toFixed(2)),
          item.fuelStock ? "complet" : "hors_carburant",
        ],
      );
    }
    equipmentTotal += Number((cost - fuelCost).toFixed(2));
    fuelTotal += fuelCost;
  }

  const total = Number((laborOccasional + intrantTotal + equipmentTotal + fuelTotal).toFixed(2));
  await client.query(
    `UPDATE operation_agricole
     SET cout_main_oeuvre_permanente = $1,
         cout_main_oeuvre_occasionnelle = $2,
         cout_main_oeuvre = $2,
         cout_intrants = $3,
         cout_equipement = $4,
         cout_carburant_mad = $5,
         cout_operation = $6,
         cout_total_operation = $6
     WHERE id_operation = $7`,
    [
      laborPermanent,
      laborOccasional,
      intrantTotal,
      equipmentTotal,
      fuelTotal,
      total,
      idOperation,
    ],
  );

  if (plannedOperationId) {
    await client.query(
      `UPDATE operation_planifiee
       SET statut_execution = 'executee',
           id_operation_reelle = $1,
           date_execution_reelle = $2,
           ecart_jours_execution = (
             $2::date - COALESCE(date_planifiee_utilisateur, date_cible_calculee, date_cible_suggeree)::date
           ),
           visible_accueil = FALSE
       WHERE id_operation_planifiee = $3`,
      [idOperation, startDate, plannedOperationId],
    );
  }

  return idOperation;
}

async function createHarvestLot({
  idExploitation,
  parcel,
  idOperation,
  quantity,
  unit,
  dateRecolte,
  modeRecolte,
  qualite = "commercialisable",
  remarque = null,
}) {
  const culture = parcel.crop;
  const variete = parcel.variety || null;
  const recolte = await client.query(
    `INSERT INTO recolte
     (id_exploitation, id_parcelle, id_parcelle_culture, id_operation,
      culture_snapshot, variete_snapshot, quantite_recoltee, unite_recolte,
      mode_recolte, qualite, date_recolte, remarque)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
     RETURNING id_recolte`,
    [
      idExploitation,
      parcel.id,
      parcel.pcId,
      idOperation || null,
      culture,
      variete,
      quantity,
      unit,
      modeRecolte,
      qualite,
      dateRecolte,
      remarque,
    ],
  );
  const idRecolte = Number(recolte.rows[0].id_recolte);
  const prefix = normalized(culture).replace(/[^a-z]/g, "").slice(0, 3).toUpperCase().padEnd(3, "X");
  const lotNumber = `${prefix}-${dateRecolte.slice(0, 4)}-${parcel.key.toUpperCase()}-DEMO`;
  const lot = await client.query(
    `INSERT INTO lot_recolte
     (id_recolte, id_parcelle, id_exploitation, numero_lot,
      culture_snapshot, variete_snapshot, quantite_initiale, quantite_restante,
      unite, qualite, statut, date_recolte, remarque)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$7,$8,$9,'disponible',$10,$11)
     RETURNING *`,
    [
      idRecolte,
      parcel.id,
      idExploitation,
      lotNumber,
      culture,
      variete,
      quantity,
      unit,
      qualite,
      dateRecolte,
      remarque,
    ],
  );
  return lot.rows[0];
}

async function createSaleFromLot({
  lot,
  parcel,
  saleDate,
  quantity,
  totalAmount,
  buyer,
  channel,
  note = null,
}) {
  const remaining = Number(lot.quantite_restante || 0) - quantity;
  const status =
    remaining <= 0
      ? "epuise"
      : remaining < Number(lot.quantite_initiale || 0)
        ? "partiellement_vendu"
        : "disponible";
  await client.query(
    `UPDATE lot_recolte
     SET quantite_restante = $1, statut = $2, updated_at = CURRENT_TIMESTAMP
     WHERE id_lot_recolte = $3`,
    [remaining, status, lot.id_lot_recolte],
  );
  const unit = lot.unite || "kg";
  const standardUnits = new Set(["kg", "tonne", "caisse", "sac"]);
  const unitValue = standardUnits.has(unit) ? unit : "autre";
  const otherUnit = standardUnits.has(unit) ? null : unit;
  const unitPrice = totalAmount / quantity;
  await client.query(
    `INSERT INTO vente
     (id_produit, id_client, id_parcelle, id_parcelle_culture, id_lot_recolte,
      id_recolte, culture_snapshot, variete_snapshot, produit_vendu_snapshot,
      date_vente, quantite_vendue, unite_quantite, unite_autre_libelle,
      montant_total_recu_mad, prix_unitaire_calcule_mad, prix_unitaire,
      acheteur, canal_vente, remarque, updated_at)
     VALUES (NULL,NULL,$1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$13,$14,$15,$16,CURRENT_TIMESTAMP)`,
    [
      parcel.id,
      parcel.pcId,
      lot.id_lot_recolte,
      lot.id_recolte,
      parcel.crop,
      parcel.variety || null,
      productFromCulture(parcel.crop, parcel.variety),
      saleDate,
      quantity,
      unitValue,
      otherUnit,
      totalAmount,
      unitPrice,
      buyer,
      channel,
      note,
    ],
  );
  lot.quantite_restante = remaining;
  lot.statut = status;
}

async function main() {
  await client.connect();
  await client.query("BEGIN");
  try {
    await ensureDemoEconomicSchema();
    const idExploitant = await upsertDemoUser();
    await cleanupDemoUser(idExploitant);

    const expRow = await client.query(
      `INSERT INTO exploitation
       (id_exploitant, nom_exploitation, superficie_exp, longitude, latitude, nombre_parcelle)
       VALUES ($1, 'Ferme Demo Complete AgriSense', 8.64, -5.558350, 33.895150, 4)
       RETURNING id_exploitation`,
      [idExploitant],
    );
    const idExploitation = Number(expRow.rows[0].id_exploitation);

    const fournisseurRows = await Promise.all([
      client.query(
        `INSERT INTO fournisseur (id_exploitant, nom_fournisseur, type_fournisseur, contact, adresse)
         VALUES ($1, 'Cooperative Agro Meknes', 'Intrants', '+212535000001', 'Meknes')
         RETURNING id_fournisseur`,
        [idExploitant],
      ),
      client.query(
        `INSERT INTO client (id_exploitant, nom_client, type_client, contact)
         VALUES ($1, 'Marche de gros Fes', 'Grossiste', '+212535000002')
         RETURNING id_client`,
        [idExploitant],
      ),
    ]);
    void fournisseurRows;

    const cultures = {
      oignon: await getOrCreateCulture("Oignon", "Jaune de Valence"),
      potato: await getOrCreateCulture("Pomme de terre", "Desiree"),
      tomate: await getOrCreateCulture("Tomate", "Roma VF"),
      courge: await getOrCreateCulture("Courge", "Courgette verte"),
    };
    const itineraires = {
      oignon: await getOrCreateItineraire("Itineraire oignon demo riche", 150),
      potato: await getOrCreateItineraire("Itineraire pomme de terre demo riche", 120),
      tomate: await getOrCreateItineraire("Itineraire tomate demo riche", 130),
      courge: await getOrCreateItineraire("Planning manuel courge demo riche", 90),
    };

    const parcelSeeds = [
      {
        key: "oignon",
        name: "Parcelle Nord - Oignon",
        area: 2.12,
        soil: "limono-argileux",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.oignon,
        itinId: itineraires.oignon,
        previous: "Cereales",
        crop: "Oignon",
        variety: "Jaune de Valence",
        j0: "2026-05-20",
        polygon: polygon([[-5.5623,33.8981],[-5.5582,33.8992],[-5.5569,33.8966],[-5.5607,33.8957],[-5.5623,33.8981]]),
      },
      {
        key: "potato",
        name: "Parcelle Est - Pomme de terre",
        area: 1.76,
        soil: "argileux",
        irrigation: "Aspersion",
        cultureId: cultures.potato,
        itinId: itineraires.potato,
        previous: "Legumineuses",
        crop: "Pomme de terre",
        variety: "Desiree",
        j0: "2026-05-15",
        campaign: "Vraie saison",
        polygon: polygon([[-5.5551,33.8964],[-5.5518,33.8972],[-5.5506,33.8947],[-5.5539,33.8938],[-5.5551,33.8964]]),
      },
      {
        key: "tomate",
        name: "Parcelle Sud - Tomate",
        area: 1.94,
        soil: "sableux",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.tomate,
        itinId: itineraires.tomate,
        previous: "Jachere",
        crop: "Tomate",
        variety: "Roma VF",
        j0: "2026-04-30",
        locationNote: "La zone de production a ete estimee automatiquement depuis la localisation.",
        polygon: polygon([[-5.5611,33.8932],[-5.5576,33.8940],[-5.5567,33.8914],[-5.5602,33.8908],[-5.5611,33.8932]]),
      },
      {
        key: "courge",
        name: "Parcelle Ouest - Courgette",
        area: 2.82,
        soil: "hamri",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.courge,
        itinId: itineraires.courge,
        previous: "Pomme de terre",
        crop: "Courge",
        variety: "Courgette verte",
        j0: "2026-06-10",
        subtype: "Courgette",
        polygon: polygon([[-5.5660,33.8942],[-5.5630,33.8951],[-5.5620,33.8929],[-5.5651,33.8920],[-5.5660,33.8942]]),
      },
    ];

    const parcels = {};
    for (const seed of parcelSeeds) {
      const parcel = await client.query(
        `INSERT INTO parcelle
         (id_exploitation, nom_parcelle, superficie_parcelle, type_sol, methode_irrigation, coordonnees_polygone)
         VALUES ($1,$2,$3,$4,$5,$6)
         RETURNING id_parcelle`,
        [idExploitation, seed.name, seed.area, seed.soil, seed.irrigation, seed.polygon],
      );
      const id = Number(parcel.rows[0].id_parcelle);
      const pc = await client.query(
        `INSERT INTO parcelle_culture
         (id_parcelle, id_culture, id_itineraire, date_debut, date_fin, precedent_cultural)
         VALUES ($1,$2,$3,$4,NULL,$5)
         RETURNING id_parcelle_culture`,
        [id, seed.cultureId, seed.itinId, seed.j0, seed.previous],
      );
      parcels[seed.key] = { ...seed, id, pcId: Number(pc.rows[0].id_parcelle_culture) };
    }

    const stocks = {
      dap: await createStock({
        idExploitation, category: "fertilisant", name: "DAP 18-46", type: "Engrais phosphates",
        quantity: 700, unit: "kg", price: 4.75, threshold: 100, supplier: "Cooperative Agro Meknes",
        conditionnement: "Sacs de 50 kg", lot: "DAP-DEMO-2026", extra: { composition: "N 18%, P2O5 46%" },
      }),
      npk: await createStock({
        idExploitation, category: "fertilisant", name: "NPK 15-15-15", type: "NPK",
        quantity: 420, unit: "kg", price: 6.2, threshold: 80, supplier: "Cooperative Agro Meknes",
        conditionnement: "Sacs de 50 kg", lot: "NPK-DEMO-2026", extra: { composition: "15-15-15" },
      }),
      phyto: await createStock({
        idExploitation, category: "produit_phyto", name: "Ridomil Gold MZ", type: "Fongicide",
        quantity: 18, unit: "kg", price: 145, threshold: 4, supplier: "Phyto Services",
        conditionnement: "Boite 1 kg", lot: "PHY-DEMO-2026", extra: { forme: "Poudre / granule", matiere_active: "Mancozebe + metalaxyl-M" },
      }),
      semenceOignon: await createStock({
        idExploitation, category: "semence", name: "Semence oignon Jaune de Valence", type: "Semence",
        quantity: 14, unit: "kg", price: 280, threshold: 3, supplier: "Semences Maroc",
        conditionnement: "Boite 1 kg", lot: "SEM-OIGNON-DEMO", extra: { culture: "Oignon", variete: "Jaune de Valence" },
      }),
      plantsTomate: await createStock({
        idExploitation, category: "semence", name: "Plants tomate Roma VF", type: "Plant",
        quantity: 18000, unit: "plant", price: 0.55, threshold: 1000, supplier: "Pepiniere Saiss",
        conditionnement: "Plateaux de plants", lot: "PLANT-TOMATE-DEMO", extra: { culture: "Tomate", variete: "Roma VF" },
      }),
      diesel: await createStock({
        idExploitation, category: "carburant", name: "Diesel / Gasoil", type: "Diesel",
        quantity: 320, unit: "L", price: 12.2, threshold: 40, supplier: "Station Afriquia",
        conditionnement: "Cuve exploitation", lot: "DIESEL-DEMO", extra: { marque: "Afriquia" },
      }),
      essence: await createStock({
        idExploitation, category: "carburant", name: "Essence", type: "Essence",
        quantity: 90, unit: "L", price: 14.8, threshold: 20, supplier: "Station Afriquia",
        conditionnement: "Bidons securises", lot: "ESSENCE-DEMO", extra: { marque: "Afriquia" },
      }),
      ficelle: await createStock({
        idExploitation, category: "autre", name: "Ficelle de palissage", type: "Petit consommable",
        quantity: 80, unit: "unite", price: 8, threshold: 10, supplier: "Quincaillerie Agricole",
        conditionnement: "Bobines", lot: "AUTRE-DEMO",
      }),
    };

    const workers = {};
    async function addWorker(data) {
      const row = await client.query(
        `INSERT INTO main_oeuvre
         (cin, id_exploitation, nom_mo, type_mo, poste, cout, type_main_oeuvre,
          nom, prenom, telephone, fonction, poste_ou_role, date_debut, date_entree,
          salaire_mensuel_mad, cotisations_sociales_mensuelles_mad,
          mode_calcul_cout_horaire, cout_horaire_calcule_mad_h,
          cout_horaire_personnalise_mad_h, cout_horaire_retenu_mad_h,
          declare_cnss, numero_cnss, date_affiliation_cnss, actif, remarque)
         VALUES ($1,$2,$3,'permanent',$4,$5,'permanent',$6,$7,$8,$9,$4,$10,$10,
          $11,$12,$13,$14,$15,$16,$17,$18,$19,TRUE,$20)
         RETURNING *`,
        [
          data.cin, idExploitation, `${data.prenom} ${data.nom}`, data.fonction,
          data.hourly, data.nom, data.prenom, data.phone, data.fonction, data.start,
          data.salary, data.cnssCost, data.mode, data.calculatedHourly,
          data.customHourly, data.hourly, data.cnssDeclared, data.cnssNumber,
          data.cnssDate, data.note,
        ],
      );
      workers[data.key] = row.rows[0];
    }
    await addWorker({
      key: "tractoriste", cin: "DEMO-RICHE-PERM-001", nom: "Benali", prenom: "Karim",
      fonction: "Tractoriste", phone: "+212661111111", start: "2024-01-10",
      salary: 4200, cnssCost: 800, mode: "automatique", calculatedHourly: 24.04,
      customHourly: null, hourly: 24.04, cnssDeclared: true, cnssNumber: "CNSS-DEMO-001",
      cnssDate: "2024-02-01", note: "Conducteur principal des equipements.",
    });
    await addWorker({
      key: "irrigation", cin: "DEMO-RICHE-PERM-002", nom: "El Idrissi", prenom: "Salma",
      fonction: "Responsable irrigation", phone: "+212662222222", start: "2025-03-01",
      salary: 3600, cnssCost: 600, mode: "automatique", calculatedHourly: 20.19,
      customHourly: null, hourly: 20.19, cnssDeclared: true, cnssNumber: "CNSS-DEMO-002",
      cnssDate: "2025-03-15", note: "Suivi irrigation et fertigation.",
    });
    await addWorker({
      key: "polyvalent", cin: "DEMO-RICHE-PERM-003", nom: "Ait Lahcen", prenom: "Youssef",
      fonction: "Ouvrier polyvalent", phone: "+212663333333", start: "2025-09-01",
      salary: 3200, cnssCost: 0, mode: "personnalise", calculatedHourly: 15.38,
      customHourly: 22, hourly: 22, cnssDeclared: false, cnssNumber: null,
      cnssDate: null, note: "Exemple de cout horaire personnalise sans CNSS.",
    });

    const refs = {
      tractor: await materialRef("Tracteur agricole < 80"),
      charrue: await materialRef("Charrue"),
      epandeur: await materialRef("pandeur"),
      pulve: await materialRef("Pulv"),
      motopompe: await materialRef("Motopompe diesel"),
      remorque: await materialRef("Remorque"),
    };
    const equipments = {
      tractor: await createEquipment(idExploitation, refs.tractor, {
        name: "Tracteur Massey Ferguson 75 ch",
        brand: "Massey Ferguson",
        model: "MF 375",
        price: 185000,
        maintenance: 14000,
        year: 2021,
        hours: 420,
        fuelType: "diesel",
        power: 75,
        consumption: 7,
      }),
      charrue: await createEquipment(idExploitation, refs.charrue, {
        name: "Charrue a socs 3 corps",
        brand: "Agrofer",
        price: 28000,
        maintenance: 1800,
        year: 2022,
      }),
      pulve: await createEquipment(idExploitation, refs.pulve, {
        name: "Pulverisateur porte 600 L",
        brand: "Berthoud",
        price: 32000,
        maintenance: 2200,
        year: 2023,
      }),
      motopompe: await createEquipment(idExploitation, refs.motopompe, {
        name: "Motopompe diesel puits 1",
        brand: "Honda",
        price: 26000,
        maintenance: 2800,
        year: 2022,
        fuelType: "diesel",
        consumption: 2.4,
      }),
    };

    const oignonPlanId = await createRichPlan(parcels.oignon, "Oignon", "Jaune de Valence", parcels.oignon.j0, [
      { category: "Preparation du sol", name: "Preparation du sol", trigger: "avant_j0", startOffset: -35, targetOffset: -25, endOffset: -15, short: "Preparer une parcelle bien nivelee avant repiquage.", warning: "Operation normalement realisee avant J0." },
      { category: "Fertilisation", name: "Fumure de fond", trigger: "avant_j0", startOffset: -25, targetOffset: -15, endOffset: -7, short: "Incorporer l'apport de fond avant la mise en place." },
      { category: "Semis & plantation", name: "Repiquage au champ", trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0, short: "Repiquer les plants d'oignon au champ.", importance: "elevee" },
      { category: "Irrigation", name: "Irrigation de reprise", trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 2, short: "Assurer une bonne humidite apres repiquage." },
      { category: "Surveillance", name: "Surveillance de la reprise", trigger: "apres_j0", startOffset: 5, targetOffset: 8, endOffset: 12, short: "Verifier la reprise des plants." },
      { category: "Entretien cultural", name: "Premier desherbage / binage", trigger: "apres_j0", startOffset: 20, targetOffset: 30, endOffset: 40, short: "Reduire la concurrence des adventices." },
      { category: "Fertilisation", name: "Premiere fertilisation de couverture", trigger: "apres_j0", startOffset: 25, targetOffset: 35, endOffset: 45, short: "Réaliser le premier apport de couverture." },
      { category: "Surveillance", name: "Surveillance sanitaire et hydrique", trigger: "apres_j0", startOffset: 35, targetOffset: 45, endOffset: 60, short: "Controle sanitaire et humidite du sol." },
      { category: "Surveillance", name: "Surveillance du debut de bulbaison", trigger: "liee_a_un_stade", startOffset: 70, targetOffset: 85, endOffset: 100, short: "Verifier l'entree en bulbaison." },
      { category: "Recolte", name: "Recolte / arrachage", trigger: "fenetre_etendue", startOffset: 120, targetOffset: 140, endOffset: 160, short: "Organiser l'arrachage des bulbes.", multi: true },
    ], [
      ["Reprise apres repiquage", 0, 15],
      ["Croissance vegetative", 15, 70],
      ["Debut de bulbaison", 70, 100],
      ["Grossissement du bulbe", 90, 130],
      ["Maturation", 120, 150],
    ]);

    const potatoPlanId = await createRichPlan(parcels.potato, "Pomme de terre", "Desiree", parcels.potato.j0, [
      { category: "Preparation du sol", name: "Preparation du sol", trigger: "avant_j0", startOffset: -35, targetOffset: -30, endOffset: -20, short: "Preparer un sol meuble avant plantation." },
      { category: "Fertilisation", name: "Fumure de fond", trigger: "avant_j0", startOffset: -35, targetOffset: -30, endOffset: -20, short: "Incorporer la fumure de fond." },
      { category: "Semis & plantation", name: "Plantation des tubercules", trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0, short: "Mettre en place les tubercules au champ.", importance: "elevee" },
      { category: "Surveillance", name: "Surveillance de la levee", trigger: "apres_j0", startOffset: 10, targetOffset: 15, endOffset: 25, short: "Verifier la regularite de la levee." },
      { category: "Entretien cultural", name: "Binage / desherbage initial", trigger: "apres_j0", startOffset: 20, targetOffset: 25, endOffset: 35, short: "Limiter les adventices." },
      { category: "Entretien cultural", name: "Premier buttage", trigger: "apres_j0", startOffset: 30, targetOffset: 35, endOffset: 45, short: "Renforcer les buttes." },
      { category: "Irrigation", name: "Irrigation a la tuberisation", trigger: "apres_j0", startOffset: 55, targetOffset: 57, endOffset: 60, short: "Maintenir l'humidite pendant la tuberisation." },
      { category: "Surveillance", name: "Surveillance sanitaire et hydrique", trigger: "apres_j0", startOffset: 55, targetOffset: 60, endOffset: 70, short: "Suivre maladies et stress hydrique." },
      { category: "Irrigation", name: "Arret de l'irrigation", trigger: "apres_j0", startOffset: 95, targetOffset: 100, endOffset: 110, short: "Suspendre progressivement avant recolte." },
      { category: "Recolte", name: "Recolte pomme de terre", trigger: "fenetre_etendue", startOffset: 100, targetOffset: 115, endOffset: 130, short: "Organiser la recolte a maturite.", multi: true },
    ], [
      ["Installation et levee", 0, 20],
      ["Croissance vegetative", 20, 50],
      ["Tuberisation", 50, 70],
      ["Grossissement des tubercules", 70, 100],
      ["Maturation", 100, 120],
    ]);

    const tomatePlanId = await createRichPlan(parcels.tomate, "Tomate", "Roma VF", parcels.tomate.j0, [
      { category: "Preparation du sol", name: "Preparation du sol", trigger: "avant_j0", startOffset: -35, targetOffset: -25, endOffset: -15, short: "Preparer la parcelle avant transplantation." },
      { category: "Fertilisation", name: "Fumure de fond", trigger: "avant_j0", startOffset: -25, targetOffset: -15, endOffset: -7, short: "Réaliser l'apport de fond." },
      { category: "Semis & plantation", name: "Transplantation au champ", trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0, short: "Installer les plants de tomate au champ." },
      { category: "Irrigation", name: "Irrigation de reprise", trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 1, short: "Irriguer apres transplantation." },
      { category: "Surveillance", name: "Surveillance de la reprise", trigger: "apres_j0", startOffset: 5, targetOffset: 7, endOffset: 12, short: "Verifier l'etat des plants." },
      { category: "Entretien cultural", name: "Remplacement des manquants", trigger: "apres_j0", startOffset: 5, targetOffset: 8, endOffset: 12, short: "Remplacer les plants non repris." },
      { category: "Fertilisation", name: "Apport de couverture 1", trigger: "liee_a_un_stade", startOffset: 20, targetOffset: 25, endOffset: 35, short: "Premier apport de couverture." },
      { category: "Surveillance", name: "Surveillance du premier bouquet floral", trigger: "liee_a_un_stade", startOffset: 35, targetOffset: 40, endOffset: 50, short: "Verifier le premier bouquet floral." },
      { category: "Surveillance", name: "Surveillance floraison / nouaison", trigger: "liee_a_un_stade", startOffset: 45, targetOffset: 55, endOffset: 65, short: "Controle de la nouaison et de l'etat sanitaire." },
      { category: "Recolte", name: "Recolte tomate", trigger: "fenetre_etendue", startOffset: 80, targetOffset: 90, endOffset: 120, short: "Prevoir les premieres recoltes.", multi: true },
    ], [
      ["Reprise apres transplantation", 0, 10],
      ["Croissance vegetative", 10, 35],
      ["Apparition du premier bouquet", 35, 50],
      ["Floraison et nouaison", 45, 65],
      ["Entree en recolte", 80, 120],
    ]);

    const courgePlanId = await createRichPlan(parcels.courge, "Courge", "Courgette verte", parcels.courge.j0, [
      { category: "Preparation du sol", name: "Preparation du sol personnalisee", source: "operation_personnalisee", trigger: "apres_j0", target: "2026-05-22", start: "2026-05-20", end: "2026-05-24", short: "Preparer manuellement les lignes de semis." },
      { category: "Fertilisation", name: "Apport compost local", source: "ajoutee_par_utilisateur", trigger: "apres_j0", target: "2026-05-25", start: "2026-05-24", end: "2026-05-27", short: "Ajouter compost avant le semis." },
      { category: "Semis & plantation", name: "Semis direct courgette", source: "ajoutee_par_utilisateur", trigger: "apres_j0", target: "2026-06-10", start: "2026-06-10", end: "2026-06-10", short: "Semer directement au champ." },
      { category: "Surveillance", name: "Surveillance de la levee", source: "ajoutee_par_utilisateur", trigger: "apres_j0", target: "2026-06-20", start: "2026-06-17", end: "2026-06-25", short: "Verifier la regularite de levee." },
      { category: "Recolte", name: "Recolte courgette", source: "operation_personnalisee", trigger: "fenetre_etendue", target: "2026-08-01", start: "2026-07-20", end: "2026-08-25", short: "Recoltes echelonnees.", multi: true },
    ], [], "cree_manuellement");

    void oignonPlanId;
    void tomatePlanId;
    void courgePlanId;

    const potatoPlantingPlannedId = await findPlannedOperationId(
      potatoPlanId,
      "Plantation des tubercules",
    );

    const realizedIds = [];
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.oignon.id,
      idExploitation,
      category: "Preparation du sol",
      name: "Labour et preparation des planches",
      detail: "Labour",
      startDate: "2026-05-08",
      duration: 4,
      area: parcels.oignon.area,
      notes: "Labour realise avant repiquage.",
      details: { profondeur_cm: 25, type_travail: "Labour" },
      labor: [
        { cin: workers.tractoriste.cin, hours: 4, task: "Conduite tracteur" },
        { name: "Equipe occasionnelle", hours: 18, people: 3, amount: 420, task: "Preparation manuelle" },
      ],
      equipments: [
        { equipment: equipments.tractor, hours: 4, fuelStock: stocks.diesel, fuelQty: 28 },
        { equipment: equipments.charrue, hours: 4 },
      ],
    }));
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.oignon.id,
      idExploitation,
      category: "Fertilisation",
      name: "Fertilisation de fond DAP",
      detail: "Epandage manuel et mecanise",
      startDate: TODAY,
      duration: 3,
      area: parcels.oignon.area,
      notes: "Dose calculee automatiquement dans le recapitulatif.",
      details: { mode_application: "Epandage mecanise" },
      labor: [{ cin: workers.tractoriste.cin, hours: 3, task: "Epandage" }],
      intrants: [{ stock: stocks.dap, qty: 180 }],
      equipments: [
        { equipment: equipments.tractor, hours: 2.5, fuelStock: stocks.diesel, fuelQty: 16 },
        { ref: refs.epandeur, name: "Epandeur d'engrais loue", billing: "heure", rate: 180, qty: 2.5, operatorIncluded: false },
      ],
    }));
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.tomate.id,
      idExploitation,
      category: "Traitement phytosanitaire",
      name: "Traitement fongicide preventif",
      detail: "Fongicide",
      startDate: "2026-05-14",
      duration: 2,
      area: parcels.tomate.area,
      notes: "Application apres observation d'un risque mildiou.",
      details: { type_traitement: "Fongicide" },
      labor: [
        { cin: workers.irrigation.cin, hours: 2, task: "Preparation bouillie et suivi" },
        { cin: workers.polyvalent.cin, hours: 1.5, task: "Aide application" },
      ],
      intrants: [{ stock: stocks.phyto, qty: 3 }],
      equipments: [
        { equipment: equipments.tractor, hours: 2, fuelStock: stocks.diesel, fuelQty: 11 },
        { equipment: equipments.pulve, hours: 2 },
      ],
    }));
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.potato.id,
      idExploitation,
      category: "Irrigation",
      name: "Irrigation de demarrage",
      detail: "Irrigation reguliere",
      startDate: TODAY,
      duration: 5,
      area: parcels.potato.area,
      notes: "Volume d'eau estime et cout carburant impute.",
      details: { volume_eau_m3: 92, volume_m3_ha: 52.27 },
      labor: [{ cin: workers.irrigation.cin, hours: 5, task: "Pilotage irrigation" }],
      equipments: [{ equipment: equipments.motopompe, hours: 5, fuelStock: stocks.diesel, fuelQty: 12 }],
    }));
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.potato.id,
      idExploitation,
      category: "Semis & plantation",
      name: "Plantation des tubercules",
      detail: "Plantation",
      startDate: "2026-05-18",
      duration: 2,
      area: parcels.potato.area,
      notes: "Operation reelle creee depuis une tache de planification pour tester la liaison.",
      details: { mode_implantation: "Plantation" },
      labor: [{ cin: workers.polyvalent.cin, hours: 2, task: "Mise en place des tubercules" }],
      plannedOperationId: potatoPlantingPlannedId,
    }));
    const tomatoHarvestOperationId = await createRealOperation({
      idParcelle: parcels.tomate.id,
      idExploitation,
      category: "Recolte",
      name: "Recolte tomate test multi-jours",
      detail: "Recolte manuelle",
      startDate: "2026-05-10",
      endDate: "2026-05-12",
      duration: 18,
      area: 1.2,
      notes: "Operation multi-jours pour tester le calendrier reel.",
      details: { quantite_recoltee: 2.8, unite: "tonne", mode_recolte: "Manuelle" },
      labor: [
        { name: "Equipe de recolte occasionnelle", hours: 96, people: 8, amount: 2400, task: "Recolte et tri" },
      ],
      equipments: [
        { ref: refs.remorque, name: "Remorque louee recolte", billing: "jour", rate: 350, qty: 3, operatorIncluded: true },
      ],
    });
    realizedIds.push(tomatoHarvestOperationId);

    const potatoHarvestOperationId = await createRealOperation({
      idParcelle: parcels.potato.id,
      idExploitation,
      category: "Recolte",
      name: "Recolte pomme de terre de campagne",
      detail: "Recolte mecanisee",
      startDate: "2026-08-18",
      endDate: "2026-08-20",
      duration: 22,
      area: parcels.potato.area,
      notes: "Recolte demo avec entree en stock de production et vente partielle.",
      details: { quantite_recoltee: 50400, unite_recolte: "kg", mode_recolte: "Mecanisee" },
      labor: [
        { name: "Equipe de recolte occasionnelle", hours: 120, people: 10, amount: 3600, task: "Tri et chargement" },
      ],
      equipments: [
        { equipment: equipments.tractor, hours: 8, fuelStock: stocks.diesel, fuelQty: 44 },
        { ref: refs.remorque, name: "Remorque agricole louee", billing: "jour", rate: 450, qty: 3, operatorIncluded: true },
      ],
    });
    realizedIds.push(potatoHarvestOperationId);
    realizedIds.push(await createRealOperation({
      idParcelle: parcels.courge.id,
      idExploitation,
      category: "Semis & plantation",
      name: "Mise en place plants tomate de bordure",
      detail: "Plantation",
      startDate: "2026-05-13",
      duration: 4,
      area: 0.5,
      notes: "Exemple avec plants sortis du stock et dose par hectare.",
      details: { mode_implantation: "Plantation" },
      labor: [
        { cin: workers.polyvalent.cin, hours: 3, task: "Plantation" },
        { cin: workers.irrigation.cin, hours: 1, task: "Organisation" },
        { name: "Main-d'oeuvre occasionnelle", hours: 24, people: 4, amount: 620, task: "Plantation" },
      ],
      intrants: [{ stock: stocks.plantsTomate, qty: 2500 }],
      equipments: [],
    }));

    const tomatoLot = await createHarvestLot({
      idExploitation,
      parcel: parcels.tomate,
      idOperation: tomatoHarvestOperationId,
      quantity: 2.8,
      unit: "tonne",
      dateRecolte: "2026-05-12",
      modeRecolte: "Manuelle",
      remarque: "Lot demo issu de la recolte tomate multi-jours.",
    });
    await createSaleFromLot({
      lot: tomatoLot,
      parcel: parcels.tomate,
      saleDate: "2026-05-13",
      quantity: 2.1,
      totalAmount: 12600,
      buyer: "Marche de gros Fes",
      channel: "marche_de_gros",
      note: "Vente partielle du lot de tomate.",
    });

    const potatoLot = await createHarvestLot({
      idExploitation,
      parcel: parcels.potato,
      idOperation: potatoHarvestOperationId,
      quantity: 50400,
      unit: "kg",
      dateRecolte: "2026-08-20",
      modeRecolte: "Mecanisee",
      remarque: "Lot demo de pomme de terre stocke apres recolte.",
    });
    await createSaleFromLot({
      lot: potatoLot,
      parcel: parcels.potato,
      saleDate: "2026-08-28",
      quantity: 42000,
      totalAmount: 201600,
      buyer: "Plateforme export Casa",
      channel: "intermediaire",
      note: "Vente principale de la campagne pomme de terre.",
    });
    await createSaleFromLot({
      lot: potatoLot,
      parcel: parcels.potato,
      saleDate: "2026-09-04",
      quantity: 8400,
      totalAmount: 40320,
      buyer: "Marche local",
      channel: "vente_directe",
      note: "Vente du solde disponible du lot pomme de terre.",
    });

    await client.query(
      `INSERT INTO meteo
       (id_exploitation, latitude, longitude, date_mesure, temperature, humidite,
        precipitation, pluie, vitesse_vent, direction_vent, code_meteo, source, payload)
       VALUES ($1, 33.89515, -5.55835, CURRENT_TIMESTAMP, 23.4, 55, 0, 0, 11.2, 280, 2, 'seed_demo',
        jsonb_build_object('description','Partiellement nuageux'))`,
      [idExploitation],
    );

    await client.query("COMMIT");
    console.log(JSON.stringify({
      email: DEMO.email,
      password: DEMO.password,
      id_exploitant: idExploitant,
      id_exploitation: idExploitation,
      parcelles: Object.fromEntries(Object.entries(parcels).map(([key, value]) => [key, value.id])),
      operations_realisees: realizedIds,
    }, null, 2));
  } catch (error) {
    await client.query("ROLLBACK");
    throw error;
  } finally {
    await client.end();
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
