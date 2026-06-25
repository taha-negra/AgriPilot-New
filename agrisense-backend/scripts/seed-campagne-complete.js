#!/usr/bin/env node
/**
 * seed-campagne-complete.js
 * -----------------------------------------------------------------------------
 * Cree un compte de demonstration et simule une campagne agricole complete
 * en passant par l'API HTTP du backend, comme le ferait un utilisateur reel.
 *
 * Etapes simulees :
 *   1. POST /exploitants                                            (creation compte)
 *   2. POST /exploitants/login                                      (JWT + ID)
 *   3. POST /exploitations                                          (creation exploitation)
 *   4. POST /parcelles  x 3                                         (3 parcelles GPS)
 *   5. POST /parcelle-cultures x 3                                  (cultures liees)
 *   6. POST /plans/generer  x 3                                     (planification automatique)
 *   7. POST /main-oeuvre  x 2                                       (employes permanents)
 *   8. POST /equipements  x 2                                       (tracteur + outil)
 *   9. POST /stocks/intrants/achat x 3                              (semences, fertilisant, phyto)
 *  10. POST /operations  x 4                                        (preparation, semis, fertilisation, recolte)
 *  11. POST /clients + POST /ventes                                 (commercialisation)
 *  12. GET /dashboard/exploitation/:id                              (verification KPI)
 *
 * Chaque etape est mesuree et affichee. Les erreurs HTTP sont capturees et
 * agglomerees dans un rapport final. Le script est non destructif : si le
 * compte existe deja (meme email), il s'arrete proprement et donne les
 * identifiants.
 *
 * Utilisation :
 *   node scripts/seed-campagne-complete.js
 *
 * Pre-requis : backend lance sur http://localhost:3002.
 */

const http = require("node:http");

const BASE_URL = process.env.AGRISENSE_API_URL || "http://localhost:3002";
const DEMO_EMAIL = "demo.campagne@agrisense.test";
const DEMO_PASSWORD = "Campagne2026!";

// Token JWT recupere a l'etape login - utilise dans tous les appels suivants.
let JWT = null;

// Compteurs / collecteur d'erreurs pour le rapport final.
const issues = [];
const stats = {};

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function nowMs() {
  return Date.now();
}

function logSection(title) {
  console.log("\n" + "=".repeat(72));
  console.log(" " + title);
  console.log("=".repeat(72));
}

function logStep(label, durationMs, ok = true, detail = "") {
  const symbol = ok ? "OK " : "KO ";
  const padded = label.padEnd(54, ".");
  const time = `${String(durationMs).padStart(5)} ms`;
  console.log(`  [${symbol}] ${padded} ${time}${detail ? "  " + detail : ""}`);
}

function record(stepKey, durationMs, ok, detail = "") {
  stats[stepKey] = { duration: durationMs, ok, detail };
}

function reportIssue(step, error, body) {
  issues.push({ step, error, body });
}

/** Appel HTTP minimal avec timeout et capture detaillee des erreurs. */
function apiCall(method, path, body = null) {
  return new Promise((resolve) => {
    const url = new URL(BASE_URL + path);
    const headers = { "Content-Type": "application/json" };
    if (JWT) headers["Authorization"] = "Bearer " + JWT;

    const req = http.request(
      {
        method,
        hostname: url.hostname,
        port: url.port,
        path: url.pathname + url.search,
        headers,
        timeout: 15000,
      },
      (res) => {
        let chunks = "";
        res.on("data", (c) => (chunks += c));
        res.on("end", () => {
          let parsed = null;
          try {
            parsed = chunks ? JSON.parse(chunks) : null;
          } catch (_) {
            parsed = chunks;
          }
          resolve({ status: res.statusCode, body: parsed });
        });
      },
    );
    req.on("error", (err) => {
      resolve({ status: 0, body: { message: err.message, code: err.code } });
    });
    req.on("timeout", () => {
      req.destroy();
      resolve({ status: 0, body: { message: "Timeout 15s" } });
    });
    if (body) req.write(JSON.stringify(body));
    req.end();
  });
}

async function timed(stepKey, label, fn) {
  const start = nowMs();
  try {
    const result = await fn();
    const dur = nowMs() - start;
    record(stepKey, dur, true);
    logStep(label, dur, true);
    return result;
  } catch (err) {
    const dur = nowMs() - start;
    record(stepKey, dur, false, err.message);
    logStep(label, dur, false, err.message);
    reportIssue(label, err.message, err.body);
    return null;
  }
}

