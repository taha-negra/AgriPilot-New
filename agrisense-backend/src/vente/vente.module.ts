import { Module } from "@nestjs/common";
import { AnalyseEconomiqueModule } from "../analyse-economique/analyse-economique.module";
import { VenteController } from "./vente.controller";
import { VenteService } from "./vente.service";

@Module({
  imports: [AnalyseEconomiqueModule],
  controllers: [VenteController],
  providers: [VenteService],
  exports: [VenteService],
})
export class VenteModule {}
