import { Injectable } from "@nestjs/common";

@Injectable()
export class AppService {
  getHealth() {
    return {
      app: "FilahaPilot",
      status: "ok",
      swagger: "/api-docs",
    };
  }
}
