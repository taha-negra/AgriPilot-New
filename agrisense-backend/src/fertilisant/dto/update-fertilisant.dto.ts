import { ApiProperty } from "@nestjs/swagger";

export class UpdateFertilisantDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_stock?: number | null;

  @ApiProperty({ example: "NPK 15-15-15", required: false, nullable: true })
  nom_fertilisant?: string | null;

  @ApiProperty({ example: "granule", required: false, nullable: true })
  type_fertilisant?: string | null;

  @ApiProperty({ example: 6.5, required: false, nullable: true })
  prix_unitaire?: number | null;
}
