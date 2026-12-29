/**
 * Ferme de démonstration : ses données, et leur saisie par l'API, comme le
 * ferait un utilisateur. Les coûts, les stocks, les lots, les marges et le
 * planning sont donc calculés par l'application.
 *
 * Les dates sont calées sur le jour d'exécution. Toutes les personnes, ventes
 * et quantités sont fictives. Voir les scripts create-*-demo-account.js.
 */

const path = require("node:path");

require("dotenv").config({
  path: path.join(__dirname, "..", "..", ".env"),
  quiet: true,
});

const API = process.env.AGRISENSE_API_URL || "http://localhost:3002";
const SIMULATION = process.argv.includes("--simulation");
const REFAIRE = process.argv.includes("--refaire");

// ---------------------------------------------------------------------------
// Outils
// ---------------------------------------------------------------------------

const maintenant = new Date();

/** Date AAAA-MM-JJ, decalee d'un nombre de jours par rapport a aujourd'hui. */
function jour(decalage) {
  const date = new Date(
    Date.UTC(
      maintenant.getFullYear(),
      maintenant.getMonth(),
      maintenant.getDate() + decalage,
    ),
  );
  return date.toISOString().slice(0, 10);
}

const arrondi = (valeur, decimales = 2) => Number(valeur.toFixed(decimales));

/** Surface en hectares d'un polygone [longitude, latitude], comme l'application. */
function surfaceHa(points) {
  const radians = (degres) => (degres * Math.PI) / 180;
  const total = points.reduce((somme, [x1, y1], i) => {
    const [x2, y2] = points[(i + 1) % points.length];
    return (
      somme +
      radians(x2 - x1) * (2 + Math.sin(radians(y1)) + Math.sin(radians(y2)))
    );
  }, 0);
  return Math.abs((total * 6378137 ** 2) / 2) / 10000;
}

let jeton = null;
let compte = null;

async function api(methode, chemin, corps) {
  const reponse = await fetch(API + chemin, {
    method: methode,
    headers: {
      "Content-Type": "application/json",
      ...(jeton ? { Authorization: `Bearer ${jeton}` } : {}),
    },
    body: corps === undefined ? undefined : JSON.stringify(corps),
    signal: AbortSignal.timeout(60000),
  });
  const texte = await reponse.text();
  let donnees = texte;
  try {
    donnees = texte ? JSON.parse(texte) : null;
  } catch {
    // Reponse non JSON : le texte brut suffit pour le message d'erreur.
  }
  if (!reponse.ok) {
    const message = donnees?.message ?? texte;
    throw new Error(
      `${methode} ${chemin} -> ${reponse.status} : ${[].concat(message).join(", ")}`,
    );
  }
  return donnees;
}

// ---------------------------------------------------------------------------
// Donnees de la ferme
// ---------------------------------------------------------------------------

const FERME = {
  longitude: -5.3637,
  latitude: 33.8061,
};

const EMPLOYES = [
  {
    cin: "01",
    nom: "Benali",
    prenom: "Youssef",
    fonction: "Tractoriste",
    categorie_main_oeuvre: "ouvriers_qualifies",
    salaire_mensuel_mad: 3900,
    cotisations_sociales_mensuelles_mad: 700,
    remarque: "Travaux du sol, traitements et transport de récolte.",
  },
  {
    cin: "02",
    nom: "El Idrissi",
    prenom: "Khadija",
    fonction: "Responsable irrigation",
    categorie_main_oeuvre: "techniciens",
    salaire_mensuel_mad: 4200,
    cotisations_sociales_mensuelles_mad: 750,
    remarque: "Pilotage du goutte-à-goutte et suivi des cultures.",
  },
];

// cle : [reference catalogue, nom affiche, prix, entretien annuel, annees d'age, ch]
const MATERIEL = {
  tracteur: ["Tracteur 2 roues motrices", "Tracteur 90 ch", 298000, 9500, 3, 90],
  charrue: ["Charrue portée 4-8 corps", "Charrue 4 corps", 34000, 1200, 4],
  epandeur: ["Épandeur engrais centrifuge", "Épandeur d'engrais 600 L", 18500, 600, 3],
  pulverisateur: ["Pulvérisateur traîné grande largeur", "Pulvérisateur traîné 1 000 L", 27500, 900, 2],
  planteuse: ["Planteuse pommes de terre", "Planteuse 2 rangs", 42000, 1100, 2],
  pompe: ["Autre matériel agricole", "Pompe solaire du forage", 39000, 2400, 3],
  remorque: ["Remorque agricole", "Remorque 4 tonnes", 36000, 700, 4],
};
const ARRACHEUSE_LOUEE = "Arracheuse pommes de terre";

// cle : { achat, prix total paye }. Les achats precedent toujours l'utilisation.
const STOCKS = {
  gasoil: [
    { quantite: 1050, prix: 11970, le: -270, seuil: 200 },
    { quantite: 400, prix: 4680, le: -66, seuil: 200 },
  ],
  npk: [{ quantite: 1500, prix: 9300, le: -256, seuil: 100 }],
  dap: [{ quantite: 900, prix: 6570, le: -170, seuil: 30 }],
  ammonitrate: [{ quantite: 1300, prix: 7150, le: -215, seuil: 150 }],
  potasse: [{ quantite: 1600, prix: 16000, le: -212, seuil: 100 }],
  cuivre: [{ quantite: 22, prix: 2860, le: -200, seuil: 5 }],
  soufre: [{ quantite: 15, prix: 570, le: -130, seuil: 3 }],
  plantsTomate: [{ quantite: 48000, prix: 21600, le: -238 }],
  graineCourgette: [{ quantite: 4, prix: 4800, le: -172 }],
  spunta: [{ quantite: 3400, prix: 28560, le: -138 }],
  desiree: [{ quantite: 2500, prix: 22250, le: -61 }],
  plantsOignon: [{ quantite: 330000, prix: 14850, le: -60 }],
  graineOignon: [{ quantite: 6, prix: 5700, le: -12, seuil: 1 }],
  caisses: [{ quantite: 900, prix: 25200, le: -150, seuil: 50 }],
};

