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
  AdminOnly,
  OwnedList,
  OwnedParams,
  RequireOwned,
  SharedData,
} from "../common/auth/access.decorators";
import { CreateIntrantPurchaseDto } from "./dto/create-intrant-purchase.dto";
import { CreateStockDto } from "./dto/create-stock.dto";
import { UpdateStockDto } from "./dto/update-stock.dto";
import { StockService } from "./stock.service";

@ApiTags("stocks")
@Controller("stocks")
@OwnedParams({ id: "stock" })
export class StockController {
  constructor(private readonly stockService: StockService) {}

  @Post()
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateStockDto })
  create(@Body() dto: CreateStockDto) {
    return this.stockService.create(dto);
  }

  @Get()
  @OwnedList("exploitation", "id_exploitation")
  findAll() {
    return this.stockService.findAll();
  }

  @Get("alertes")
  @OwnedList("exploitation", "id_exploitation")
  findAlertes() {
    return this.stockService.findAlertes();
  }

  @Get("fertilisants/references")
  @SharedData()
  findFertilizerReferences() {
    return this.stockService.findFertilizerReferences();
  }

  @Get("fertilisants/references/grouped")
  @SharedData()
  findFertilizerReferencesGrouped() {
    return this.stockService.findFertilizerReferencesGrouped();
  }

  @Get("exploitation/:idExploitation")
  findByExploitation(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findByExploitation(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/fertilisants")
  findFertilizers(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsByCategory(
      Number(idExploitation),
      "fertilisant",
    );
  }

  @Get("exploitation/:idExploitation/produits-phyto")
  findPhytoProducts(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsByCategory(
      Number(idExploitation),
      "produit_phyto",
    );
  }

  @Get("exploitation/:idExploitation/semences-plants")
  findSeedsAndPlants(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsByCategory(
      Number(idExploitation),
      "semence",
    );
  }

  @Get("exploitation/:idExploitation/carburants")
  findFuels(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsByCategory(
      Number(idExploitation),
      "carburant",
    );
  }

  @Get("exploitation/:idExploitation/autres")
  findOtherArticles(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsByCategory(
      Number(idExploitation),
      "autre",
    );
  }

  @Get("intrants/exploitation/:idExploitation")
  findIntrantsSummary(@Param("idExploitation") idExploitation: string) {
    return this.stockService.findIntrantsSummary(Number(idExploitation));
  }

  @Get("intrants/:categorie/:idIntrant/mouvements")
  findIntrantMovements(
    @Param("categorie") categorie: string,
    @Param("idIntrant") idIntrant: string,
  ) {
    return this.stockService.findIntrantMovements(categorie, Number(idIntrant));
  }

  @Post("intrants/achat")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createIntrantPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createIntrantPurchase(dto);
  }

  @Post("achats/fertilisant")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createFertilizerPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createPurchaseForCategory("fertilisant", dto);
  }

  @Post("achats/produit-phyto")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createPhytoPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createPurchaseForCategory("produit_phyto", dto);
  }

  @Post("achats/semence-plant")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createSeedPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createPurchaseForCategory("semence", dto);
  }

  @Post("achats/carburant")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createFuelPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createPurchaseForCategory("carburant", dto);
  }

  @Post("achats/autre")
  @RequireOwned("body", "id_exploitation")
  @ApiBody({ type: CreateIntrantPurchaseDto })
  createOtherPurchase(@Body() dto: CreateIntrantPurchaseDto) {
    return this.stockService.createPurchaseForCategory("autre", dto);
  }

  @Get("articles/:idStock/mouvements")
  findArticleMovements(@Param("idStock") idStock: string) {
    return this.stockService.findArticleMovements(Number(idStock));
  }

  @Post("intrants/demo/:idExploitation")
  seedDemoData(@Param("idExploitation") idExploitation: string) {
    return this.stockService.seedDemoData(Number(idExploitation));
  }

  @Post("intrants/demo")
  @AdminOnly()
  seedDemoDataForAllExploitations() {
    return this.stockService.seedDemoDataForAllExploitations();
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.stockService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateStockDto })
  update(@Param("id", ParseIntPipe) id: number, @Body() dto: UpdateStockDto) {
    return this.stockService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.stockService.remove(Number(id));
  }
}
