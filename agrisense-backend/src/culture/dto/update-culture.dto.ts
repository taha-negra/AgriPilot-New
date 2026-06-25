import { ApiProperty } from "@nestjs/swagger";

export class UpdateCultureDto {
  @ApiProperty({ example: "Tomate", required: false })
  nom_culture?: string;

  @ApiProperty({ example: "Roma VF", required: false, nullable: true })
  variete?: string | null;
}
