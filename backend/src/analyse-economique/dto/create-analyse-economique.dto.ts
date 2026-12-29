import { ApiProperty } from "@nestjs/swagger";

export class CreateAnalyseEconomiqueDto {
  @ApiProperty({ example: 1 })
  id_produit: number;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_vente?: number | null;
}
