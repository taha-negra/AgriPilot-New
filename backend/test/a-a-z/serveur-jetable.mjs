// Démarre une base PostgreSQL vide sur cet ordinateur, puis le serveur
// AgriPilot branché dessus. Tout disparaît à l'arrêt.
//
// La vraie base n'est jamais jointe : le serveur part d'un dossier sans fichier
// .env et ne reçoit que les réglages écrits ici.
//
//   node test/a-a-z/serveur-jetable.mjs [port]   garde le serveur ouvert
import { spawn } from "node:child_process";
import { randomBytes } from "node:crypto";
import { mkdtempSync, readdirSync, readFileSync, rmSync } from "node:fs";
import { createServer as createHttpServer } from "node:http";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";

const backend = fileURLToPath(new URL("../..", import.meta.url));

/**
 * PostGIS n'est pas livré avec la base de test. Il ne sert qu'à une colonne de
 * contrôle que l'application n'affiche pas : cette partie est laissée de côté.
 */
const NEEDS_POSTGIS = /postgis/i;
const POSTGIS_PART =
  /CREATE EXTENSION IF NOT EXISTS postgis;[\s\S]*?EXECUTE FUNCTION parcelle_sync_geom\(\);/;

const freePort = () =>
  new Promise((resolve, reject) => {
    const probe = createServer();
    probe.once("error", reject);
    probe.listen(0, "127.0.0.1", () => {
      const { port } = probe.address();
      probe.close(() => resolve(port));
    });
  });

/** Remplace le service d'IA : aucune clé, aucun envoi sur Internet. */
const startFakeAssistant = () =>
  new Promise((resolve) => {
    const assistant = createHttpServer((request, response) => {
      request.resume();
      request.once("end", () => {
        response.setHeader("content-type", "application/json");
        response.end(
          JSON.stringify({
            choices: [{ message: { content: "Réponse d’essai" } }],
          }),
        );
      });
    });
    assistant.listen(0, "127.0.0.1", () => resolve(assistant));
  });

async function createTables(settings) {
  const client = new pg.Client(settings);
  await client.connect();
  try {
    const migrations = readdirSync(join(backend, "migrations"))
      .filter((file) => file.endsWith(".sql") && !NEEDS_POSTGIS.test(file))
      .sort();
    for (const file of [
      "database.sql",
      ...migrations.map((name) => join("migrations", name)),
    ]) {
      try {
        const sql = readFileSync(join(backend, file), "utf8");
        await client.query(sql.replace(POSTGIS_PART, ""));
      } catch (error) {
        throw new Error(`${file} : ${error.message}`);
      }
    }
  } finally {
    await client.end();
  }
}

/** Nombre de lignes de chaque table. */
async function countRows(settings) {
  const client = new pg.Client(settings);
  await client.connect();
  try {
    const tables = await client.query(
      "SELECT quote_ident(tablename) AS name FROM pg_tables WHERE schemaname = 'public'",
    );
    const counts = {};
    for (const { name } of tables.rows) {
      const { rows } = await client.query(`SELECT COUNT(*)::int AS n FROM ${name}`);
      counts[name] = rows[0].n;
    }
    return counts;
  } finally {
    await client.end();
  }
}

/** @returns {Promise<{ url: string, countRows: () => Promise<Record<string, number>>, database: object, logs: () => string, stop: () => Promise<void> }>} */
export async function startThrowawayServer({ port, settings: extra } = {}) {
  const folder = mkdtempSync(join(tmpdir(), "agripilot-test-"));
  const password = randomBytes(12).toString("hex");
  const [databasePort, serverPort] = [
    await freePort(),
    port ?? (await freePort()),
  ];
  const database = new EmbeddedPostgres({
    databaseDir: join(folder, "base"),
    user: "postgres",
    password,
    port: databasePort,
    persistent: false,
    initdbFlags: ["--encoding=UTF8", "--locale=C"],
    onLog: () => {},
    onError: () => {},
  });
  let server;
  let assistant;
  let logs = "";

  const stop = async () => {
    if (server && server.exitCode === null) {
      const closed = new Promise((resolve) => server.once("exit", resolve));
      server.kill();
      await closed;
    }
    assistant?.close();
    await database.stop().catch(() => {});
    rmSync(folder, {
      recursive: true,
      force: true,
      maxRetries: 5,
      retryDelay: 300,
    });
  };

  try {
    await database.initialise();
    await database.start();
    const settings = {
      host: "127.0.0.1",
      port: databasePort,
      user: "postgres",
      password,
      database: "postgres",
    };
    await createTables(settings);
    assistant = await startFakeAssistant();

    server = spawn(process.execPath, [join(backend, "dist", "main.js")], {
      cwd: folder,
      env: {
        PATH: process.env.PATH,
        SystemRoot: process.env.SystemRoot,
        TEMP: folder,
        NODE_ENV: "test",
        PORT: String(serverPort),
        DB_HOST: settings.host,
        DB_PORT: String(databasePort),
        DB_USERNAME: settings.user,
        DB_PASSWORD: password,
        DB_DATABASE: settings.database,
        JWT_SECRET: randomBytes(32).toString("hex"),
        SENSOR_API_ENCRYPTION_KEY: randomBytes(32).toString("hex"),
        OPENROUTER_API_KEY: "essai",
        OPENROUTER_BASE_URL: `http://127.0.0.1:${assistant.address().port}`,
        ...extra,
      },
    });
    for (const output of [server.stdout, server.stderr]) {
      output.on("data", (text) => (logs = (logs + text).slice(-200_000)));
    }

    const url = `http://127.0.0.1:${serverPort}`;
    const deadline = Date.now() + 60_000;
    for (;;) {
      if (server.exitCode !== null)
        throw new Error(`Serveur arrêté.\n${logs.slice(-3000)}`);
      try {
        await fetch(url);
        break;
      } catch {
        if (Date.now() > deadline)
          throw new Error(`Serveur muet.\n${logs.slice(-3000)}`);
        await new Promise((resolve) => setTimeout(resolve, 250));
      }
    }
    return {
      url,
      database: settings,
      countRows: () => countRows(settings),
      logs: () => logs,
      stop,
    };
  } catch (error) {
    await stop();
    throw error;
  }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const { url, stop } = await startThrowawayServer({
    port: Number(process.argv[2]) || undefined,
    // Pour essayer les réglages de la mise en ligne.
    settings: Object.fromEntries(
      ["NODE_ENV", "WEB_DIR", "READ_ONLY_ACCOUNTS"]
        .filter((name) => process.env[name])
        .map((name) => [name, process.env[name]]),
    ),
  });
  console.log(`Serveur de test prêt : ${url} (Ctrl+C pour tout effacer)`);
  for (const signal of ["SIGINT", "SIGTERM"]) {
    process.once(signal, async () => {
      await stop();
      process.exit(0);
    });
  }
}
