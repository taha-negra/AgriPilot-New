import {
  Body,
  Controller,
  Delete,
  Get,
  HttpException,
  Post,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { APP_GUARD, APP_INTERCEPTOR } from "@nestjs/core";
import { JwtModule, JwtService } from "@nestjs/jwt";
import type { NestExpressApplication } from "@nestjs/platform-express";
import { Test } from "@nestjs/testing";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import request from "supertest";
import { envValidationSchema } from "../config/env.validation";
import { Public, SharedData } from "./auth/access.decorators";
import { JwtAuthGuard } from "./auth/jwt-auth.guard";
import {
  AllowedInDemo,
  HiddenInDemo,
  IsDemo,
  ReadOnlyGuard,
  readOnlyAccounts,
} from "./auth/read-only";
import { Limited, LimitsInterceptor, visitorAddress } from "./limits/limits";
import {
  assertPublicHost,
  isInternalAddress,
  PUBLIC_ONLY,
} from "./utils/public-address";
import { serveInterface } from "./web/interface";

@Controller("essai")
@SharedData()
class TrialController {
  @Get()
  read(@IsDemo() isDemo: boolean) {
    return { isDemo };
  }

  @Get("cache")
  @HiddenInDemo()
  hidden() {
    return { ok: true };
  }

  @Post()
  write() {
    return { ok: true };
  }

  @Delete()
  erase() {
    return { ok: true };
  }

  @Post("apercu")
  @AllowedInDemo((call) => call.body?.preview === true)
  preview() {
    return { ok: true };
  }

  @Post("connexion")
  @Public()
  @Limited({
    max: 3,
    minutes: 15,
    key: (call) => `${visitorAddress(call)} ${call.body?.nom}`,
    except: "success",
    message: "Trop d’essais.",
  })
  signIn(@Body() body: { juste?: boolean }) {
    if (!body.juste) throw new HttpException("Mot de passe incorrect", 401);
    return { ok: true };
  }

  @Post("question")
  @Public()
  @Limited({
    max: 2,
    minutes: 60,
    key: visitorAddress,
    except: "failure",
    message: "Trop de questions.",
  })
  ask(@Body() body: { panne?: boolean }) {
    if (body.panne) throw new HttpException("Assistant en panne", 503);
    return { ok: true };
  }
}

describe("Mise en ligne", () => {
  let app: NestExpressApplication;
  let folder: string;
  let visitor: string;
  let farmer: string;
  const environment = process.env.NODE_ENV;

  beforeEach(async () => {
    folder = mkdtempSync(join(tmpdir(), "agripilot-interface-"));
    writeFileSync(join(folder, "index.html"), "<title>AgriPilot</title>");
    writeFileSync(join(folder, "main.dart.js"), "demarrer()");
    writeFileSync(join(folder, "logo.png"), "image");

    const moduleRef = await Test.createTestingModule({
      imports: [JwtModule.register({ secret: "secret-de-test-0123456789" })],
      controllers: [TrialController],
      providers: [
        {
          provide: ConfigService,
          useValue: { get: () => "vitrine@exemple.test, demo*@exemple.test" },
        },
        { provide: APP_GUARD, useClass: JwtAuthGuard },
        { provide: APP_GUARD, useClass: ReadOnlyGuard },
        { provide: APP_INTERCEPTOR, useClass: LimitsInterceptor },
      ],
    }).compile();
    app = moduleRef.createNestApplication<NestExpressApplication>({
      logger: false,
    });
    expect(serveInterface(app, folder)).toBe(true);
    // Ouvert une seule fois : sinon chaque demande ouvre puis ferme le serveur,
    // et coupe celles lancees en meme temps.
    await app.listen(0);
    const jwt = moduleRef.get(JwtService);
    visitor = jwt.sign({ sub: 1, email: "Vitrine@exemple.test" });
    farmer = jwt.sign({ sub: 2, email: "ferme@exemple.test" });
  });

  afterEach(async () => {
    process.env.NODE_ENV = environment;
    await app.close();
    rmSync(folder, { recursive: true, force: true });
  });

  const server = () => request(app.getHttpServer());
  const as = (token: string) => ({ Authorization: `Bearer ${token}` });

  describe("compte de demonstration", () => {
    it("lit tout, n'enregistre rien", async () => {
      const read = await server().get("/essai").set(as(visitor)).expect(200);
      expect(read.body).toEqual({ isDemo: true });
      const refused = await server()
        .post("/essai")
        .set(as(visitor))
        .expect(403);
      expect(refused.body.message).toContain("Compte de démonstration");
      await server().delete("/essai").set(as(visitor)).expect(403);
      await server().get("/essai/cache").set(as(visitor)).expect(403);
    });

    it("garde les actions qui n'enregistrent rien", async () => {
      const preview = (body: object) =>
        server().post("/essai/apercu").set(as(visitor)).send(body);
      await preview({ preview: true }).expect(201);
      await preview({ preview: "true" }).expect(403);
      await preview({}).expect(403);
    });

    it("ne change rien pour les autres comptes", async () => {
      const read = await server().get("/essai").set(as(farmer)).expect(200);
      expect(read.body).toEqual({ isDemo: false });
      await server().post("/essai").set(as(farmer)).expect(201);
      await server().delete("/essai").set(as(farmer)).expect(200);
      await server().get("/essai/cache").set(as(farmer)).expect(200);
      await server().post("/essai/apercu").set(as(farmer)).expect(201);
    });

    it("reconnait les adresses de la liste, entieres", () => {
      const isDemo = readOnlyAccounts("a.b@x.test, demo*@x.test,");
      expect(isDemo("A.B@x.test")).toBe(true);
      expect(isDemo("demo-12@x.test")).toBe(true);
      expect(isDemo("aXb@x.test")).toBe(false);
      expect(isDemo("a.b@x.test.fr")).toBe(false);
      expect(isDemo(undefined)).toBe(false);
      expect(readOnlyAccounts("")("a.b@x.test")).toBe(false);
      expect(readOnlyAccounts(undefined)("a.b@x.test")).toBe(false);
    });
  });

  describe("limites", () => {
    const signIn = (body: object, address = "") =>
      server().post("/essai/connexion").set("X-Real-IP", address).send(body);

    it("arrete les essais de mot de passe, meme lances ensemble", async () => {
      const answers = await Promise.all(
        Array.from({ length: 8 }, () => signIn({ nom: "a" })),
      );
      const codes = answers.map((answer) => answer.status).sort();
      expect(codes).toEqual([401, 401, 401, 429, 429, 429, 429, 429]);
      const refused = await signIn({ nom: "a", juste: true }).expect(429);
      expect(refused.body.message).toBe("Trop d’essais.");
      expect(Number(refused.headers["retry-after"])).toBeGreaterThan(800);
      await signIn({ nom: "b", juste: true }).expect(201);
    });

    it("ne compte pas les connexions reussies", async () => {
      for (let i = 0; i < 6; i += 1) {
        await signIn({ nom: "a", juste: true }).expect(201);
      }
    });

    it("ne compte pas les questions restees sans reponse", async () => {
      const ask = (body = {}) => server().post("/essai/question").send(body);
      for (let i = 0; i < 4; i += 1) await ask({ panne: true }).expect(503);
      await ask().expect(201);
      await ask().expect(201);
      await ask().expect(429);
    });

    it("recommence a compter apres le delai", async () => {
      for (let i = 0; i < 3; i += 1) await signIn({ nom: "a" }).expect(401);
      await signIn({ nom: "a" }).expect(429);
      const later = Date.now() + 16 * 60_000;
      const clock = jest.spyOn(Date, "now").mockReturnValue(later);
      try {
        await signIn({ nom: "a" }).expect(401);
      } finally {
        clock.mockRestore();
      }
    });

    it("ne croit l'adresse donnee par l'hebergeur qu'en ligne", async () => {
      for (let i = 0; i < 3; i += 1) {
        await signIn({ nom: "a" }, `9.9.9.${i}`).expect(401);
      }
      await signIn({ nom: "a" }, "9.9.9.9").expect(429);
      process.env.NODE_ENV = "production";
      await signIn({ nom: "a" }, "9.9.9.9").expect(401);
    });
  });

  describe("interface", () => {
    it("affiche l'application a toutes les adresses ouvertes a la main", async () => {
      for (const path of ["/", "/essai", "/n-importe-quoi"]) {
        const page = await server()
          .get(path)
          .set("Accept", "text/html,application/xhtml+xml,*/*;q=0.8")
          .expect(200);
        expect(page.text).toContain("AgriPilot");
        expect(page.headers["cache-control"]).toBe("no-cache");
      }
    });

    it("laisse l'API repondre a l'application", async () => {
      await server().get("/essai").expect(401);
      await server().get("/essai").set(as(farmer)).expect(200);
      await server().get("/n-importe-quoi").expect(404);
    });

    it("fait verifier les programmes, garde les images", async () => {
      const code = await server().get("/main.dart.js").expect(200);
      expect(code.headers["cache-control"]).toBe("no-cache");
      await server()
        .get("/main.dart.js")
        .set("If-None-Match", code.headers.etag)
        .expect(304);
      const image = await server().get("/logo.png").expect(200);
      expect(image.headers["cache-control"]).toBe("public, max-age=86400");
    });

    it("ne sert rien sans interface compilee", () => {
      expect(serveInterface(app, join(folder, "absent"))).toBe(false);
    });
  });
});

describe("Adresses saisies par l'utilisateur", () => {
  it("refuse le reseau interne", () => {
    for (const address of [
      "127.0.0.1",
      "10.1.2.3",
      "172.20.0.1",
      "192.168.1.1",
      "169.254.169.254",
      "100.64.0.1",
      "0.0.0.0",
      "::1",
      "fd12::1",
      "fe80::1",
      "::ffff:127.0.0.1",
    ]) {
      expect([address, isInternalAddress(address)]).toEqual([address, true]);
    }
    for (const address of ["8.8.8.8", "172.32.0.1", "2606:4700::1111"]) {
      expect([address, isInternalAddress(address)]).toEqual([address, false]);
    }
  });

  it("refuse aussi les autres ecritures d'une adresse interne", () => {
    for (const url of [
      "http://127.0.0.1/",
      "http://2130706433/",
      "http://0x7f.1/",
      "http://[::1]/",
    ]) {
      expect(() => assertPublicHost(new URL(url).hostname)).toThrow();
      expect(() =>
        PUBLIC_ONLY.beforeRedirect({ hostname: new URL(url).hostname }),
      ).toThrow();
    }
    expect(() => assertPublicHost("api.exemple.fr")).not.toThrow();
  });

  it("refuse un nom qui mene au reseau interne", async () => {
    const lookup = (PUBLIC_ONLY.httpAgent as any).options.lookup;
    for (const all of [true, false]) {
      const error = await new Promise((resolve) =>
        lookup("localhost", { all }, resolve),
      );
      expect(error).toBeInstanceOf(Error);
    }
  });
});

describe("Reglages de mise en ligne", () => {
  const check = (settings: Record<string, string>) =>
    envValidationSchema.validate(
      { JWT_SECRET: "x".repeat(32), ...settings },
      { abortEarly: false },
    );
  const online = {
    NODE_ENV: "production",
    DATABASE_URL: "postgresql://a:b@exemple.test/base",
    SENSOR_API_ENCRYPTION_KEY: "y".repeat(24),
  };

  it("se contente de l'adresse de la base", () => {
    expect(check(online).error).toBeUndefined();
    expect(check({ ...online, DATABASE_URL: "" }).error?.message).toContain(
      "DB_PASSWORD",
    );
    expect(check({}).error?.message).toContain("DB_PASSWORD");
    expect(check({ DB_PASSWORD: "p" }).error).toBeUndefined();
  });

  it("exige une vraie cle de chiffrement en ligne seulement", () => {
    const { SENSOR_API_ENCRYPTION_KEY: _key, ...without } = online;
    expect(check(without).error?.message).toContain(
      "SENSOR_API_ENCRYPTION_KEY",
    );
    const local = check({ DB_PASSWORD: "p" });
    expect(local.value.SENSOR_API_ENCRYPTION_KEY).toHaveLength(39);
  });
});
