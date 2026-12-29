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
import { CreateProduitPhytoDto } from "./dto/create-produit-phyto.dto";
import { UpdateProduitPhytoDto } from "./dto/update-produit-phyto.dto";
import { ProduitPhytoService } from "./produit-phyto.service";

@ApiTags("produits-phyto")
@Controller("produits-phyto")
@OwnedParams({ id: "produitPhyto" })
export class ProduitPhytoController {
  constructor(private readonly produitPhytoService: ProduitPhytoService) {}

  @Post()
  @RequireOwned("body", "id_stock")
  @ApiBody({ type: CreateProduitPhytoDto })
  create(@Body() dto: CreateProduitPhytoDto) {
    return this.produitPhytoService.create(dto);
  }

  @Get()
  @OwnedList("stock", "id_stock")
  findAll() {
    return this.produitPhytoService.findAll();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.produitPhytoService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateProduitPhytoDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateProduitPhytoDto) {
    return this.produitPhytoService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.produitPhytoService.remove(Number(id));
  }
}