const ARTICLES = {
  gasoil: {
    categorie: "carburant",
    nom_intrant: "Gasoil",
    type_carburant: "Gasoil",
    unite: "L",
    fournisseur: "Station-service agricole",
  },
  npk: { categorie: "fertilisant", reference: "NPK 15-15-15", unite: "kg" },
  dap: { categorie: "fertilisant", reference: "Phosphate Diammonique (DAP) 18-46-0", unite: "kg" },
  ammonitrate: { categorie: "fertilisant", reference: "Ammonitrate 33,5%", unite: "kg" },
  potasse: { categorie: "fertilisant", reference: "Sulfate de potassium (SOP) 50%", unite: "kg" },
  cuivre: {
    categorie: "produit_phyto",
    nom_intrant: "Hydroxyde de cuivre 50 %",
    type_detail: "Fongicide",
    matiere_active: "Hydroxyde de cuivre",
    forme_produit: "Poudre",
    unite: "kg",
  },
  soufre: {
    categorie: "produit_phyto",
    nom_intrant: "Soufre mouillable 80 %",
    type_detail: "Fongicide",
    matiere_active: "Soufre",
    forme_produit: "Poudre",
    unite: "kg",
  },
  plantsTomate: {
    categorie: "semence",
    nom_intrant: "Plants de tomate Roma VF",
    variete: "Roma VF",
    culture_associee: "Tomate",
    type_materiel_vegetal: "Plant",
    unite: "plant",
  },
  graineCourgette: {
    categorie: "semence",
    nom_intrant: "Semence de courgette verte",
    variete: "Verte maraîchère",
    culture_associee: "Courgette",
    type_materiel_vegetal: "Graine",
    unite: "kg",
  },
  spunta: {
    categorie: "semence",
    nom_intrant: "Tubercules Spunta certifiés",
    variete: "Spunta",
    culture_associee: "Pomme de terre",
    type_materiel_vegetal: "Tubercule-semence",
    unite: "kg",
  },
  desiree: {
    categorie: "semence",
    nom_intrant: "Tubercules Désirée certifiés",
    variete: "Désirée",
    culture_associee: "Pomme de terre",
    type_materiel_vegetal: "Tubercule-semence",
    unite: "kg",
  },
  plantsOignon: {
    categorie: "semence",
    nom_intrant: "Plants d'oignon Rouge des Doukkala",
    variete: "Rouge des Doukkala",
    culture_associee: "Oignon",
    type_materiel_vegetal: "Plant",
    unite: "plant",
  },
  graineOignon: {
    categorie: "semence",
    nom_intrant: "Semence d'oignon Jaune de Valence",
    variete: "Jaune de Valence",
    culture_associee: "Oignon",
    type_materiel_vegetal: "Graine",
    unite: "kg",
  },
  caisses: {
    categorie: "autre",
    nom_intrant: "Caisses plastiques 25 kg",
    sous_type: "Emballage",
    unite: "unité",
    fournisseur: "Emballages du Saïss",
  },
};

const CONSOMMATION_L_H = { tracteur: 8 };
const JOURNEE_MAD = 110;

/**
 * Une operation realisee.
 * n : ordre dans l'itineraire (code) ou operation ajoutee par l'agriculteur
 * j : jours apres la mise en place ; h : duree ; perm : [personnes, heures]
 * mo : [ouvriers occasionnels, jours] ; eq : heures par materiel
 * intrants : quantites PAR HECTARE, sauf "total" ; recolte : tonnes
 */
