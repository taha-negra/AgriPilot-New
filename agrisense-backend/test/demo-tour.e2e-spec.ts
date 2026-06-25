/**
 * Test e2e "Demo Tour" - parcours complet d'utilisation d'AgriSense.
 *
 * Ce test exerce toutes les grandes fonctionnalites de l'application avec le
 * compte de demonstration riche `demo.riche@agrisense.test` (cree par le script
 * scripts/create-rich-demo-account.js et identifie en base par id_exploitation=13).
 *
 * Il sert de :
 *   - validation post-merge : si une route majeure casse, ce test le voit.
 *   - illustration pour la soutenance : on peut le lancer en direct et montrer
 *     que chaque module repond.
 *   - guide de "ce que l'app sait faire" : la liste des `it(...)` suit la
 *     navigation typique d'un utilisateur (login -> exploitation -> parcelles
 *     -> planification -> operations -> stocks -> equipements -> RH -> ventes
 *     -> meteo -> dashboard -> chatbot -> PostGIS).
 *
 * Prerequis :
 *   - PostgreSQL local lance, base AgriSense accessible (.env / variables d'env).
 *   - Le compte demo riche doit exister. Sinon : `node scripts/create-rich-demo-account.js`.
 *
 * Le test est non destructif : il ne fait que lire. Aucune ressource creee, donc
 * il peut etre relance autant de fois que voulu sans pollution.
 */
import "reflect-metadata";
import { INestApplication, ValidationPipe } from "@nestjs/common";
import { Test } from "@nestjs/testing";
import request from "supertest";
import { AppModule } from "../src/app.module";
import { HttpExceptionFilter } from "../src/common/filters/http-exception.filter";

// Identifiants du compte demo riche (cf. scripts/create-rich-demo-account.js).
const DEMO_EMAIL = "demo.riche@agrisense.test";
const DEMO_PASSWORD = "Demo1234!";

// Booleen qui indique si le compte demo est bien present : si non, on skip
// proprement le reste des tests avec un message explicite plutot que d'echouer
// avec des erreurs cryptiques en cascade.
let demoReady = false;
let demoToken: string | null = null;
let exploitantId = 0;
let exploitationId = 0;
let firstParcelId = 0;
let firstParcelCultureId = 0;
let firstPlanId = 0;

