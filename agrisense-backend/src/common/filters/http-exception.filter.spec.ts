import {
  ArgumentsHost,
  BadRequestException,
  HttpException,
} from "@nestjs/common";
import { HttpExceptionFilter } from "./http-exception.filter";

function makeHost(
  method = "POST",
  url = "/test",
): {
  host: ArgumentsHost;
  res: { status: jest.Mock; json: jest.Mock };
} {
  const res: any = {};
  res.status = jest.fn().mockReturnValue(res);
  res.json = jest.fn().mockReturnValue(res);
  const req = { method, url, originalUrl: url };
  const host = {
    switchToHttp: () => ({
      getResponse: () => res,
      getRequest: () => req,
    }),
  } as unknown as ArgumentsHost;
  return { host, res };
}

describe("HttpExceptionFilter", () => {
  let filter: HttpExceptionFilter;

  beforeEach(() => {
    filter = new HttpExceptionFilter();
  });

  it("standardise une BadRequestException avec un message simple", () => {
    const { host, res } = makeHost("POST", "/exploitants");
    filter.catch(new BadRequestException("Email invalide"), host);
    expect(res.status).toHaveBeenCalledWith(400);
    const body = res.json.mock.calls[0][0];
    expect(body.statusCode).toBe(400);
    expect(body.message).toBe("Email invalide");
    // NestJS injecte error="Bad Request" dans la response object de BadRequestException
    expect(body.error).toBe("Bad Request");
    expect(body.path).toBe("/exploitants");
    expect(body.timestamp).toBeDefined();
  });

  it("preserve un tableau de messages (cas ValidationPipe)", () => {
    const { host, res } = makeHost();
    const validationError = new BadRequestException({
      message: ["email doit etre valide", "mot_de_passe trop court"],
      error: "Bad Request",
      statusCode: 400,
    });
    filter.catch(validationError, host);
    const body = res.json.mock.calls[0][0];
    expect(Array.isArray(body.message)).toBe(true);
    expect(body.message).toEqual([
      "email doit etre valide",
      "mot_de_passe trop court",
    ]);
  });

  it("transforme une Error non-HTTP en 500 sans rien dévoiler", () => {
    const { host, res } = makeHost();
    filter.catch(new Error("boom interne"), host);
    expect(res.status).toHaveBeenCalledWith(500);
    const body = res.json.mock.calls[0][0];
    expect(body.statusCode).toBe(500);
    expect(JSON.stringify(body)).not.toContain("boom interne");
    expect(body.message).toContain("Réessayez");
    expect(body).not.toHaveProperty("stack");
  });

  it.each([
    [{ code: "23505" }, 409, "déjà enregistrée"],
    [
      { code: "23505", constraint: "main_oeuvre_pkey" },
      409,
      "numéro d'identité",
    ],
    [{ code: "22003" }, 400, "trop grand"],
    [{ statusCode: 413 }, 413, "trop volumineux"],
  ])("explique un refus en français : %j", (cause, status, words) => {
    const { host, res } = makeHost();
    const refusal = Object.assign(
      new Error('duplicate key value violates "main_oeuvre_pkey"'),
      cause,
    );
    filter.catch(refusal, host);
    expect(res.status).toHaveBeenCalledWith(status);
    const body = res.json.mock.calls[0][0];
    expect(body.message).toContain(words);
    expect(JSON.stringify(body)).not.toContain("duplicate key");
  });

  it("gere une HttpException custom avec status arbitraire", () => {
    const { host, res } = makeHost();
    filter.catch(new HttpException("rate limited", 429), host);
    expect(res.status).toHaveBeenCalledWith(429);
    const body = res.json.mock.calls[0][0];
    expect(body.statusCode).toBe(429);
    expect(body.message).toBe("rate limited");
  });
});
