import { Controller, Get, Param } from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { DashboardService } from "./dashboard.service";

@ApiTags("dashboard")
@Controller("dashboard")
export class DashboardController {
  constructor(private readonly dashboardService: DashboardService) {}

  @Get("exploitation/:idExploitation")
  exploitationResume(@Param("idExploitation") idExploitation: string) {
    return this.dashboardService.exploitationResume(Number(idExploitation));
  }

  @Get("summary/:idExploitation")
  summary(@Param("idExploitation") idExploitation: string) {
    return this.dashboardService.summary(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/comparaison-parcelles")
  comparaisonParcelles(@Param("idExploitation") idExploitation: string) {
    return this.dashboardService.comparaisonParcelles(Number(idExploitation));
  }

  @Get("stocks/exploitation/:idExploitation")
  stocksResume(@Param("idExploitation") idExploitation: string) {
    return this.dashboardService.stocksResume(Number(idExploitation));
  }

  @Get("parcelle/:idParcelle")
  parcelleResume(@Param("idParcelle") idParcelle: string) {
    return this.dashboardService.parcelleResume(Number(idParcelle));
  }

  @Get("parcelle/:idParcelle/couts-detail")
  coutsDetailParcelle(@Param("idParcelle") idParcelle: string) {
    return this.dashboardService.coutsDetailParcelle(Number(idParcelle));
  }

  @Get("parcelle/:idParcelle/repartition-couts")
  repartitionCoutsParcelle(@Param("idParcelle") idParcelle: string) {
    return this.dashboardService.repartitionCoutsParcelle(Number(idParcelle));
  }

  @Get("parcelle/:idParcelle/ventes")
  ventesParcelle(@Param("idParcelle") idParcelle: string) {
    return this.dashboardService.ventesParcelle(Number(idParcelle));
  }

  @Get("parcelle/:idParcelle/marges")
  margesParcelle(@Param("idParcelle") idParcelle: string) {
    return this.dashboardService.margesParcelle(Number(idParcelle));
  }

}
