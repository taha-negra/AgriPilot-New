import { ApiProperty } from "@nestjs/swagger";

export class CreateStockDto {
  @ApiProperty({ example: 1 })
  id_exploitation: number;

  @ApiProperty({ example: "fertilisants", required: false, nullable: true })
  type_stock_intrant?: string | null;

  @ApiProperty({ example: 1000, required: false, nullable: true })
  quantite_stock?: number | null;

  @ApiProperty({ example: "entree initiale", required: false, nullable: true })
  mouvement_stock?: string | null;

  @ApiProperty({ example: 100, required: false, nullable: true })
  seuil_alerte?: number | null;
}
