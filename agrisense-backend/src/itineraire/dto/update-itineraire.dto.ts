import { ApiProperty } from "@nestjs/swagger";

export class UpdateItineraireDto {
  @ApiProperty({
    example: "Tomate plein champ - cycle standard",
    required: false,
  })
  nom_itineraire?: string;

  @ApiProperty({ example: 120, required: false, nullable: true })
  duree_totale?: number | null;
}
