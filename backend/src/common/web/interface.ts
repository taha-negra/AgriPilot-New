import type { NestExpressApplication } from "@nestjs/platform-express";
import type { NextFunction, Request, Response } from "express";
import { existsSync } from "node:fs";
import { join } from "node:path";

/**
 * Sert l'interface compilee a la meme adresse que l'API : un seul service a
 * heberger, et rien a regler entre les deux. Sans interface dans [folder], le
 * serveur ne repond qu'a l'API.
 */
export function serveInterface(app: NestExpressApplication, folder: string) {
  const page = join(folder, "index.html");
  if (!existsSync(page)) return false;

  app.useStaticAssets(folder, {
    setHeaders: (response: Response, path: string) => {
      // Les fichiers de Flutter gardent leur nom d'une version a l'autre : le
      // navigateur demande donc chaque fois s'ils ont change.
      const isMedia = /\.(png|jpe?g|webp|ttf|otf|woff2?)$/i.test(path);
      response.setHeader(
        "Cache-Control",
        isMedia ? "public, max-age=86400" : "no-cache",
      );
    },
  });

  // Une adresse ouverte dans le navigateur affiche l'application. Les demandes
  // de l'application, elles, n'annoncent pas attendre une page.
  app.use((request: Request, response: Response, next: NextFunction) => {
    const opensPage =
      request.method === "GET" &&
      !request.path.startsWith("/api-docs") &&
      request.accepts(["json", "html"]) === "html";
    if (!opensPage) return next();
    response.setHeader("Cache-Control", "no-cache");
    response.sendFile(page);
  });
  return true;
}
