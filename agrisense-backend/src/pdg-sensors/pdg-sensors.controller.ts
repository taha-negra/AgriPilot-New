import { Controller, Get, Query } from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { SharedData } from "../common/auth/access.decorators";
import { PdgSensorsService } from "./pdg-sensors.service";

@ApiTags("pdg-sensors")
@Controller("pdg-sensors")
@SharedData()
export class PdgSensorsController {
  constructor(private readonly service: PdgSensorsService) {}

  @Get("sensors")
  getSensors() {
    return this.service.getSensors();
  }

  @Get("latest")
  getLatestValues() {
    return this.service.getLatestValues();
  }

  @Get("readings")
  getReadings(@Query("sensor_id") sensorId?: string) {
    return this.service.getReadings(sensorId);
  }

  @Get("reading-values")
  getReadingValues(
    @Query("sensor_id") sensorId?: string,
    @Query("reading_id") readingId?: string,
    @Query("start_date") startDate?: string,
    @Query("end_date") endDate?: string,
    @Query("limit") limit?: string,
  ) {
    return this.service.getReadingValues({
      sensorId,
      readingId,
      startDate,
      endDate,
      limit,
    });
  }
}