const CYCLES = [
  {
    parcelle: "Parcelle du Grand Chemin",
    polygone: [
      [-5.36541, 33.80805],
      [-5.36434, 33.80795],
      [-5.36382, 33.80655],
      [-5.36512, 33.80648],
    ],
    type_sol: "Limono-argileux",
    methode_irrigation: "Goutte-à-goutte",
    culture: ["Tomate", "Roma VF"],
    j0: -235,
    fin: -112,
    ops: [
      { n: "TOMATO_SOIL_PREPARATION", j: -26, h: 10, perm: [1, 10], eq: { tracteur: 10, charrue: 10 }, note: "Labour à 30 cm puis affinage du lit de plantation." },
      { n: "TOMATO_BASE_FERTILIZATION", j: -15, h: 4, perm: [1, 4], eq: { tracteur: 4, epandeur: 4 }, intrants: { npk: 500 }, note: "Engrais de fond enfoui avant la pose des gaines." },
      { n: "TOMATO_TRANSPLANTING", j: 0, h: 16, jours: 2, perm: [2, 32], mo: [15, 2], intrants: { plantsTomate: 25000 }, note: "Plantation en lignes simples, plants vigoureux et homogènes." },
      { n: "TOMATO_ESTABLISHMENT_IRRIGATION", j: 0, h: 9, perm: [1, 9], eq: { pompe: 9 }, note: "Irrigation de reprise immédiatement après plantation." },
      { n: "TOMATO_ESTABLISHMENT_MONITORING", j: 7, h: 2, perm: [1, 2], note: "Reprise estimée à 96 %." },
      { n: "TOMATO_MISSING_PLANTS_REPLACEMENT", j: 9, h: 5, perm: [1, 5], mo: [4, 1], intrants: { plantsTomate: 900 }, note: "Remplacement des plants manquants." },
      { n: "TOMATO_HOEING", j: 21, h: 8, perm: [1, 8], mo: [10, 2], note: "Binage manuel et nettoyage des rangs." },
      { n: "TOMATO_TOP_DRESSING_1", j: 26, h: 4, perm: [1, 4], eq: { tracteur: 3, epandeur: 3 }, intrants: { ammonitrate: 130 }, note: "Premier apport azoté de couverture." },
      { n: "TOMATO_FIRST_FLOWER_CLUSTER_MONITORING", j: 40, h: 2, perm: [1, 2], note: "Premier bouquet visible sur 80 % des plants." },
      { n: "TOMATO_TOP_DRESSING_2", j: 43, h: 4, perm: [1, 4], eq: { tracteur: 3, epandeur: 3 }, intrants: { ammonitrate: 90, potasse: 110 }, note: "Apport azote + potasse à la floraison." },
      { libre: "Traitement phytosanitaire", type: "Traitement préventif contre le mildiou", j: 48, h: 3, perm: [1, 3], eq: { tracteur: 3, pulverisateur: 3 }, intrants: { cuivre: 2.5 }, note: "Intervention tôt le matin, vent faible." },
      { libre: "Irrigation", type: "Irrigation goutte-à-goutte", j: 52, h: 12, perm: [1, 6], eq: { pompe: 12 }, note: "Forte demande en eau, températures élevées." },
      { n: "TOMATO_FLOWERING_FRUIT_SET_MONITORING", j: 56, h: 2, perm: [1, 2], note: "Bonne nouaison, pas de coulure observée." },
      { n: "TOMATO_TOP_DRESSING_3", j: 65, h: 4, perm: [1, 4], eq: { tracteur: 3, epandeur: 3 }, intrants: { potasse: 130 }, note: "Potasse pour le calibre et la coloration." },
      { libre: "Irrigation", type: "Irrigation goutte-à-goutte", j: 72, h: 12, perm: [1, 6], eq: { pompe: 12 }, note: "Irrigation de grossissement des fruits." },
      { n: "TOMATO_FRUIT_SANITARY_MONITORING", j: 76, h: 2, perm: [1, 2], note: "État sanitaire satisfaisant avant récolte." },
      { n: "TOMATO_HARVEST", j: 90, h: 24, jours: 3, perm: [2, 40], mo: [28, 3], eq: { tracteur: 10, remorque: 10 }, intrants: { caisses: { total: 250 } }, recolte: 44, note: "Première récolte, calibre homogène." },
      { libre: "Récolte", type: "Deuxième récolte", j: 104, h: 24, jours: 3, perm: [2, 36], mo: [24, 3], eq: { tracteur: 9, remorque: 9 }, recolte: 36, note: "Deuxième passage." },
      { libre: "Récolte", type: "Troisième récolte", j: 119, h: 16, jours: 2, perm: [2, 24], mo: [20, 2], eq: { tracteur: 6, remorque: 6 }, recolte: 23, note: "Dernier passage de la saison." },
    ],
    // [recolte, jours apres la recolte, tonnes, MAD/kg, acheteur, canal, transport]
    ventes: [
      [0, 1, 44, 2.1, "Grossiste – marché de gros", "marche_gros", 4200],
      [1, 1, 24, 2.35, "Unité de transformation", "intermediaire", 2300],
      [1, 3, 12, 2.6, "Coopérative locale", "cooperative", 900],
      [2, 1, 23, 2.9, "Grossiste – marché de gros", "marche_gros", 2400],
    ],
    cloture: "Bonne campagne : trois récoltes et des prix en hausse en fin de saison.",
  },
  {
    parcelle: "Parcelle du Hangar",
    polygone: [
      [-5.36629, 33.80676],
      [-5.36538, 33.80694],
      [-5.36522, 33.80591],
      [-5.36616, 33.8059],
    ],
    type_sol: "Hamri",
    methode_irrigation: "Goutte-à-goutte",
    culture: ["Courgette", "Verte maraichere"],
    sous_type_courge: "courgette",
    j0: -168,
    fin: -75,
    ops: [
      { n: "SQUASH_SOIL_PREPARATION", j: -20, h: 5, perm: [1, 5], eq: { tracteur: 5, charrue: 5 }, note: "Labour et préparation du lit de semis." },
      { n: "SQUASH_POCKET_PREPARATION", j: -5, h: 8, perm: [1, 8], mo: [5, 1], note: "Poquets tous les 80 cm." },
      { n: "SQUASH_BASE_FERTILIZATION", j: -5, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { npk: 420 }, note: "Engrais de fond localisé sur la ligne." },
      { n: "SQUASH_DIRECT_SOWING", j: 0, h: 8, perm: [1, 8], mo: [6, 1], intrants: { graineCourgette: 4 }, note: "Deux graines par poquet." },
      { n: "SQUASH_ESTABLISHMENT_IRRIGATION", j: 0, h: 5, perm: [1, 5], eq: { pompe: 5 }, note: "Irrigation légère après semis." },
      { n: "SQUASH_EMERGENCE_MONITORING", j: 9, h: 2, perm: [1, 2], note: "Levée régulière, 92 % des poquets." },
      { n: "SQUASH_THINNING", j: 15, h: 6, perm: [1, 6], mo: [4, 1], note: "Un plant conservé par poquet." },
      { n: "SQUASH_HOEING_HILLING", j: 26, h: 8, perm: [1, 8], mo: [7, 1], note: "Binage et léger buttage." },
      { n: "SQUASH_TOP_DRESSING", j: 35, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { ammonitrate: 160 }, note: "Apport azoté avant floraison." },
      { libre: "Traitement phytosanitaire", type: "Traitement préventif contre l'oïdium", j: 42, h: 2, perm: [1, 2], eq: { tracteur: 2, pulverisateur: 2 }, intrants: { soufre: 6 }, note: "Application en fin de journée." },
      { libre: "Irrigation", type: "Irrigation goutte-à-goutte", j: 46, h: 8, perm: [1, 4], eq: { pompe: 8 }, note: "Irrigation d'entretien." },
      { n: "SQUASH_FLOWERING_FRUIT_SET_MONITORING", j: 50, h: 2, perm: [1, 2], note: "Floraison abondante, premiers fruits noués." },
      { n: "ZUCCHINI_HARVEST", j: 60, h: 24, jours: 3, perm: [2, 30], mo: [12, 3], eq: { tracteur: 4, remorque: 4 }, intrants: { caisses: { total: 220 } }, recolte: 9.6, note: "Fruits de 16 à 20 cm, belle présentation." },
      { libre: "Récolte", type: "Deuxième récolte", j: 74, h: 24, jours: 3, perm: [2, 26], mo: [10, 3], eq: { tracteur: 4, remorque: 4 }, recolte: 8.2, note: "Production soutenue." },
      { libre: "Récolte", type: "Troisième récolte", j: 90, h: 16, jours: 2, perm: [2, 18], mo: [8, 2], eq: { tracteur: 3, remorque: 3 }, recolte: 4.9, note: "Fin de production." },
    ],
    ventes: [
      [0, 1, 9.6, 3.6, "Grossiste – marché de gros", "marche_gros", 1100],
      [1, 1, 8.2, 4.1, "Coopérative locale", "cooperative", 700],
      [2, 1, 4.9, 4.8, "Primeurs et restaurants", "vente_directe", 600],
    ],
    cloture: "Objectif de rendement atteint, à renouveler l'an prochain.",
  },
  {
    parcelle: "Parcelle des Amandiers",
    polygone: [
      [-5.3651, 33.80645],
      [-5.36381, 33.80654],
      [-5.36329, 33.80545],
      [-5.36499, 33.80568],
    ],
    type_sol: "Limono-argileux",
    methode_irrigation: "Aspersion",
    culture: ["Pomme de terre", "Spunta"],
    j0: -135,
    ops: [
      { n: "POTATO_SOIL_PREPARATION", j: -31, h: 9, perm: [1, 9], eq: { tracteur: 9, charrue: 9 }, note: "Labour profond et reprise croisée." },
      { n: "POTATO_BASE_FERTILIZATION", j: -29, h: 4, perm: [1, 4], eq: { tracteur: 3, epandeur: 3 }, intrants: { dap: 280, potasse: 200 }, note: "Fumure de fond phosphate + potasse." },
      { n: "POTATO_PLANTING", j: 0, h: 9, perm: [2, 18], mo: [6, 1], eq: { tracteur: 8, planteuse: 8 }, intrants: { spunta: 2300 }, note: "Plantation mécanisée, 75 cm entre rangs." },
      { n: "POTATO_EMERGENCE_MONITORING", j: 16, h: 2, perm: [1, 2], note: "Levée homogène sur toute la parcelle." },
      { n: "POTATO_INITIAL_WEEDING", j: 26, h: 8, perm: [1, 8], mo: [9, 1], note: "Désherbage manuel sur le rang." },
      { n: "POTATO_FIRST_HILLING", j: 35, h: 5, perm: [1, 5], eq: { tracteur: 5 }, note: "Premier buttage mécanique." },
      { n: "POTATO_FIRST_TOP_DRESSING", j: 35, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { ammonitrate: 180, potasse: 90 }, note: "Couverture azote + potasse." },
      { n: "POTATO_MID_GROWTH_IRRIGATION", j: 41, h: 9, perm: [1, 5], eq: { pompe: 9 }, note: "Irrigation d'appoint par aspersion." },
      { libre: "Traitement phytosanitaire", type: "Traitement préventif contre le mildiou", j: 45, h: 3, perm: [1, 3], eq: { tracteur: 3, pulverisateur: 3 }, intrants: { cuivre: 2.5 }, note: "Risque lié à l'humidité nocturne." },
      { n: "POTATO_SECOND_HILLING", j: 50, h: 5, perm: [1, 5], eq: { tracteur: 5 }, note: "Deuxième buttage avant fermeture des rangs." },
      { n: "POTATO_TUBERIZATION_IRRIGATION", j: 57, h: 10, perm: [1, 5], eq: { pompe: 10 }, note: "Sol maintenu frais à la tubérisation." },
      { n: "POTATO_SANITARY_WATER_MONITORING", j: 61, h: 2, perm: [1, 2], note: "Aucun foyer de mildiou détecté." },
      { n: "POTATO_BULKING_IRRIGATION", j: 77, h: 10, perm: [1, 5], eq: { pompe: 10 }, note: "Irrigation de grossissement." },
      { n: "POTATO_POTASSIUM_TOP_DRESSING", j: 78, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { potasse: 110 }, note: "Potasse pour le calibre et la conservation." },
      { n: "POTATO_STOP_IRRIGATION", j: 100, h: 1, perm: [1, 1], note: "Arrêt de l'eau pour durcir la peau." },
      { n: "POTATO_HARVEST", j: 115, h: 24, jours: 3, perm: [2, 44], mo: [20, 3], eq: { tracteur: 9, remorque: 9 }, loue: [ARRACHEUSE_LOUEE, 950, 10], intrants: { caisses: { total: 330 } }, recolte: 45, note: "Rendement supérieur à l'objectif de 30 t/ha." },
    ],
    ventes: [
      [0, 3, 18, 3.9, "Grossiste – marché de gros", "marche_gros", 2600],
      [0, 11, 14, 4.2, "Coopérative locale", "cooperative", 1500],
      [0, 17, 6, 4.7, "Primeurs et restaurants", "vente_directe", 800],
    ],
  },
  {
    parcelle: "Parcelle du Puits",
    polygone: [
      [-5.36399, 33.8071],
      [-5.36281, 33.80701],
      [-5.36237, 33.80625],
      [-5.36355, 33.80621],
    ],
    type_sol: "Hamri",
    methode_irrigation: "Goutte-à-goutte",
    culture: ["Oignon", "Rouge des doukkala"],
    j0: -58,
    ops: [
      { n: "ONION_SOIL_PREPARATION", j: -25, h: 7, perm: [1, 7], eq: { tracteur: 7, charrue: 7 }, note: "Sol bien ameubli, planches de 1,20 m." },
      { n: "ONION_BASE_FERTILIZATION", j: -14, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { dap: 250, potasse: 150 }, note: "Fumure de fond avant repiquage." },
      { n: "ONION_TRANSPLANTING", j: 0, h: 24, jours: 3, perm: [2, 36], mo: [18, 3], intrants: { plantsOignon: 310000 }, note: "Repiquage manuel de plants calibrés." },
      { n: "ONION_ESTABLISHMENT_IRRIGATION", j: 1, h: 7, perm: [1, 5], eq: { pompe: 7 }, note: "Irrigation de reprise." },
      { n: "ONION_ESTABLISHMENT_MONITORING", j: 8, h: 2, perm: [1, 2], note: "Très bonne reprise des plants." },
      { n: "ONION_FIRST_WEEDING", j: 29, h: 16, jours: 2, perm: [1, 12], mo: [9, 2], note: "Désherbage et binage des interlignes." },
      { n: "ONION_TOP_DRESSING_1", j: 35, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { ammonitrate: 140 }, note: "Premier apport de couverture." },
      { n: "ONION_SANITARY_WATER_MONITORING", j: 46, h: 2, perm: [1, 2], note: "Feuillage sain, humidité du sol correcte." },
      { libre: "Traitement phytosanitaire", type: "Traitement préventif contre le mildiou", j: 50, h: 2, perm: [1, 2], eq: { tracteur: 2, pulverisateur: 2 }, intrants: { cuivre: 2.5 }, note: "Traitement réalisé avant l'épisode pluvieux." },
    ],
  },
  {
    parcelle: "Parcelle de la Source",
    polygone: [
      [-5.36355, 33.8062],
      [-5.36236, 33.80624],
      [-5.36195, 33.80549],
      [-5.36324, 33.8054],
    ],
    type_sol: "Limono-argileux",
    methode_irrigation: "Goutte-à-goutte",
    culture: ["Pomme de terre", "Désirée"],
    j0: -57,
    ops: [
      { n: "POTATO_SOIL_PREPARATION", j: -30, h: 7, perm: [1, 7], eq: { tracteur: 7, charrue: 7 }, note: "Labour après une culture de céréales." },
      { n: "POTATO_BASE_FERTILIZATION", j: -28, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { dap: 220, potasse: 180 }, note: "Fumure de fond selon analyse de sol." },
      { n: "POTATO_PLANTING", j: 0, h: 7, perm: [2, 14], mo: [5, 1], eq: { tracteur: 6, planteuse: 6 }, intrants: { desiree: 2300 }, note: "Plantation primeur dans la fenêtre conseillée." },
      { n: "POTATO_EMERGENCE_MONITORING", j: 17, h: 2, perm: [1, 2], note: "Levée à 94 %." },
      { n: "POTATO_INITIAL_WEEDING", j: 27, h: 8, perm: [1, 8], mo: [7, 1], note: "Binage entre les rangs." },
      { n: "POTATO_FIRST_HILLING", j: 36, h: 4, perm: [1, 4], eq: { tracteur: 4 }, note: "Buttage à 20 cm." },
      { n: "POTATO_FIRST_TOP_DRESSING", j: 36, h: 3, perm: [1, 3], eq: { tracteur: 2, epandeur: 2 }, intrants: { ammonitrate: 180, potasse: 80 }, note: "Couverture azote + potasse." },
      { n: "POTATO_MID_GROWTH_IRRIGATION", j: 41, h: 7, perm: [1, 4], eq: { pompe: 7 }, note: "Apport modéré, pluies attendues." },
      { n: "POTATO_SECOND_HILLING", j: 49, h: 4, perm: [1, 4], eq: { tracteur: 4 }, note: "Deuxième buttage réalisé sur sol ressuyé." },
      { libre: "Traitement phytosanitaire", type: "Traitement préventif contre le mildiou", j: 53, h: 2, perm: [1, 2], eq: { tracteur: 2, pulverisateur: 2 }, intrants: { cuivre: 2.5 }, note: "Fenêtre météo favorable, vent inférieur à 15 km/h." },
    ],
  },
  {
    parcelle: "Parcelle de la Rivière",
    polygone: [
      [-5.36254, 33.80389],
      [-5.36104, 33.80402],
      [-5.36052, 33.80302],
      [-5.3623, 33.8033],
    ],
    type_sol: "Limono-argileux",
    methode_irrigation: "Goutte-à-goutte",
    culture: ["Oignon", "Jaune de Valence"],
    j0: 26,
    debut: -5,
    ops: [],
  },
];

