import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
} from "../common/auth/access.decorators";
import { CreateParcelleDto } from "./dto/create-parcelle.dto";
import { UpdateParcelleDto } from "./dto/update-parcelle.dto";
import { ParcelleService } from "./parcelle.service";

@ApiTags("parcelles")
@Controller("parcelles")
@OwnedParams({ id: "parcelle" })
export class ParcelleController {
  constructor(private readonly parcelleService: ParcelleService) {}

  @Post()
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateParcelleDto })
  create(@Body() dto: CreateParcelleDto) {
    return this.parcelleService.create(dto);
  }

  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll() {
    return this.parcelleService.findAll();
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation") idExploitation: string) {
    return this.parcelleService.findByExploitation(Number(idExploitation));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleService.findOne(Number(id));
  }

  @Get(":id/superficie-postgis")
  computeSurfacePostgis(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleService.computeSurfacePostgis(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateParcelleDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateParcelleDto) {
    return this.parcelleService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleService.remove(Number(id));
  }
}
