import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Query,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
  SharedData,
} from "../common/auth/access.decorators";
import {
  TestSensorApiSourceDto,
  UpsertSensorApiSourceDto,
} from "./dto/sensor-api-source.dto";
import { SensorApiSourceService } from "./sensor-api-source.service";

@ApiTags("sensor-api-sources")
@Controller("sensor-api-sources")
@OwnedParams({ id: "sourceCapteurs" })
export class SensorApiSourceController {
  constructor(private readonly service: SensorApiSourceService) {}

  @Post()
  @RequireOwned("body", "exploitation_id")
  @ApiBody({ type: UpsertSensorApiSourceDto })
  create(@Body() dto: UpsertSensorApiSourceDto) {
    return this.service.create(dto);
  }

  @Get()
  @OwnedList("exploitation", "exploitation_id")
  findAll(
    @Query("exploitation_id") exploitationId?: string,
    @Query("user_id") userId?: string,
  ) {
    return this.service.findAll({
      exploitationId: exploitationId ? Number(exploitationId) : undefined,
      userId: userId ? Number(userId) : undefined,
    });
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.service.findOne(id);
  }

  @Patch(":id")
  @ApiBody({ type: UpsertSensorApiSourceDto })
  update(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: UpsertSensorApiSourceDto,
  ) {
    return this.service.update(id, dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.service.remove(id);
  }

  @Post("test-connection")
  @SharedData()
  @ApiBody({ type: TestSensorApiSourceDto })
  testConnection(@Body() dto: TestSensorApiSourceDto) {
    return this.service.testConnection(dto);
  }

  @Get(":id/sensors")
  sensors(@Param("id", ParseIntPipe) id: number) {
    return this.service.sensors(id);
  }

  @Get(":id/latest")
  latest(@Param("id", ParseIntPipe) id: number) {
    return this.service.latest(id);
  }

  @Get(":id/readings")
  readings(@Param("id", ParseIntPipe) id: number) {
    return this.service.readings(id);
  }

  @Get(":id/reading-values")
  readingValues(
    @Param("id", ParseIntPipe) id: number,
    @Query("sensor_id") sensorId?: string,
    @Query("reading_id") readingId?: string,
    @Query("date_start") dateStart?: string,
    @Query("date_end") dateEnd?: string,
    @Query("limit") limit?: string,
  ) {
    return this.service.readingValues(id, {
      sensor_id: sensorId,
      reading_id: readingId,
      date_start: dateStart,
      date_end: dateEnd,
      limit,
    });
  }

  @Post(":id/sync-latest")
  syncLatest(@Param("id", ParseIntPipe) id: number) {
    return this.service.syncLatest(id);
  }
}
