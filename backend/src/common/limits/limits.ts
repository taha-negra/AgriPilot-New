import {
  CallHandler,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
  NestInterceptor,
  SetMetadata,
} from "@nestjs/common";
import { Reflector } from "@nestjs/core";
import type { Request, Response } from "express";
import { tap } from "rxjs";

export interface Limit {
  max: number;
  minutes: number;
  /** Ce que l'on compte : une adresse, un compte... */
  key: (request: Request) => string;
  message: string;
  /** Resultat qui ne compte pas. */
  except?: "success" | "failure";
}

const LIMITS = "limits";

/** Nombre d'appels permis sur une route. */
export const Limited = (...limits: Limit[]) => SetMetadata(LIMITS, limits);

/**
 * Adresse du visiteur. En ligne, l'hebergeur la donne dans `X-Real-IP` ; sur un
 * ordinateur, n'importe qui pourrait ecrire cet en-tete : il est alors ignore.
 */
export function visitorAddress(request: Request): string {
  const forwarded =
    process.env.NODE_ENV === "production" && request.headers["x-real-ip"];
  const address = String(forwarded || request.socket.remoteAddress || "");
  // Un abonne IPv6 dispose de tout un bloc d'adresses : on compte le bloc.
  return address.split(":").slice(0, 4).join(":");
}

interface Count {
  used: number;
  endsAt: number;
}

/**
 * Compte les appels des routes marquees `@Limited()`.
 *
 * Les comptes sont en memoire : ils repartent de zero au redemarrage, et ne
 * valent que pour un seul serveur. Avec plusieurs, les garder dans la base.
 */
@Injectable()
export class LimitsInterceptor implements NestInterceptor {
  private readonly counts = new Map<string, Count>();

  constructor(private readonly reflector: Reflector) {}

  intercept(context: ExecutionContext, next: CallHandler) {
    const handler = context.getHandler();
    const limits = this.reflector.get<Limit[] | undefined>(LIMITS, handler);
    if (!limits) return next.handle();

    const request = context.switchToHttp().getRequest<Request>();
    const route = `${context.getClass().name}.${handler.name}`;
    const now = Date.now();
    this.forgetOldCounts(now);

    const counted = limits.map((limit, index) => ({
      limit,
      count: this.countOf(
        `${route}|${index}|${limit.key(request)}`,
        now + limit.minutes * 60_000,
        now,
      ),
    }));
    const full = counted.find(({ limit, count }) => count.used >= limit.max);
    if (full) {
      const wait = Math.ceil((full.count.endsAt - now) / 1000);
      context
        .switchToHttp()
        .getResponse<Response>()
        .setHeader("Retry-After", String(wait));
      throw new HttpException(full.limit.message, HttpStatus.TOO_MANY_REQUESTS);
    }

    // Compte avant la reponse : des essais lances ensemble comptent tous.
    for (const { count } of counted) count.used += 1;
    const giveBack = (result: Limit["except"]) => {
      for (const { limit, count } of counted) {
        if (limit.except === result) count.used -= 1;
      }
    };
    return next.handle().pipe(
      tap({
        complete: () => giveBack("success"),
        error: () => giveBack("failure"),
      }),
    );
  }

  private countOf(key: string, endsAt: number, now: number): Count {
    let count = this.counts.get(key);
    if (!count || count.endsAt <= now) {
      count = { used: 0, endsAt };
      this.counts.set(key, count);
    }
    return count;
  }

  private forgetOldCounts(now: number) {
    if (this.counts.size < 5_000) return;
    for (const [key, count] of this.counts) {
      if (count.endsAt <= now || count.used <= 0) this.counts.delete(key);
    }
  }
}
