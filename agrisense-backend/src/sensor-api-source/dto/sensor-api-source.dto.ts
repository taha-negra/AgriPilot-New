import { ApiProperty } from "@nestjs/swagger";

export type SensorApiAuthType = "api_key_header" | "api_key_query" | "bearer";

export class UpsertSensorApiSourceDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  user_id?: number | null;

  @ApiProperty({ example: 1 })
  exploitation_id?: number | null;

  @ApiProperty({ example: "VisioGreen ENA Meknes" })
  source_name?: string | null;

  @ApiProperty({ example: "VisioGreen" })
  provider_name?: string | null;

  @ApiProperty({
    example: "https://api.visiogreenafrica.com/api/clients/pdg",
  })
  base_url?: string | null;

  @ApiProperty({ example: "18", required: false, nullable: true })
  farm_external_id?: string | null;

  @ApiProperty({ example: "farm_id", required: false })
  farm_param_name?: string | null;

  @ApiProperty({
    example: "api_key_header",
    enum: ["api_key_header", "api_key_query", "bearer"],
  })
  auth_type?: SensorApiAuthType | null;

  @ApiProperty({ example: "x-api-key", required: false })
  auth_header_name?: string | null;

  @ApiProperty({
    example: "CLE_RETIREE_CLE_RETIREE_CLE_RETIREE_",
    required: false,
    nullable: true,
    description:
      "Envoyee uniquement vers le backend. Laisser vide lors d'une modification pour conserver la cle existante.",
  })
  api_key?: string | null;

  @ApiProperty({ example: "/latest", required: false })
  latest_endpoint?: string | null;

  @ApiProperty({ example: "/sensors", required: false })
  sensors_endpoint?: string | null;

  @ApiProperty({ example: "/readings", required: false })
  readings_endpoint?: string | null;

  @ApiProperty({ example: "/reading-values", required: false })
  reading_values_endpoint?: string | null;

  @ApiProperty({
    example: ["farm_id", "sensor_id", "reading_id", "date_start", "date_end"],
    required: false,
    nullable: true,
  })
  parameter_names?: string[] | null;

  @ApiProperty({ example: true, required: false })
  is_active?: boolean | null;
}

export class TestSensorApiSourceDto extends UpsertSensorApiSourceDto {
  @ApiProperty({
    example: 1,
    required: false,
    nullable: true,
    description:
      "Si renseigne, le backend peut tester une source deja enregistree sans renvoyer la cle au frontend.",
  })
  source_id?: number | null;
}
