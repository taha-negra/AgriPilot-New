import {
  Controller,
  Get,
  Param,
  ParseIntPipe,
  Query,
} from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { OwnedList, OwnedParams } from "../common/auth/access.decorators";
import { LotRecolteService } from "./lot-recolte.service";

@ApiTags("lots-recolte")
@Controller("lots-recolte")
@OwnedParams({ id: "lotRecolte" })
export class LotRecolteController {
  constructor(private readonly lotRecolteService: LotRecolteService) {}

  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll(
    @Query("statut") statut?: string,
    @Query("id_exploitation") idExploitation?: string,
  ) {
    return this.lotRecolteService.findAll({
      statut,
      id_exploitation: idExploitation ? parseInt(idExploitation, 10) : undefined,
    });
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.lotRecolteService.findOne(id);
  }

  @Get("parcelle/:idParcelle")
  findByParcelle(@Param("idParcelle", ParseIntPipe) idParcelle: number) {
    return this.lotRecolteService.findByParcelle(idParcelle);
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation", ParseIntPipe) idExploitation: number) {
    return this.lotRecolteService.findByExploitation(idExploitation);
  }

  @Get(":id/ventes")
  findVentesByLot(@Param("id", ParseIntPipe) id: number) {
    return this.lotRecolteService.findVentesByLot(id);
  }

  @Get(":id/resume")
  getResume(@Param("id", ParseIntPipe) id: number) {
    return this.lotRecolteService.getResume(id);
  }
}
