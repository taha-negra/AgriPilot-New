import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Patch,
  Post,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
  SharedData,
} from "../common/auth/access.decorators";
import { CreateEquipementDto } from "./dto/create-equipement.dto";
import { UpdateEquipementDto } from "./dto/update-equipement.dto";
import { EquipementService } from "./equipement.service";

@ApiTags("equipements")
@Controller("equipements")
@OwnedParams({ id: "equipement" })
export class EquipementController {
  constructor(private readonly equipementService: EquipementService) {}

  @Post()
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateEquipementDto })
  create(@Body() dto: CreateEquipementDto) {
    return this.equipementService.create(dto);
  }

  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll() {
    return this.equipementService.findAll();
  }

  @Get("referentiel")
  @SharedData()
  findReferences() {
    return this.equipementService.findReferences();
  }

  @Get("referentiel/compatibles/:categorieOperation")
  @SharedData()
  findCompatibleReferences(@Param("categorieOperation") category: string) {
    return this.equipementService.findCompatibleReferences(category);
  }

  @Get("referentiel/:id")
  @SharedData()
  findReference(@Param("id", ParseIntPipe) id: number) {
    return this.equipementService.findReference(Number(id));
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation") idExploitation: string) {
    return this.equipementService.findByExploitation(Number(idExploitation));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.equipementService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateEquipementDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateEquipementDto) {
    return this.equipementService.update(Number(id), dto);
  }

  @Patch(":id")
  @ApiBody({ type: UpdateEquipementDto })
  patch(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateEquipementDto) {
    return this.equipementService.update(Number(id), dto);
  }

  @Patch(":id/statut")
  setStatus(@Param("id", ParseIntPipe) id: number, @Body() dto: { actif?: boolean }) {
    return this.equipementService.setActive(Number(id), dto.actif !== false);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.equipementService.remove(Number(id));
  }
}
