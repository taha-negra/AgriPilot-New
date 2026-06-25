import { ApiProperty } from "@nestjs/swagger";

export class CreateOperationMainOeuvreDto {
  @ApiProperty({ example: 1 })
  id_operation: number;

  @ApiProperty({ example: "AB123456", required: false, nullable: true })
  cin?: string | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_main_oeuvre?: number | null;

  @ApiProperty({ example: "permanent" })
  type_intervenant_snapshot: string;

  @ApiProperty({ example: "Alaoui Youssef", required: false, nullable: true })
  nom_snapshot?: string | null;

  @ApiProperty({ example: "Applicateur" })
  tache: string;

  @ApiProperty({ example: "horaire" })
  mode_remuneration: string;

  @ApiProperty({ example: 25 })
  tarif_snapshot: number;

  @ApiProperty({ example: 4, required: false, nullable: true })
  duree_heures_imputee?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  nombre_jours_imputes?: number | null;

  @ApiProperty({ example: 6, required: false, nullable: true })
  nombre_ouvriers?: number | null;

  @ApiProperty({ example: 2.5, required: false, nullable: true })
  quantite_facturee?: number | null;

  @ApiProperty({ example: 100, required: false, nullable: true })
  cout_total?: number | null;

  @ApiProperty({
    example: "Travail effectue le matin",
    required: false,
    nullable: true,
  })
  remarque?: string | null;
}
