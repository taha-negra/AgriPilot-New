import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  HttpException,
  HttpStatus,
  Logger,
} from "@nestjs/common";
import type { Request, Response } from "express";

interface ErrorBody {
  statusCode: number;
  message: string | string[];
  error?: string;
  path: string;
  timestamp: string;
}

const VALEUR_REFUSEE =
  "Une valeur saisie n'est pas acceptée. Vérifiez le formulaire.";

/** Refus de la base, par code PostgreSQL. */
const DATABASE_REFUSALS: Record<string, [HttpStatus, string]> = {
  "23505": [HttpStatus.CONFLICT, "Cette donnée est déjà enregistrée."],
  "23503": [
    HttpStatus.CONFLICT,
    "Cette donnée est liée à une autre, ou a été supprimée. Actualisez la page.",
  ],
  "23502": [HttpStatus.BAD_REQUEST, VALEUR_REFUSEE],
  "23514": [HttpStatus.BAD_REQUEST, VALEUR_REFUSEE],
  "22001": [HttpStatus.BAD_REQUEST, "Un des textes saisis est trop long."],
  "22003": [HttpStatus.BAD_REQUEST, "Un des nombres saisis est trop grand."],
  "22007": [HttpStatus.BAD_REQUEST, VALEUR_REFUSEE],
  "22P02": [HttpStatus.BAD_REQUEST, VALEUR_REFUSEE],
};

/** Refus dont on connaît la cause exacte, par nom de contrainte. */
const KNOWN_CONSTRAINTS: Record<string, string> = {
  main_oeuvre_pkey:
    "Un ouvrier est déjà enregistré avec ce numéro d'identité. Vérifiez le numéro.",
};

/**
 * Ce que la personne doit lire d'une erreur imprévue. Le texte d'origine, en
 * anglais et qui nomme les tables de la base, reste dans le journal.
 */
function readUnexpected(exception: unknown): [HttpStatus, string] {
  const error = (exception ?? {}) as {
    code?: unknown;
    constraint?: unknown;
    statusCode?: unknown;
  };
  if (error.statusCode === 413) {
    return [HttpStatus.PAYLOAD_TOO_LARGE, "Le fichier est trop volumineux."];
  }
  if (error.statusCode === 400) {
    return [HttpStatus.BAD_REQUEST, "La demande est illisible."];
  }
  const refusal = DATABASE_REFUSALS[String(error.code)];
  if (refusal) {
    return [
      refusal[0],
      KNOWN_CONSTRAINTS[String(error.constraint)] ?? refusal[1],
    ];
  }
  return [
    HttpStatus.INTERNAL_SERVER_ERROR,
    "Le serveur a rencontré un problème. Réessayez dans un instant.",
  ];
}

@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(HttpExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    let [status, message]: [number, string | string[]] =
      readUnexpected(exception);
    let errorName = HttpStatus[status] ?? "Error";

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const exceptionResponse = exception.getResponse();
      errorName = exception.name;

      if (typeof exceptionResponse === "string") {
        message = exceptionResponse;
      } else if (
        exceptionResponse &&
        typeof exceptionResponse === "object" &&
        "message" in exceptionResponse
      ) {
        const candidate = (exceptionResponse as { message: unknown }).message;
        if (Array.isArray(candidate) || typeof candidate === "string") {
          message = candidate as string | string[];
        }
        if (
          "error" in exceptionResponse &&
          typeof (exceptionResponse as { error: unknown }).error === "string"
        ) {
          errorName = (exceptionResponse as { error: string }).error;
        }
      }
    }

    const body: ErrorBody = {
      statusCode: status,
      message,
      error: errorName,
      path: request.originalUrl ?? request.url,
      timestamp: new Date().toISOString(),
    };

    if (status >= 500 || !(exception instanceof HttpException)) {
      this.logger.error(
        `${request.method} ${body.path} -> ${status} ${errorName}`,
        exception instanceof Error ? exception.stack : undefined,
      );
    } else {
      this.logger.warn(
        `${request.method} ${body.path} -> ${status} ${JSON.stringify(message)}`,
      );
    }

    response.status(status).json(body);
  }
}
