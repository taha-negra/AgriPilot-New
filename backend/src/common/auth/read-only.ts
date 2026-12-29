import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
} from "@nestjs/common";
import { Reflector } from "@nestjs/core";
import type { AuthenticatedRequest } from "./jwt-auth.guard";

/**
 * Comptes de demonstration en ligne : beaucoup de visiteurs partagent le meme.
 * Ils voient tout, mais n'enregistrent rien : sinon le premier venu pourrait
 * vider la ferme, ou changer le mot de passe, pour tous les autres.
 *
 * READ_ONLY_ACCOUNTS contient leurs e-mails, separes par des virgules. `*`
 * remplace une suite de caracteres : `demo*@agrisense.test`.
 */
export function readOnlyAccounts(setting: string | undefined) {
  const patterns = (setting ?? "")
    .split(",")
    .map((entry) => entry.trim())
    .filter(Boolean)
    .map((entry) => {
      const parts = entry
        .split("*")
        .map((part) => part.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
      return new RegExp(`^${parts.join(".*")}$`, "i");
    });
  return (email: unknown) =>
    patterns.some((pattern) => pattern.test(String(email ?? "")));
}

const IN_DEMO = "access:in-demo";
type DemoRule = (request: AuthenticatedRequest) => boolean;

/** Action permise aux comptes de demonstration : elle n'enregistre rien. */
export const AllowedInDemo = (when: DemoRule = () => true) =>
  SetMetadata(IN_DEMO, when);

/** Lecture refusee aux comptes de demonstration. */
export const HiddenInDemo = () => SetMetadata(IN_DEMO, () => false);

/** Vrai si le compte connecte est un compte de demonstration. */
export const IsDemo = createParamDecorator(
  (_data: unknown, context: ExecutionContext): boolean =>
    context.switchToHttp().getRequest<AuthenticatedRequest>().user.readOnly,
);

@Injectable()
export class ReadOnlyGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    // Sans compte connecte, la route est publique : inscription, connexion...
    if (!request.user?.readOnly) return true;

    const rule = this.reflector.get<DemoRule | undefined>(
      IN_DEMO,
      context.getHandler(),
    );
    const allowed = rule
      ? rule(request)
      : ["GET", "HEAD"].includes(request.method);
    if (!allowed) {
      throw new ForbiddenException(
        "Compte de démonstration : rien n’est enregistré ici. Créez votre compte gratuit pour saisir vos données.",
      );
    }
    return true;
  }
}
