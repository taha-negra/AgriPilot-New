/**
 * Test e2e du flux d'authentification AgriSense.
 *
 * Suppose une base PostgreSQL accessible avec les variables d'env standard
 * (DB_HOST, DB_PASSWORD, DB_DATABASE, etc.). Cree un compte temporaire,
 * valide la chaine register -> login -> validation entree -> filter d'erreur,
 * puis nettoie le compte cree.
 */
import "reflect-metadata";
import { INestApplication, ValidationPipe } from "@nestjs/common";
import { Test } from "@nestjs/testing";
import request from "supertest";
import { DataSource } from "typeorm";
import { AppModule } from "../src/app.module";
import { HttpExceptionFilter } from "../src/common/filters/http-exception.filter";

describe("Auth flow (e2e)", () => {
  let app: INestApplication;
  let dataSource: DataSource;
  const testEmail = `e2e-test-${Date.now()}@agrisense.test`;
  const testPassword = "TestPass123";

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleRef.createNestApplication();
    app.useGlobalPipes(new ValidationPipe());
    app.useGlobalFilters(new HttpExceptionFilter());
    await app.init();

    dataSource = moduleRef.get(DataSource);
  });

  afterAll(async () => {
    if (dataSource?.isInitialized) {
      await dataSource.query(
        "DELETE FROM exploitant WHERE LOWER(email) = $1",
        [testEmail.toLowerCase()],
      );
    }
    if (app) {
      await app.close();
    }
  });

  it("POST /exploitants/login avec un mauvais mot de passe -> 401 standardise", async () => {
    const res = await request(app.getHttpServer())
      .post("/exploitants/login")
      .send({ email: "demo.campagne@agrisense.test", mot_de_passe: "wrong" })
      .expect(401);
    expect(res.body).toMatchObject({
      statusCode: 401,
      path: "/exploitants/login",
    });
    expect(res.body.timestamp).toBeDefined();
  });

  it("POST /exploitants avec email invalide -> 400 et messages explicites", async () => {
    const res = await request(app.getHttpServer())
      .post("/exploitants")
      .send({
        nom: "Test",
        prenom: "E2E",
        email: "pas-un-email",
        mot_de_passe: "abc",
      })
      .expect(400);
    expect(res.body.statusCode).toBe(400);
    expect(Array.isArray(res.body.message)).toBe(true);
    expect(res.body.message.join(" ")).toMatch(/e-mail/i);
    expect(res.body.message.join(" ")).toMatch(/mot de passe/i);
  });

  it("POST /exploitants cree un compte valide et renvoie l'utilisateur public", async () => {
    const res = await request(app.getHttpServer())
      .post("/exploitants")
      .send({
        nom: "E2E",
        prenom: "Test",
        email: testEmail,
        mot_de_passe: testPassword,
        telephone: "+212600000099",
      })
      .expect(201);
    expect(res.body.email).toBe(testEmail);
    expect(res.body.id_exploitant).toBeGreaterThan(0);
    // Le hash du mot de passe ne doit jamais sortir
    expect(res.body).not.toHaveProperty("mot_de_passe");
  });

  it("POST /exploitants/login avec les bonnes credentials -> JWT renvoye", async () => {
    const res = await request(app.getHttpServer())
      .post("/exploitants/login")
      .send({ email: testEmail, mot_de_passe: testPassword })
      .expect(201);
    expect(res.body.email).toBe(testEmail);
    expect(typeof res.body.access_token).toBe("string");
    expect(res.body.access_token.split(".").length).toBe(3); // JWT = 3 segments
  });

  it("sans connexion, l'API refuse de donner les donnees", async () => {
    for (const path of ["/exploitants", "/parcelles", "/ventes"]) {
      await request(app.getHttpServer()).get(path).expect(401);
    }
  });

  it("un compte ne voit que lui-meme", async () => {
    const api = request.agent(app.getHttpServer());
    const login = await api
      .post("/exploitants/login")
      .send({ email: testEmail, mot_de_passe: testPassword })
      .expect(201);
    const res = await api.get("/exploitants").expect(200);
    expect(res.body.map((user: any) => user.id_exploitant)).toEqual([
      login.body.id_exploitant,
    ]);
    const parcelles = await api.get("/parcelles").expect(200);
    expect(parcelles.body).toEqual([]);
  });
});
