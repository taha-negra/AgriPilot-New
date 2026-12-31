import {
  Body,
  Controller,
  Get,
  INestApplication,
  Param,
  Post,
} from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { APP_GUARD, APP_INTERCEPTOR } from "@nestjs/core";
import { JwtModule, JwtService } from "@nestjs/jwt";
import { Test } from "@nestjs/testing";
import request from "supertest";
import { DataSource } from "typeorm";
import {
  AdminOnly,
  CurrentUserId,
  OwnedList,
  OwnedParams,
  Public,
  RequireOwned,
  SelfScoped,
  SharedData,
} from "./access.decorators";
import { JwtAuthGuard } from "./jwt-auth.guard";
import { OwnedListInterceptor } from "./owned-list.interceptor";
import { collectOwnedReferences } from "./owned-resources";
import { OwnershipGuard } from "./ownership.guard";
import { OwnershipService } from "./ownership.service";

const SECRET = "secret-de-test-suffisamment-long-0123456789";

// Le compte 1 possede la parcelle 10, l'exploitation 100 et le salarie AB1.
const OWNERS: Record<string, number> = {
  "parcelle:10": 1,
  "parcelle:20": 2,
  "exploitation:100": 1,
  "exploitation:200": 2,
  "mainOeuvre:AB1": 1,
  "mainOeuvre:ZZ9": 2,
};

/** Simule la requete UNION ALL construite par OwnershipService. */
const fakeDataSource = {
  query: jest.fn(async (sql: string, [owner, ...idLists]: any[]) =>
    [...sql.matchAll(/SELECT '(\w+)' AS resource/g)].flatMap(
      ([, resource], index) =>
        idLists[index]
          .filter((id: string) => OWNERS[`${resource}:${id}`] === owner)
          .map((id: string) => ({ resource, id })),
    ),
  ),
};

@Controller("parcelles")
@OwnedParams({ id: "parcelle" })
class ParcellesController {
  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll() {
    return [
      { id_parcelle: 10, id_exploitation: 100 },
      { id_parcelle: 20, id_exploitation: 200 },
      { id_parcelle: 30, id_exploitation: null },
    ];
  }

  @Get("ouverte")
  @Public()
  open() {
    return { ok: true };
  }

  @Get("commune")
  @SharedData()
  shared() {
    return { ok: true };
  }

  @Get("moi")
  @SelfScoped()
  me(@CurrentUserId() id: number) {
    return { id };
  }

  @Get("oubliee")
  undeclared() {
    return { fuite: true };
  }

  @Get(":id")
  findOne(@Param("id") id: string) {
    return { id };
  }

  @Post()
  @RequireOwned("body", "id_exploitation")
  create(@Body() body: unknown) {
    return body;
  }

  @Post("reinitialiser")
  @AdminOnly()
  reset() {
    return { fuite: true };
  }
}

