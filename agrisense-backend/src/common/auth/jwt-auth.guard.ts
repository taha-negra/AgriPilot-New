import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { Reflector } from "@nestjs/core";
import { JwtService } from "@nestjs/jwt";
import type { Request, Response } from "express";
import { ACCESS_MODE, AccessMode } from "./access.decorators";
import { readSessionToken } from "./session";

export type AuthenticatedRequest = Request & { user: { id: number } };

/**
 * Authentification : exige un JWT valide sur toutes les routes, sauf celles
 * marquees `@Public()`. Le compte connecte est attache a `request.user`.
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwtService: JwtService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const mode = this.reflector.getAllAndOverride<AccessMode | undefined>(
      ACCESS_MODE,
      [context.getHandler(), context.getClass()],
    );
    if (mode === "public") return true;

    const request = context.switchToHttp().getRequest<AuthenticatedRequest>();
    const token = readSessionToken(request);
    const id = token ? await this.verifiedUserId(token) : null;
    if (id === null) {
      // Distingue une session refusee des autres erreurs 401 (mot de passe
      // incorrect, cle d'un fournisseur de capteurs...).
      context
        .switchToHttp()
        .getResponse<Response>()
        .setHeader("WWW-Authenticate", "Bearer");
      throw new UnauthorizedException(
        token
          ? "Session invalide ou expirée. Reconnectez-vous."
          : "Connexion requise.",
      );
    }
    request.user = { id };
    return true;
  }

  private async verifiedUserId(token: string): Promise<number | null> {
    try {
      const payload = await this.jwtService.verifyAsync(token);
      const id = Number(payload?.sub);
      return Number.isSafeInteger(id) && id > 0 ? id : null;
    } catch {
      return null;
    }
  }
}
