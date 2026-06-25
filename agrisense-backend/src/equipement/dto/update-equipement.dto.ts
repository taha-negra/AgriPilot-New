import { ApiProperty } from "@nestjs/swagger";

export class UpdateEquipementDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_exploitation?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_materiel_reference?: number | null;

  @ApiProperty({
    example: "Tracteur principal",
    required: false,
    nullable: true,
  })
  nom_interne?: string | null;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_fournisseur?: number | null;

  @ApiProperty({ example: "tracteur", required: false, nullable: true })
  type_em?: string | null;

  @ApiProperty({ example: "2025-10-01", required: false, nullable: true })
  date_acquisition?: string | null;

  @ApiProperty({ example: 120, required: false, nullable: true })
  cout_utilisation?: number | null;

  @ApiProperty({ example: "operationnel", required: false, nullable: true })
  etat?: string | null;

  @ApiProperty({ example: "Massey Ferguson", required: false, nullable: true })
  marque?: string | null;

  @ApiProperty({ example: "MF 4708", required: false, nullable: true })
  modele?: string | null;

  @ApiProperty({ example: "neuf", required: false, nullable: true })
  etat_acquisition?: string | null;

  @ApiProperty({ example: 2024, required: false, nullable: true })
  annee_acquisition?: number | null;

  @ApiProperty({ example: 2022, required: false, nullable: true })
  annee_fabrication?: number | null;

  @ApiProperty({ example: 3200, required: false, nullable: true })
  heures_utilisation_avant_achat?: number | null;

  @ApiProperty({ example: 35, required: false, nullable: true })
  majoration_reparation_occasion_pct?: number | null;

  @ApiProperty({ example: 4500, required: false, nullable: true })
  cout_remise_etat_initiale_mad?: number | null;

  @ApiProperty({ example: "bon", required: false, nullable: true })
  etat_actuel?: string | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  actif?: boolean | null;

  @ApiProperty({ example: 220000, required: false, nullable: true })
  prix_achat_mad?: number | null;

  @ApiProperty({ example: 12000, required: false, nullable: true })
  cout_annuel_entretien_mad?: number | null;

  @ApiProperty({ example: 15, required: false, nullable: true })
  duree_vie_retenue_ans?: number | null;

  @ApiProperty({ example: 400, required: false, nullable: true })
  heures_annuelles_retenues?: number | null;

  @ApiProperty({ example: 0.33, required: false, nullable: true })
  taux_valeur_residuelle_applique?: number | null;

  @ApiProperty({ example: "diesel", required: false, nullable: true })
  type_carburant?: string | null;

  @ApiProperty({ example: 80, required: false, nullable: true })
  puissance_ch?: number | null;

  @ApiProperty({ example: 8.5, required: false, nullable: true })
  consommation_moyenne_l_h?: number | null;

  @ApiProperty({
    example: "Utilise pour les travaux du sol.",
    required: false,
    nullable: true,
  })
  remarque?: string | null;
}
