import { Logger, Module } from "@nestjs/common";
import { ConfigModule, ConfigService } from "@nestjs/config";
import { ScheduleModule } from "@nestjs/schedule";
import { TypeOrmModule } from "@nestjs/typeorm";
import { envValidationSchema } from "./config/env.validation";
import { AppController } from "./app.controller";
import { AppService } from "./app.service";
import { AccessControlModule } from "./common/auth/access-control.module";
import { readDateColumnsAsText } from "./common/utils/date-columns";
import { ExploitantModule } from "./exploitant/exploitant.module";
import { ExploitationModule } from "./exploitation/exploitation.module";
import { ParcelleModule } from "./parcelle/parcelle.module";
import { CultureModule } from "./culture/culture.module";
import { ItineraireModule } from "./itineraire/itineraire.module";
import { ParcelleCultureModule } from "./parcelle-culture/parcelle-culture.module";
import { PlanModule } from "./plan/plan.module";
import { OperationModule } from "./operation/operation.module";
import { MainOeuvreModule } from "./main-oeuvre/main-oeuvre.module";
import { FournisseurModule } from "./fournisseur/fournisseur.module";
import { EquipementModule } from "./equipement/equipement.module";
import { StockModule } from "./stock/stock.module";
import { SemenceModule } from "./semence/semence.module";
import { FertilisantModule } from "./fertilisant/fertilisant.module";
import { ProduitPhytoModule } from "./produit-phyto/produit-phyto.module";
import { ProductionModule } from "./production/production.module";
import { ClientModule } from "./client/client.module";
import { VenteModule } from "./vente/vente.module";
import { RecolteModule } from "./recolte/recolte.module";
import { LotRecolteModule } from "./lot-recolte/lot-recolte.module";
import { AnalyseEconomiqueModule } from "./analyse-economique/analyse-economique.module";
import { ChatbotModule } from "./chatbot/chatbot.module";
import { OperationMainOeuvreModule } from "./operation-main-oeuvre/operation-main-oeuvre.module";
import { OperationEquipementModule } from "./operation-equipement/operation-equipement.module";
import { OperationIntrantModule } from "./operation-intrant/operation-intrant.module";
import { MeteoModule } from "./meteo/meteo.module";
import { DashboardModule } from "./dashboard/dashboard.module";
import { GeoModule } from "./geo/geo.module";
import { SensorApiSourceModule } from "./sensor-api-source/sensor-api-source.module";
import { PdgSensorsModule } from "./pdg-sensors/pdg-sensors.module";

/**
 * Garde les connexions ouvertes deux minutes au lieu de dix secondes : en ouvrir
 * une vers la base distante coute plus d'une demi-seconde a chaque clic. Elles se
 * ferment ensuite, pour que la base puisse se mettre en veille.
 */
const OPEN_CONNECTIONS = {
  max: 10,
  idleTimeoutMillis: 2 * 60 * 1000,
  keepAlive: true,
};

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      validationSchema: envValidationSchema,
      validationOptions: { abortEarly: false },
    }),
    TypeOrmModule.forRootAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => {
        readDateColumnsAsText();
        const logger = new Logger("DatabaseConfig");
        const databaseUrl = config.get<string>("DATABASE_URL")?.trim();
        const dbSsl = config.get<boolean>("DB_SSL") === true;
        const sslRejectUnauthorized =
          config.get<boolean>("DB_SSL_REJECT_UNAUTHORIZED") === true;

        if (databaseUrl) {
          logger.log("Connexion PostgreSQL via DATABASE_URL.");
          return {
            type: "postgres" as const,
            url: databaseUrl,
            ssl: dbSsl
              ? {
                  rejectUnauthorized: sslRejectUnauthorized,
                }
              : false,
            synchronize: false,
            autoLoadEntities: false,
            extra: OPEN_CONNECTIONS,
          };
        }

        const password = config.get<string>("DB_PASSWORD");
        if (
          config.get<string>("NODE_ENV") === "production" &&
          password === "01102003"
        ) {
          logger.warn(
            "DB_PASSWORD utilise la valeur par defaut du dev local. Definir une valeur dans .env pour la production.",
          );
        }
        return {
          type: "postgres",
          host: config.get<string>("DB_HOST"),
          port: config.get<number>("DB_PORT"),
          username: config.get<string>("DB_USERNAME"),
          password,
          database: config.get<string>("DB_DATABASE"),
          synchronize: false,
          autoLoadEntities: false,
          extra: OPEN_CONNECTIONS,
        };
      },
    }),
    ScheduleModule.forRoot(),
    AccessControlModule,
    ExploitantModule,
    ExploitationModule,
    ParcelleModule,
    CultureModule,
    ItineraireModule,
    ParcelleCultureModule,
    PlanModule,
    OperationModule,
    MainOeuvreModule,
    FournisseurModule,
    EquipementModule,
    StockModule,
    SemenceModule,
    FertilisantModule,
    ProduitPhytoModule,
    ProductionModule,
    ClientModule,
    VenteModule,
    RecolteModule,
    LotRecolteModule,
    AnalyseEconomiqueModule,
    ChatbotModule,
    OperationMainOeuvreModule,
    OperationEquipementModule,
    OperationIntrantModule,
    MeteoModule,
    DashboardModule,
    GeoModule,
    SensorApiSourceModule,
    PdgSensorsModule,
  ],
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {}
