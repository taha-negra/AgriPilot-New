import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from "@nestjs/common";
import { JwtService } from "@nestjs/jwt";
import type { Request } from "express";

/**
 * Guard JWT optionnel : si un header `Authorization: Bearer <token>` est fourni,
 * il est verifie et la charge utile est attachee a `request.user`. Si le header
 * est absent, le guard laisse passer la requete (mode "compatibilite avec les
 * appels non authentifies du PFE local").
 *
 * Pour exiger l'authentification, utiliser @UseGuards(JwtAuthGuard) sur le
 * controller/route et combiner avec un check explicite de `request.user`.
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(private readonly jwtService: JwtService) {}

  canActivate(context: ExecutionContext): boolean {
    const request = context.switchToHttp().getRequest<Request>();
    const auth = request.headers.authorization;
    if (!auth || !auth.startsWith("Bearer ")) {
      return true; // pas de token = on laisse passer (PFE local)
    }
    const token = auth.slice("Bearer ".length).trim();
    try {
      const payload = this.jwtService.verify(token);
      (request as any).user = payload;
      return true;
    } catch {
      throw new UnauthorizedException("Token JWT invalide ou expire.");
    }
  }
}
