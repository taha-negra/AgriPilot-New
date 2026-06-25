// Demo "campagne complete" : cree un compte ou plusieurs parcelles ont
// deja parcouru un cycle agricole complet (semis -> recolte -> vente ->
// analyse economique), pour pouvoir tester l'integralite des modules de
// l'application en un seul login.
//
// Identifiants : demo.campagne@agrisense.test / Demo1234!
// Script reexecutable : il nettoie d'abord les donnees du compte et les
// recree depuis zero dans une seule transaction.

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
  email: process.env.DEMO_EMAIL || "demo.campagne@agrisense.test",
  password: process.env.DEMO_PASSWORD || "Demo1234!",
  nom: "Campagne",
  prenom: "AgriSense",
  telephone: "+212611111111",
  adresse: "Meknes, Saiss, Maroc",
};

// "Aujourd'hui" = date de reference du script
const TODAY = "2026-05-16";

function hashPassword(password) {
  const salt = randomBytes(16).toString("hex");
  const hash = scryptSync(password, salt, 64).toString("hex");
  return `scrypt$${salt}$${hash}`;
}

function date(value) {
  const [y, m, d] = value.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d));
}
function pgDate(value) {
  return value.toISOString().slice(0, 10);
}
function addDays(value, days) {
  const next = date(value);
  next.setUTCDate(next.getUTCDate() + days);
  return pgDate(next);
}
function diffDays(a, b) {
  return Math.round((date(a) - date(b)) / 86400000);
}
function polygon(points) {
  return JSON.stringify({ type: "Polygon", coordinates: [points] });
}

async function firstId(query, params) {
  const r = await client.query(query, params);
  return r.rows[0];
}

async function getOrCreateCulture(nom, variete) {
  const existing = await client.query(
    "SELECT id_culture FROM culture WHERE nom_culture=$1 AND variete=$2 LIMIT 1",
    [nom, variete],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_culture);
  const row = await firstId(
    `INSERT INTO culture (nom_culture, variete) VALUES ($1,$2) RETURNING id_culture`,
    [nom, variete],
  );
  return Number(row.id_culture);
}

async function getOrCreateItineraire(nom, duree) {
  const existing = await client.query(
    "SELECT id_itineraire FROM itineraire_cultural WHERE nom_itineraire=$1 LIMIT 1",
    [nom],
  );
  if (existing.rows[0]) return Number(existing.rows[0].id_itineraire);
  const row = await firstId(
    `INSERT INTO itineraire_cultural (nom_itineraire, duree_totale)
     VALUES ($1,$2) RETURNING id_itineraire`,
    [nom, duree],
  );
  return Number(row.id_itineraire);
}

async function materialRef(pattern) {
  const r = await client.query(
    "SELECT * FROM materiel_reference WHERE nom ILIKE $1 ORDER BY id_materiel_reference LIMIT 1",
    [`%${pattern}%`],
  );
  if (!r.rows[0]) throw new Error(`Materiel reference introuvable: ${pattern}`);
  return r.rows[0];
}

// ---------------------------------------------------------------------------
// Nettoyage : on supprime tout ce qui appartient au compte demo precedent.
// ---------------------------------------------------------------------------
async function cleanupExistingDemo() {
  const u = await client.query(
    "SELECT id_exploitant FROM exploitant WHERE LOWER(email)=$1",
    [DEMO.email.toLowerCase()],
  );
  if (!u.rows[0]) return null;
  const idExploitant = Number(u.rows[0].id_exploitant);

  const exps = await client.query(
    "SELECT id_exploitation FROM exploitation WHERE id_exploitant=$1",
    [idExploitant],
  );
  for (const e of exps.rows) {
    const idExp = Number(e.id_exploitation);
    // Cascades suppriment parcelle/plan/operations/stocks/workers/equipments/etc.
    await client.query("DELETE FROM exploitation WHERE id_exploitation=$1", [
      idExp,
    ]);
  }
  await client.query("DELETE FROM client WHERE id_exploitant=$1", [
    idExploitant,
  ]);
  await client.query("DELETE FROM fournisseur WHERE id_exploitant=$1", [
    idExploitant,
  ]);
  return idExploitant;
}

async function upsertUser() {
  const existing = await cleanupExistingDemo();
  const hash = hashPassword(DEMO.password);
  if (existing) {
    await client.query(
      `UPDATE exploitant SET mot_de_passe=$1, telephone=$2, adresse=$3
       WHERE id_exploitant=$4`,
      [hash, DEMO.telephone, DEMO.adresse, existing],
    );
    return existing;
  }
  const row = await firstId(
    `INSERT INTO exploitant (nom, prenom, email, mot_de_passe, telephone, adresse)
     VALUES ($1,$2,$3,$4,$5,$6) RETURNING id_exploitant`,
    [DEMO.nom, DEMO.prenom, DEMO.email, hash, DEMO.telephone, DEMO.adresse],
  );
  return Number(row.id_exploitant);
}

// ---------------------------------------------------------------------------
// Helpers : stock + consommation
// ---------------------------------------------------------------------------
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
  const total = Number((quantity * price).toFixed(2));
  const stockRow = await firstId(
    `INSERT INTO stock
     (id_exploitation, type_stock_intrant, quantite_stock, mouvement_stock,
      seuil_alerte, unite, lot, conditionnement)
     VALUES ($1,$2,$3,'entree',$4,$5,$6,$7) RETURNING id_stock`,
    [idExploitation, category, quantity, threshold, unit, lot, conditionnement],
  );
  const idStock = Number(stockRow.id_stock);

  let idIntrant = null;
  let nomIntrant = name;
  if (category === "fertilisant") {
    const r = await firstId(
      `INSERT INTO fertilisant
       (id_stock, nom_fertilisant, type_fertilisant, composition, marque, unite)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING id_fertilisant`,
      [
        idStock,
        name,
        type,
        extra.composition || null,
        extra.marque || supplier,
        unit,
      ],
    );
    idIntrant = Number(r.id_fertilisant);
  } else if (category === "produit_phyto") {
    const r = await firstId(
      `INSERT INTO produit_phytosanitaire
       (id_stock, nom_produit, type_produit, matiere_active, marque, unite)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING id_produit_phyto`,
      [
        idStock,
        name,
        type,
        extra.matiere_active || null,
        extra.marque || supplier,
        unit,
      ],
    );
    idIntrant = Number(r.id_produit_phyto);
  } else if (category === "semence") {
    const r = await firstId(
      `INSERT INTO semence
       (id_stock, nom_semence, type_semence, variete, culture_associee, unite)
       VALUES ($1,$2,$3,$4,$5,$6) RETURNING id_semence`,
      [
        idStock,
        name,
        type,
        extra.variete || null,
        extra.culture || null,
        unit,
      ],
    );
    idIntrant = Number(r.id_semence);
  } else if (category === "carburant") {
    const r = await firstId(
      `INSERT INTO carburant_stock
       (id_stock, type_carburant, marque, unite)
       VALUES ($1,$2,$3,$4) RETURNING id_carburant`,
      [idStock, type, extra.marque || supplier, unit],
    );
    idIntrant = Number(r.id_carburant);
  } else {
    const r = await firstId(
      `INSERT INTO autre_article_stock
       (id_stock, nom_article, type_article, unite)
       VALUES ($1,$2,$3,$4) RETURNING id_article_autre`,
      [idStock, name, type, unit],
    );
    idIntrant = Number(r.id_article_autre);
  }

  // Trace de l'achat initial dans mouvement_stock_intrant
  await client.query(
    `INSERT INTO mouvement_stock_intrant
     (id_exploitation, id_stock, type_intrant, ${categoryColumn(category)},
      nom_intrant, type_mouvement, date_mouvement, quantite, unite,
      prix_unitaire, fournisseur, source_module, reference_type, note, lot)
     VALUES ($1,$2,$3,$4,$5,'entree',$6,$7,$8,$9,$10,'stocks','achat_initial',$11,$12)`,
    [
      idExploitation,
      idStock,
      category,
      idIntrant,
      name,
      addDays(TODAY, -180),
      quantity,
      unit,
      price,
      supplier,
      `Stock initial campagne 2025-2026`,
      lot,
    ],
  );

  return {
    idStock,
    intrantId: idIntrant,
    category,
    name,
    unit,
    price,
    nomIntrant,
  };
}
function categoryColumn(category) {
  return {
    fertilisant: "id_fertilisant",
    produit_phyto: "id_produit_phyto",
    semence: "id_semence",
    carburant: "id_carburant",
    autre: "id_article_autre",
  }[category];
}

