import { ApiProperty } from "@nestjs/swagger";

export class CreateCultureDto {
  @ApiProperty({ example: "Tomate" })
  nom_culture: string;

  @ApiProperty({ example: "Roma VF", required: false, nullable: true })
  variete?: string | null;
}