for (const cycle of CYCLES) {
  cycle.surface = arrondi(surfaceHa(cycle.polygone));
}

/**
 * Un travail refait sur une parcelle [echelle] fois plus grande : plus
 * d'ouvriers et plus d'heures. Une visite de surveillance ne change pas.
 */
function aLEchelle(op, echelle) {
  if (!op.mo && !op.eq) return op;
  const fois = (valeur) => Math.max(1, Math.round(valeur * echelle));
  const h = op.jours ? op.h : fois(op.h);
  const heures = (valeur, personnes = 1) =>
    Math.min(fois(valeur), h * personnes);
  const { caisses, ...intrants } = op.intrants ?? {};
  if (caisses) intrants.caisses = { total: fois(caisses.total) };
  return {
    ...op,
    h,
    jours: op.jours ?? (h > 10 ? 2 : undefined),
    perm: op.perm && [op.perm[0], heures(op.perm[1], op.perm[0])],
    mo: op.mo && [fois(op.mo[0]), op.mo[1]],
    eq:
      op.eq &&
      Object.fromEntries(
        Object.entries(op.eq).map(([cle, valeur]) => [cle, heures(valeur)]),
      ),
    loue: op.loue && [op.loue[0], op.loue[1], heures(op.loue[2])],
    intrants: op.intrants && intrants,
  };
}

