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
import { CreateParcelleCultureDto } from "./dto/create-parcelle-culture.dto";
import { UpdateParcelleCultureDto } from "./dto/update-parcelle-culture.dto";
import { ParcelleCultureService } from "./parcelle-culture.service";

@ApiTags("parcelle-cultures")
@Controller("parcelle-cultures")
@OwnedParams({ id: "parcelleCulture" })
export class ParcelleCultureController {
  constructor(
    private readonly parcelleCultureService: ParcelleCultureService,
  ) {}

  @Post()
  @RequireOwned("body", "id_parcelle")
  @ApiBody({ type: CreateParcelleCultureDto })
  create(@Body() dto: CreateParcelleCultureDto) {
    return this.parcelleCultureService.create(dto);
  }

  @Get()
  @OwnedList("parcelle", "id_parcelle")
  findAll() {
    return this.parcelleCultureService.findAll();
  }

  @Get("parcelle/:idParcelle")
  findByParcelle(@Param("idParcelle") idParcelle: string) {
    return this.parcelleCultureService.findByParcelle(Number(idParcelle));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleCultureService.findOne(Number(id));
  }

  @Get(":id/diagnostic-cloture")
  diagnosticCloture(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleCultureService.diagnosticCloture(Number(id));
  }

  @Post(":id/cloturer")
  cloturer(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.parcelleCultureService.cloturer(Number(id), dto);
  }

  @Post(":id/reouvrir")
  reouvrir(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: Record<string, any>,
  ) {
    return this.parcelleCultureService.reouvrir(Number(id), dto);
  }

  @Post(":id/recalculer-resultats")
  recalculerResultats(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleCultureService.recalculerResultats(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateParcelleCultureDto })
  update(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: UpdateParcelleCultureDto,
  ) {
    return this.parcelleCultureService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.parcelleCultureService.remove(Number(id));
  }
}
