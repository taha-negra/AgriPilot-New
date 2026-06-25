import { ApiProperty } from "@nestjs/swagger";

export class UpdateClientDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_exploitant?: number | null;

  @ApiProperty({
    example: "Coopérative Atlas Primeurs",
    required: false,
    nullable: true,
  })
  nom_client?: string | null;

  @ApiProperty({ example: "cooperative", required: false, nullable: true })
  type_client?: string | null;

  @ApiProperty({ example: "+212661111111", required: false, nullable: true })
  contact?: string | null;
}
