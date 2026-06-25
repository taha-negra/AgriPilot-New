import { ApiProperty } from "@nestjs/swagger";

export class CreateIntrantPurchaseDto {
  @ApiProperty({ example: 1 })
  id_exploitation: number;

  @ApiProperty({ example: "Ammonitrate" })
  nom_intrant: string;

  @ApiProperty({
    example: "fertilisant",
    description: "fertilisant, produit_phyto, semence, carburant ou autre",
  })
  categorie: string;

  @ApiProperty({ example: 5, required: false, nullable: true })
  id_fertilisant_reference?: number | null;

  @ApiProperty({ example: "NPK", required: false, nullable: true })
  type_detail?: string | null;

  @ApiProperty({ example: "15-15-15", required: false, nullable: true })
  composition?: string | null;

  @ApiProperty({ example: "Mancozebe", required: false, nullable: true })
  matiere_active?: string | null;

  @ApiProperty({ example: "Liquide", required: false, nullable: true })
  forme_produit?: string | null;

  @ApiProperty({ example: "Spunta", required: false, nullable: true })
  variete?: string | null;

  @ApiProperty({ example: "Pomme de terre", required: false, nullable: true })
  culture_associee?: string | null;

  @ApiProperty({
    example: "Tubercule-semence",
    required: false,
    nullable: true,
  })
  type_materiel_vegetal?: string | null;

  @ApiProperty({ example: "Diesel / Gasoil", required: false, nullable: true })
  type_carburant?: string | null;

  @ApiProperty({ example: "Emballage", required: false, nullable: true })
  sous_type?: string | null;

  @ApiProperty({ example: "AgriMaroc", required: false, nullable: true })
  marque?: string | null;

  @ApiProperty({ example: "2026-05-11" })
  date_achat: string;

  @ApiProperty({ example: "Cooperative Meknes", required: false })
  fournisseur?: string | null;

  @ApiProperty({ example: 100 })
  quantite: number;

  @ApiProperty({ example: "direct", required: false, nullable: true })
  mode_quantite?: string | null;

  @ApiProperty({ example: 10, required: false, nullable: true })
  nombre_sacs?: number | null;

  @ApiProperty({ example: 50, required: false, nullable: true })
  poids_sac_kg?: number | null;

  @ApiProperty({ example: "kg", required: false })
  unite?: string | null;

  @ApiProperty({ example: 20, required: false, nullable: true })
  seuil_alerte?: number | null;

  @ApiProperty({ example: "LOT-2026-05", required: false, nullable: true })
  lot?: string | null;

  @ApiProperty({ example: "2027-05-11", required: false, nullable: true })
  date_expiration?: string | null;

  @ApiProperty({ example: 480 })
  prix_total_paye?: number | null;

  @ApiProperty({
    example: 4.8,
    required: false,
    nullable: true,
    description: "Conserve la compatibilite avec les anciens appels.",
  })
  prix_unitaire?: number | null;

  @ApiProperty({ example: "Sac 50 kg", required: false, nullable: true })
  conditionnement?: string | null;

  @ApiProperty({ example: "Achat initial", required: false, nullable: true })
  note?: string | null;
}
