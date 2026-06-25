import { Module } from "@nestjs/common";
import { ItineraireController } from "./itineraire.controller";
import { ItineraireService } from "./itineraire.service";

@Module({
  controllers: [ItineraireController],
  providers: [ItineraireService],
  exports: [ItineraireService],
})
export class ItineraireModule {}
