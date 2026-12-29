import { Controller, Get } from "@nestjs/common";
import { ApiTags } from "@nestjs/swagger";
import { Public } from "./common/auth/access.decorators";
import { AppService } from "./app.service";

@ApiTags("health")
@Controller()
@Public()
export class AppController {
  constructor(private readonly appService: AppService) {}

  @Get()
  getHealth() {
    return this.appService.getHealth();
  }

  /** Demandee par l'hebergeur : l'adresse « / » y affiche l'application. */
  @Get("health")
  getHealthForHost() {
    return this.appService.getHealth();
  }
}
