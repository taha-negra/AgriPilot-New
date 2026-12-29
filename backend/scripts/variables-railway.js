/**
 * Copie dans le presse-papiers les réglages à coller dans Railway (onglet
 * Variables, bouton « Raw Editor »). Rien n'est affiché ni envoyé : les valeurs
 * viennent du fichier .env de cet ordinateur.
 *
 *   node scripts/variables-railway.js
 *
 * Voir docs/guides/METTRE_EN_LIGNE_RAILWAY.md.
 */

const { spawnSync } = require("node:child_process");
const { randomBytes } = require("node:crypto");
const path = require("node:path");

/** Comptes d'essai : en ligne, on peut les visiter mais pas les modifier. */
const READ_ONLY =
  "utilisateur.demo@gmail.com,demo*@agrisense.test,test*@agrisense.test";

/** Repris du fichier .env. Sans la clé de l'assistant, le reste fonctionne. */
const REQUIRED = ["DATABASE_URL", "SENSOR_API_ENCRYPTION_KEY"];
const OPTIONAL = ["OPENROUTER_API_KEY", "OPENROUTER_MODEL"];

function main() {
  require("dotenv").config({
    path: path.join(__dirname, "..", ".env"),
    quiet: true,
  });
  const missing = REQUIRED.filter((name) => !process.env[name]?.trim());
  if (missing.length) {
    console.error(
      `À remplir d'abord dans backend/.env : ${missing.join(", ")}`,
    );
    process.exit(1);
  }

  const settings = [...REQUIRED, ...OPTIONAL]
    .filter((name) => process.env[name]?.trim())
    .map((name) => [name, process.env[name].trim()]);
  // Une clé neuve : une session ouverte sur cet ordinateur ne vaut pas en ligne.
  settings.push(["JWT_SECRET", randomBytes(48).toString("hex")]);
  settings.push(["READ_ONLY_ACCOUNTS", READ_ONLY]);

  const text = settings
    .map(([name, value]) => `${name}=${JSON.stringify(value)}`)
    .join("\n");
  const [command, ...args] = {
    win32: ["clip"],
    darwin: ["pbcopy"],
  }[process.platform] ?? ["xclip", "-selection", "clipboard"];
  const copy = spawnSync(command, args, { input: text });
  if (copy.error || copy.status !== 0) {
    console.error("Le presse-papiers n'est pas accessible.");
    process.exit(1);
  }
  console.log(`Copié : ${settings.map(([name]) => name).join(", ")}.`);
  console.log("Collez dans Railway, puis copiez autre chose pour l'effacer.");
}

module.exports = { READ_ONLY };
if (require.main === module) main();
