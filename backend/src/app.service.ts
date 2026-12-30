import { Injectable } from "@nestjs/common";

@Injectable()
export class AppService {
  getHealth() {
    return {
      app: "ENA-AgriPilot",
      status: "ok",
      swagger: "/api-docs",
    };
  }
}
