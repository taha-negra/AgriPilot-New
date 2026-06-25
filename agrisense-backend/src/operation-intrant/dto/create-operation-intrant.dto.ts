import { ApiProperty } from "@nestjs/swagger";

export class CreateOperationIntrantDto {
  @ApiProperty({ example: 1 })
  id_operation: number;

  @ApiProperty({ example: "fertilisant" })
  type_intrant: string;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_semence?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_fertilisant?: number | null;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_produit_phyto?: number | null;

  @ApiProperty({ example: 12, required: false, nullable: true })
  quantite_utilisee?: number | null;
}
