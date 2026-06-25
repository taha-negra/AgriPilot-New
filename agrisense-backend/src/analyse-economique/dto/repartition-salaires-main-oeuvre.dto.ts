import { ApiProperty } from "@nestjs/swagger";

export class RepartitionSalairesMainOeuvreCategorieDto {
  @ApiProperty({ example: "techniciens" })
  categorie: string;

  @ApiProperty({ example: "Techniciens" })
  libelle: string;

  @ApiProperty({ example: 2 })
  nombreSalaries: number;

  @ApiProperty({ example: 7200 })
  salaireMensuel: number;

  @ApiProperty({ example: 1200 })
  cotisationsMensuelles: number;

  @ApiProperty({ example: 8400 })
  coutMensuelTotal: number;

  @ApiProperty({ example: 42.5 })
  partPourcentage: number;

  @ApiProperty({ example: 21.4, nullable: true })
  coutHoraireRetenuMoyen: number | null;
}

export class RepartitionSalairesMainOeuvreDto {
  @ApiProperty({ example: 1 })
  idExploitation: number;

  @ApiProperty({ example: 4 })
  nombreSalaries: number;

  @ApiProperty({ example: 16800 })
  salaireMensuelTotal: number;

  @ApiProperty({ example: 2400 })
  cotisationsMensuellesTotal: number;

  @ApiProperty({ example: 19200 })
  masseSalarialeMensuelle: number;

  @ApiProperty({
    type: RepartitionSalairesMainOeuvreCategorieDto,
    isArray: true,
  })
  categories: RepartitionSalairesMainOeuvreCategorieDto[];
}
