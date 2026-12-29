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
import { CreateProductionDto } from "./dto/create-production.dto";
import { UpdateProductionDto } from "./dto/update-production.dto";
import { ProductionService } from "./production.service";

@ApiTags("productions")
@Controller("productions")
@OwnedParams({ id: "production" })
export class ProductionController {
  constructor(private readonly productionService: ProductionService) {}

  @Post()
  @RequireOwned("body", "id_parcelle_culture")
  @ApiBody({ type: CreateProductionDto })
  create(@Body() dto: CreateProductionDto) {
    return this.productionService.create(dto);
  }

  @Get()
  @OwnedList("parcelleCulture", "id_parcelle_culture")
  findAll() {
    return this.productionService.findAll();
  }

  @Get("parcelle-culture/:idParcelleCulture/calculate-cost")
  calculateCost(@Param("idParcelleCulture") idParcelleCulture: string) {
    return this.productionService.calculateCost(Number(idParcelleCulture));
  }

  @Get("parcelle-culture/:idParcelleCulture")
  findByParcelleCulture(@Param("idParcelleCulture") idParcelleCulture: string) {
    return this.productionService.findByParcelleCulture(
      Number(idParcelleCulture),
    );
  }

  @Get(":id/calculate-rendement")
  calculateRendement(@Param("id", ParseIntPipe) id: number) {
    return this.productionService.calculateRendement(Number(id));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.productionService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateProductionDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateProductionDto) {
    return this.productionService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.productionService.remove(Number(id));
  }
}
