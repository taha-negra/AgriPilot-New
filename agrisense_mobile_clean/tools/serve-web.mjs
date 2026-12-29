import {
  createServer as createHttpServer,
  request as httpRequest,
} from "node:http";
import { createServer as createHttpsServer } from "node:https";
import { createReadStream, existsSync, readFileSync, statSync } from "node:fs";
import { extname, join, normalize, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(
  fileURLToPath(new URL("../build/web", import.meta.url)),
);
const host = process.env.HOST || "0.0.0.0";
const port = Number(process.env.PORT || 5556);
const backendUrl = new URL(process.env.API_TARGET || "http://127.0.0.1:3002");
const httpsEnabled = isTruthy(process.env.AGRISENSE_HTTPS || process.env.HTTPS);
const defaultPfxPath = resolve(
  fileURLToPath(new URL("certs/agrisense-server.pfx", import.meta.url)),
);
const caCertificatePath = resolve(
  fileURLToPath(new URL("certs/agrisense-local-ca.cer", import.meta.url)),
);
const pfxPath = process.env.AGRISENSE_HTTPS_PFX || defaultPfxPath;
const pfxPassphrase =
  process.env.AGRISENSE_HTTPS_PASSPHRASE || "agrisense-dev";

const apiPrefixes = new Set([
  "analyses",
  "api-docs",
  "chatbot",
  "cultures",
  "dashboard",
  "equipements",
  "exploitants",
  "exploitations",
  "geo",
  "gestion-economique",
  "lots-recolte",
  "main-oeuvre",
  "meteo",
  "operations",
  "parcelle-cultures",
  "parcelles",
  "pdg-sensors",
  "plans",
  "productions",
  "recoltes",
  "sensor-api-sources",
  "stocks",
  "ventes",
]);

const mimeTypes = {
  ".html": "text/html; charset=utf-8",
  ".js": "application/javascript; charset=utf-8",
  ".mjs": "application/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".svg": "image/svg+xml",
  ".wasm": "application/wasm",
  ".ico": "image/x-icon",
  ".cer": "application/x-x509-ca-cert",
};

function isTruthy(value) {
  return ["1", "true", "yes", "on"].includes(String(value ?? "").toLowerCase());
}

function requestPath(url) {
  try {
    return new URL(url || "/", "http://localhost").pathname;
  } catch {
    return "/";
  }
}

function isApiRequest(url) {
  const firstSegment = requestPath(url).split("/").filter(Boolean)[0];
  return firstSegment ? apiPrefixes.has(firstSegment) : false;
}

function resolveFile(urlPath) {
  const requested = normalize(decodeURIComponent(urlPath.split("?")[0]));
  const candidate = resolve(join(root, requested));
  if (!candidate.startsWith(root)) {
    return null;
  }
  if (existsSync(candidate) && statSync(candidate).isFile()) {
    return candidate;
  }
  return join(root, "index.html");
}

function proxyApiRequest(request, response) {
  const target = new URL(request.url || "/", backendUrl);
  const proxy = httpRequest(
    target,
    {
      method: request.method,
      headers: {
        ...request.headers,
        host: backendUrl.host,
        // Permet au backend de reserver le cookie de session au HTTPS.
        "x-forwarded-proto": httpsEnabled ? "https" : "http",
      },
    },
    (proxyResponse) => {
      response.writeHead(proxyResponse.statusCode || 502, proxyResponse.headers);
      proxyResponse.pipe(response);
    },
  );

  proxy.on("error", (error) => {
    response.writeHead(502, {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store",
    });
    response.end(
      JSON.stringify({
        message: "Backend AgriPilot indisponible",
        detail: error.message,
      }),
    );
  });

  request.pipe(proxy);
}

function handleRequest(request, response) {
  if (requestPath(request.url) === "/agrisense-local-ca.cer") {
    if (!existsSync(caCertificatePath)) {
      response.writeHead(404);
      response.end("Certificate not found");
      return;
    }
    response.writeHead(200, {
      "Content-Type": mimeTypes[".cer"],
      "Content-Disposition": 'attachment; filename="agrisense-local-ca.cer"',
      "Cache-Control": "no-store",
    });
    createReadStream(caCertificatePath).pipe(response);
    return;
  }

  if (isApiRequest(request.url)) {
    proxyApiRequest(request, response);
    return;
  }

  const filePath = resolveFile(request.url || "/");
  if (!filePath || !existsSync(filePath)) {
    response.writeHead(404);
    response.end("Not found");
    return;
  }

  response.writeHead(200, {
    "Content-Type": mimeTypes[extname(filePath)] || "application/octet-stream",
    "Cache-Control": "no-store",
  });
  createReadStream(filePath).pipe(response);
}

const server = httpsEnabled
  ? createHttpsServer(
      {
        pfx: readFileSync(pfxPath),
        passphrase: pfxPassphrase,
      },
      handleRequest,
    )
  : createHttpServer(handleRequest);

server.listen(port, host, () => {
  const protocol = httpsEnabled ? "https" : "http";
  console.log(`AgriPilot web served at ${protocol}://${host}:${port}`);
  console.log(`AgriPilot API proxied to ${backendUrl.origin}`);
});
