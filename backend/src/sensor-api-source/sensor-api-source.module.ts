import { Module } from "@nestjs/common";
import { SensorApiSourceController } from "./sensor-api-source.controller";
import { SensorApiSourceService } from "./sensor-api-source.service";

@Module({
  controllers: [SensorApiSourceController],
  providers: [SensorApiSourceService],
})
export class SensorApiSourceModule {}
