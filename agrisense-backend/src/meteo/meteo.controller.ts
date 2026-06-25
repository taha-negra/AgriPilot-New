import { Controller, Get, Param } from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { MeteoService } from "./meteo.service";

@ApiTags("meteo")
@Controller("meteo")
export class MeteoController {
  constructor(private readonly meteoService: MeteoService) {}

  @Get("import/:idExploitation")
  importForExploitation(@Param("idExploitation") idExploitation: string) {
    return this.meteoService.importForExploitation(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/historique")
  historique(@Param("idExploitation") idExploitation: string) {
    return this.meteoService.historique(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/latest")
  latest(@Param("idExploitation") idExploitation: string) {
    return this.meteoService.latest(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/previsions")
  previsions(@Param("idExploitation") idExploitation: string) {
    return this.meteoService.previsions(Number(idExploitation));
  }

  @Get("exploitation/:idExploitation/alertes")
  alertes(@Param("idExploitation") idExploitation: string) {
    return this.meteoService.alertes(Number(idExploitation));
  }
}
