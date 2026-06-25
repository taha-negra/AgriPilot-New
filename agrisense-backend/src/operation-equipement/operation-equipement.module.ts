import { Module } from "@nestjs/common";
import { OperationEquipementController } from "./operation-equipement.controller";
import { OperationEquipementService } from "./operation-equipement.service";

@Module({
  controllers: [OperationEquipementController],
  providers: [OperationEquipementService],
  exports: [OperationEquipementService],
})
export class OperationEquipementModule {}
