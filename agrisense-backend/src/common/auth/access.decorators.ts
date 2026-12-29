import {
  createParamDecorator,
  ExecutionContext,
  SetMetadata,
} from "@nestjs/common";
import type { OwnedResource } from "./owned-resources";

/**
 * Regles d'acces des routes.
 *
 * Par defaut, une route exige une connexion ET que chaque identifiant recu
 * (chemin, query, body) appartienne a l'exploitant connecte. Une route qui ne
 * permet pas de savoir a qui sont les donnees est refusee : il faut alors
 * l'annoter avec l'un des decorateurs ci-dessous.
 */
export type AccessMode = "public" | "shared" | "self" | "admin";

export const ACCESS_MODE = "access:mode";
export const OWNED_PARAMS = "access:owned-params";
export const REQUIRE_OWNED = "access:require-owned";
export const OWNED_LIST = "access:owned-list";
export const IGNORED_FIELDS = "access:ignored-fields";

/** Accessible sans connexion. */
export const Public = () => SetMetadata(ACCESS_MODE, "public");

/** Donnees communes a tous les comptes connectes (cultures, references...). */
export const SharedData = () => SetMetadata(ACCESS_MODE, "shared");

/** Le handler se limite lui-meme au compte connecte via `@CurrentUserId()`. */
export const SelfScoped = () => SetMetadata(ACCESS_MODE, "self");

/**
 * Action qui touche les donnees de tous les comptes. L'application n'a pas de
 * role administrateur : ces routes sont donc refusees a tout le monde.
 */
export const AdminOnly = () => SetMetadata(ACCESS_MODE, "admin");

/** Precise ce que designe un parametre de chemin, ex. `{ id: "parcelle" }`. */
export const OwnedParams = (params: Record<string, OwnedResource>) =>
  SetMetadata(OWNED_PARAMS, params);

export interface RequiredOwnedFields {
  source: "body" | "query";
  fields: string[];
}

/** Au moins un de ces champs doit etre fourni (et appartenir au compte). */
export const RequireOwned = (
  source: RequiredOwnedFields["source"],
  ...fields: string[]
) => SetMetadata(REQUIRE_OWNED, { source, fields });

export interface OwnedListRule {
  resource: OwnedResource;
  column: string;
}

/** Ne garde que les lignes de la liste qui appartiennent au compte connecte. */
export const OwnedList = (resource: OwnedResource, column: string) =>
  SetMetadata(OWNED_LIST, { resource, column });

/** Champs du body qui creent un identifiant au lieu d'en designer un. */
export const IgnoreOwnedFields = (...fields: string[]) =>
  SetMetadata(IGNORED_FIELDS, fields);

/** Identifiant de l'exploitant connecte. */
export const CurrentUserId = createParamDecorator(
  (_data: unknown, context: ExecutionContext): number =>
    context.switchToHttp().getRequest().user.id,
);
