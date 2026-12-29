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
import { CreateVenteDto } from "./dto/create-vente.dto";
import { UpdateVenteDto } from "./dto/update-vente.dto";
import { VenteService } from "./vente.service";

@ApiTags("ventes")
@Controller("ventes")
@OwnedParams({ id: "vente" })
export class VenteController {
  constructor(private readonly venteService: VenteService) {}

  @Post()
  @RequireOwned("body", "id_lot_recolte")
  @ApiBody({ type: CreateVenteDto })
  create(@Body() dto: CreateVenteDto) {
    return this.venteService.create(dto);
  }

  @Get()
  @OwnedList("vente", "id_vente")
  findAll() {
    return this.venteService.findAll();
  }

  @Get("production/:idProduit/chiffre-affaires")
  chiffreAffairesProduction(@Param("idProduit") idProduit: string) {
    return this.venteService.chiffreAffairesProduction(Number(idProduit));
  }

  @Get("production/:idProduit")
  findByProduction(@Param("idProduit") idProduit: string) {
    return this.venteService.findByProduction(Number(idProduit));
  }

  @Get("parcelle/:idParcelle/resume")
  resumeByParcelle(@Param("idParcelle") idParcelle: string) {
    return this.venteService.resumeByParcelle(Number(idParcelle));
  }

  @Get("exploitation/:idExploitation/resume")
  resumeByExploitation(@Param("idExploitation") idExploitation: string) {
    return this.venteService.resumeByExploitation(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation") idExploitation: string) {
    return this.venteService.findByExploitation(Number(idExploitation));
  }

  @Get("parcelle/:idParcelle")
  findByParcelle(@Param("idParcelle") idParcelle: string) {
    return this.venteService.findByParcelle(Number(idParcelle));
  }

  @Get("lot-recolte/:idLotRecolte/resume")
  resumeByLotRecolte(@Param("idLotRecolte") idLotRecolte: string) {
    return this.venteService.resumeByLotRecolte(Number(idLotRecolte));
  }

  @Get("lot-recolte/:idLotRecolte")
  findByLotRecolte(@Param("idLotRecolte") idLotRecolte: string) {
    return this.venteService.findByLotRecolte(Number(idLotRecolte));
  }

  @Get("lot-recolte/:idLotRecolte/cout-revient")
  coutRevientUnitaire(@Param("idLotRecolte") idLotRecolte: string) {
    return this.venteService.coutRevientUnitaire(Number(idLotRecolte));
  }

  @Get(":id/chiffre-affaires")
  chiffreAffairesVente(@Param("id", ParseIntPipe) id: number) {
    return this.venteService.chiffreAffairesVente(Number(id));
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.venteService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateVenteDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateVenteDto) {
    return this.venteService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.venteService.remove(Number(id));
  }
}
