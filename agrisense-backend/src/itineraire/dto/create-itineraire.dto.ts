import { ApiProperty } from "@nestjs/swagger";

export class CreateItineraireDto {
  @ApiProperty({ example: "Tomate plein champ - cycle standard" })
  nom_itineraire: string;

  @ApiProperty({ example: 120, required: false, nullable: true })
  duree_totale?: number | null;
}
