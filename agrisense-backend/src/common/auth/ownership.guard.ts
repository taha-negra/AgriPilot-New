import {
  BadRequestException,
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
} from "@nestjs/common";
import { Reflector } from "@nestjs/core";
import type { AuthenticatedRequest } from "./jwt-auth.guard";
import {
  ACCESS_MODE,
  AccessMode,
  IGNORED_FIELDS,
  OWNED_LIST,
  OWNED_PARAMS,
  REQUIRE_OWNED,
  RequiredOwnedFields,
} from "./access.decorators";
import {
  collectOwnedReferences,
  OwnedReference,
  OwnedResource,
  readIds,
  resourceForParam,
} from "./owned-resources";
import { OwnershipService } from "./ownership.service";

/**
 * Autorisation : chaque compte n'atteint que ses propres donnees.
 *
 * S'execute apres JwtAuthGuard. Tous les identifiants prives de la requete sont
 * verifies, y compris ceux imbriques dans le body. Une route sans regle d'acces
 * est refusee (voir access.decorators.ts).
 */
@Injectable()
export class OwnershipGuard implements CanActivate {
  private readonly logger = new Logger(OwnershipGuard.name);

  constructor(
    private readonly reflector: Reflector,
    private readonly ownership: OwnershipService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const targets = [context.getHandler(), context.getClass()];
    const mode = this.reflector.getAllAndOverride<AccessMode | undefined>(
      ACCESS_MODE,
      targets,
    );
    if (mode === "public") return true;
    if (mode === "admin") {
      throw new ForbiddenException(
        "Cette action modifie des données communes à tous les comptes.",
      );
    }

    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const references: OwnedReference[] = [];
    if (!mode) {
      references.push(...this.requireOwnedData(context, request));
    }
    const ignored =
      this.reflector.get<string[] | undefined>(
        IGNORED_FIELDS,
        context.getHandler(),
      ) ?? [];
    references.push(
      ...collectOwnedReferences(request.query),
      ...collectOwnedReferences(request.body, ignored),
    );
    await this.ownership.assertOwned(request.user.id, references);
    return true;
  }

  /** Verifie que la route indique a qui sont les donnees demandees. */
  private requireOwnedData(
    context: ExecutionContext,
    request: AuthenticatedRequest,
  ): OwnedReference[] {
    const handler = context.getHandler();
    const targets = [handler, context.getClass()];

    const overrides: Record<string, OwnedResource> = {
      ...this.reflector.get(OWNED_PARAMS, context.getClass()),
      ...this.reflector.get(OWNED_PARAMS, handler),
    };
    const references: OwnedReference[] = [];
    for (const [name, value] of Object.entries(request.params)) {
      const resource = resourceForParam(name, request.params, overrides);
      if (resource === null) continue;
      if (resource === undefined) this.refuseUndeclared(context);
      const [id] = readIds(resource, value);
      if (id === undefined) throw new NotFoundException("Donnée introuvable.");
      references.push({ resource, id });
    }

    const required = this.reflector.getAllAndOverride<
      RequiredOwnedFields | undefined
    >(REQUIRE_OWNED, targets);
    if (required) {
      const source: Record<string, unknown> = request[required.source] ?? {};
      const provided = required.fields.some((field) => {
        return collectOwnedReferences({ [field]: source[field] }).length > 0;
      });
      if (!provided) {
        throw new BadRequestException(
          `Champ obligatoire : ${required.fields.join(" ou ")}.`,
        );
      }
    }

    const isFilteredList = !!this.reflector.get(OWNED_LIST, handler);
    if (references.length === 0 && !required && !isFilteredList) {
      this.refuseUndeclared(context);
    }
    return references;
  }

  private refuseUndeclared(context: ExecutionContext): never {
    this.logger.error(
      `Aucune regle d'acces pour ${context.getClass().name}.${context.getHandler().name}`,
    );
    throw new ForbiddenException("Accès refusé.");
  }
}
