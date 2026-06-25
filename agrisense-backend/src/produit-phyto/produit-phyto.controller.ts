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
import { CreateProduitPhytoDto } from "./dto/create-produit-phyto.dto";
import { UpdateProduitPhytoDto } from "./dto/update-produit-phyto.dto";
import { ProduitPhytoService } from "./produit-phyto.service";

@ApiTags("produits-phyto")
@Controller("produits-phyto")
export class ProduitPhytoController {
  constructor(private readonly produitPhytoService: ProduitPhytoService) {}

  @Post()
  @ApiBody({ type: CreateProduitPhytoDto })
  create(@Body() dto: CreateProduitPhytoDto) {
    return this.produitPhytoService.create(dto);
  }

  @Get()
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
