#!/usr/bin/env node
/**
 * create-linkedin-demo-account.js
 * -----------------------------------------------------------------------------
 * Cree le premier compte "vitrine" d'ENA-AgriPilot : une ferme fictive avec des
 * donnees soignees, pour des captures d'ecran ou une video de presentation.
 *
 * Le planning vieillit avec le temps : relancer avec --refaire juste avant une
 * demonstration.
 *
 *   node scripts/create-linkedin-demo-account.js --simulation  # n'ecrit rien
 *   node scripts/create-linkedin-demo-account.js               # cree le compte
 *   node scripts/create-linkedin-demo-account.js --refaire     # le recree a neuf
 *
 * Pre-requis : backend lance sur http://localhost:3002 et .env renseigne,
 * avec le mot de passe du compte dans DEMO_LINKEDIN_PASSWORD.
 * Le script ne touche qu'au compte ci-dessous. Toutes les personnes, ventes et
 * quantites sont fictives.
 */

const { lancer } = require("./demo/ferme-demo");

lancer({
  email: "demo.linkedin@agrisense.test",
  motDePasse: process.env.DEMO_LINKEDIN_PASSWORD,
  prenom: "Karim",
  nom: "Démo",
  ferme: "Ferme Démo ENA-AgriPilot",
  prefixeCin: "DEMO-LI",
});
