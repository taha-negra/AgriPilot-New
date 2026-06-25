import { Module } from "@nestjs/common";
import { OperationMainOeuvreController } from "./operation-main-oeuvre.controller";
import { OperationMainOeuvreService } from "./operation-main-oeuvre.service";

@Module({
  controllers: [OperationMainOeuvreController],
  providers: [OperationMainOeuvreService],
  exports: [OperationMainOeuvreService],
})
export class OperationMainOeuvreModule {}
