import { ApiProperty } from "@nestjs/swagger";

export class UpdatePlanDto {
  @ApiProperty({ example: 1, required: false })
  id_parcelle_culture?: number;

  @ApiProperty({ example: "2026-03-03", required: false, nullable: true })
  date_demande?: string | null;

  @ApiProperty({ example: "2026-03-05", required: false, nullable: true })
  date_operation?: string | null;

  @ApiProperty({ example: "planifie", required: false, nullable: true })
  etat?: string | null;
}
