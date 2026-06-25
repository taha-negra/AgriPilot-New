import { Module } from "@nestjs/common";
import { ProduitPhytoController } from "./produit-phyto.controller";
import { ProduitPhytoService } from "./produit-phyto.service";

@Module({
  controllers: [ProduitPhytoController],
  providers: [ProduitPhytoService],
  exports: [ProduitPhytoService],
})
export class ProduitPhytoModule {}