/** Les travaux de [modele], une saison plus tôt et sur une autre parcelle. */
function saisonPassee(modele, parcelle, { recoltes, ...changements }) {
  const reste = [...recoltes];
  const { surface, polygone, type_sol, methode_irrigation } = parcelle;
  return {
    ...modele,
    parcelle: parcelle.parcelle,
    surface,
    polygone,
    type_sol,
    methode_irrigation,
    ops: modele.ops.map((op) => ({
      ...aLEchelle(op, surface / modele.surface),
      ...(op.recolte && { recolte: reste.shift() }),
      note: undefined,
    })),
    ...changements,
  };
}

const [GRAND_CHEMIN, HANGAR, AMANDIERS] = CYCLES;

/**
 * Campagnes de l'année d'avant, clôturées : l'historique a deux années.
 * Rotation : ni tomate avant pomme de terre, ni l'inverse (même famille).
 */
const SAISONS_PASSEES = [
  saisonPassee(HANGAR, GRAND_CHEMIN, {
    j0: -533,
    fin: -440,
    recoltes: [16.5, 14, 8.5],
    ventes: [
      [0, 1, 16.5, 3.3, "Grossiste – marché de gros", "marche_gros", 1900],
      [1, 1, 14, 3.6, "Coopérative locale", "cooperative", 1300],
      [2, 1, 8.5, 4.2, "Primeurs et restaurants", "vente_directe", 1000],
    ],
    cloture: "Rendement correct, prix en hausse à l'automne.",
  }),
  saisonPassee(AMANDIERS, HANGAR, {
    j0: -500,
    fin: -366,
    recoltes: [23.8],
    ventes: [
      [0, 3, 12, 3.3, "Grossiste – marché de gros", "marche_gros", 1700],
      [0, 11, 8, 3.5, "Coopérative locale", "cooperative", 900],
      [0, 17, 3.8, 3.9, "Primeurs et restaurants", "vente_directe", 500],
    ],
    cloture: "Rendement un peu faible, prix bas en décembre.",
  }),
];
const STOCKS_PASSES = {
  gasoil: { quantite: 600, prix: 6720, le: -560, seuil: 200 },
  npk: { quantite: 780, prix: 4680, le: -560, seuil: 100 },
  graineCourgette: { quantite: 7.5, prix: 8850, le: -545 },
  soufre: { quantite: 11, prix: 400, le: -520, seuil: 3 },
  dap: { quantite: 260, prix: 1820, le: -540, seuil: 30 },
  ammonitrate: { quantite: 455, prix: 2410, le: -540, seuil: 150 },
  potasse: { quantite: 370, prix: 3550, le: -540, seuil: 100 },
  cuivre: { quantite: 2.5, prix: 320, le: -480, seuil: 5 },
  spunta: { quantite: 2150, prix: 17200, le: -505 },
  caisses: { quantite: 660, prix: 17800, le: -490, seuil: 50 },
};

// ---------------------------------------------------------------------------
// Simulation : aucune ecriture, verifie stocks, dates et resultats attendus
// ---------------------------------------------------------------------------

