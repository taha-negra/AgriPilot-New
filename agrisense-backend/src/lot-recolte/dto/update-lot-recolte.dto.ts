import { PartialType } from "@nestjs/swagger";
import { CreateLotRecolteDto } from "./create-lot-recolte.dto";

export class UpdateLotRecolteDto extends PartialType(CreateLotRecolteDto) {}
