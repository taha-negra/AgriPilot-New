import { Module } from "@nestjs/common";
import { PdgSensorsController } from "./pdg-sensors.controller";
import { PdgSensorsService } from "./pdg-sensors.service";

@Module({
  controllers: [PdgSensorsController],
  providers: [PdgSensorsService],
})
export class PdgSensorsModule {}
