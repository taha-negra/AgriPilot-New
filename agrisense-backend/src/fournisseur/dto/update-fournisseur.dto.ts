import { ApiProperty } from "@nestjs/swagger";

export class UpdateFournisseurDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_exploitant?: number | null;

  @ApiProperty({
    example: "Agro Services Maroc",
    required: false,
    nullable: true,
  })
  nom_fournisseur?: string | null;

  @ApiProperty({
    example: "intrants et matériel",
    required: false,
    nullable: true,
  })
  type_fournisseur?: string | null;

  @ApiProperty({ example: "+212522000000", required: false, nullable: true })
  contact?: string | null;

  @ApiProperty({
    example: "Zone industrielle Ait Melloul",
    required: false,
    nullable: true,
  })
  adresse?: string | null;
}
