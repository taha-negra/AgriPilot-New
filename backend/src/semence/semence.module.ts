import { Module } from "@nestjs/common";
import { SemenceController } from "./semence.controller";
import { SemenceService } from "./semence.service";

@Module({
  controllers: [SemenceController],
  providers: [SemenceService],
  exports: [SemenceService],
})
export class SemenceModule {}
