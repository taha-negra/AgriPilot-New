import { ApiProperty } from "@nestjs/swagger";
import {
  OperationEquipmentLineDto,
  OperationIntrantDto,
  OperationMainOeuvreLineDto,
} from "./create-operation.dto";

export class UpdateOperationDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_plan?: number | null;

  @ApiProperty({
    example: 12,
    required: false,
    nullable: true,
    description:
      "Operation planifiee source si la realisation vient du planning",
  })
  id_operation_planifiee?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_parcelle?: number | null;

  @ApiProperty({
    example: "Fertilisation de fond",
    required: false,
    nullable: true,
  })
  type_operation?: string | null;

  @ApiProperty({
    example: "POTATO_PLANTING",
    required: false,
    nullable: true,
    description:
      "Code stable de l'operation planifiee, independant du libelle affiche",
  })
  operation_code?: string | null;

  @ApiProperty({ example: "2026-03-05", required: false, nullable: true })
  date_operation?: string | null;

  @ApiProperty({
    example: "2026-03-07",
    required: false,
    nullable: true,
    description:
      "Date de fin reelle si l'operation s'est deroulee sur plusieurs jours",
  })
  date_fin_reelle?: string | null;

  @ApiProperty({ example: 4, required: false, nullable: true })
  duree_operation?: number | null;

  @ApiProperty({
    example: "realisation",
    required: false,
    nullable: true,
  })
  origine_operation?: string | null;

  @ApiProperty({
    example: "Fertilisation",
    required: false,
    nullable: true,
  })
  categorie_operation?: string | null;

  @ApiProperty({
    example: "manuel",
    required: false,
    nullable: true,
  })
  type_detaille?: string | null;

  @ApiProperty({ example: 3.5, required: false, nullable: true })
  duree_heures?: number | null;

  @ApiProperty({ example: false, required: false, nullable: true })
  multi_jours?: boolean | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  nombre_jours?: number | null;

  @ApiProperty({ example: 1.25, required: false, nullable: true })
  surface_concernee?: number | null;

  @ApiProperty({
    example: 4,
    required: false,
    nullable: true,
    description:
      "Nombre de permanents mobilises; sert uniquement aux ratios d'imputation, pas au cout direct.",
  })
  nombre_personnes_permanentes?: number | null;

  @ApiProperty({
    example: 20,
    required: false,
    nullable: true,
    description:
      "Heures-homme reelles de main-d'oeuvre permanente; valeur d'analyse, jamais cout direct d'operation.",
  })
  heures_reelles_main_oeuvre_permanente?: number | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  heures_reelles_disponibles?: boolean | null;

  @ApiProperty({
    example: "Intervention realisee apres ressuyage du sol.",
    required: false,
    nullable: true,
  })
  remarques?: string | null;

  @ApiProperty({
    example: { mode_application: "manuel" },
    required: false,
    nullable: true,
  })
  details_techniques?: Record<string, any> | null;

  @ApiProperty({
    example: ["CIN000001", "CIN000002"],
    required: false,
    nullable: true,
  })
  main_oeuvre_cins?: string[] | null;

  @ApiProperty({
    type: [OperationMainOeuvreLineDto],
    required: false,
    nullable: true,
  })
  main_oeuvre_lignes?: OperationMainOeuvreLineDto[] | null;

  @ApiProperty({ example: [1, 2], required: false, nullable: true })
  equipements_ids?: number[] | null;

  @ApiProperty({
    type: [OperationEquipmentLineDto],
    required: false,
    nullable: true,
  })
  equipements_lignes?: OperationEquipmentLineDto[] | null;

  @ApiProperty({
    type: [OperationIntrantDto],
    required: false,
    nullable: true,
  })
  intrants?: OperationIntrantDto[] | null;
}
