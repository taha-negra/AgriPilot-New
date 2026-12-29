import "reflect-metadata";
import { ValidationPipe } from "@nestjs/common";
import { ConfigService } from "@nestjs/config";
import { NestFactory } from "@nestjs/core";
import { DocumentBuilder, SwaggerModule } from "@nestjs/swagger";
import { json, urlencoded } from "express";
import { AppModule } from "./app.module";
import { HttpExceptionFilter } from "./common/filters/http-exception.filter";

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.use(json({ limit: "5mb" }));
  app.use(urlencoded({ extended: true, limit: "5mb" }));
  const config = app.get(ConfigService);
  const corsOrigin = config.get<string>("CORS_ORIGIN") ?? "*";
  app.enableCors({
    origin: corsOrigin.includes(",")
      ? corsOrigin.split(",").map((origin) => origin.trim())
      : corsOrigin,
    credentials: true,
    exposedHeaders: ["WWW-Authenticate"],
  });

  // ValidationPipe sans `whitelist` ni `transform` global.
  //
  // IMPORTANT : ne PAS activer `whitelist: true` tant que tous les DTOs
  // (operation, stock, equipement, main-oeuvre, ...) n'ont pas ete decores
  // avec class-validator. Sinon, `whitelist` strip silencieusement toutes
  // les proprietes non decorees, et le service recoit un objet vide :
  //   - POST /operations  -> "La parcelle est obligatoire."
  //   - POST /equipements -> "Type de materiel introuvable."
  //   - POST /main-oeuvre -> "Indiquez si le salarie est declare a la CNSS."
  //   - POST /stocks/achats/* -> "La quantite doit etre strictement positif"
  // Ces erreurs venaient d'un seul interrupteur dans main.ts.
  //
  // Les DTOs qui possedent deja des decorateurs (exploitant, exploitation,
  // parcelle) restent valides; les autres passent intacts.
  app.useGlobalPipes(new ValidationPipe());

  app.useGlobalFilters(new HttpExceptionFilter());

  const swaggerConfig = new DocumentBuilder()
    .setTitle("AgriPilot API")
    .setDescription(
      "API REST agricole pour exploitations, parcelles, operations, stocks, meteo et chatbot.",
    )
    .setVersion("1.0.0")
    .addBearerAuth()
    .addSecurityRequirements("bearer")
    .build();

  const document = SwaggerModule.createDocument(app, swaggerConfig);
  SwaggerModule.setup("api-docs", app, document);

  const port = config.get<number>("PORT") ?? 3002;
  const server = await app.listen(port);
  // Node coupe une connexion au bout de 5 s sans demande. L'application et les
  // hébergeurs la réutilisent plus longtemps, et tombaient parfois sur une
  // connexion déjà fermée.
  server.keepAliveTimeout = 65_000;
  server.headersTimeout = 66_000;
  console.log(`AgriPilot API running on http://localhost:${port}/api-docs`);
}

bootstrap();
