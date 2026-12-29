import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseIntPipe,
  Post,
  Query,
  Put,
} from "@nestjs/common";
import { ApiBody, ApiOkResponse, ApiTags } from "@nestjs/swagger";
import {
  OwnedList,
  OwnedParams,
  RequireOwned,
  SharedData,
} from "../common/auth/access.decorators";
import { CreateAnalyseEconomiqueDto } from "./dto/create-analyse-economique.dto";
import { CoutFixeMainOeuvreMensuelDto } from "./dto/cout-fixe-main-oeuvre-mensuel.dto";
import { RepartitionSalairesMainOeuvreDto } from "./dto/repartition-salaires-main-oeuvre.dto";
import { UpdateAnalyseEconomiqueDto } from "./dto/update-analyse-economique.dto";
import { AnalyseEconomiqueService } from "./analyse-economique.service";

@ApiTags("analyses-economiques")
@Controller("analyses-economiques")
@OwnedParams({ id: "analyseEconomique" })
export class AnalyseEconomiqueController {
  constructor(
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {}

  @Post()
  @RequireOwned("body", "id_produit", "id_vente")
  @ApiBody({ type: CreateAnalyseEconomiqueDto })
  create(@Body() dto: CreateAnalyseEconomiqueDto) {
    return this.analyseEconomiqueService.create(dto);
  }

  @Get()
  @OwnedList("analyseEconomique", "id_analyse_eco")
  findAll() {
    return this.analyseEconomiqueService.findAll();
  }

  @Get("production/:idProduit/calculate")
  calculateForProduction(@Param("idProduit") idProduit: string) {
    return this.analyseEconomiqueService.calculateForProduction(
      Number(idProduit),
    );
  }

  @Get("exploitation/:idExploitation/comparaison-parcelles")
  comparaisonParcelles(@Param("idExploitation") idExploitation: string) {
    return this.analyseEconomiqueService.comparaisonParcelles(
      Number(idExploitation),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/repartition-salaires")
  @ApiOkResponse({ type: RepartitionSalairesMainOeuvreDto })
  repartitionSalairesMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
  ) {
    return this.analyseEconomiqueService.repartitionSalairesMainOeuvrePermanente(
      Number(idExploitation),
    );
  }

  @Get("main-oeuvre-permanente/referentiel-heures")
  @SharedData()
  referentielHeuresMainOeuvre(
    @Query("culture") culture?: string,
    @Query("operation") operation?: string,
  ) {
    return this.analyseEconomiqueService.referentielHeuresMainOeuvre(
      culture,
      operation,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/effort-previsionnel")
  effortPrevisionnelMainOeuvre(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee?: string,
  ) {
    return this.analyseEconomiqueService.effortPrevisionnelMainOeuvre(
      Number(idExploitation),
      annee ? Number(annee) : undefined,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/effort-ratio")
  effortRatioMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.effortRatioMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/imputation-mensuelle")
  imputationMensuelleMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.imputationMensuelleMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/ecarts-mensuels")
  ecartsMensuelsMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.ecartsMensuelsMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/ecarts-annuels")
  ecartsAnnuelsMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.ecartsAnnuelsMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/comparaison-campagne")
  comparaisonCampagneMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.comparaisonCampagneMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/comparaison-prevu-realise")
  comparaisonPrevuRealiseMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.comparaisonPrevuRealiseMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Post("exploitation/:idExploitation/main-oeuvre/ajustement-final")
  ajustementFinalMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.ajustementFinalMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Post("exploitation/:idExploitation/main-oeuvre/recalculer-imputation")
  recalculerImputationMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.recalculerImputationMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("parcelle/:idParcelle/cout-fixe-mo")
  @ApiOkResponse({ type: CoutFixeMainOeuvreMensuelDto, isArray: true })
  calculerCoutFixeMainOeuvreMensuel(
    @Param("idParcelle") idParcelle: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.calculerCoutFixeMainOeuvreMensuel(
      Number(idParcelle),
      Number(annee),
    );
  }

  @Get(":id")
  findOne(@Param("id", ParseIntPipe) id: number) {
    return this.analyseEconomiqueService.findOne(Number(id));
  }

  @Put(":id")
  @ApiBody({ type: UpdateAnalyseEconomiqueDto })
  update(
    @Param("id", ParseIntPipe) id: number,
    @Body() dto: UpdateAnalyseEconomiqueDto,
  ) {
    return this.analyseEconomiqueService.update(Number(id), dto);
  }

  @Delete(":id")
  remove(@Param("id", ParseIntPipe) id: number) {
    return this.analyseEconomiqueService.remove(Number(id));
  }
}

@ApiTags("analyses")
@Controller("analyses")
export class AnalyseEconomiqueAliasController {
  constructor(
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {}

  @Get("parcelle/:idParcelle/cout-fixe-mo")
  @ApiOkResponse({ type: CoutFixeMainOeuvreMensuelDto, isArray: true })
  calculerCoutFixeMainOeuvreMensuel(
    @Param("idParcelle") idParcelle: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.calculerCoutFixeMainOeuvreMensuel(
      Number(idParcelle),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/repartition-salaires")
  @ApiOkResponse({ type: RepartitionSalairesMainOeuvreDto })
  repartitionSalairesMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
  ) {
    return this.analyseEconomiqueService.repartitionSalairesMainOeuvrePermanente(
      Number(idExploitation),
    );
  }

  @Get("main-oeuvre-permanente/referentiel-heures")
  @SharedData()
  referentielHeuresMainOeuvre(
    @Query("culture") culture?: string,
    @Query("operation") operation?: string,
  ) {
    return this.analyseEconomiqueService.referentielHeuresMainOeuvre(
      culture,
      operation,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/effort-previsionnel")
  effortPrevisionnelMainOeuvre(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee?: string,
  ) {
    return this.analyseEconomiqueService.effortPrevisionnelMainOeuvre(
      Number(idExploitation),
      annee ? Number(annee) : undefined,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/effort-ratio")
  effortRatioMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.effortRatioMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/imputation-mensuelle")
  imputationMensuelleMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.imputationMensuelleMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/ecarts-mensuels")
  ecartsMensuelsMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.ecartsMensuelsMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/ecarts-annuels")
  ecartsAnnuelsMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.ecartsAnnuelsMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/comparaison-campagne")
  comparaisonCampagneMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.comparaisonCampagneMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("exploitation/:idExploitation/main-oeuvre/comparaison-prevu-realise")
  comparaisonPrevuRealiseMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.comparaisonPrevuRealiseMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Post("exploitation/:idExploitation/main-oeuvre/ajustement-final")
  ajustementFinalMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.ajustementFinalMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Post("exploitation/:idExploitation/main-oeuvre/recalculer-imputation")
  recalculerImputationMainOeuvrePermanente(
    @Param("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.recalculerImputationMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }
}

@ApiTags("main-oeuvre-permanente")
@Controller("main-oeuvre-permanente")
@RequireOwned("query", "idExploitation")
export class MainOeuvrePermanenteController {
  constructor(
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {}

  @Get("referentiel-heures")
  @SharedData()
  referentielHeuresMainOeuvre(
    @Query("culture") culture?: string,
    @Query("operation") operation?: string,
  ) {
    return this.analyseEconomiqueService.referentielHeuresMainOeuvre(
      culture,
      operation,
    );
  }

  @Get("effort-previsionnel")
  effortPrevisionnelMainOeuvre(
    @Query("idExploitation") idExploitation: string,
    @Query("annee") annee?: string,
  ) {
    return this.analyseEconomiqueService.effortPrevisionnelMainOeuvre(
      Number(idExploitation),
      annee ? Number(annee) : undefined,
    );
  }

  @Get("effort-ratio")
  effortRatioMainOeuvrePermanente(
    @Query("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.effortRatioMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Get("imputation-mensuelle")
  imputationMensuelleMainOeuvrePermanente(
    @Query("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.imputationMensuelleMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }

  @Get("comparaison-prevu-realise")
  comparaisonPrevuRealiseMainOeuvrePermanente(
    @Query("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
  ) {
    return this.analyseEconomiqueService.comparaisonPrevuRealiseMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
    );
  }

  @Post("ajustement-final")
  ajustementFinalMainOeuvrePermanente(
    @Query("idExploitation") idExploitation: string,
    @Query("annee") annee: string,
    @Query("mois") mois?: string,
  ) {
    return this.analyseEconomiqueService.ajustementFinalMainOeuvrePermanente(
      Number(idExploitation),
      Number(annee),
      mois ? Number(mois) : null,
    );
  }
}

@ApiTags("gestion-economique-marges")
@Controller("gestion-economique/marges")
@RequireOwned("query", "idExploitation")
export class GestionEconomiqueMargesController {
  constructor(
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {}

  @Get("parcelle")
  margesParParcelle(
    @Query("idExploitation") idExploitation: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margesParParcelle(
      Number(idExploitation),
      query,
    );
  }

  @Get("culture")
  margesParCulture(
    @Query("idExploitation") idExploitation: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margesParCulture(
      Number(idExploitation),
      query,
    );
  }

  @Get("campagne")
  margesCampagne(
    @Query("idExploitation") idExploitation: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margesCampagne(
      Number(idExploitation),
      query,
    );
  }

  @Get("mensuelles")
  margesMensuelles(
    @Query("idExploitation") idExploitation: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margesMensuelles(
      Number(idExploitation),
      query,
    );
  }

  @Get("cumulees")
  margesCumulees(
    @Query("idExploitation") idExploitation: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margesCumulees(
      Number(idExploitation),
      query,
    );
  }
}

@ApiTags("gestion-economique-parcelles")
@Controller("gestion-economique/parcelles")
export class GestionEconomiqueParcellesController {
  constructor(
    private readonly analyseEconomiqueService: AnalyseEconomiqueService,
  ) {}

  @Get(":idParcelle/marge-details")
  margeDetailsParcelle(
    @Param("idParcelle") idParcelle: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.margeDetailsParcelle(
      Number(idParcelle),
      query,
    );
  }

  @Get(":idParcelle/bilan-final")
  bilanFinalParcelle(
    @Param("idParcelle") idParcelle: string,
    @Query() query: Record<string, any>,
  ) {
    return this.analyseEconomiqueService.bilanFinalParcelle(
      Number(idParcelle),
      query,
    );
  }

  @Get(":idParcelle/historique")
  historiqueEconomiqueParcelle(@Param("idParcelle") idParcelle: string) {
    return this.analyseEconomiqueService.historiqueEconomiqueParcelle(
      Number(idParcelle),
    );
  }
}
