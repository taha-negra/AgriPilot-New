// Teste toute l'application de A à Z : base vide, vrai serveur, vrais services
// de l'app Flutter.
//
//   npm run test:a-a-z
//
// FLUTTER : chemin de flutter s'il n'est pas dans le PATH.
// APP_FLUTTER : autre copie de l'app à tester.
import { spawn } from "node:child_process";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { delimiter, join } from "node:path";
import { fileURLToPath } from "node:url";
import { startThrowawayServer } from "./serveur-jetable.mjs";

const app =
  process.env.APP_FLUTTER ??
  fileURLToPath(new URL("../../../frontend", import.meta.url));

function flutterCommand() {
  if (process.env.FLUTTER) return process.env.FLUTTER;
  const name = process.platform === "win32" ? "flutter.bat" : "flutter";
  const local = join(homedir(), "flutter", "bin", name);
  return existsSync(local) ? local : name;
}

/**
 * Catalogues communs à tous les comptes. Le serveur les remplit tout seul
 * après son démarrage, parfois après le premier comptage.
 */
const SHARED = new Set([
  "culture",
  "materiel_reference",
  "fertilisant_reference",
]);

/**
 * GitHub ne montre le journal complet qu'aux personnes connectées. Une erreur
 * annoncée ainsi s'affiche pour tous, en haut de la page du contrôle.
 */
function announce(title, text) {
  if (!process.env.GITHUB_ACTIONS || !text) return;
  const line = text
    .slice(0, 3500)
    .replaceAll("%", "%25")
    .replaceAll("\r", "%0D")
    .replaceAll("\n", "%0A");
  console.log(`::error title=${title}::${line}`);
}

const server = await startThrowawayServer().catch((error) => {
  announce("Serveur de test", error.message);
  throw error;
});
let output = "";
let code = 1;
try {
  const before = await server.countRows();
  code = await new Promise((resolve, reject) => {
    const tests = spawn(
      `"${flutterCommand()}"`,
      [
        "test",
        "--no-pub",
        "--reporter",
        "expanded",
        `--dart-define=API_BASE_URL=${server.url}`,
        "test_complet/parcours_complet_test.dart",
      ],
      {
        cwd: app,
        shell: true,
        stdio: ["inherit", "pipe", "inherit"],
        env: {
          ...process.env,
          PATH: [join(homedir(), "Git", "cmd"), process.env.PATH].join(
            delimiter,
          ),
        },
      },
    );
    tests.stdout.on("data", (text) => {
      process.stdout.write(text);
      output += text;
    });
    tests.once("error", reject);
    tests.once("close", (status) => resolve(status ?? 1));
  });
  // Le dernier test a supprimé tous les comptes : rien ne doit en rester.
  const after = await server.countRows();
  const left = Object.keys(after).filter(
    (table) => !SHARED.has(table) && after[table] > (before[table] ?? 0),
  );
  if (code === 0 && left.length) {
    code = 1;
    console.log("\nRestes après la suppression des comptes :");
    for (const table of left) console.log(`  ${table} : ${after[table]}`);
  } else if (code === 0) {
    console.log("\nAprès la suppression des comptes, la base est vide.");
  }
  const failures = server
    .logs()
    .split("\n")
    .filter((line) => /\bERROR\b/.test(line));
  if (failures.length) {
    console.log("\nErreurs relevées par le serveur :");
    console.log(failures.slice(0, 30).join("\n"));
  }
  if (code !== 0) {
    // Du nom du test raté jusqu'au test suivant.
    const failed = output
      .split(/\r?\n(?=\d\d:\d\d )/)
      .filter((part) => /\[E\]/.test(part));
    announce("Parcours complet", failed.join("\n") || output.slice(-3000));
    announce("Serveur", failures.slice(-15).join("\n"));
  }
} finally {
  await server.stop();
}
// Sous Windows, un processus de la base peut survivre et retenir celui-ci.
process.exit(code);
