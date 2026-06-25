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

@Catch()
export class HttpExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(HttpExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost): void {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let message: string | string[] = "Erreur interne du serveur.";
    let errorName = "InternalServerError";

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
    } else if (exception instanceof Error) {
      message = exception.message || message;
      errorName = exception.name || errorName;
    }

    const body: ErrorBody = {
      statusCode: status,
      message,
      error: errorName,
      path: request.originalUrl ?? request.url,
      timestamp: new Date().toISOString(),
    };

    if (status >= 500) {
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
