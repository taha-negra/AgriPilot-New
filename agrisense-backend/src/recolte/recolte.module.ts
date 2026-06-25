import { Module } from "@nestjs/common";
import { RecolteService } from "./recolte.service";
import { RecolteController } from "./recolte.controller";

@Module({
  controllers: [RecolteController],
  providers: [RecolteService],
  exports: [RecolteService],
})
export class RecolteModule {}