describe("Protection de l'API", () => {
  let app: INestApplication;
  let token: string;
  let jwt: JwtService;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [JwtModule.register({ secret: SECRET })],
      controllers: [ParcellesController],
      providers: [
        OwnershipService,
        { provide: DataSource, useValue: fakeDataSource },
        { provide: ConfigService, useValue: { get: () => undefined } },
        { provide: APP_GUARD, useClass: JwtAuthGuard },
        { provide: APP_GUARD, useClass: OwnershipGuard },
        { provide: APP_INTERCEPTOR, useClass: OwnedListInterceptor },
      ],
    }).compile();
    app = moduleRef.createNestApplication({ logger: false });
    await app.init();
    jwt = moduleRef.get(JwtService);
    token = jwt.sign({ sub: 1 });
  });

  afterAll(() => app.close());

  const get = (path: string, bearer: string | null = token) => {
    const call = request(app.getHttpServer()).get(path);
    return bearer ? call.set("Authorization", `Bearer ${bearer}`) : call;
  };
  const post = (path: string, body: object) =>
    request(app.getHttpServer())
      .post(path)
      .set("Authorization", `Bearer ${token}`)
      .send(body);

  describe("connexion", () => {
    it("refuse une requete sans jeton, sauf route publique", async () => {
      await get("/parcelles/10", null).expect(401);
      await get("/parcelles", null).expect(401);
      await get("/parcelles/ouverte", null).expect(200);
    });

    it("signale une session refusee par l'en-tete WWW-Authenticate", async () => {
      const anonymous = await get("/parcelles/10", null).expect(401);
      const invalid = await get("/parcelles/10", "n-importe-quoi").expect(401);
      expect(anonymous.headers["www-authenticate"]).toBe("Bearer");
      expect(invalid.headers["www-authenticate"]).toBe("Bearer");
      const foreign = await get("/parcelles/20").expect(404);
      expect(foreign.headers["www-authenticate"]).toBeUndefined();
    });

    it("refuse un jeton falsifie, expire ou sans compte", async () => {
      const forged = new JwtService({ secret: "un-autre-secret" });
      await get("/parcelles/10", forged.sign({ sub: 1 })).expect(401);
      await get(
        "/parcelles/10",
        jwt.sign({ sub: 1 }, { expiresIn: -1 }),
      ).expect(401);
      await get("/parcelles/10", jwt.sign({ email: "a@b.c" })).expect(401);
      await get("/parcelles/10", "n-importe-quoi").expect(401);
    });

    it("accepte aussi le cookie de session", async () => {
      await request(app.getHttpServer())
        .get("/parcelles/10")
        .set("Cookie", `autre=1; filahapilot_session=${token}`)
        .expect(200);
      await request(app.getHttpServer())
        .get("/parcelles/10")
        .set("Cookie", `faux_filahapilot_session=${token}`)
        .expect(401);
    });
  });

  describe("appartenance", () => {
    it("donne acces a ses donnees, pas a celles des autres", async () => {
      await get("/parcelles/10").expect(200);
      await get("/parcelles/20").expect(404);
    });

    it("repond pareil pour une donnee d'autrui et une donnee absente", async () => {
      const foreign = await get("/parcelles/20");
      const missing = await get("/parcelles/999");
      expect(foreign.status).toBe(missing.status);
      expect(foreign.body.message).toBe(missing.body.message);
    });

    it("refuse un identifiant mal forme", async () => {
      await get("/parcelles/abc").expect(400);
      await get("/parcelles/-10").expect(400);
      await get("/parcelles/0").expect(404);
    });

    it("filtre les listes, lignes sans proprietaire comprises", async () => {
      const res = await get("/parcelles").expect(200);
      expect(res.body).toEqual([{ id_parcelle: 10, id_exploitation: 100 }]);
    });

    it("verifie les identifiants du body, meme imbriques", async () => {
      await post("/parcelles", { id_exploitation: 100 }).expect(201);
      await post("/parcelles", { id_exploitation: 200 }).expect(404);
      await post("/parcelles", { id_exploitation: "200" }).expect(404);
      await post("/parcelles", {
        id_exploitation: 100,
        lignes: [{ details: { cin: "ZZ9" } }],
      }).expect(404);
      await post("/parcelles", {
        id_exploitation: 100,
        main_oeuvre_cins: ["AB1", "ZZ9"],
      }).expect(404);
    });

    it("exige l'identifiant du proprietaire a la creation", async () => {
      await post("/parcelles", { nom: "A" }).expect(400);
      await post("/parcelles", { id_exploitation: null }).expect(400);
    });

    it("ignore un identifiant de query qui n'ouvre aucun droit", async () => {
      await get("/parcelles/20?id_exploitation=100").expect(404);
      await get("/parcelles/10?id_exploitation=200").expect(404);
    });
  });

  describe("cas particuliers", () => {
    it("refuse une route sans regle d'acces", async () => {
      await get("/parcelles/oubliee").expect(403);
      await get("/parcelles/oubliee?id_exploitation=100").expect(403);
    });

    it("refuse les actions touchant tous les comptes", async () => {
      await post("/parcelles/reinitialiser", {}).expect(403);
    });

    it("laisse passer donnees communes et donnees du compte", async () => {
      await get("/parcelles/commune").expect(200);
      const res = await get("/parcelles/moi").expect(200);
      expect(res.body).toEqual({ id: 1 });
    });
  });
});

describe("collectOwnedReferences", () => {
  it("reconnait les differentes ecritures d'un meme champ", () => {
    expect(
      collectOwnedReferences({
        idParcelle: 1,
        parcelleId: "2",
        id_parcelle: 3,
      }),
    ).toEqual([
      { resource: "parcelle", id: "1" },
      { resource: "parcelle", id: "2" },
      { resource: "parcelle", id: "3" },
    ]);
  });

  it("ignore les champs vides et les references communes", () => {
    expect(
      collectOwnedReferences({
        id_plan: null,
        id_parcelle: "",
        id_stock: 0,
        id_culture: 5,
        id_materiel_reference: 7,
      }),
    ).toEqual([]);
  });

  it("refuse les valeurs qui contourneraient le controle", () => {
    for (const value of [true, {}, "12abc", 1.5, -1]) {
      expect(() => collectOwnedReferences({ id_parcelle: value })).toThrow(
        "Identifiant invalide.",
      );
    }
  });

  it("lit les identifiants repetes ou places dans un tableau", () => {
    expect(collectOwnedReferences({ id_parcelle: ["1", ["2"]] })).toEqual([
      { resource: "parcelle", id: "1" },
      { resource: "parcelle", id: "2" },
    ]);
  });
});
