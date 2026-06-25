import { ApiProperty } from "@nestjs/swagger";

export class UpdateProductionDto {
  @ApiProperty({ example: 1, required: false })
  id_parcelle_culture?: number;

  @ApiProperty({ example: 18000, required: false, nullable: true })
  quantite_produite?: number | null;
}
