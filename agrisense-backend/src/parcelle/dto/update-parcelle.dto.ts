import { ApiProperty } from "@nestjs/swagger";

export class UpdateParcelleDto {
  @ApiProperty({ example: 1, required: false })
  id_exploitation?: number;

  @ApiProperty({ example: "Parcelle Nord", required: false })
  nom_parcelle?: string;

  @ApiProperty({ example: 6.75, required: false, nullable: true })
  superficie_parcelle?: number | null;

  @ApiProperty({ example: "limono-argileux", required: false, nullable: true })
  type_sol?: string | null;

  @ApiProperty({ example: "goutte-a-goutte", required: false, nullable: true })
  methode_irrigation?: string | null;

  @ApiProperty({
    example: {
      type: "Polygon",
      coordinates: [
        [
          [-9.598, 30.428],
          [-9.597, 30.428],
          [-9.597, 30.429],
          [-9.598, 30.429],
          [-9.598, 30.428],
        ],
      ],
    },
    required: false,
    nullable: true,
  })
  coordonnees_polygone?: Record<string, any> | null;
}
