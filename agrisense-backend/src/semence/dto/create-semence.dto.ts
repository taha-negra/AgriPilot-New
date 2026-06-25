import { ApiProperty } from "@nestjs/swagger";

export class CreateSemenceDto {
  @ApiProperty({ example: 1 })
  id_stock: number;

  @ApiProperty({
    example: "Semence tomate Roma VF",
    required: false,
    nullable: true,
  })
  nom_semence?: string | null;

  @ApiProperty({ example: "maraichere", required: false, nullable: true })
  type_semence?: string | null;

  @ApiProperty({ example: 15, required: false, nullable: true })
  prix_unitaire?: number | null;

  @ApiProperty({ example: "Roma VF", required: false, nullable: true })
  variete?: string | null;

  @ApiProperty({ example: "Tomate", required: false, nullable: true })
  culture_associee?: string | null;
}