async function consumeStock(stock, idExploitation, idOperation, ref, qty) {
  const cost = Number((qty * stock.price).toFixed(2));
  await client.query(
    `UPDATE stock SET quantite_stock = GREATEST(quantite_stock - $1, 0)
     WHERE id_stock=$2`,
    [qty, stock.idStock],
  );
  await client.query(
    `INSERT INTO mouvement_stock_intrant
     (id_exploitation, id_stock, type_intrant, ${categoryColumn(stock.category)},
      nom_intrant, type_mouvement, date_mouvement, quantite, unite,
      prix_unitaire, source_module, reference_type, reference_id, note)
     VALUES ($1,$2,$3,$4,$5,'sortie',CURRENT_DATE,$6,$7,$8,'operations',$9,$10,$11)`,
    [
      idExploitation,
      stock.idStock,
      stock.category,
      stock.intrantId,
      stock.name,
      qty,
      stock.unit,
      stock.price,
      ref.type,
      ref.id,
      `Consommation pour operation ${idOperation}`,
    ],
  );
  return cost;
}

// ---------------------------------------------------------------------------
// Equipement
// ---------------------------------------------------------------------------
async function createEquipment(idExploitation, ref, data) {
  // Calcul du cout horaire d'amortissement + d'entretien, en reproduisant
  // exactement la formule du backend (cf. equipement.service.ts).
  // Les valeurs par defaut viennent de materiel_reference (recalibrees sur
  // ASABE EP496.3 + INRA + FAO via la migration 2026-05-17-materiel-reference-recalibrage.sql).
  const life = data.lifespan
    ?? Number(ref.duree_vie_defaut_ans)
    ?? 10;
  const annualHours = data.hoursPerYear
    ?? Number(ref.heures_annuelles_suggerees)
    ?? 400;
  const residualRate = data.residualRate
    ?? Number(ref.taux_valeur_residuelle_defaut)
    ?? 0.33;
  const residualValue = Number((data.price * residualRate).toFixed(2));
  const annualDepreciation = Number(((data.price - residualValue) / life).toFixed(2));
  const hourlyDepreciation = Number((annualDepreciation / annualHours).toFixed(4));
  const hourlyMaintenance = Number((data.maintenance / annualHours).toFixed(4));
  const hourlyWithoutFuel = Number((hourlyDepreciation + hourlyMaintenance).toFixed(4));

  const r = await firstId(
    `INSERT INTO equipement_materiel
     (id_exploitation, id_materiel_reference, nom_interne, type_em, marque, modele,
      date_acquisition, prix_achat_mad, cout_annuel_entretien_mad,
      annee_acquisition, etat_acquisition, etat, etat_actuel, actif,
      duree_vie_retenue_ans, heures_annuelles_retenues,
      taux_valeur_residuelle_applique, valeur_residuelle_estimee_mad,
      amortissement_annuel_mad, amortissement_horaire_mad_h,
      entretien_horaire_mad_h, cout_horaire_hors_carburant_mad_h,
      cout_utilisation, type_carburant, consommation_moyenne_l_h, puissance_ch)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,'neuf','bon','bon',TRUE,
             $11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22)
     RETURNING *`,
    [
      idExploitation,
      ref.id_materiel_reference,
      data.name,
      ref.nom,
      data.brand || null,
      data.model || null,
      addDays(TODAY, -365),
      data.price,
      data.maintenance,
      data.year,
      life,
      annualHours,
      residualRate,
      residualValue,
      annualDepreciation,
      hourlyDepreciation,
      hourlyMaintenance,
      hourlyWithoutFuel,
      Number(hourlyWithoutFuel.toFixed(2)),
      data.fuelType || null,
      data.consumption || null,
      data.power || null,
    ],
  );
  return r;
}

