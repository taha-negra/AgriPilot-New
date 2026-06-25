import { Module } from "@nestjs/common";
import { RecolteModule } from "../recolte/recolte.module";
import { OperationController } from "./operation.controller";
import { OperationService } from "./operation.service";

@Module({
  imports: [RecolteModule],
  controllers: [OperationController],
  providers: [OperationService],
  exports: [OperationService],
})
export class OperationModule {}
