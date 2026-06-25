import { Module } from "@nestjs/common";
import {
  AnalyseEconomiqueAliasController,
  AnalyseEconomiqueController,
  GestionEconomiqueMargesController,
  GestionEconomiqueParcellesController,
  MainOeuvrePermanenteController,
} from "./analyse-economique.controller";
import { AnalyseEconomiqueService } from "./analyse-economique.service";

@Module({
  controllers: [
    AnalyseEconomiqueController,
    AnalyseEconomiqueAliasController,
    MainOeuvrePermanenteController,
    GestionEconomiqueMargesController,
    GestionEconomiqueParcellesController,
  ],
  providers: [AnalyseEconomiqueService],
  exports: [AnalyseEconomiqueService],
})
export class AnalyseEconomiqueModule {}
