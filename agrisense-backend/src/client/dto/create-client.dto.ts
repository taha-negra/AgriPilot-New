import { ApiProperty } from "@nestjs/swagger";

export class CreateClientDto {
  @ApiProperty({ example: 1 })
  id_exploitant: number;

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
