#!/usr/bin/env node
/**
 * create-demo-account.js
 * -----------------------------------------------------------------------------
 * Cree le compte de decouverte d'ENA-AgriPilot, a donner a ceux qui veulent essayer
 * l'application : deux saisons, des parcelles cloturees avec leur bilan final et
 * d'autres en cours de campagne.
 *
 * Le planning vieillit avec le temps : relancer avec --refaire juste avant une
 * demonstration.
 *
 *   node scripts/create-demo-account.js --simulation  # n'ecrit rien
 *   node scripts/create-demo-account.js               # cree le compte
 *   node scripts/create-demo-account.js --refaire     # le recree a neuf
 *
 * Pre-requis : backend lance sur http://localhost:3002 et .env renseigne,
 * avec le mot de passe du compte dans DEMO_PASSWORD.
 * Le script ne touche qu'au compte ci-dessous. Toutes les personnes, ventes et
 * quantites sont fictives.
 */

const { lancer } = require("./demo/ferme-demo");

lancer({
  email: "utilisateur.demo@gmail.com",
  motDePasse: process.env.DEMO_PASSWORD,
  prenom: "Utilisateur",
  nom: "Demo",
  ferme: "Ferme du Saïss",
  prefixeCin: "DEMO-UT",
  deuxSaisons: true,
});
