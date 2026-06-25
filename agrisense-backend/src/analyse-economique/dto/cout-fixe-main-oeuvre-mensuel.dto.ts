import { ApiProperty } from "@nestjs/swagger";

export class CoutFixeMainOeuvreMensuelDto {
  @ApiProperty({ example: 2, description: "Mois de l'annee, de 1 a 12." })
  mois: number;

  @ApiProperty({
    example: 12000,
    description:
      "Masse salariale mensuelle globale des ouvriers permanents actifs de l'exploitation.",
  })
  masseSalarialeGlobale: number;

  @ApiProperty({
    example: 160,
    description:
      "Total des heures d'operations agricoles realisees sur la parcelle cible pendant ce mois.",
  })
  heuresParcelle: number;

  @ApiProperty({
    example: 200,
    description:
      "Total des heures d'operations agricoles realisees sur toutes les parcelles de l'exploitation pendant ce mois.",
  })
  heuresTotalesExploitation: number;

  @ApiProperty({
    example: 0.8,
    description:
      "Ratio d'effort ABC = heuresParcelle / heuresTotalesExploitation.",
  })
  ratioEffort: number;

  @ApiProperty({
    example: 9600,
    description:
      "Part mensuelle de la masse salariale permanente imputee a la parcelle.",
  })
  coutImputeMensuel: number;

  @ApiProperty({
    example: 9600,
    description:
      "Cumul progressif du cout impute depuis le debut de l'annee.",
  })
  coutImputeCumule: number;
}
