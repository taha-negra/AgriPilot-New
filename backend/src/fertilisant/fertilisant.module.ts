import { Module } from "@nestjs/common";
import { FertilisantController } from "./fertilisant.controller";
import { FertilisantService } from "./fertilisant.service";

@Module({
  controllers: [FertilisantController],
  providers: [FertilisantService],
  exports: [FertilisantService],
})
export class FertilisantModule {}
