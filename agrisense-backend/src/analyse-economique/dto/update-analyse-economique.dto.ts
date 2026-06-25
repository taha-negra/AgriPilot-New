import { ApiProperty } from "@nestjs/swagger";

export class UpdateAnalyseEconomiqueDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_produit?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_vente?: number | null;
}
