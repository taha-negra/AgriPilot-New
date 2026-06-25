import { Module } from "@nestjs/common";
import { LotRecolteService } from "./lot-recolte.service";
import { LotRecolteController } from "./lot-recolte.controller";

@Module({
  controllers: [LotRecolteController],
  providers: [LotRecolteService],
  exports: [LotRecolteService],
})
export class LotRecolteModule {}
