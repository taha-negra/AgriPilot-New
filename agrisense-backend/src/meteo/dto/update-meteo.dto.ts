import { ApiProperty } from "@nestjs/swagger";

export class UpdateMeteoDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_exploitation?: number | null;

  @ApiProperty({ example: 30.4278, required: false, nullable: true })
  latitude?: number | null;

  @ApiProperty({ example: -9.5981, required: false, nullable: true })
  longitude?: number | null;

  @ApiProperty({
    example: "2026-05-06T10:00:00Z",
    required: false,
    nullable: true,
  })
  date_mesure?: string | null;

  @ApiProperty({ example: 24.8, required: false, nullable: true })
  temperature?: number | null;

  @ApiProperty({ example: 62, required: false, nullable: true })
  humidite?: number | null;

  @ApiProperty({ example: 0.2, required: false, nullable: true })
  precipitation?: number | null;

  @ApiProperty({ example: 11.4, required: false, nullable: true })
  vitesse_vent?: number | null;

  @ApiProperty({ example: "Open-Meteo", required: false, nullable: true })
  source?: string | null;
}
