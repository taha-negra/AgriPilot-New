import { Module } from "@nestjs/common";
import { ParcelleCultureController } from "./parcelle-culture.controller";
import { ParcelleCultureService } from "./parcelle-culture.service";

@Module({
  controllers: [ParcelleCultureController],
  providers: [ParcelleCultureService],
  exports: [ParcelleCultureService],
})
export class ParcelleCultureModule {}