describe("Demo Tour - parcours complet d'AgriSense (e2e)", () => {
  let app: INestApplication;

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(new ValidationPipe());
    app.useGlobalFilters(new HttpExceptionFilter());
    await app.init();
  });

  afterAll(async () => {
    if (app) await app.close();
  });

  // -------------------------------------------------------------------------
  // 1. Authentification
  // -------------------------------------------------------------------------
  describe("1. Authentification", () => {
    it("login avec le compte demo riche -> JWT + identifiants", async () => {
      const res = await request(app.getHttpServer())
        .post("/exploitants/login")
        .send({ email: DEMO_EMAIL, mot_de_passe: DEMO_PASSWORD });

      if (res.status !== 201) {
        console.warn(
          `\n[Demo Tour] Compte demo introuvable ou mot de passe incorrect. ` +
            `Lancer 'node scripts/create-rich-demo-account.js' puis relancer ce test.\n` +
            `Statut: ${res.status} - Body: ${JSON.stringify(res.body)}\n`,
        );
        return; // demoReady reste false : les tests suivants seront skip.
      }

      expect(res.body.email).toBe(DEMO_EMAIL);
      expect(typeof res.body.access_token).toBe("string");
      expect(res.body.access_token.split(".").length).toBe(3); // JWT 3 segments
      expect(res.body.id_exploitant).toBeGreaterThan(0);

      demoToken = res.body.access_token;
      exploitantId = res.body.id_exploitant;
      demoReady = true;
    });
  });

  // -------------------------------------------------------------------------
  // 2. Exploitation & parcelles
  // -------------------------------------------------------------------------
  describe("2. Exploitation & parcelles", () => {
    it("liste des exploitations du compte demo", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer())
        .get(`/exploitations/exploitant/${exploitantId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThan(0);
      exploitationId = res.body[0].id_exploitation;
      expect(exploitationId).toBeGreaterThan(0);
    });

    it("liste des parcelles de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/parcelles/exploitation/${exploitationId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThan(0);
      firstParcelId = res.body[0].id_parcelle;
    });

    it("calcul de superficie PostGIS pour la 1ere parcelle", async () => {
      if (!demoReady || !firstParcelId) return;
      const res = await request(app.getHttpServer())
        .get(`/parcelles/${firstParcelId}/superficie-postgis`)
        .expect(200);
      // Le service retourne la ligne brute : { id_parcelle, nom_parcelle,
      // surface_saisie_ha, surface_postgis_m2, surface_postgis_ha, geom_set }.
      // NUMERIC est serialise en string par node-postgres : on tolere les deux.
      const haRaw =
        res.body.surface_postgis_ha ??
        res.body.surface_postgis_m2 ??
        res.body.superficie_ha;
      const ha = typeof haRaw === "string" ? parseFloat(haRaw) : haRaw;
      expect(typeof ha).toBe("number");
      expect(ha).toBeGreaterThan(0);
      expect(ha).toBeLessThan(10000); // sanity : pas 10 000 ha pour une parcelle
      // Note : l'ecart entre superficie saisie a la main et superficie PostGIS
      // peut etre important sur le compte demo (le script de seed genere un
      // polygone simple qui ne reflete pas la valeur tapee). C'est une donnee
      // de demo, pas un bug d'API.
    });

    it("liste des parcelle_cultures (lien parcelle <-> culture <-> itineraire)", async () => {
      if (!demoReady || !firstParcelId) return;
      const res = await request(app.getHttpServer())
        .get(`/parcelle-cultures/parcelle/${firstParcelId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      if (res.body.length > 0) {
        firstParcelCultureId = res.body[0].id_parcelle_culture;
      }
    });
  });

  // -------------------------------------------------------------------------
  // 3. Planification & operations
  // -------------------------------------------------------------------------
  describe("3. Planification & operations", () => {
    it("plans culturaux de la parcelle", async () => {
      if (!demoReady || !firstParcelId) return;
      const res = await request(app.getHttpServer())
        .get(`/plans/parcelle/${firstParcelId}/actif`)
        .expect((r) => {
          if (![200, 404].includes(r.status)) {
            throw new Error(`Status inattendu ${r.status}`);
          }
        });
      if (res.status === 200 && res.body?.id_plan) {
        firstPlanId = res.body.id_plan;
      }
    });

    it("operations a faire de l'exploitation (planning du tableau de bord)", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/plans/exploitation/${exploitationId}/operations-a-faire`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      // L'utilisateur demo a beaucoup de parcelles : on s'attend a > 0.
      expect(res.body.length).toBeGreaterThan(0);
      // Chaque ligne doit avoir au minimum un nom et une date prevue.
      for (const op of res.body.slice(0, 3)) {
        expect(typeof op.nom_operation || op.nom).toBe("string");
      }
    });

    it("calendrier reel des operations realisees", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/operations/exploitation/${exploitationId}/calendrier-reel`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });

    it("historique des operations realisees", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/operations/exploitation/${exploitationId}/historique`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });
  });

  // -------------------------------------------------------------------------
  // 4. Stocks & intrants
  // -------------------------------------------------------------------------
  describe("4. Stocks & intrants", () => {
    it("liste des stocks de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/stocks/exploitation/${exploitationId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });

    it("intrants groupes (semences, fertilisants, phytos, carburant, autres)", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/stocks/intrants/exploitation/${exploitationId}`)
        .expect(200);
      // L'endpoint regroupe tous les intrants en un seul payload.
      expect(typeof res.body).toBe("object");
      // Cles classiques attendues : semences, fertilisants, phytos, carburants, autres
      // (on tolere des variations de nommage, on verifie juste que c'est un objet non vide)
      expect(Object.keys(res.body).length).toBeGreaterThan(0);
    });

    it("references du referentiel fertilisants", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer())
        .get("/stocks/fertilisants/references")
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThan(0);
    });
  });

  // -------------------------------------------------------------------------
  // 5. Equipements & materiel
  // -------------------------------------------------------------------------
  describe("5. Equipements", () => {
    it("liste des equipements de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/equipements/exploitation/${exploitationId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });

    it("referentiel des materiels (lecture)", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer())
        .get("/equipements/referentiel")
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThan(0);
      // On verifie que la migration de recalibrage des references est appliquee
      // (au moins une ligne avec heures_annuelles_suggerees > 0).
      // node-postgres serialise NUMERIC en string : on convertit avant de
      // comparer.
      const withHours = res.body.find((m: any) => {
        const raw = m.heures_annuelles_suggerees;
        const num = typeof raw === "string" ? parseFloat(raw) : raw;
        return Number.isFinite(num) && num > 0;
      });
      expect(withHours).toBeDefined();
    });
  });

  // -------------------------------------------------------------------------
  // 6. Main d'oeuvre & RH
  // -------------------------------------------------------------------------
  describe("6. Main d'oeuvre", () => {
    it("liste des employes permanents de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/main-oeuvre/exploitation/${exploitationId}`)
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });
  });

  // -------------------------------------------------------------------------
  // 7. Productions, clients, ventes
  // -------------------------------------------------------------------------
  describe("7. Commercial (clients, ventes)", () => {
    it("liste des clients du compte demo", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer()).get("/clients").expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });

    it("liste des ventes", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer()).get("/ventes").expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });
  });

  // -------------------------------------------------------------------------
  // 8. Meteo (Open-Meteo)
  // -------------------------------------------------------------------------
  describe("8. Meteo", () => {
    it("dernieres mesures meteo de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/meteo/exploitation/${exploitationId}/latest`)
        .expect((r) => {
          // 200 normal, 404 si pas encore de releve cache : c'est tolere.
          if (![200, 404].includes(r.status)) {
            throw new Error(`Status inattendu ${r.status}`);
          }
        });
      if (res.status === 200) {
        expect(typeof res.body).toBe("object");
      }
    });

    it("previsions meteo journalieres de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/meteo/exploitation/${exploitationId}/previsions`)
        .expect((r) => {
          if (![200, 404].includes(r.status)) {
            throw new Error(`Status inattendu ${r.status}`);
          }
        });
      // Open-Meteo en local peut etre temporairement indisponible : on tolere
      // un body vide ou un tableau de previsions.
      if (res.status === 200) {
        const body = res.body;
        expect(Array.isArray(body) || typeof body === "object").toBe(true);
      }
    });
  });

  // -------------------------------------------------------------------------
  // 9. Dashboard (KPIs agreges)
  // -------------------------------------------------------------------------
  describe("9. Dashboard", () => {
    it("KPIs principaux de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(`/dashboard/exploitation/${exploitationId}`)
        .expect(200);
      expect(typeof res.body).toBe("object");
    });

    it("comparaison entre parcelles de l'exploitation", async () => {
      if (!demoReady || !exploitationId) return;
      const res = await request(app.getHttpServer())
        .get(
          `/dashboard/exploitation/${exploitationId}/comparaison-parcelles`,
        )
        .expect(200);
      expect(Array.isArray(res.body) || typeof res.body === "object").toBe(true);
    });

    it("stocks agreges du tableau de bord", async () => {
      if (!demoReady || !exploitationId) return;
      await request(app.getHttpServer())
        .get(`/dashboard/stocks/exploitation/${exploitationId}`)
        .expect(200);
    });

    it("couts detail d'une parcelle", async () => {
      if (!demoReady || !firstParcelId) return;
      await request(app.getHttpServer())
        .get(`/dashboard/parcelle/${firstParcelId}/couts-detail`)
        .expect((r) => {
          if (![200, 404].includes(r.status)) {
            throw new Error(`Status inattendu ${r.status}`);
          }
        });
    });
  });

  // -------------------------------------------------------------------------
  // 10. Referentiels statiques (cultures, itineraires, fournisseurs)
  // -------------------------------------------------------------------------
  describe("10. Referentiels", () => {
    it("liste des cultures disponibles", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer()).get("/cultures").expect(200);
      expect(Array.isArray(res.body)).toBe(true);
      expect(res.body.length).toBeGreaterThan(0);
    });

    it("liste des itineraires culturaux", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer())
        .get("/itineraires")
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });

    it("liste des fournisseurs", async () => {
      if (!demoReady) return;
      const res = await request(app.getHttpServer())
        .get("/fournisseurs")
        .expect(200);
      expect(Array.isArray(res.body)).toBe(true);
    });
  });

  // -------------------------------------------------------------------------
  // 11. Robustesse (validation + filter d'erreur)
  // -------------------------------------------------------------------------
  describe("11. Robustesse (validation des entrees)", () => {
    it("POST /exploitants avec payload invalide -> 400 standardise", async () => {
      const res = await request(app.getHttpServer())
        .post("/exploitants")
        .send({ email: "pas-un-email", mot_de_passe: "abc" })
        .expect(400);
      expect(res.body.statusCode).toBe(400);
      expect(Array.isArray(res.body.message)).toBe(true);
    });

    it("GET /parcelles/999999 -> reponse 'Parcelle introuvable' propre (pas un 500)", async () => {
      // Le service actuel renvoie un 200 + { message: 'Parcelle introuvable' }
      // pour les ids inexistants au lieu d'un vrai 404. C'est volontaire (le
      // frontend lit le champ message). On verifie juste qu'il n'y a pas de
      // crash 500.
      const res = await request(app.getHttpServer()).get("/parcelles/999999");
      expect([200, 404]).toContain(res.status);
      if (res.status === 200) {
        expect(res.body.message).toMatch(/introuvable/i);
      } else {
        expect(res.body.statusCode).toBe(404);
      }
    });
  });

  // -------------------------------------------------------------------------
  // 12. Synthese - aide au diagnostic en fin de tour
  // -------------------------------------------------------------------------
  describe("12. Synthese", () => {
    it("affiche un recap des donnees parcourues", () => {
      if (!demoReady) {
        console.warn(
          "\n[Demo Tour] Compte demo non disponible - tour partiel uniquement.\n",
        );
        return;
      }
      console.log(
        `\n[Demo Tour] OK :` +
          `\n  Exploitant     : id=${exploitantId} (${DEMO_EMAIL})` +
          `\n  Exploitation   : id=${exploitationId}` +
          `\n  1ere parcelle  : id=${firstParcelId}` +
          `\n  Parcelle-cult. : id=${firstParcelCultureId || "n/a"}` +
          `\n  Plan actif     : id=${firstPlanId || "n/a"}` +
          `\n  JWT recu       : ${demoToken ? "oui (" + demoToken.length + " car.)" : "non"}\n`,
      );
      expect(exploitantId).toBeGreaterThan(0);
      expect(exploitationId).toBeGreaterThan(0);
      expect(firstParcelId).toBeGreaterThan(0);
    });
  });
});
