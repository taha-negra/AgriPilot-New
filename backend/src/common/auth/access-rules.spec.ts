import "reflect-metadata";
import { ForbiddenException, RequestMethod } from "@nestjs/common";
import { METHOD_METADATA, PATH_METADATA } from "@nestjs/common/constants";
import { Reflector } from "@nestjs/core";
import { readdirSync } from "node:fs";
import { join } from "node:path";
import {
  ACCESS_MODE,
  REQUIRE_OWNED,
  RequiredOwnedFields,
} from "./access.decorators";
import { OwnershipGuard } from "./ownership.guard";
import type { OwnershipService } from "./ownership.service";

const reflector = new Reflector();

interface Route {
  name: string;
  path: string;
  controller: any;
  handler: any;
  mode: string | undefined;
}

/** Toutes les routes declarees dans les fichiers *.controller.ts du projet. */
function findRoutes(): Route[] {
  const src = join(__dirname, "..", "..");
  return readdirSync(src, { recursive: true, encoding: "utf8" })
    .filter((file) => file.endsWith(".controller.ts"))
    .flatMap((file) => Object.values<any>(require(join(src, file))))
    .filter((controller) => Reflect.hasMetadata(PATH_METADATA, controller))
    .flatMap((controller) => {
      const prefix = Reflect.getMetadata(PATH_METADATA, controller);
      return Object.getOwnPropertyNames(controller.prototype)
        .map((key) => controller.prototype[key])
        .filter((handler) => Reflect.hasMetadata(METHOD_METADATA, handler))
        .map((handler) => {
          const path = [prefix, Reflect.getMetadata(PATH_METADATA, handler)]
            .map((part) => String(part).replace(/^\/|\/$/g, ""))
            .filter(Boolean)
            .join("/");
          const method = Reflect.getMetadata(METHOD_METADATA, handler);
          return {
            name: `${RequestMethod[method]} /${path}`,
            path,
            controller,
            handler,
            mode: reflector.getAllAndOverride(ACCESS_MODE, [
              handler,
              controller,
            ]),
          };
        });
    });
}

const routes = findRoutes();
const namesWithMode = (mode: string) =>
  routes
    .filter((route) => route.mode === mode)
    .map((route) => route.name)
    .sort();

function contextOf(route: Route, request: Record<string, unknown>) {
  return {
    getHandler: () => route.handler,
    getClass: () => route.controller,
    switchToHttp: () => ({ getRequest: () => request }),
  } as any;
}

describe("Regles d'acces des routes", () => {
  it("trouve bien les routes du projet", () => {
    expect(routes.length).toBeGreaterThan(200);
  });

  it.each(routes.map((route) => [route.name, route] as const))(
    "%s a une regle d'acces",
    async (_name, route) => {
      const checked: unknown[] = [];
      const guard = new OwnershipGuard(reflector, {
        assertOwned: async (_id: number, references: unknown[]) => {
          checked.push(...references);
        },
      } as unknown as OwnershipService);
      const params = Object.fromEntries(
        [...route.path.matchAll(/:(\w+)/g)].map(([, name]) => [
          name,
          name === "categorie" ? "semence" : "1",
        ]),
      );
      const required = reflector.getAllAndOverride<
        RequiredOwnedFields | undefined
      >(REQUIRE_OWNED, [route.handler, route.controller]);
      const request: Record<string, unknown> = { user: { id: 1 }, params };
      if (required) request[required.source] = { [required.fields[0]]: 1 };

      const access = guard.canActivate(contextOf(route, request));
      if (route.mode === "admin") {
        await expect(access).rejects.toThrow(ForbiddenException);
        return;
      }
      await expect(access).resolves.toBe(true);
      if (!route.mode && (required || Object.keys(params).length > 0)) {
        expect(checked.length).toBeGreaterThan(0);
      }
    },
  );

  // Ces listes sont volontairement figees : ouvrir une route doit etre un choix.
  it("n'ouvre sans connexion que l'accueil, l'inscription et la session", () => {
    expect(namesWithMode("public")).toEqual([
      "GET /",
      "GET /health",
      "POST /exploitants",
      "POST /exploitants/login",
      "POST /exploitants/logout",
    ]);
  });

  it("ne partage entre comptes que les donnees de reference", () => {
    expect(namesWithMode("shared")).toEqual([
      "GET /analyses-economiques/main-oeuvre-permanente/referentiel-heures",
      "GET /analyses/main-oeuvre-permanente/referentiel-heures",
      "GET /cultures",
      "GET /cultures/:id",
      "GET /equipements/referentiel",
      "GET /equipements/referentiel/:id",
      "GET /equipements/referentiel/compatibles/:categorieOperation",
      "GET /geo/search",
      "GET /itineraires",
      "GET /itineraires/:id",
      "GET /main-oeuvre-permanente/referentiel-heures",
      "GET /pdg-sensors/latest",
      "GET /pdg-sensors/reading-values",
      "GET /pdg-sensors/readings",
      "GET /pdg-sensors/sensors",
      "GET /stocks/fertilisants/references",
      "GET /stocks/fertilisants/references/grouped",
      "POST /cultures",
      "POST /itineraires",
      "POST /sensor-api-sources/test-connection",
    ]);
    expect(namesWithMode("self")).toEqual([
      "DELETE /chatbot/conversations/:conversationId",
      "GET /chatbot/conversations/:conversationId",
    ]);
  });
});
