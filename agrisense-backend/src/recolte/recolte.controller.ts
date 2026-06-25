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
import { ApiTags } from "@nestjs/swagger";
import { RecolteService } from "./recolte.service";
import { CreateRecolteDto } from "./dto/create-recolte.dto";
import { UpdateRecolteDto } from "./dto/update-recolte.dto";

@ApiTags("recoltes")
@Controller("recoltes")
export class RecolteController {
  constructor(private readonly recolteService: RecolteService) {}

  @Post()
  create(@Body() dto: CreateRecolteDto) {
    return this.recolteService.create(dto);
  }

  @Get()
  findAll() {
    return this.recolteService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.recolteService.findOne(id);
  }

  @Get("parcelle/:idParcelle")
  findByParcelle(@Param("idParcelle", ParseIntPipe) idParcelle: number) {
    return this.recolteService.findByParcelle(idParcelle);
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation", ParseIntPipe) idExploitation: number) {
    return this.recolteService.findByExploitation(idExploitation);
  }

  @Put(":id")
  update(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: UpdateRecolteDto,
  ) {
    return this.recolteService.update(id, dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.recolteService.remove(id);
  }
}