// ---------------------------------------------------------------------------
// Operations agricoles realisees
// ---------------------------------------------------------------------------
async function createRealOperation({
  idParcelle,
  idExploitation,
  category,
  name,
  detail,
  startDate,
  endDate,
  duration,
  area,
  notes,
  labor = [],
  laborOccasional = [],
  intrants = [],
  equipments = [],
}) {
  let laborTotal = 0;
  let laborOccasionalTotal = 0;
  let intrantTotal = 0;
  let equipmentTotal = 0;
  let fuelTotal = 0;

  const op = await firstId(
    `INSERT INTO operation_agricole
     (id_parcelle, categorie_operation, type_operation, type_detaille,
      date_operation, date_fin_reelle, duree_operation, duree_heures,
      multi_jours, nombre_jours, surface_concernee, remarques, origine_operation)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,'realisation')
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
    ],
  );
  const idOperation = Number(op.id_operation);

  for (const line of labor) {
    const worker = await client.query(
      "SELECT * FROM main_oeuvre WHERE cin=$1",
      [line.cin],
    );
    const w = worker.rows[0];
    if (!w) continue;
    const rate = Number(w.cout_horaire_retenu_mad_h || w.cout || 0);
    const hours = Number(line.hours || 0);
    const cost = Number((rate * hours).toFixed(2));
    laborTotal += cost;
    await client.query(
      `INSERT INTO operation_main_oeuvre
       (id_operation, cin, id_main_oeuvre, type_intervenant_snapshot,
        nom_snapshot, tache, mode_remuneration, tarif_snapshot,
        duree_heures_imputee, cout_total)
       VALUES ($1,$2,$3,'permanent',$4,$5,'horaire',$6,$7,$8)`,
      [
        idOperation,
        line.cin,
        w.id_main_oeuvre,
        w.nom_mo,
        line.task,
        rate,
        hours,
        cost,
      ],
    );
  }

  for (const line of laborOccasional) {
    const hours = Number(line.hours || 0);
    const people = line.people == null ? null : Number(line.people);
    const cost = Number(line.amount || 0);
    if (hours <= 0 && cost <= 0) continue;
    laborOccasionalTotal += cost;
    const hourlyIndicator = hours > 0 ? Number((cost / hours).toFixed(3)) : cost;
    await client.query(
      `INSERT INTO operation_main_oeuvre
       (id_operation, type_intervenant_snapshot, nom_snapshot, tache,
        mode_remuneration, tarif_snapshot, duree_heures_imputee,
        nombre_ouvriers, cout_total, remarque)
       VALUES ($1,'occasionnelle_globale',$2,$3,'montant_global',$4,$5,$6,$7,$8)`,
      [
        idOperation,
        line.name || "Main-d'oeuvre occasionnelle",
        line.task || "Travail occasionnel",
        hourlyIndicator,
        hours || null,
        people && people > 0 ? people : null,
        cost,
        line.note || null,
      ],
    );
  }

  for (const item of intrants) {
    const qty = Number(item.qty || 0);
    const cost = Number((qty * item.stock.price).toFixed(2));
    const dose = Number((qty / area).toFixed(3));
    const r = await firstId(
      `INSERT INTO operation_intrant
       (id_operation, type_intrant, id_semence, id_fertilisant,
        id_produit_phyto, id_carburant, id_article_autre, quantite_utilisee,
        nom_intrant_snapshot, unite, prix_unitaire_pondere_snapshot,
        cout_total, dose_par_ha_calculee, unite_dose)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14)
       RETURNING id_operation_intrant`,
      [
        idOperation,
        item.stock.category,
        item.stock.category === "semence" ? item.stock.intrantId : null,
        item.stock.category === "fertilisant" ? item.stock.intrantId : null,
        item.stock.category === "produit_phyto" ? item.stock.intrantId : null,
        item.stock.category === "carburant" ? item.stock.intrantId : null,
        item.stock.category === "autre" ? item.stock.intrantId : null,
        qty,
        item.stock.name,
        item.stock.unit,
        item.stock.price,
        cost,
        dose,
        `${item.stock.unit}/ha`,
      ],
    );
    await consumeStock(
      item.stock,
      idExploitation,
      idOperation,
      { type: "operation_intrant", id: Number(r.id_operation_intrant) },
      qty,
    );
    if (item.stock.category === "carburant") {
      fuelTotal += cost;
    } else {
      intrantTotal += cost;
    }
  }

  for (const item of equipments) {
    const hours = Number(item.hours || 0);
    const hourlyDep = Number(item.equipment.amortissement_horaire_mad_h || 0);
    const hourlyMaint = Number(item.equipment.entretien_horaire_mad_h || 0);
    let fuelCost = 0;
    if (item.fuelStock && item.fuelQty) {
      fuelCost = await consumeStock(
        item.fuelStock,
        idExploitation,
        idOperation,
        { type: "operation_equipement", id: idOperation },
        Number(item.fuelQty),
      );
    }
    const horsFuel = Number(((hourlyDep + hourlyMaint) * hours).toFixed(2));
    const total = horsFuel + fuelCost;
    equipmentTotal += horsFuel;
    fuelTotal += fuelCost;
    await client.query(
      `INSERT INTO operation_equipement
       (id_operation, id_em, type_usage, id_equipement_permanent,
        id_materiel_reference, nom_materiel_snapshot, duree_utilisation_heures,
        amortissement_horaire_snapshot, entretien_horaire_snapshot,
        cout_hors_carburant, cout_carburant_mad, cout_total_equipement_mad,
        cout_equipement_par_ha_mad, niveau_precision_cout)
       VALUES ($1,$2,'permanent',$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)`,
      [
        idOperation,
        item.equipment.id_em,
        item.equipment.id_materiel_reference,
        item.equipment.nom_interne,
        hours,
        hourlyDep,
        hourlyMaint,
        horsFuel,
        fuelCost,
        total,
        Number((total / area).toFixed(2)),
        item.fuelStock ? "complet" : "hors_carburant",
      ],
    );
  }

  const total = Number(
    (laborOccasionalTotal + intrantTotal + equipmentTotal + fuelTotal).toFixed(2),
  );
  await client.query(
    `UPDATE operation_agricole SET
       cout_main_oeuvre_permanente=$1,
       cout_main_oeuvre_occasionnelle=$2,
       cout_main_oeuvre=$2,
       cout_intrants=$3, cout_equipement=$4,
       cout_carburant_mad=$5,
       cout_operation=$6, cout_total_operation=$6
     WHERE id_operation=$7`,
    [
      laborTotal,
      laborOccasionalTotal,
      intrantTotal,
      equipmentTotal,
      fuelTotal,
      total,
      idOperation,
    ],
  );
  return { idOperation, total };
}

async function createHarvestLot({
  idExploitation,
  parcel,
  idOperation,
  dateRecolte,
  quantityKg,
  mode = "Manuelle",
  quality = "Bon calibre",
  remark = null,
}) {
  const recolte = await firstId(
    `INSERT INTO recolte
     (id_exploitation, id_parcelle, id_parcelle_culture, id_operation,
      culture_snapshot, variete_snapshot, quantite_recoltee, unite_recolte,
      mode_recolte, qualite, date_recolte, remarque)
     VALUES ($1,$2,$3,$4,$5,$6,$7,'kg',$8,$9,$10,$11)
     RETURNING id_recolte`,
    [
      idExploitation,
      parcel.id,
      parcel.pcId,
      idOperation,
      parcel.crop,
      parcel.variety,
      quantityKg,
      mode,
      quality,
      dateRecolte,
      remark,
    ],
  );
  const idRecolte = Number(recolte.id_recolte);
  const lot = await firstId(
    `INSERT INTO lot_recolte
     (id_recolte, id_parcelle, id_exploitation, numero_lot,
      culture_snapshot, variete_snapshot, quantite_initiale, quantite_restante,
      unite, qualite, statut, date_recolte, remarque)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$7,'kg',$8,'disponible',$9,$10)
     RETURNING id_lot_recolte`,
    [
      idRecolte,
      parcel.id,
      idExploitation,
      `${parcel.crop.slice(0, 3).toUpperCase()}-${parcel.id}-DEMO`,
      parcel.crop,
      parcel.variety,
      quantityKg,
      quality,
      dateRecolte,
      "Lot demo avec stock restant disponible pour tester les ventes.",
    ],
  );
  return {
    idRecolte,
    idLotRecolte: Number(lot.id_lot_recolte),
  };
}

async function createSale({
  productionId,
  clientId,
  parcel,
  harvest,
  dateVente,
  quantityKg,
  priceKg,
  buyer,
  canal,
}) {
  const amount = Number((quantityKg * priceKg).toFixed(2));
  const sale = await firstId(
    `INSERT INTO vente
     (id_produit, id_client, id_parcelle, id_parcelle_culture, id_recolte,
      id_lot_recolte, culture_snapshot, variete_snapshot,
      produit_vendu_snapshot, date_vente, quantite_vendue, unite_quantite,
      montant_total_recu_mad, prix_unitaire, prix_unitaire_calcule_mad,
      acheteur, canal_vente, remarque)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,'kg',$12,$13,$13,$14,$15,$16)
     RETURNING id_vente`,
    [
      productionId,
      clientId,
      parcel.id,
      parcel.pcId,
      harvest.idRecolte,
      harvest.idLotRecolte,
      parcel.crop,
      parcel.variety,
      parcel.crop,
      dateVente,
      quantityKg,
      amount,
      priceKg,
      buyer,
      canal,
      "Vente issue du compte demo campagne complete.",
    ],
  );

  const lotState = await firstId(
    `SELECT quantite_initiale, quantite_restante
     FROM lot_recolte
     WHERE id_lot_recolte=$1
     FOR UPDATE`,
    [harvest.idLotRecolte],
  );
  const initialQuantity = Number(lotState.quantite_initiale ?? 0);
  const currentRemaining = Number(lotState.quantite_restante ?? 0);
  if (quantityKg > currentRemaining) {
    throw new Error(
      `Vente demo incoherente: ${quantityKg} kg demandes, ${currentRemaining} kg disponibles sur le lot ${harvest.idLotRecolte}.`,
    );
  }
  const nextRemaining = Number((currentRemaining - quantityKg).toFixed(2));
  const nextStatus =
    nextRemaining <= 0
      ? "epuise"
      : nextRemaining < initialQuantity
        ? "partiellement_vendu"
        : "disponible";
  await client.query(
    `UPDATE lot_recolte
     SET quantite_restante=$1, statut=$2
     WHERE id_lot_recolte=$3`,
    [nextRemaining, nextStatus, harvest.idLotRecolte],
  );

  return {
    idVente: Number(sale.id_vente),
    chiffreAffaires: amount,
  };
}

// ---------------------------------------------------------------------------
// Plans culturaux + operations planifiees
// ---------------------------------------------------------------------------
async function createPlan(parcel, culture, variete, j0) {
  const row = await firstId(
    `INSERT INTO plan_cultural
     (id_parcelle, id_parcelle_culture, type_plan, origine_plan,
      date_j0_choisie, date_optimale_suggeree, j0_dans_fenetre_optimale,
      situation_culture, zone_agronomique_estimee, culture, variete, actif)
     VALUES ($1,$2,'itineraire_suggere','genere_par_suggestion',$3,$3,TRUE,
             'a_planifier','zone_interieure',$4,$5,TRUE)
     RETURNING id_plan`,
    [parcel.id, parcel.pcId, j0, culture, variete],
  );
  return Number(row.id_plan);
}

async function addPlannedOperation(planId, op, j0, index) {
  await client.query(
    `INSERT INTO operation_planifiee
     (id_plan, culture, variete, categorie_operation, nom_operation,
      operation_code, type_declenchement, offset_jours_debut, offset_jours_cible,
      offset_jours_fin, date_debut_calculee, date_cible_calculee,
      date_fin_calculee, ordre_affichage, actif_dans_plan)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,TRUE)`,
    [
      planId,
      op.culture,
      op.variete,
      op.category,
      op.name,
      op.code,
      op.trigger || "apres_j0",
      op.startOffset,
      op.targetOffset,
      op.endOffset,
      addDays(j0, op.startOffset),
      addDays(j0, op.targetOffset),
      addDays(j0, op.endOffset),
      index,
    ],
  );
}

// ---------------------------------------------------------------------------
// MAIN
// ---------------------------------------------------------------------------
async function main() {
  await client.connect();
  await client.query("BEGIN");
  try {
    const idExploitant = await upsertUser();

    const expRow = await firstId(
      `INSERT INTO exploitation
       (id_exploitant, nom_exploitation, superficie_exp, longitude, latitude, nombre_parcelle)
       VALUES ($1,'Ferme Campagne 2025-2026 (demo)',9.5,-5.55,33.90,4)
       RETURNING id_exploitation`,
      [idExploitant],
    );
    const idExploitation = Number(expRow.id_exploitation);

    await client.query(
      `INSERT INTO fournisseur (id_exploitant, nom_fournisseur, type_fournisseur, contact, adresse)
       VALUES ($1,'Cooperative Agro Saiss','Intrants','+212535990001','Meknes')`,
      [idExploitant],
    );
    const clientMarche = await firstId(
      `INSERT INTO client (id_exploitant, nom_client, type_client, contact)
       VALUES ($1,'Marche de gros Meknes','Grossiste','+212535990002')
       RETURNING id_client`,
      [idExploitant],
    );
    const clientPlateforme = await firstId(
      `INSERT INTO client (id_exploitant, nom_client, type_client, contact)
       VALUES ($1,'Plateforme export Casa','Exportateur','+212535990003')
       RETURNING id_client`,
      [idExploitant],
    );

    const cultures = {
      oignon: await getOrCreateCulture("Oignon", "Jaune de Valence"),
      potato: await getOrCreateCulture("Pomme de terre", "Spunta"),
      tomate: await getOrCreateCulture("Tomate", "Roma VF"),
      courge: await getOrCreateCulture("Courge", "Courgette verte"),
    };
    const itineraires = {
      oignon: await getOrCreateItineraire("Itin. oignon - campagne demo", 165),
      potato: await getOrCreateItineraire("Itin. PdT - campagne demo", 130),
      tomate: await getOrCreateItineraire("Itin. tomate - campagne demo", 130),
      courge: await getOrCreateItineraire("Itin. courge - campagne demo", 90),
    };

    // Cycles :
    //  - OIGNON     : J0 = 2025-11-01, recolte fin avril 2026  (TERMINE)
    //  - POMME TERRE: J0 = 2025-12-15, recolte mai 2026         (TERMINE)
    //  - TOMATE     : J0 = 2026-01-10, recolte mai 2026         (TERMINE)
    //  - COURGE     : J0 = 2026-03-01, recolte mai 2026         (TERMINE)
    const parcelSeeds = [
      {
        key: "oignon",
        name: "Parcelle Nord - Oignon",
        area: 2.0,
        soil: "limono-argileux",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.oignon,
        itinId: itineraires.oignon,
        previous: "Cereales",
        crop: "Oignon",
        variety: "Jaune de Valence",
        j0: "2025-11-01",
        stage: "termine",
        polygon: polygon([[-5.5623,33.8981],[-5.5582,33.8992],[-5.5569,33.8966],[-5.5607,33.8957],[-5.5623,33.8981]]),
      },
      {
        key: "potato",
        name: "Parcelle Est - Pomme de terre",
        area: 1.8,
        soil: "argileux",
        irrigation: "Aspersion",
        cultureId: cultures.potato,
        itinId: itineraires.potato,
        previous: "Legumineuses",
        crop: "Pomme de terre",
        variety: "Spunta",
        j0: "2025-12-15",
        stage: "termine",
        polygon: polygon([[-5.5551,33.8964],[-5.5518,33.8972],[-5.5506,33.8947],[-5.5539,33.8938],[-5.5551,33.8964]]),
      },
      {
        key: "tomate",
        name: "Parcelle Sud - Tomate",
        area: 1.9,
        soil: "sableux",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.tomate,
        itinId: itineraires.tomate,
        previous: "Jachere",
        crop: "Tomate",
        variety: "Roma VF",
        j0: "2026-01-10",
        stage: "termine",
        polygon: polygon([[-5.5611,33.8932],[-5.5576,33.8940],[-5.5567,33.8914],[-5.5602,33.8908],[-5.5611,33.8932]]),
      },
      {
        key: "courge",
        name: "Parcelle Ouest - Courgette",
        area: 1.8,
        soil: "hamri",
        irrigation: "Goutte-a-goutte",
        cultureId: cultures.courge,
        itinId: itineraires.courge,
        previous: "Pomme de terre",
        crop: "Courge",
        variety: "Courgette verte",
        j0: "2026-03-01",
        stage: "termine",
        polygon: polygon([[-5.5660,33.8942],[-5.5630,33.8951],[-5.5620,33.8929],[-5.5651,33.8920],[-5.5660,33.8942]]),
      },
    ];

    const parcels = {};
    for (const seed of parcelSeeds) {
      const p = await firstId(
        `INSERT INTO parcelle
         (id_exploitation, nom_parcelle, superficie_parcelle, type_sol,
          methode_irrigation, coordonnees_polygone)
         VALUES ($1,$2,$3,$4,$5,$6) RETURNING id_parcelle`,
        [idExploitation, seed.name, seed.area, seed.soil, seed.irrigation, seed.polygon],
      );
      const pc = await firstId(
        `INSERT INTO parcelle_culture
         (id_parcelle, id_culture, id_itineraire, date_debut, date_fin, precedent_cultural)
         VALUES ($1,$2,$3,$4,NULL,$5) RETURNING id_parcelle_culture`,
        [Number(p.id_parcelle), seed.cultureId, seed.itinId, seed.j0, seed.previous],
      );
      parcels[seed.key] = {
        ...seed,
        id: Number(p.id_parcelle),
        pcId: Number(pc.id_parcelle_culture),
      };
    }

    // -----------------------------------------------------------------------
    // STOCKS, MAIN D'OEUVRE, EQUIPEMENTS
    // -----------------------------------------------------------------------
    const stocks = {
      dap: await createStock({
        idExploitation, category: "fertilisant", name: "DAP 18-46", type: "Engrais phosphates",
        quantity: 800, unit: "kg", price: 4.8, threshold: 100, supplier: "Cooperative Agro Saiss",
        conditionnement: "Sacs 50 kg", lot: "DAP-CAMP-26", extra: { composition: "N 18%, P2O5 46%" },
      }),
      npk: await createStock({
        idExploitation, category: "fertilisant", name: "NPK 15-15-15", type: "NPK",
        quantity: 1000, unit: "kg", price: 6.2, threshold: 80, supplier: "Cooperative Agro Saiss",
        conditionnement: "Sacs 50 kg", lot: "NPK-CAMP-26", extra: { composition: "15-15-15" },
      }),
      uree: await createStock({
        idExploitation, category: "fertilisant", name: "Uree 46", type: "Engrais azote",
        quantity: 800, unit: "kg", price: 5.5, threshold: 60, supplier: "Cooperative Agro Saiss",
        conditionnement: "Sacs 50 kg", lot: "UREE-CAMP-26",
      }),
      phyto: await createStock({
        idExploitation, category: "produit_phyto", name: "Ridomil Gold MZ", type: "Fongicide",
        quantity: 40, unit: "kg", price: 145, threshold: 4, supplier: "Phyto Services",
        conditionnement: "Boite 1 kg", lot: "PHY-CAMP-26", extra: { matiere_active: "Mancozebe + metalaxyl-M" },
      }),
      herbicide: await createStock({
        idExploitation, category: "produit_phyto", name: "Glyphosate 360", type: "Herbicide",
        quantity: 30, unit: "L", price: 60, threshold: 5, supplier: "Phyto Services",
        conditionnement: "Bidon 5 L", lot: "HERB-CAMP-26", extra: { matiere_active: "Glyphosate" },
      }),
      semenceOignon: await createStock({
        idExploitation, category: "semence", name: "Semence oignon Jaune de Valence", type: "Semence",
        quantity: 16, unit: "kg", price: 280, threshold: 3, supplier: "Semences Maroc",
        conditionnement: "Boite 1 kg", lot: "SEM-OIG-26", extra: { variete: "Jaune de Valence", culture: "Oignon" },
      }),
      plantsPotato: await createStock({
        idExploitation, category: "semence", name: "Plants pomme de terre Spunta", type: "Tubercule-semence",
        quantity: 4500, unit: "kg", price: 9, threshold: 200, supplier: "Semences Maroc",
        conditionnement: "Sacs 25 kg", lot: "PLANT-POT-26", extra: { variete: "Spunta", culture: "Pomme de terre" },
      }),
      plantsTomate: await createStock({
        idExploitation, category: "semence", name: "Plants tomate Roma VF", type: "Plant",
        quantity: 20000, unit: "plant", price: 0.55, threshold: 500, supplier: "Pepiniere Saiss",
        conditionnement: "Plateaux 200 plants", lot: "PLANT-TOM-26", extra: { variete: "Roma VF", culture: "Tomate" },
      }),
      diesel: await createStock({
        idExploitation, category: "carburant", name: "Diesel / Gasoil", type: "Diesel",
        quantity: 900, unit: "L", price: 12.5, threshold: 50, supplier: "Station Afriquia",
        conditionnement: "Cuve exploitation", lot: "DIESEL-CAMP", extra: { marque: "Afriquia" },
      }),
    };

    async function addWorker(data) {
      const r = await firstId(
        `INSERT INTO main_oeuvre
         (cin, id_exploitation, nom_mo, type_mo, poste, cout, type_main_oeuvre, categorie_main_oeuvre,
          nom, prenom, telephone, fonction, poste_ou_role, date_debut, date_entree,
          salaire_mensuel_mad, cotisations_sociales_mensuelles_mad,
          mode_calcul_cout_horaire, cout_horaire_calcule_mad_h,
          cout_horaire_personnalise_mad_h, cout_horaire_retenu_mad_h,
          declare_cnss, numero_cnss, date_affiliation_cnss, actif)
         VALUES ($1,$2,$3,'permanent',$4,$5,'permanent',$15,$6,$7,$8,$4,$4,$9,$9,
                 $10,$11,'automatique',$5,NULL,$5,$12,$13,$14,TRUE)
         RETURNING *`,
        [
          data.cin, idExploitation, `${data.prenom} ${data.nom}`, data.fonction,
          data.hourly, data.nom, data.prenom, data.phone, data.start,
          data.salary, data.cnssCost, data.cnssDeclared, data.cnssNumber, data.cnssDate,
          data.category,
        ],
      );
      return r;
    }
    await addWorker({
      cin: "CAMP-PERM-000", nom: "El Amrani", prenom: "Amina", fonction: "Responsable de cultures",
      category: "ingenieurs_cadres", phone: "+212661010000", start: "2023-09-01",
      salary: 6500, cnssCost: 1300, hourly: 37.5, cnssDeclared: true,
      cnssNumber: "CNSS-CAMP-000", cnssDate: "2023-10-01",
    });
    await addWorker({
      cin: "CAMP-PERM-001", nom: "Benani", prenom: "Karim", fonction: "Tractoriste",
      category: "ouvriers_qualifies",
      phone: "+212661010001", start: "2024-01-10", salary: 4200, cnssCost: 800,
      hourly: 24.04, cnssDeclared: true, cnssNumber: "CNSS-CAMP-001", cnssDate: "2024-02-01",
    });
    await addWorker({
      cin: "CAMP-PERM-002", nom: "Idrissi", prenom: "Salma", fonction: "Responsable irrigation",
      category: "techniciens",
      phone: "+212661010002", start: "2024-03-01", salary: 3600, cnssCost: 600,
      hourly: 20.19, cnssDeclared: true, cnssNumber: "CNSS-CAMP-002", cnssDate: "2024-04-01",
    });
    await addWorker({
      cin: "CAMP-PERM-003", nom: "Ait Lahcen", prenom: "Youssef", fonction: "Ouvrier polyvalent",
      category: "ouvriers_non_qualifies_saisonniers",
      phone: "+212661010003", start: "2025-01-10", salary: 3200, cnssCost: 0,
      hourly: 17.31, cnssDeclared: false, cnssNumber: null, cnssDate: null,
    });

    const refs = {
      tractor: await materialRef("Tracteur agricole < 80"),
      charrue: await materialRef("Charrue"),
      pulve: await materialRef("Pulv"),
      epandeur: await materialRef("pandeur"),
    };
    const equipments = {
      tractor: await createEquipment(idExploitation, refs.tractor, {
        name: "Tracteur Massey Ferguson 75 ch", brand: "Massey Ferguson",
        model: "MF 375", price: 185000, maintenance: 14000, year: 2023,
        fuelType: "diesel", consumption: 7, power: 75,
      }),
      charrue: await createEquipment(idExploitation, refs.charrue, {
        name: "Charrue 3 corps", brand: "Agrofer", price: 28000,
        maintenance: 1800, year: 2023,
      }),
      pulve: await createEquipment(idExploitation, refs.pulve, {
        name: "Pulverisateur porte 600L", brand: "Berthoud", price: 32000,
        maintenance: 2200, year: 2023,
      }),
    };

    // -----------------------------------------------------------------------
    // PLANS + OPERATIONS PLANIFIEES (4 parcelles)
    // -----------------------------------------------------------------------
    async function buildPlannedOps(parcel, ops) {
      const planId = await createPlan(parcel, parcel.crop, parcel.variety, parcel.j0);
      let i = 0;
      for (const op of ops) {
        await addPlannedOperation(planId, { ...op, culture: parcel.crop, variety: parcel.variety }, parcel.j0, ++i);
      }
      return planId;
    }

    const ops_oignon = [
      { category: "Preparation du sol", name: "Preparation du sol", code: "OIGNON_1",
        trigger: "avant_j0", startOffset: -30, targetOffset: -20, endOffset: -10 },
      { category: "Fertilisation", name: "Fumure de fond", code: "OIGNON_2",
        trigger: "avant_j0", startOffset: -20, targetOffset: -10, endOffset: -5 },
      { category: "Semis & plantation", name: "Repiquage", code: "OIGNON_3",
        trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0 },
      { category: "Irrigation", name: "Irrigation de reprise", code: "OIGNON_4",
        trigger: "a_j0", startOffset: 0, targetOffset: 1, endOffset: 3 },
      { category: "Entretien cultural", name: "Premier desherbage", code: "OIGNON_5",
        trigger: "apres_j0", startOffset: 25, targetOffset: 30, endOffset: 40 },
      { category: "Fertilisation", name: "Couverture azotee 1", code: "OIGNON_6",
        trigger: "apres_j0", startOffset: 30, targetOffset: 40, endOffset: 50 },
      { category: "Protection phytosanitaire", name: "Traitement fongicide", code: "OIGNON_7",
        trigger: "apres_j0", startOffset: 60, targetOffset: 70, endOffset: 80 },
      { category: "Fertilisation", name: "Couverture azotee 2", code: "OIGNON_8",
        trigger: "apres_j0", startOffset: 80, targetOffset: 90, endOffset: 100 },
      { category: "Recolte", name: "Arrachage et recolte", code: "OIGNON_9",
        trigger: "fenetre_etendue", startOffset: 150, targetOffset: 165, endOffset: 175 },
    ];
    const ops_potato = [
      { category: "Preparation du sol", name: "Preparation du sol", code: "POMME_1",
        trigger: "avant_j0", startOffset: -30, targetOffset: -20, endOffset: -10 },
      { category: "Fertilisation", name: "Fumure de fond", code: "POMME_2",
        trigger: "avant_j0", startOffset: -25, targetOffset: -15, endOffset: -7 },
      { category: "Semis & plantation", name: "Plantation tubercules", code: "POMME_3",
        trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0 },
      { category: "Entretien cultural", name: "Premier buttage", code: "POMME_4",
        trigger: "apres_j0", startOffset: 30, targetOffset: 35, endOffset: 45 },
      { category: "Irrigation", name: "Irrigation tuberisation", code: "POMME_5",
        trigger: "apres_j0", startOffset: 55, targetOffset: 60, endOffset: 70 },
      { category: "Fertilisation", name: "Couverture", code: "POMME_6",
        trigger: "apres_j0", startOffset: 50, targetOffset: 60, endOffset: 75 },
      { category: "Protection phytosanitaire", name: "Traitement mildiou", code: "POMME_7",
        trigger: "apres_j0", startOffset: 70, targetOffset: 80, endOffset: 90 },
      { category: "Recolte", name: "Arrachage pomme de terre", code: "POMME_8",
        trigger: "fenetre_etendue", startOffset: 115, targetOffset: 130, endOffset: 140 },
    ];
    const ops_tomate = [
      { category: "Preparation du sol", name: "Preparation du sol", code: "TOMATE_1",
        trigger: "avant_j0", startOffset: -25, targetOffset: -15, endOffset: -7 },
      { category: "Fertilisation", name: "Fumure de fond", code: "TOMATE_2",
        trigger: "avant_j0", startOffset: -20, targetOffset: -10, endOffset: -5 },
      { category: "Semis & plantation", name: "Transplantation au champ", code: "TOMATE_3",
        trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0 },
      { category: "Irrigation", name: "Irrigation de reprise", code: "TOMATE_4",
        trigger: "a_j0", startOffset: 0, targetOffset: 1, endOffset: 3 },
      { category: "Entretien cultural", name: "Tuteurage", code: "TOMATE_5",
        trigger: "apres_j0", startOffset: 20, targetOffset: 30, endOffset: 40 },
      { category: "Fertilisation", name: "Apport de couverture 1", code: "TOMATE_6",
        trigger: "apres_j0", startOffset: 25, targetOffset: 35, endOffset: 45 },
      { category: "Protection phytosanitaire", name: "Traitement fongicide", code: "TOMATE_7",
        trigger: "apres_j0", startOffset: 60, targetOffset: 70, endOffset: 80 },
      { category: "Recolte", name: "Recolte tomate", code: "TOMATE_8",
        trigger: "fenetre_etendue", startOffset: 100, targetOffset: 120, endOffset: 140 },
    ];
    const ops_courge = [
      { category: "Preparation du sol", name: "Preparation du sol", code: "COURGE_1",
        trigger: "avant_j0", startOffset: -20, targetOffset: -10, endOffset: -5 },
      { category: "Semis & plantation", name: "Plantation des plants", code: "COURGE_2",
        trigger: "a_j0", startOffset: 0, targetOffset: 0, endOffset: 0 },
      { category: "Irrigation", name: "Irrigation de reprise", code: "COURGE_3",
        trigger: "a_j0", startOffset: 0, targetOffset: 1, endOffset: 3 },
      { category: "Entretien cultural", name: "Desherbage initial", code: "COURGE_4",
        trigger: "apres_j0", startOffset: 15, targetOffset: 20, endOffset: 28 },
      { category: "Fertilisation", name: "Apport de couverture", code: "COURGE_5",
        trigger: "apres_j0", startOffset: 25, targetOffset: 30, endOffset: 40 },
      { category: "Recolte", name: "Recolte courgette", code: "COURGE_6",
        trigger: "fenetre_etendue", startOffset: 60, targetOffset: 75, endOffset: 90 },
    ];

    await buildPlannedOps(parcels.oignon, ops_oignon);
    await buildPlannedOps(parcels.potato, ops_potato);
    await buildPlannedOps(parcels.tomate, ops_tomate);
    await buildPlannedOps(parcels.courge, ops_courge);

    // -----------------------------------------------------------------------
    // OPERATIONS REALISEES (couvrent le cycle de chaque parcelle)
    // -----------------------------------------------------------------------

    // ==== OIGNON : cycle complet (semis nov 2025 -> recolte avril 2026) ====
    const oignon = parcels.oignon;
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Preparation du sol",
      name: "Labour et preparation", detail: "Labour profond + nivellement",
      startDate: addDays(oignon.j0, -25), duration: 6, area: oignon.area,
      notes: "Sol parfaitement prepare avant repiquage",
      labor: [{ cin: "CAMP-PERM-001", task: "Conducteur", hours: 6 }],
      equipments: [
        { equipment: equipments.tractor, hours: 6, fuelStock: stocks.diesel, fuelQty: 42 },
        { equipment: equipments.charrue, hours: 6 },
      ],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Fertilisation",
      name: "Fumure de fond DAP", detail: "Epandage manuel DAP",
      startDate: addDays(oignon.j0, -10), duration: 4, area: oignon.area,
      notes: "Apport DAP avant repiquage",
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 4 }],
      intrants: [{ stock: stocks.dap, qty: 280 }],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Semis & plantation",
      name: "Repiquage oignon", detail: "Repiquage des bulbilles",
      startDate: oignon.j0, duration: 8, area: oignon.area,
      notes: "Repiquage avec densite 350 000 plants/ha",
      labor: [
        { cin: "CAMP-PERM-002", task: "Suivi technique", hours: 8 },
        { cin: "CAMP-PERM-003", task: "Repiquage", hours: 8 },
      ],
      laborOccasional: [
        { name: "Equipe occasionnelle", task: "Repiquage manuel", hours: 64, people: 8, amount: 1600 },
      ],
      intrants: [{ stock: stocks.semenceOignon, qty: 6 }],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Irrigation",
      name: "Irrigation de reprise", detail: "Mise en eau goutte-a-goutte",
      startDate: addDays(oignon.j0, 1), duration: 3, area: oignon.area,
      notes: "Apport 25 mm",
      labor: [{ cin: "CAMP-PERM-002", task: "Suivi irrigation", hours: 3 }],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Entretien cultural",
      name: "Desherbage manuel", detail: "Premier desherbage",
      startDate: addDays(oignon.j0, 30), duration: 6, area: oignon.area,
      notes: "Reduction adventices",
      labor: [{ cin: "CAMP-PERM-003", task: "Desherbage", hours: 6 }],
      laborOccasional: [
        { name: "Equipe desherbage", task: "Desherbage manuel", hours: 28, people: 4, amount: 700 },
      ],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Fertilisation",
      name: "Couverture azotee", detail: "Apport uree",
      startDate: addDays(oignon.j0, 40), duration: 3, area: oignon.area,
      notes: "Apport azote vegetatif",
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.uree, qty: 180 }],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Protection phytosanitaire",
      name: "Traitement preventif fongicide", detail: "Pulverisation",
      startDate: addDays(oignon.j0, 70), duration: 4, area: oignon.area,
      notes: "Prevention mildiou et alternariose",
      labor: [{ cin: "CAMP-PERM-001", task: "Pulverisation", hours: 4 }],
      intrants: [{ stock: stocks.phyto, qty: 4 }],
      equipments: [
        { equipment: equipments.tractor, hours: 4, fuelStock: stocks.diesel, fuelQty: 18 },
        { equipment: equipments.pulve, hours: 4 },
      ],
    });
    await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Fertilisation",
      name: "Couverture azotee 2", detail: "Second apport uree",
      startDate: addDays(oignon.j0, 90), duration: 3, area: oignon.area,
      notes: "Pendant bulbaison",
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.uree, qty: 120 }],
    });
    const oignonHarvestOp = await createRealOperation({
      idParcelle: oignon.id, idExploitation, category: "Recolte",
      name: "Arrachage et recolte", detail: "Recolte mecanisee et conditionnement",
      startDate: addDays(oignon.j0, 160), endDate: addDays(oignon.j0, 165),
      duration: 6, area: oignon.area,
      notes: "Rendement final 32 t/ha",
      labor: [
        { cin: "CAMP-PERM-001", task: "Conducteur", hours: 30 },
        { cin: "CAMP-PERM-003", task: "Recolte manuelle", hours: 30 },
      ],
      laborOccasional: [
        { name: "Equipe recolte occasionnelle", task: "Arrachage, tri et mise en sacs", hours: 96, people: 8, amount: 2600 },
      ],
      equipments: [
        { equipment: equipments.tractor, hours: 30, fuelStock: stocks.diesel, fuelQty: 90 },
      ],
    });

    // Production + Vente + Analyse pour OIGNON
    // Quantites stockees en kg (rendement 32 t/ha = 32000 kg/ha), prix en DH/kg.
    const oignonRendementHa = 32; // t/ha (affiche)
    const oignonQtyKg = Number((oignon.area * oignonRendementHa * 1000).toFixed(2));
    const oignonSoldKg = Number((oignonQtyKg * 0.65).toFixed(2));
    const oignonPrixKg = 5.2;
    const oignonHarvest = await createHarvestLot({
      idExploitation,
      parcel: oignon,
      idOperation: oignonHarvestOp.idOperation,
      dateRecolte: addDays(oignon.j0, 165),
      quantityKg: oignonQtyKg,
      mode: "Mecanisee + tri manuel",
      quality: "Calibre commercial",
    });
    const oignonProd = await firstId(
      `INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
       VALUES ($1,$2,$3,$4) RETURNING id_produit`,
      [oignon.pcId, oignonQtyKg, 145000, oignonRendementHa],
    );
    const oignonVente = await createSale({
      productionId: Number(oignonProd.id_produit),
      clientId: Number(clientMarche.id_client),
      parcel: oignon,
      harvest: oignonHarvest,
      dateVente: addDays(oignon.j0, 170),
      quantityKg: oignonSoldKg,
      priceKg: oignonPrixKg,
      buyer: "Marche de gros Meknes",
      canal: "marche_gros",
    });
    await client.query(
      `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
       VALUES ($1,$2,$3,$4,$5)`,
      [
        Number(oignonProd.id_produit),
        oignonVente.idVente,
        oignonVente.chiffreAffaires,
        145000,
        Number((oignonVente.chiffreAffaires - 145000).toFixed(2)),
      ],
    );

    // ==== POMME DE TERRE : cycle complet (dec 2025 -> mai 2026) ====
    const potato = parcels.potato;
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Preparation du sol",
      name: "Labour et nivellement", detail: "Labour profond",
      startDate: addDays(potato.j0, -20), duration: 6, area: potato.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Conducteur", hours: 6 }],
      equipments: [
        { equipment: equipments.tractor, hours: 6, fuelStock: stocks.diesel, fuelQty: 42 },
        { equipment: equipments.charrue, hours: 6 },
      ],
    });
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Fertilisation",
      name: "Fumure de fond NPK", detail: "Epandage avant plantation",
      startDate: addDays(potato.j0, -10), duration: 4, area: potato.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 4 }],
      intrants: [{ stock: stocks.npk, qty: 320 }],
    });
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Semis & plantation",
      name: "Plantation tubercules", detail: "Plantation Spunta",
      startDate: potato.j0, duration: 6, area: potato.area,
      labor: [
        { cin: "CAMP-PERM-001", task: "Conducteur", hours: 6 },
        { cin: "CAMP-PERM-003", task: "Plantation", hours: 6 },
      ],
      laborOccasional: [
        { name: "Equipe plantation", task: "Mise en place des tubercules", hours: 36, people: 6, amount: 900 },
      ],
      intrants: [{ stock: stocks.plantsPotato, qty: 1800 }],
      equipments: [{ equipment: equipments.tractor, hours: 6, fuelStock: stocks.diesel, fuelQty: 32 }],
    });
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Entretien cultural",
      name: "Buttage", detail: "Premier buttage",
      startDate: addDays(potato.j0, 35), duration: 5, area: potato.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Conducteur", hours: 5 }],
      equipments: [{ equipment: equipments.tractor, hours: 5, fuelStock: stocks.diesel, fuelQty: 22 }],
    });
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Fertilisation",
      name: "Couverture", detail: "Apport uree en couverture",
      startDate: addDays(potato.j0, 60), duration: 3, area: potato.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.uree, qty: 150 }],
    });
    await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Protection phytosanitaire",
      name: "Traitement mildiou", detail: "Pulverisation Ridomil",
      startDate: addDays(potato.j0, 80), duration: 4, area: potato.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Pulverisation", hours: 4 }],
      intrants: [{ stock: stocks.phyto, qty: 5 }],
      equipments: [
        { equipment: equipments.tractor, hours: 4, fuelStock: stocks.diesel, fuelQty: 18 },
        { equipment: equipments.pulve, hours: 4 },
      ],
    });
    const potatoHarvestOp = await createRealOperation({
      idParcelle: potato.id, idExploitation, category: "Recolte",
      name: "Arrachage pomme de terre", detail: "Recolte mecanisee",
      startDate: addDays(potato.j0, 125), endDate: addDays(potato.j0, 130),
      duration: 6, area: potato.area,
      notes: "Rendement final 28 t/ha",
      labor: [
        { cin: "CAMP-PERM-001", task: "Conducteur", hours: 25 },
        { cin: "CAMP-PERM-003", task: "Tri et conditionnement", hours: 25 },
      ],
      laborOccasional: [
        { name: "Equipe recolte pomme de terre", task: "Ramassage, tri et chargement", hours: 90, people: 9, amount: 2400 },
      ],
      equipments: [{ equipment: equipments.tractor, hours: 25, fuelStock: stocks.diesel, fuelQty: 75 }],
    });

    const potatoRendementHa = 28; // t/ha
    const potatoQtyKg = Number((potato.area * potatoRendementHa * 1000).toFixed(2));
    const potatoSoldKg = Number((potatoQtyKg * 0.55).toFixed(2));
    const potatoPrixKg = 4.8;
    const potatoHarvest = await createHarvestLot({
      idExploitation,
      parcel: potato,
      idOperation: potatoHarvestOp.idOperation,
      dateRecolte: addDays(potato.j0, 130),
      quantityKg: potatoQtyKg,
      mode: "Mecanisee",
      quality: "Primeur calibre regulier",
    });
    const potatoProd = await firstId(
      `INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
       VALUES ($1,$2,$3,$4) RETURNING id_produit`,
      [potato.pcId, potatoQtyKg, 110000, potatoRendementHa],
    );
    const potatoVente = await createSale({
      productionId: Number(potatoProd.id_produit),
      clientId: Number(clientPlateforme.id_client),
      parcel: potato,
      harvest: potatoHarvest,
      dateVente: addDays(potato.j0, 135),
      quantityKg: potatoSoldKg,
      priceKg: potatoPrixKg,
      buyer: "Plateforme export Casa",
      canal: "plateforme_export",
    });
    await client.query(
      `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
       VALUES ($1,$2,$3,$4,$5)`,
      [
        Number(potatoProd.id_produit),
        potatoVente.idVente,
        potatoVente.chiffreAffaires,
        110000,
        Number((potatoVente.chiffreAffaires - 110000).toFixed(2)),
      ],
    );

    // ==== TOMATE : cycle complet (transplantee fev 2026 -> recolte juin 2026) ====
    const tomate = parcels.tomate;
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Preparation du sol",
      name: "Preparation du sol", detail: "Labour et nivellement",
      startDate: addDays(tomate.j0, -18), duration: 5, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Conducteur", hours: 5 }],
      equipments: [
        { equipment: equipments.tractor, hours: 5, fuelStock: stocks.diesel, fuelQty: 35 },
        { equipment: equipments.charrue, hours: 5 },
      ],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Fertilisation",
      name: "Fumure de fond", detail: "DAP + NPK",
      startDate: addDays(tomate.j0, -12), duration: 4, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 4 }],
      intrants: [
        { stock: stocks.dap, qty: 200 },
        { stock: stocks.npk, qty: 150 },
      ],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Semis & plantation",
      name: "Transplantation", detail: "Plants Roma VF",
      startDate: tomate.j0, duration: 7, area: tomate.area,
      labor: [
        { cin: "CAMP-PERM-002", task: "Suivi technique", hours: 7 },
        { cin: "CAMP-PERM-003", task: "Transplantation", hours: 14 },
      ],
      laborOccasional: [
        { name: "Equipe transplantation", task: "Transplantation des plants", hours: 54, people: 6, amount: 1500 },
      ],
      intrants: [{ stock: stocks.plantsTomate, qty: 7500 }],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Irrigation",
      name: "Irrigation de reprise", detail: "Goutte-a-goutte",
      startDate: addDays(tomate.j0, 2), duration: 3, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-002", task: "Suivi irrigation", hours: 3 }],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Entretien cultural",
      name: "Tuteurage", detail: "Mise en place piquets et ficelles",
      startDate: addDays(tomate.j0, 30), duration: 8, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Tuteurage", hours: 16 }],
      laborOccasional: [
        { name: "Equipe tuteurage", task: "Pose des tuteurs et ficelles", hours: 32, people: 4, amount: 900 },
      ],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Fertilisation",
      name: "Couverture 1", detail: "NPK en couverture",
      startDate: addDays(tomate.j0, 35), duration: 3, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.npk, qty: 100 }],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Protection phytosanitaire",
      name: "Traitement fongicide", detail: "Ridomil",
      startDate: addDays(tomate.j0, 70), duration: 4, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Pulverisation", hours: 4 }],
      intrants: [{ stock: stocks.phyto, qty: 3 }],
      equipments: [
        { equipment: equipments.tractor, hours: 4, fuelStock: stocks.diesel, fuelQty: 18 },
        { equipment: equipments.pulve, hours: 4 },
      ],
    });
    await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Fertilisation",
      name: "Couverture grossissement", detail: "NPK fin de cycle",
      startDate: addDays(tomate.j0, 92), duration: 3, area: tomate.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.npk, qty: 120 }],
    });
    const tomateHarvestOp = await createRealOperation({
      idParcelle: tomate.id, idExploitation, category: "Recolte",
      name: "Recolte tomate", detail: "Recolte manuelle en plusieurs passages",
      startDate: addDays(tomate.j0, 110), endDate: addDays(tomate.j0, 118),
      duration: 9, area: tomate.area,
      notes: "Rendement final 54 t/ha",
      labor: [
        { cin: "CAMP-PERM-002", task: "Suivi qualite", hours: 9 },
        { cin: "CAMP-PERM-003", task: "Recolte manuelle", hours: 36 },
      ],
      laborOccasional: [
        { name: "Equipe recolte tomate", task: "Cueillette et tri", hours: 160, people: 10, amount: 4300 },
      ],
      equipments: [{ equipment: equipments.tractor, hours: 12, fuelStock: stocks.diesel, fuelQty: 36 }],
    });

    const tomateRendementHa = 54;
    const tomateQtyKg = Number((tomate.area * tomateRendementHa * 1000).toFixed(2));
    const tomateSoldKg = Number((tomateQtyKg * 0.63).toFixed(2));
    const tomatePrixKg = 3.9;
    const tomateHarvest = await createHarvestLot({
      idExploitation,
      parcel: tomate,
      idOperation: tomateHarvestOp.idOperation,
      dateRecolte: addDays(tomate.j0, 118),
      quantityKg: tomateQtyKg,
      mode: "Manuelle",
      quality: "Extra et premier choix",
    });
    const tomateProd = await firstId(
      `INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
       VALUES ($1,$2,$3,$4) RETURNING id_produit`,
      [tomate.pcId, tomateQtyKg, 125000, tomateRendementHa],
    );
    const tomateVente = await createSale({
      productionId: Number(tomateProd.id_produit),
      clientId: Number(clientMarche.id_client),
      parcel: tomate,
      harvest: tomateHarvest,
      dateVente: addDays(tomate.j0, 120),
      quantityKg: tomateSoldKg,
      priceKg: tomatePrixKg,
      buyer: "Marche de gros Meknes",
      canal: "marche_gros",
    });
    await client.query(
      `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
       VALUES ($1,$2,$3,$4,$5)`,
      [
        Number(tomateProd.id_produit),
        tomateVente.idVente,
        tomateVente.chiffreAffaires,
        125000,
        Number((tomateVente.chiffreAffaires - 125000).toFixed(2)),
      ],
    );

    // ==== COURGETTE : cycle complet (mars 2026 -> mai 2026) ====
    const courge = parcels.courge;
    await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Preparation du sol",
      name: "Preparation du sol", detail: "Labour leger",
      startDate: addDays(courge.j0, -12), duration: 4, area: courge.area,
      labor: [{ cin: "CAMP-PERM-001", task: "Conducteur", hours: 4 }],
      equipments: [
        { equipment: equipments.tractor, hours: 4, fuelStock: stocks.diesel, fuelQty: 28 },
        { equipment: equipments.charrue, hours: 4 },
      ],
    });
    await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Semis & plantation",
      name: "Plantation courgettes", detail: "Plants en lignes",
      startDate: courge.j0, duration: 5, area: courge.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Plantation", hours: 10 }],
      laborOccasional: [
        { name: "Equipe plantation courgette", task: "Plantation manuelle", hours: 24, people: 4, amount: 620 },
      ],
    });
    await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Irrigation",
      name: "Irrigation de reprise", detail: "Goutte-a-goutte",
      startDate: addDays(courge.j0, 2), duration: 3, area: courge.area,
      labor: [{ cin: "CAMP-PERM-002", task: "Suivi irrigation", hours: 3 }],
    });
    await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Entretien cultural",
      name: "Desherbage initial", detail: "Desherbage manuel",
      startDate: addDays(courge.j0, 18), duration: 5, area: courge.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Desherbage", hours: 10 }],
      laborOccasional: [
        { name: "Equipe desherbage courgette", task: "Desherbage manuel", hours: 20, people: 4, amount: 520 },
      ],
    });
    await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Fertilisation",
      name: "Apport de couverture", detail: "Uree",
      startDate: addDays(courge.j0, 28), duration: 3, area: courge.area,
      labor: [{ cin: "CAMP-PERM-003", task: "Epandage", hours: 3 }],
      intrants: [{ stock: stocks.uree, qty: 60 }],
    });
    const courgeHarvestOp = await createRealOperation({
      idParcelle: courge.id, idExploitation, category: "Recolte",
      name: "Recolte courgette", detail: "Recolte manuelle selective",
      startDate: addDays(courge.j0, 65), endDate: addDays(courge.j0, 78),
      duration: 10, area: courge.area,
      notes: "Rendement final 24 t/ha",
      labor: [
        { cin: "CAMP-PERM-002", task: "Suivi qualite", hours: 6 },
        { cin: "CAMP-PERM-003", task: "Recolte manuelle", hours: 28 },
      ],
      laborOccasional: [
        { name: "Equipe recolte courgette", task: "Recolte selective", hours: 80, people: 8, amount: 2100 },
      ],
      equipments: [{ equipment: equipments.tractor, hours: 8, fuelStock: stocks.diesel, fuelQty: 24 }],
    });

    const courgeRendementHa = 24;
    const courgeQtyKg = Number((courge.area * courgeRendementHa * 1000).toFixed(2));
    const courgeSoldKg = Number((courgeQtyKg * 0.56).toFixed(2));
    const courgePrixKg = 4.1;
    const courgeHarvest = await createHarvestLot({
      idExploitation,
      parcel: courge,
      idOperation: courgeHarvestOp.idOperation,
      dateRecolte: addDays(courge.j0, 78),
      quantityKg: courgeQtyKg,
      mode: "Manuelle",
      quality: "Produit frais commercialisable",
    });
    const courgeProd = await firstId(
      `INSERT INTO production (id_parcelle_culture, quantite_produite, cout_production, rendement_hectare)
       VALUES ($1,$2,$3,$4) RETURNING id_produit`,
      [courge.pcId, courgeQtyKg, 76000, courgeRendementHa],
    );
    const courgeVente = await createSale({
      productionId: Number(courgeProd.id_produit),
      clientId: Number(clientMarche.id_client),
      parcel: courge,
      harvest: courgeHarvest,
      dateVente: addDays(courge.j0, 80),
      quantityKg: courgeSoldKg,
      priceKg: courgePrixKg,
      buyer: "Marche de gros Meknes",
      canal: "marche_gros",
    });
    await client.query(
      `INSERT INTO analyse_economique (id_produit, id_vente, chiffre_affaires, charges, marges)
       VALUES ($1,$2,$3,$4,$5)`,
      [
        Number(courgeProd.id_produit),
        courgeVente.idVente,
        courgeVente.chiffreAffaires,
        76000,
        Number((courgeVente.chiffreAffaires - 76000).toFixed(2)),
      ],
    );

    await client.query("COMMIT");
    console.log("");
    console.log("=== Compte campagne demo cree ===");
    console.log(`Email     : ${DEMO.email}`);
    console.log(`Password  : ${DEMO.password}`);
    console.log(`id_exp.   : ${idExploitation}`);
    console.log(`4 parcelles, 4 cycles termines jusqu'a recolte et ventes partielles`);
    console.log("Operations, stocks, main-d'oeuvre, equipements, recoltes, lots sources, ventes et analyses economiques disponibles.");
    console.log("Chaque lot de recolte garde un stock restant pour tester les ventes depuis le stock.");
  } catch (err) {
    await client.query("ROLLBACK");
    console.error("Echec du script:", err);
    process.exitCode = 1;
  } finally {
    await client.end();
  }
}

main();