/** Quantites d'intrants d'une operation, carburant du materiel compris. */
function consommations(op, surface) {
  const lignes = Object.entries(op.intrants ?? {}).map(([cle, dose]) => ({
    cle,
    quantite:
      typeof dose === "object"
        ? dose.total
        : arrondi(dose * surface, dose * surface > 1000 ? 0 : 1),
  }));
  const gasoil = Object.entries(op.eq ?? {}).reduce(
    (total, [cle, heures]) => total + heures * (CONSOMMATION_L_H[cle] ?? 0),
    0,
  );
  return { lignes, gasoil };
}

function simuler() {
  const anomalies = [];
  const mouvements = [];
  for (const [cle, achats] of Object.entries(compte.stocks)) {
    for (const achat of achats) {
      mouvements.push({ cle, le: achat.le, delta: achat.quantite });
    }
  }
  for (const cycle of compte.cycles) {
    const recoltes = [];
    for (const op of cycle.ops) {
      const le = cycle.j0 + op.j;
      if (le + (op.jours ?? 1) - 1 > 0) {
        anomalies.push(`${cycle.parcelle} : ${op.n ?? op.type} est dans le futur`);
      }
      const { lignes, gasoil } = consommations(op, cycle.surface);
      for (const { cle, quantite } of lignes) {
        mouvements.push({ cle, le, delta: -quantite });
      }
      if (gasoil) mouvements.push({ cle: "gasoil", le, delta: -gasoil });
      if (op.recolte) recoltes.push({ le, reste: op.recolte });
    }
    let recettes = 0;
    for (const [index, apres, tonnes, prix] of cycle.ventes ?? []) {
      recoltes[index].reste = arrondi(recoltes[index].reste - tonnes, 3);
      recettes += tonnes * 1000 * prix;
      if (recoltes[index].reste < 0) {
        anomalies.push(`${cycle.parcelle} : vente superieure a la recolte`);
      }
      if (recoltes[index].le + apres > 0) {
        anomalies.push(`${cycle.parcelle} : vente dans le futur`);
      }
    }
    const tonnes = cycle.ops.reduce((s, op) => s + (op.recolte ?? 0), 0);
    console.log(
      `${cycle.parcelle.padEnd(26)} ${String(cycle.surface).padStart(5)} ha  ${cycle.culture.join(" ").padEnd(28)} mise en place ${jour(cycle.j0)}  ${cycle.ops.length} operations  ${tonnes ? `${arrondi(tonnes / cycle.surface, 1)} t/ha, recettes ${Math.round(recettes)} MAD` : ""}`,
    );
  }
  // A date egale, l'achat passe avant l'utilisation.
  mouvements.sort((a, b) => a.le - b.le || b.delta - a.delta);
  const soldes = {};
  for (const { cle, le, delta } of mouvements) {
    soldes[cle] = arrondi((soldes[cle] ?? 0) + delta, 3);
    if (soldes[cle] < 0) {
      anomalies.push(`stock ${cle} negatif le ${jour(le)} : ${soldes[cle]}`);
    }
  }
  console.log("\nStocks restants :");
  for (const [cle, solde] of Object.entries(soldes)) {
    const seuil = compte.stocks[cle].at(-1).seuil;
    const alerte = solde <= 0 ? "  RUPTURE" : seuil && solde <= seuil ? "  STOCK FAIBLE" : "";
    console.log(`  ${cle.padEnd(16)} ${solde}${alerte}`);
  }
  return anomalies;
}

// ---------------------------------------------------------------------------
// Suppression du compte vitrine (et de lui seul)
// ---------------------------------------------------------------------------

async function supprimerCompte() {
  const { Client } = require("pg");
  const oui = (valeur) => /^(true|1|yes|on)$/i.test(valeur ?? "");
  const connexion = process.env.DATABASE_URL?.trim()
    ? { connectionString: process.env.DATABASE_URL.trim() }
    : {
        host: process.env.DB_HOST,
        port: Number(process.env.DB_PORT || 5432),
        user: process.env.DB_USERNAME,
        password: process.env.DB_PASSWORD,
        database: process.env.DB_DATABASE,
      };
  const client = new Client({
    ...connexion,
    ssl: oui(process.env.DB_SSL)
      ? { rejectUnauthorized: oui(process.env.DB_SSL_REJECT_UNAUTHORIZED) }
      : undefined,
  });
  await client.connect();
  try {
    await client.query("BEGIN");
    const comptes = await client.query(
      "SELECT id_exploitant FROM exploitant WHERE email = $1",
      [compte.email],
    );
    if (comptes.rowCount === 0) {
      await client.query("ROLLBACK");
      return false;
    }
    const id = [comptes.rows[0].id_exploitant];
    const fermes =
      "SELECT id_exploitation FROM exploitation WHERE id_exploitant = $1";
    // Ces lignes n'ont pas de suppression en cascade : sans cela elles
    // resteraient orphelines dans la base.
    await client.query(
      `DELETE FROM analyse_economique WHERE id_produit IN (
         SELECT pr.id_produit FROM production pr
         JOIN parcelle_culture pc USING (id_parcelle_culture)
         JOIN parcelle p USING (id_parcelle)
         WHERE p.id_exploitation IN (${fermes}))`,
      id,
    );
    await client.query(
      `DELETE FROM mouvement_stock_intrant WHERE id_exploitation IN (${fermes})`,
      id,
    );
    for (const table of [
      "semence",
      "fertilisant",
      "produit_phytosanitaire",
      "carburant_stock",
      "autre_article_stock",
    ]) {
      await client.query(
        `DELETE FROM ${table} WHERE id_stock IN (
           SELECT id_stock FROM stock WHERE id_exploitation IN (${fermes}))`,
        id,
      );
    }
    await client.query("DELETE FROM exploitant WHERE id_exploitant = $1", id);
    await client.query("COMMIT");
    return true;
  } catch (erreur) {
    await client.query("ROLLBACK");
    throw erreur;
  } finally {
    await client.end();
  }
}

/** Attend la fin de toutes les saisies avant de signaler la premiere erreur. */
async function attendreTout(promesses) {
  const resultats = await Promise.allSettled(promesses);
  const echec = resultats.find((resultat) => resultat.status === "rejected");
  if (echec) throw echec.reason;
}

// ---------------------------------------------------------------------------
// Creation par l'API
// ---------------------------------------------------------------------------

/** Identifiant d'une ligne de catalogue, retrouvee par son nom exact. */
function chercher(catalogue, champNom, champId, nom) {
  const ligne = catalogue.find((item) => item[champNom] === nom);
  if (!ligne) throw new Error(`Absent du catalogue : ${nom}`);
  return Number(ligne[champId]);
}

