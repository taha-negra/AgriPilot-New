import { Module } from "@nestjs/common";
import { OperationIntrantController } from "./operation-intrant.controller";
import { OperationIntrantService } from "./operation-intrant.service";

@Module({
  controllers: [OperationIntrantController],
  providers: [OperationIntrantService],
  exports: [OperationIntrantService],
})
export class OperationIntrantModule {}
