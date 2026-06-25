import { ApiProperty } from "@nestjs/swagger";

export class GeneratePlanDto {
  @ApiProperty({ example: 1 })
  id_parcelle: number;

  @ApiProperty({ example: "2026-05-20" })
  date_j0_choisie: string;

  @ApiProperty({
    example: "a_planifier",
    enum: ["deja_mise_en_place", "a_planifier"],
  })
  situation_culture: "deja_mise_en_place" | "a_planifier";

  @ApiProperty({
    example: "courgette",
    required: false,
    nullable: true,
    enum: ["courgette", "potiron_citrouille"],
  })
  sous_type_courge?: "courgette" | "potiron_citrouille" | null;

  @ApiProperty({
    example: true,
    required: false,
    description:
      "Si true, renvoie une proposition de calendrier sans l'enregistrer.",
  })
  preview?: boolean;
}