async function creerFerme(idExploitant) {
  const [engrais, machines] = await Promise.all([
    api("GET", "/stocks/fertilisants/references"),
    api("GET", "/equipements/referentiel"),
  ]);
  const idMachine = (nom) =>
    chercher(machines, "nom", "id_materiel_reference", nom);
  const surface = CYCLES.reduce((total, cycle) => total + cycle.surface, 0);
  const ferme = await api("POST", "/exploitations", {
    id_exploitant: idExploitant,
    ...FERME,
    superficie_exp: arrondi(surface + 0.6, 1),
    nombre_parcelle: CYCLES.length,
    nom_exploitation: compte.ferme,
  });
  const idExploitation = Number(ferme.id_exploitation);

  // Employes et machines sont independants : saisie simultanee. Les achats se
  // suivent : le serveur traite ceux d'une meme ferme un par un.
  const saisieEmployes = EMPLOYES.map((employe) =>
    api("POST", "/main-oeuvre", {
      id_exploitation: idExploitation,
      type_main_oeuvre: "permanent",
      mode_calcul_cout_horaire: "automatique",
      declare_cnss: true,
      date_debut: jour(-700),
      ...employe,
      cin: `${compte.prefixeCin}-${employe.cin}`,
    }),
  );

  const materiel = {};
  const saisieMateriel = Object.entries(MATERIEL).map(async ([cle, donnees]) => {
    const [reference, nom, prix, entretien, age, puissance] = donnees;
    const cree = await api("POST", "/equipements", {
      id_exploitation: idExploitation,
      id_materiel_reference: idMachine(reference),
      nom_interne: nom,
      annee_acquisition: maintenant.getFullYear() - age,
      etat_acquisition: "neuf",
      etat_actuel: "bon",
      prix_achat_mad: prix,
      cout_annuel_entretien_mad: entretien,
      puissance_ch: puissance ?? null,
      type_carburant: CONSOMMATION_L_H[cle] ? "diesel" : null,
      consommation_moyenne_l_h: CONSOMMATION_L_H[cle] ?? null,
    });
    materiel[cle] = Number(cree.id_em ?? cree.equipement?.id_em);
  });

  await attendreTout([...saisieEmployes, ...saisieMateriel]);

  const stocks = {};
  for (const [cle, achats] of Object.entries(compte.stocks)) {
    const { reference, ...article } = ARTICLES[cle];
    for (const achat of achats) {
      const cree = await api("POST", "/stocks/intrants/achat", {
        id_exploitation: idExploitation,
        nom_intrant: cle,
        fournisseur: "Comptoir agricole régional",
        ...article,
        id_fertilisant_reference: reference
          ? chercher(engrais, "nom_affiche", "id_fertilisant_reference", reference)
          : null,
        quantite: achat.quantite,
        prix_total_paye: achat.prix,
        date_achat: jour(achat.le),
        seuil_alerte: achat.seuil ?? null,
      });
      stocks[cle] = { type: cree.type_intrant, id: Number(cree.id_intrant) };
    }
  }
  return { idExploitation, materiel, stocks, idMachine, parcelles: {}, precedents: {} };
}

const COLONNE_INTRANT = {
  semence: "id_semence",
  fertilisant: "id_fertilisant",
  produit_phyto: "id_produit_phyto",
  autre: "id_article_autre",
};

function corpsOperation(op, cycle, idParcelle, idPlanifiee, ferme) {
  const { materiel, stocks, idMachine } = ferme;
  const debut = cycle.j0 + op.j;
  const details = { libelle: op.type ?? null };
  if (op.recolte) {
    Object.assign(details, {
      quantite_recoltee: op.recolte * 1000,
      unite_recolte: "kg",
      mode_recolte: op.loue ? "Récolte mécanisée" : "Récolte manuelle",
    });
  }
  const [occasionnels, journees] = op.mo ?? [];
  const equipements = Object.entries(op.eq ?? {}).map(([cle, heures]) => ({
    type_usage: "permanent",
    id_equipement_permanent: materiel[cle],
    duree_utilisation_heures: heures,
    ...(CONSOMMATION_L_H[cle]
      ? {
          quantite_carburant_mode: "estimee",
          origine_carburant: "stock",
          id_article_stock_carburant: stocks.gasoil.id,
        }
      : {}),
  }));
  if (op.loue) {
    const [reference, tarifHa, heures] = op.loue;
    equipements.push({
      type_usage: "loue",
      id_materiel_reference: idMachine(reference),
      mode_facturation: "hectare",
      tarif_unitaire_mad: tarifHa,
      duree_utilisation_heures: heures,
      operateur_inclus: true,
      carburant_inclus_location: true,
    });
  }
  return {
    id_parcelle: idParcelle,
    id_operation_planifiee: idPlanifiee,
    origine_operation: "issue_planification",
    type_detaille: op.type ?? null,
    type_operation: op.type ?? null,
    date_operation: jour(debut),
    duree_heures: op.h,
    multi_jours: Boolean(op.jours),
    nombre_jours: op.jours ?? null,
    date_fin_reelle: op.jours ? jour(debut + op.jours - 1) : null,
    surface_concernee: cycle.surface,
    remarques: op.note,
    details_techniques: details,
    nombre_personnes_permanentes: op.perm[0],
    heures_reelles_main_oeuvre_permanente: op.perm[1],
    heures_reelles_disponibles: true,
    main_oeuvre_lignes: op.mo
      ? [
          {
            type_intervenant: "occasionnelle_globale",
            nombre_ouvriers: occasionnels,
            heures_totales_travaillees: occasionnels * journees * 8,
            montant_total_paye: occasionnels * journees * JOURNEE_MAD,
          },
        ]
      : [],
    equipements_lignes: equipements,
    intrants: consommations(op, cycle.surface).lignes.map(({ cle, quantite }) => ({
      type_intrant: stocks[cle].type,
      [COLONNE_INTRANT[stocks[cle].type]]: stocks[cle].id,
      quantite_utilisee: quantite,
    })),
  };
}