function check(res, label) {
  if (res.status < 200 || res.status >= 300) {
    const message =
      (res.body && (res.body.message || res.body.error)) ||
      `HTTP ${res.status}`;
    const detail = Array.isArray(message) ? message.join(", ") : message;
    const err = new Error(`${label}: ${detail}`);
    err.body = res.body;
    throw err;
  }
  return res.body;
}

// ---------------------------------------------------------------------------
// Polygones GPS (autour de Marrakech)
// ---------------------------------------------------------------------------
function polygonAround(lat, lon, sideMeters) {
  // Approx : 1 degre lat ~= 111 km, 1 degre lon ~= 111 km * cos(lat).
  const dLat = sideMeters / 2 / 111000;
  const dLon =
    sideMeters / 2 / (111000 * Math.cos((lat * Math.PI) / 180));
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

// ---------------------------------------------------------------------------
// Sequences
// ---------------------------------------------------------------------------

async function ensureAccount() {
  logSection("1. Compte de demonstration");

  // 1.1 Tentative de creation - si email existe deja on saute.
  const register = await apiCall("POST", "/exploitants", {
    nom: "Demo",
    prenom: "Campagne",
    email: DEMO_EMAIL,
    mot_de_passe: DEMO_PASSWORD,
    telephone: "+212600000000",
  });
  let created = false;
  if (register.status === 201) {
    created = true;
    logStep("POST /exploitants (creation)", 0, true);
  } else if (
    register.status === 409 ||
    (register.body &&
      String(register.body.message || "")
        .toLowerCase()
        .includes("existe"))
  ) {
    logStep("POST /exploitants (existe deja)", 0, true, "compte present");
  } else {
    logStep(
      "POST /exploitants",
      0,
      false,
      `HTTP ${register.status} ${JSON.stringify(register.body).slice(0, 90)}`,
    );
    reportIssue(
      "POST /exploitants",
      `status=${register.status}`,
      register.body,
    );
    return null;
  }

  // 1.2 Login : doit fonctionner dans les deux cas.
  const login = await apiCall("POST", "/exploitants/login", {
    email: DEMO_EMAIL,
    mot_de_passe: DEMO_PASSWORD,
  });
  if (login.status !== 201 && login.status !== 200) {
    logStep("POST /exploitants/login", 0, false, `HTTP ${login.status}`);
    reportIssue("login", `status=${login.status}`, login.body);
    return null;
  }
  JWT = login.body.access_token;
  logStep(
    "POST /exploitants/login",
    0,
    true,
    `id=${login.body.id_exploitant} jwt=${JWT ? JWT.length + "c" : "absent"}`,
  );
  return {
    exploitantId: login.body.id_exploitant,
    created,
  };
}

async function ensureExploitation(exploitantId) {
  logSection("2. Exploitation");

  // Verifie d'abord si une exploitation existe deja.
  const existing = await apiCall(
    "GET",
    `/exploitations/exploitant/${exploitantId}`,
  );
  if (
    existing.status === 200 &&
    Array.isArray(existing.body) &&
    existing.body.length > 0
  ) {
    logStep(
      "Exploitation deja presente",
      0,
      true,
      `id=${existing.body[0].id_exploitation}`,
    );
    return existing.body[0].id_exploitation;
  }

  const start = nowMs();
  const res = await apiCall("POST", "/exploitations", {
    id_exploitant: exploitantId,
    nom_exploitation: "Domaine de la Campagne",
    adresse: "Route de Tahanaout, km 18, Marrakech",
    latitude: 31.624,
    longitude: -7.989,
    superficie_exp: 12,
    type_culture: "maraichage",
  });
  const created = check(res, "POST /exploitations");
  logStep(
    "POST /exploitations",
    nowMs() - start,
    true,
    `id=${created.id_exploitation}`,
  );
  return created.id_exploitation;
}

async function ensureParcels(exploitationId) {
  logSection("3. Parcelles (3 polygones GPS)");

  const existing = await apiCall(
    "GET",
    `/parcelles/exploitation/${exploitationId}`,
  );
  if (
    existing.status === 200 &&
    Array.isArray(existing.body) &&
    existing.body.length >= 3
  ) {
    logStep("Parcelles deja presentes", 0, true, `count=${existing.body.length}`);
    return existing.body.slice(0, 3).map((p) => ({
      id: p.id_parcelle,
      nom: p.nom_parcelle,
      surface: Number(p.superficie_parcelle ?? 1),
    }));
  }

  const specs = [
    {
      nom: "Parcelle Nord - Tomate",
      lat: 31.625,
      lon: -7.989,
      side: 130, // ~1.7 ha
      surface: 1.7,
      type_sol: "limono-argileux",
      methode_irrigation: "goutte-a-goutte",
    },
    {
      nom: "Parcelle Est - Oignon",
      lat: 31.6235,
      lon: -7.988,
      side: 100, // ~1 ha
      surface: 1.0,
      type_sol: "sablonneux",
      methode_irrigation: "aspersion",
    },
    {
      nom: "Parcelle Sud - Pomme de terre",
      lat: 31.6228,
      lon: -7.989,
      side: 110,
      surface: 1.2,
      type_sol: "limoneux",
      methode_irrigation: "goutte-a-goutte",
    },
  ];

  const parcels = [];
  for (const spec of specs) {
    const start = nowMs();
    const res = await apiCall("POST", "/parcelles", {
      id_exploitation: exploitationId,
      nom_parcelle: spec.nom,
      superficie_parcelle: spec.surface,
      type_sol: spec.type_sol,
      methode_irrigation: spec.methode_irrigation,
      coordonnees_polygone: polygonAround(spec.lat, spec.lon, spec.side),
    });
    try {
      const created = check(res, "POST /parcelles");
      const dur = nowMs() - start;
      logStep(`POST /parcelles - ${spec.nom}`, dur, true, `id=${created.id_parcelle}`);
      parcels.push({
        id: created.id_parcelle,
        nom: created.nom_parcelle,
        surface: Number(created.superficie_parcelle ?? spec.surface),
      });
    } catch (err) {
      logStep(`POST /parcelles - ${spec.nom}`, nowMs() - start, false, err.message);
      reportIssue("POST /parcelles", err.message, err.body);
    }
  }
  return parcels;
}

async function listCultures() {
  const res = await apiCall("GET", "/cultures");
  if (res.status !== 200) return [];
  return Array.isArray(res.body) ? res.body : [];
}

async function ensureParcelCultures(parcels) {
  logSection("4. Cultures rattachees aux parcelles");

  const cultures = await listCultures();
  const findCulture = (needle) =>
    cultures.find((c) =>
      String(c.nom_culture || c.nom || "")
        .toLowerCase()
        .includes(needle.toLowerCase()),
    );

  const assignments = [
    { parcel: parcels[0], culture: findCulture("tomate") },
    { parcel: parcels[1], culture: findCulture("oignon") },
    { parcel: parcels[2], culture: findCulture("pomme de terre") },
  ];

  const today = new Date();
  const startStr = `${today.getFullYear()}-${String(today.getMonth() + 1).padStart(2, "0")}-${String(today.getDate()).padStart(2, "0")}`;

  const ids = [];
  for (const { parcel, culture } of assignments) {
    if (!parcel || !culture) {
      logStep(
        `parcelle-cultures - ${parcel?.nom || "?"}`,
        0,
        false,
        "parcelle ou culture introuvable",
      );
      continue;
    }
    // Verifie existant
    const existing = await apiCall(
      "GET",
      `/parcelle-cultures/parcelle/${parcel.id}`,
    );
    if (
      existing.status === 200 &&
      Array.isArray(existing.body) &&
      existing.body.length > 0
    ) {
      logStep(
        `parcelle-cultures - ${parcel.nom}`,
        0,
        true,
        `existant id=${existing.body[0].id_parcelle_culture}`,
      );
      ids.push({ parcelId: parcel.id, parcelleCultureId: existing.body[0].id_parcelle_culture });
      continue;
    }
    const start = nowMs();
    const res = await apiCall("POST", "/parcelle-cultures", {
      id_parcelle: parcel.id,
      id_culture: culture.id_culture,
      date_debut: startStr,
    });
    try {
      const created = check(res, "POST /parcelle-cultures");
      logStep(
        `parcelle-cultures - ${parcel.nom}`,
        nowMs() - start,
        true,
        `id=${created.id_parcelle_culture}`,
      );
      ids.push({ parcelId: parcel.id, parcelleCultureId: created.id_parcelle_culture });
    } catch (err) {
      logStep(`parcelle-cultures - ${parcel.nom}`, nowMs() - start, false, err.message);
      reportIssue("POST /parcelle-cultures", err.message, err.body);
    }
  }
  return ids;
}

async function ensurePlans(exploitationId, parcelCultures) {
  logSection("5. Planification (generer pour chaque parcelle)");

  const plans = [];
  const j0 = new Date();
  const j0Str = `${j0.getFullYear()}-${String(j0.getMonth() + 1).padStart(2, "0")}-${String(j0.getDate()).padStart(2, "0")}`;
  for (const pc of parcelCultures) {
    const start = nowMs();
    const res = await apiCall("POST", "/plans/generer", {
      id_parcelle: pc.parcelId,
      date_j0_choisie: j0Str,
      situation_culture: "deja_mise_en_place",
    });
    if (res.status >= 200 && res.status < 300) {
      logStep(
        `POST /plans/generer pc=${pc.parcelleCultureId}`,
        nowMs() - start,
        true,
        `plan=${res.body?.id_plan || "?"}`,
      );
      plans.push({ ...pc, planId: res.body?.id_plan });
    } else {
      logStep(
        `POST /plans/generer pc=${pc.parcelleCultureId}`,
        nowMs() - start,
        false,
        `HTTP ${res.status}`,
      );
      reportIssue("POST /plans/generer", `status=${res.status}`, res.body);
    }
  }
  // Lecture des operations a faire
  const start = nowMs();
  const todoRes = await apiCall(
    "GET",
    `/plans/exploitation/${exploitationId}/operations-a-faire`,
  );
  if (todoRes.status === 200) {
    const list = Array.isArray(todoRes.body) ? todoRes.body : [];
    logStep(
      "GET /plans/exploitation/.../operations-a-faire",
      nowMs() - start,
      true,
      `count=${list.length}`,
    );
  } else {
    logStep(
      "GET /plans/exploitation/.../operations-a-faire",
      nowMs() - start,
      false,
      `HTTP ${todoRes.status}`,
    );
  }
  return plans;
}

async function ensureMainOeuvre(exploitationId) {
  logSection("6. Main d'oeuvre (employes permanents)");

  const existing = await apiCall(
    "GET",
    `/main-oeuvre/exploitation/${exploitationId}`,
  );
  if (
    existing.status === 200 &&
    Array.isArray(existing.body) &&
    existing.body.length >= 2
  ) {
    logStep("Main d'oeuvre deja presente", 0, true, `count=${existing.body.length}`);
    return existing.body;
  }
  const employes = [
    {
      cin: "AA111111",
      nom: "El Amrani",
      prenom: "Hassan",
      poste: "Tractoriste",
      role: "ouvrier",
      salaire_journalier: 80,
      mode_calcul_cout_horaire: "direct",
      cout_horaire_direct: 12,
      cout_horaire_retenu_mad_h: 12,
      declare_cnss: false,
      id_exploitation: exploitationId,
    },
    {
      cin: "BB222222",
      nom: "Bennani",
      prenom: "Fatima",
      poste: "Ouvriere de champ",
      role: "ouvriere",
      salaire_journalier: 80,
      mode_calcul_cout_horaire: "direct",
      cout_horaire_direct: 11,
      cout_horaire_retenu_mad_h: 11,
      declare_cnss: false,
      id_exploitation: exploitationId,
    },
  ];
  const list = [];
  for (const emp of employes) {
    const start = nowMs();
    const res = await apiCall("POST", "/main-oeuvre", emp);
    if (res.status >= 200 && res.status < 300) {
      logStep(`POST /main-oeuvre ${emp.cin}`, nowMs() - start, true, emp.nom);
      list.push(res.body);
    } else {
      logStep(
        `POST /main-oeuvre ${emp.cin}`,
        nowMs() - start,
        false,
        `HTTP ${res.status}: ${JSON.stringify(res.body).slice(0, 60)}`,
      );
      reportIssue(`POST /main-oeuvre ${emp.cin}`, `status=${res.status}`, res.body);
    }
  }
  return list;
}

async function ensureEquipements(exploitationId) {
  logSection("7. Equipements (tracteur + outil trainé)");

  const existing = await apiCall(
    "GET",
    `/equipements/exploitation/${exploitationId}`,
  );
  if (
    existing.status === 200 &&
    Array.isArray(existing.body) &&
    existing.body.length >= 2
  ) {
    logStep("Equipements deja presents", 0, true, `count=${existing.body.length}`);
    return existing.body;
  }
  // Recupere une reference dans le referentiel
  const refsRes = await apiCall("GET", "/equipements/referentiel");
  if (refsRes.status !== 200 || !Array.isArray(refsRes.body)) {
    logStep("GET referentiel materiel", 0, false, `HTTP ${refsRes.status}`);
    return [];
  }
  const findRef = (needle) =>
    refsRes.body.find((r) =>
      String(r.nom || "")
        .toLowerCase()
        .includes(needle.toLowerCase()),
    );
  const tractor = findRef("tracteur");
  const tool = findRef("charrue") || findRef("herse") || findRef("semoir");

  const specs = [];
  if (tractor) {
    specs.push({
      id_exploitation: exploitationId,
      id_materiel_reference: tractor.id_materiel_reference,
      nom_interne: "Tracteur principal",
      marque: "John Deere",
      modele: "5050E",
      annee_achat: 2024,
      prix_achat: 220000,
      duree_vie_ans: tractor.duree_vie_defaut_ans || 12,
      heures_annuelles: tractor.heures_annuelles_suggerees || 800,
      taux_valeur_residuelle: tractor.taux_valeur_residuelle_defaut || 0.33,
    });
  }
  if (tool) {
    specs.push({
      id_exploitation: exploitationId,
      id_materiel_reference: tool.id_materiel_reference,
      nom_interne: tool.nom,
      marque: "Lemken",
      modele: "Series Std",
      annee_achat: 2024,
      prix_achat: 35000,
      duree_vie_ans: tool.duree_vie_defaut_ans || 15,
      heures_annuelles: tool.heures_annuelles_suggerees || 200,
      taux_valeur_residuelle: tool.taux_valeur_residuelle_defaut || 0.33,
    });
  }
  const list = [];
  for (const spec of specs) {
    const start = nowMs();
    const res = await apiCall("POST", "/equipements", spec);
    if (res.status >= 200 && res.status < 300) {
      logStep(`POST /equipements ${spec.nom_interne}`, nowMs() - start, true);
      list.push(res.body);
    } else {
      logStep(
        `POST /equipements ${spec.nom_interne}`,
        nowMs() - start,
        false,
        `HTTP ${res.status}: ${JSON.stringify(res.body).slice(0, 80)}`,
      );
      reportIssue(
        `POST /equipements ${spec.nom_interne}`,
        `status=${res.status}`,
        res.body,
      );
    }
  }
  return list;
}

async function ensureStockAchats(exploitationId) {
  logSection("8. Achats d'intrants (semences + fertilisant + phyto)");

  // Recupere reference fertilisant
  const fertsRes = await apiCall("GET", "/stocks/fertilisants/references");
  const fertRef =
    fertsRes.status === 200 && Array.isArray(fertsRes.body)
      ? fertsRes.body[0]
      : null;

  const today = new Date().toISOString().slice(0, 10);
  const achats = [
    {
      endpoint: "/stocks/achats/semence-plant",
      body: {
        id_exploitation: exploitationId,
        categorie: "semence",
        nom_intrant: "Semence Tomate F1",
        variete: "F1",
        culture_associee: "Tomate",
        type_materiel_vegetal: "Graines",
        date_achat: today,
        fournisseur: "AgriMaroc",
        quantite: 250,
        unite: "g",
        prix_unitaire: 12,
        prix_total_paye: 250 * 12,
      },
    },
    {
      endpoint: "/stocks/achats/fertilisant",
      body: {
        id_exploitation: exploitationId,
        categorie: "fertilisant",
        id_fertilisant_reference: fertRef?.id_fertilisant_reference,
        nom_intrant: "NPK 14-7-21",
        marque: "AgriMaroc",
        composition: "14-7-21",
        date_achat: today,
        fournisseur: "AgriMaroc",
        quantite: 500,
        unite: "kg",
        prix_unitaire: 5.5,
        prix_total_paye: 500 * 5.5,
      },
    },
    {
      endpoint: "/stocks/achats/produit-phyto",
      body: {
        id_exploitation: exploitationId,
        categorie: "produit_phyto",
        nom_intrant: "Cuivrol",
        type_detail: "fongicide",
        matiere_active: "Cuivre",
        forme_produit: "Liquide",
        date_achat: today,
        fournisseur: "AgriMaroc",
        quantite: 5,
        unite: "L",
        prix_unitaire: 95,
        prix_total_paye: 5 * 95,
      },
    },
  ];

  const created = [];
  for (const a of achats) {
    const start = nowMs();
    const res = await apiCall("POST", a.endpoint, a.body);
    if (res.status >= 200 && res.status < 300) {
      logStep(`POST ${a.endpoint}`, nowMs() - start, true);
      created.push(res.body);
    } else {
      logStep(
        `POST ${a.endpoint}`,
        nowMs() - start,
        false,
        `HTTP ${res.status}: ${JSON.stringify(res.body).slice(0, 80)}`,
      );
      reportIssue(`POST ${a.endpoint}`, `status=${res.status}`, res.body);
    }
  }
  return created;
}

async function ensureRealizedOperations(parcels) {
  logSection("9. Operations realisees (4 par parcelle principale)");

  if (!parcels || parcels.length === 0) return [];
  const parcel = parcels[0];
  const today = new Date();
  const isoOf = (offsetDays) => {
    const d = new Date(today);
    d.setDate(today.getDate() + offsetDays);
    return d.toISOString().slice(0, 10);
  };

  const recipes = [
    {
      label: "Preparation du sol",
      payload: {
        id_parcelle: parcel.id,
        categorie_operation: "Preparation du sol",
        type_detaille: "Labour",
        type_operation: "Preparation du sol - Labour",
        date_operation: isoOf(-30),
        duree_heures: 4,
        duree_operation: 4,
        multi_jours: false,
        nombre_jours: null,
        surface_concernee: parcel.surface,
        remarques: "Labour profond",
        details_techniques: { profondeur_cm: 25 },
        main_oeuvre_lignes: [],
        equipements_lignes: [],
        intrants: [],
        origine_operation: "realisation",
      },
    },
    {
      label: "Semis & plantation",
      payload: {
        id_parcelle: parcel.id,
        categorie_operation: "Semis & plantation",
        type_detaille: "Semis direct",
        type_operation: "Semis & plantation - Semis direct",
        date_operation: isoOf(-25),
        duree_heures: 5,
        duree_operation: 5,
        multi_jours: false,
        nombre_jours: null,
        surface_concernee: parcel.surface,
        remarques: "Semis tomate F1",
        details_techniques: { mode_implantation: "Semis direct" },
        main_oeuvre_lignes: [],
        equipements_lignes: [],
        intrants: [],
        origine_operation: "realisation",
      },
    },
    {
      label: "Fertilisation",
      payload: {
        id_parcelle: parcel.id,
        categorie_operation: "Fertilisation",
        type_detaille: "Fertilisation racinaire",
        type_operation: "Fertilisation - Fertilisation racinaire",
        date_operation: isoOf(-10),
        duree_heures: 3,
        duree_operation: 3,
        multi_jours: false,
        nombre_jours: null,
        surface_concernee: parcel.surface,
        remarques: "Apport NPK",
        details_techniques: { mode_application: "Fertilisation racinaire" },
        main_oeuvre_lignes: [],
        equipements_lignes: [],
        intrants: [],
        origine_operation: "realisation",
      },
    },
    {
      label: "Recolte",
      payload: {
        id_parcelle: parcel.id,
        categorie_operation: "Recolte",
        type_detaille: "Recolte manuelle",
        type_operation: "Recolte - Recolte manuelle",
        date_operation: isoOf(-1),
        duree_heures: 8,
        duree_operation: 8,
        multi_jours: false,
        nombre_jours: null,
        surface_concernee: parcel.surface,
        remarques: "Premiere recolte",
        details_techniques: {
          quantite_recoltee: 2500,
          unite_recolte: "kg",
          mode_recolte: "Recolte manuelle",
        },
        main_oeuvre_lignes: [],
        equipements_lignes: [],
        intrants: [],
        origine_operation: "realisation",
      },
    },
  ];

  const results = [];
  for (const r of recipes) {
    const start = nowMs();
    const res = await apiCall("POST", "/operations", r.payload);
    if (res.status >= 200 && res.status < 300) {
      logStep(`POST /operations - ${r.label}`, nowMs() - start, true, `id=${res.body?.id_operation || "?"}`);
      results.push(res.body);
    } else {
      logStep(
        `POST /operations - ${r.label}`,
        nowMs() - start,
        false,
        `HTTP ${res.status}: ${JSON.stringify(res.body).slice(0, 100)}`,
      );
      reportIssue(
        `POST /operations - ${r.label}`,
        `status=${res.status}`,
        res.body,
      );
    }
  }
  return results;
}

async function ensureProductionAndSale(exploitantId, exploitationId, parcelCultures) {
  logSection("10. Production (recolte) + vente");

  if (parcelCultures.length === 0) return null;
  const pc = parcelCultures[0];

  // 10.1 Production
  const start = nowMs();
  const prodRes = await apiCall("POST", "/productions", {
    id_parcelle_culture: pc.parcelleCultureId,
    quantite_produite: 2500,
  });
  let production = null;
  if (prodRes.status >= 200 && prodRes.status < 300) {
    production = prodRes.body;
    logStep(
      "POST /productions",
      nowMs() - start,
      true,
      `produit=${production.id_produit}`,
    );
  } else {
    logStep(
      "POST /productions",
      nowMs() - start,
      false,
      `HTTP ${prodRes.status}: ${JSON.stringify(prodRes.body).slice(0, 80)}`,
    );
    reportIssue("POST /productions", `status=${prodRes.status}`, prodRes.body);
  }

  // 10.2 Client
  const clientStart = nowMs();
  const clientRes = await apiCall("POST", "/clients", {
    id_exploitant: exploitantId,
    nom_client: "Marche de gros Marrakech",
    telephone: "+212522110011",
    adresse: "Marche central, Marrakech",
  });
  let client = null;
  if (clientRes.status >= 200 && clientRes.status < 300) {
    client = clientRes.body;
    logStep(
      "POST /clients",
      nowMs() - clientStart,
      true,
      `id=${client.id_client}`,
    );
  } else {
    logStep(
      "POST /clients",
      nowMs() - clientStart,
      false,
      `HTTP ${clientRes.status}`,
    );
    reportIssue("POST /clients", `status=${clientRes.status}`, clientRes.body);
  }

  // 10.3 Lot de recolte source pour la vente
  const lotsStart = nowMs();
  const lotsRes = await apiCall("GET", `/lots-recolte/exploitation/${exploitationId}`);
  let lot = null;
  if (lotsRes.status >= 200 && lotsRes.status < 300) {
    const lots = Array.isArray(lotsRes.body) ? lotsRes.body : [];
    lot = lots.find((item) => Number(item.quantite_restante ?? 0) >= 2000) ?? lots[0] ?? null;
    logStep(
      "GET /lots-recolte/exploitation/:id",
      nowMs() - lotsStart,
      Boolean(lot),
      lot ? `lot=${lot.id_lot_recolte}` : "aucun lot disponible",
    );
  } else {
    logStep(
      "GET /lots-recolte/exploitation/:id",
      nowMs() - lotsStart,
      false,
      `HTTP ${lotsRes.status}`,
    );
    reportIssue("GET /lots-recolte/exploitation/:id", `status=${lotsRes.status}`, lotsRes.body);
  }

  // 10.4 Vente
  if (production && client) {
    if (!lot) {
      reportIssue(
        "POST /ventes",
        "Aucun lot de recolte disponible: une vente doit sortir du stock de recolte.",
      );
      return { production, client };
    }
    const quantity = Math.min(2000, Number(lot.quantite_restante ?? 0));
    const price = 8.5;
    const venteStart = nowMs();
    const venteRes = await apiCall("POST", "/ventes", {
      id_lot_recolte: lot.id_lot_recolte,
      quantite_vendue: quantity,
      montant_total_recu_mad: Number((quantity * price).toFixed(2)),
      date_vente: new Date().toISOString().slice(0, 10),
      acheteur: client.nom_client,
      canal_vente: "marche_gros",
      remarque: "Vente de test issue d'un lot de recolte en stock.",
    });
    if (venteRes.status >= 200 && venteRes.status < 300) {
      logStep(
        "POST /ventes",
        nowMs() - venteStart,
        true,
        `id=${venteRes.body?.vente?.id_vente || venteRes.body?.id_vente || "?"}`,
      );
    } else {
      logStep(
        "POST /ventes",
        nowMs() - venteStart,
        false,
        `HTTP ${venteRes.status}: ${JSON.stringify(venteRes.body).slice(0, 80)}`,
      );
      reportIssue("POST /ventes", `status=${venteRes.status}`, venteRes.body);
    }
  }
  return { production, client };
}

async function checkDashboards(exploitationId, parcels) {
  logSection("11. Tableaux de bord et meteo");

  const endpoints = [
    `/dashboard/exploitation/${exploitationId}`,
    `/dashboard/exploitation/${exploitationId}/comparaison-parcelles`,
    `/dashboard/stocks/exploitation/${exploitationId}`,
    `/meteo/exploitation/${exploitationId}/latest`,
    `/meteo/exploitation/${exploitationId}/previsions`,
    parcels[0] ? `/dashboard/parcelle/${parcels[0].id}/couts-detail` : null,
  ].filter(Boolean);

  for (const ep of endpoints) {
    const start = nowMs();
    const res = await apiCall("GET", ep);
    const ok = res.status >= 200 && res.status < 300;
    logStep(
      `GET ${ep}`,
      nowMs() - start,
      ok || res.status === 404,
      ok ? "" : `HTTP ${res.status}`,
    );
    if (!ok && res.status !== 404) {
      reportIssue(`GET ${ep}`, `status=${res.status}`, res.body);
    }
  }
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------

async function main() {
  console.log("AgriSense - Seed de campagne complete");
  console.log(`URL backend : ${BASE_URL}`);
  console.log(`Compte cible : ${DEMO_EMAIL} / ${DEMO_PASSWORD}`);

  const tStart = nowMs();
  const account = await ensureAccount();
  if (!account) return finalize(tStart);

  const exploitationId = await ensureExploitation(account.exploitantId);
  if (!exploitationId) return finalize(tStart);

  const parcels = await ensureParcels(exploitationId);
  if (parcels.length === 0) {
    console.error("Pas de parcelle creee, abandon.");
    return finalize(tStart);
  }

  const parcelCultures = await ensureParcelCultures(parcels);
  await ensurePlans(exploitationId, parcelCultures);
  await ensureMainOeuvre(exploitationId);
  await ensureEquipements(exploitationId);
  await ensureStockAchats(exploitationId);
  await ensureRealizedOperations(parcels);
  await ensureProductionAndSale(account.exploitantId, exploitationId, parcelCultures);
  await checkDashboards(exploitationId, parcels);

  finalize(tStart, { exploitantId: account.exploitantId, exploitationId, parcels });
}

function finalize(tStart, ctx = null) {
  logSection("Synthese");
  const totalMs = nowMs() - tStart;
  console.log(`Duree totale     : ${totalMs} ms`);
  console.log(`Etapes mesurees  : ${Object.keys(stats).length}`);
  console.log(`Anomalies        : ${issues.length}`);
  if (issues.length > 0) {
    console.log("\nDetail des anomalies :");
    for (const issue of issues) {
      console.log(`  - ${issue.step}`);
      console.log(`      ${issue.error}`);
      if (issue.body) {
        const txt =
          typeof issue.body === "string"
            ? issue.body
            : JSON.stringify(issue.body);
        console.log(`      body=${txt.slice(0, 180)}`);
      }
    }
  }
  if (ctx) {
    console.log("\nCompte demo pret a etre teste :");
    console.log(`  Email         : ${DEMO_EMAIL}`);
    console.log(`  Mot de passe  : ${DEMO_PASSWORD}`);
    console.log(`  id_exploitant : ${ctx.exploitantId}`);
    console.log(`  id_exploitation : ${ctx.exploitationId}`);
    console.log(`  Parcelles     : ${ctx.parcels.length}`);
  }
  process.exit(issues.length > 0 ? 1 : 0);
}

main().catch((err) => {
  console.error("Erreur fatale :", err);
  process.exit(2);
});
