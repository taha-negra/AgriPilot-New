import { Module } from "@nestjs/common";
import { MainOeuvreController } from "./main-oeuvre.controller";
import { MainOeuvreService } from "./main-oeuvre.service";

@Module({
  controllers: [MainOeuvreController],
  providers: [MainOeuvreService],
  exports: [MainOeuvreService],
})
export class MainOeuvreModule {}