async function creerCycle(cycle, cultures, ferme) {
  const [nom, variete] = cycle.culture;
  const culture = cultures.find(
    (c) => c.nom_culture === nom && c.variete === variete,
  );
  if (!culture) throw new Error(`Culture absente du catalogue : ${nom} ${variete}`);

  // Une parcelle deja creee commence une nouvelle campagne.
  ferme.parcelles[cycle.parcelle] ??= await api("POST", "/parcelles", {
    id_exploitation: ferme.idExploitation,
    nom_parcelle: cycle.parcelle,
    superficie_parcelle: cycle.surface,
    type_sol: cycle.type_sol,
    methode_irrigation: cycle.methode_irrigation,
    coordonnees_polygone: {
      type: "Polygon",
      coordinates: [[...cycle.polygone, cycle.polygone[0]]],
    },
  });
  const idParcelle = Number(ferme.parcelles[cycle.parcelle].id_parcelle);
  const debut = cycle.debut ?? cycle.j0 + Math.min(...cycle.ops.map((op) => op.j));
  const parcelleCulture = await api("POST", "/parcelle-cultures", {
    id_parcelle: idParcelle,
    id_culture: Number(culture.id_culture),
    date_debut: jour(debut),
    precedent_cultural: ferme.precedents[cycle.parcelle] ?? "Céréales",
  });
  ferme.precedents[cycle.parcelle] = nom;
  const idParcelleCulture = Number(parcelleCulture.id_parcelle_culture);
  const plan = await api("POST", "/plans/generer", {
    id_parcelle: idParcelle,
    date_j0_choisie: jour(cycle.j0),
    situation_culture: cycle.j0 <= 0 ? "deja_mise_en_place" : "a_planifier",
    sous_type_courge: cycle.sous_type_courge ?? null,
  });

  for (const op of cycle.ops) {
    // Une operation hors itineraire est d'abord ajoutee au planning : sinon
    // l'application classe la campagne cloturee en "donnees incompletes".
    const planifiee = op.n
      ? plan.operations.find((item) => item.operation_code === op.n)
      : await api("POST", `/plans/${plan.id_plan}/operations`, {
          nom_operation: op.type,
          categorie_operation: op.libre,
          date_planifiee_utilisateur: jour(cycle.j0 + op.j),
          fenetre_planifiee_fin: jour(cycle.j0 + op.j + (op.jours ?? 1) - 1),
          multi_jours_possible: Boolean(op.jours),
        });
    if (!planifiee) throw new Error(`Operation absente du plan : ${op.n}`);
    await api(
      "POST",
      "/operations",
      corpsOperation(
        op,
        cycle,
        idParcelle,
        Number(planifiee.id_operation_planifiee),
        ferme,
      ),
    );
  }

  const recoltes = cycle.ops.filter((op) => op.recolte);
  if (recoltes.length) {
    // Les lots sont crees dans l'ordre des recoltes. Ceux de la campagne
    // precedente viennent avant.
    const lots = (await api("GET", `/lots-recolte/parcelle/${idParcelle}`))
      .sort((a, b) => Number(a.id_lot_recolte) - Number(b.id_lot_recolte))
      .slice(-recoltes.length);
    for (const vente of cycle.ventes) {
      const [index, apres, tonnes, prix, acheteur, canal, transport] = vente;
      await api("POST", "/ventes", {
        id_lot_recolte: Number(lots[index].id_lot_recolte),
        quantite_vendue: tonnes * 1000,
        montant_total_recu_mad: Math.round(tonnes * 1000 * prix),
        date_vente: jour(cycle.j0 + recoltes[index].j + apres),
        acheteur,
        canal_vente: canal,
        cout_transport: transport,
      });
    }
    await api("POST", "/productions", {
      id_parcelle_culture: idParcelleCulture,
      quantite_produite: recoltes.reduce((s, op) => s + op.recolte * 1000, 0),
    });
  }

  if (cycle.cloture) {
    await api("PUT", `/parcelle-cultures/${idParcelleCulture}`, {
      date_fin: jour(cycle.fin),
    });
    await api("POST", `/parcelle-cultures/${idParcelleCulture}/cloturer`, {
      cloturee_par: `${compte.prenom} ${compte.nom}`,
      commentaire_cloture: cycle.cloture,
    });
    await api("POST", `/parcelle-cultures/${idParcelleCulture}/recalculer-resultats`);
  }
  console.log(`  ${cycle.parcelle} : ${cycle.ops.length} operations, ${cycle.ventes?.length ?? 0} ventes`);
}

/**
 * Cree le compte [config] et sa ferme.
 *   --simulation : verifie les donnees, n'ecrit rien
 *   --refaire    : supprime d'abord ce compte, et lui seul
 */
async function creerCompteDemo(config) {
  const { deuxSaisons = false, ...identite } = config;
  compte = {
    ...identite,
    cycles: deuxSaisons ? [...SAISONS_PASSEES, ...CYCLES] : CYCLES,
    stocks: Object.fromEntries(
      Object.entries(STOCKS).map(([cle, achats]) => [
        cle,
        deuxSaisons && STOCKS_PASSES[cle]
          ? [STOCKS_PASSES[cle], ...achats]
          : achats,
      ]),
    ),
  };

  const anomalies = simuler();
  if (anomalies.length) {
    throw new Error(`Donnees incoherentes :\n- ${anomalies.join("\n- ")}`);
  }
  if (SIMULATION) {
    console.log("\nSimulation correcte, rien n'a ete ecrit.");
    return;
  }

  if (!compte.motDePasse) {
    throw new Error(
      "Mot de passe manquant : ajoutez-le dans .env (nom indique en haut du script).",
    );
  }

  await api("GET", "/"); // Le backend doit repondre avant toute suppression.
  if (REFAIRE && (await supprimerCompte())) {
    console.log("\nAncien compte supprime.");
  }

  // Un compte deja present s'arrete ici (409) : seul --refaire le remplace.
  const cree = await api("POST", "/exploitants", {
    nom: compte.nom,
    prenom: compte.prenom,
    email: compte.email,
    mot_de_passe: compte.motDePasse,
    adresse: "Plaine du Saïss, Fès-Meknès (données fictives)",
  });
  console.log(`\nCompte ${compte.email} cree, saisie des donnees...`);
  try {
    const session = await api("POST", "/exploitants/login", {
      identifiant: compte.email,
      mot_de_passe: compte.motDePasse,
    });
    jeton = session.access_token;
    const cultures = await api("GET", "/cultures");
    const ferme = await creerFerme(Number(cree.id_exploitant));
    for (const cycle of compte.cycles) {
      await creerCycle(cycle, cultures, ferme);
    }
    await api("GET", `/meteo/import/${ferme.idExploitation}`);
    console.log(
      `Termine : exploitation ${ferme.idExploitation}. Mot de passe : dans .env.`,
    );
  } catch (erreur) {
    await supprimerCompte();
    console.error("Echec : le compte incomplet a ete supprime.");
    throw erreur;
  }
}

module.exports = {
  /** Lance la creation et affiche une erreur lisible. */
  lancer: (config) =>
    creerCompteDemo(config).catch((erreur) => {
      console.error(erreur.message);
      process.exitCode = 1;
    }),
};
