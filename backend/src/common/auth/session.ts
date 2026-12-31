import type { CookieOptions, Request, Response } from "express";

/**
 * Session de l'application web.
 *
 * L'interface Flutter ne renvoie pas le JWT recu a la connexion. Le backend le
 * depose donc aussi dans un cookie, que le navigateur renvoie tout seul :
 *   - HttpOnly : illisible par le JavaScript de la page ;
 *   - SameSite=Strict : jamais envoye depuis un autre site (protection CSRF) ;
 *   - sans date d'expiration : supprime a la fermeture du navigateur.
 *
 * Les autres clients (mobile, scripts, Swagger) utilisent l'en-tete
 * `Authorization: Bearer <access_token>`.
 */
export const SESSION_COOKIE = "filahapilot_session";

function cookieOptions(request: Request): CookieOptions {
  const forwardedProto = String(request.headers["x-forwarded-proto"] ?? "")
    .split(",")[0]
    .trim();
  return {
    httpOnly: true,
    sameSite: "strict",
    secure: request.secure || forwardedProto === "https",
    path: "/",
  };
}

export function openSession(
  request: Request,
  response: Response,
  token: string,
) {
  response.cookie(SESSION_COOKIE, token, cookieOptions(request));
}

export function closeSession(request: Request, response: Response) {
  response.clearCookie(SESSION_COOKIE, cookieOptions(request));
}

export function readSessionToken(request: Request): string | null {
  const authorization = request.headers.authorization;
  if (authorization) {
    const [scheme, token] = authorization.trim().split(/\s+/);
    return scheme.toLowerCase() === "bearer" && token ? token : null;
  }
  for (const part of (request.headers.cookie ?? "").split(";")) {
    const separator = part.indexOf("=");
    if (part.slice(0, separator).trim() === SESSION_COOKIE) {
      return part.slice(separator + 1).trim() || null;
    }
  }
  return null;
}
