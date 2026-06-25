import { ApiProperty } from "@nestjs/swagger";

export class CreateVenteDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_produit?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_parcelle?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_parcelle_culture?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_lot_recolte?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_recolte?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_client?: number | null;

  @ApiProperty({ example: "2026-07-20", required: false, nullable: true })
  date_vente?: string | null;

  @ApiProperty({ example: 8000, required: false, nullable: true })
  quantite_vendue?: number | null;

  @ApiProperty({ example: 4.2, required: false, nullable: true })
  prix_unitaire?: number | null;

  @ApiProperty({ example: "kg", required: false, nullable: true })
  unite_quantite?: string | null;

  @ApiProperty({ example: "plateau", required: false, nullable: true })
  unite_autre_libelle?: string | null;

  @ApiProperty({ example: 4500, required: false, nullable: true })
  montant_total_recu_mad?: number | null;

  @ApiProperty({ example: 150, required: false, nullable: true })
  cout_transport?: number | null;

  @ApiProperty({ example: 50, required: false, nullable: true })
  cout_emballage?: number | null;

  @ApiProperty({ example: 100, required: false, nullable: true })
  cout_commission?: number | null;

  @ApiProperty({ example: 30, required: false, nullable: true })
  cout_manutention?: number | null;

  @ApiProperty({ example: 0, required: false, nullable: true })
  autres_charges_vente?: number | null;

  @ApiProperty({
    example: "Cooperative locale",
    required: false,
    nullable: true,
  })
  acheteur?: string | null;

  @ApiProperty({ example: "marche_gros", required: false, nullable: true })
  canal_vente?: string | null;

  @ApiProperty({
    example: "Contrat restaurant",
    required: false,
    nullable: true,
  })
  canal_vente_autre?: string | null;

  @ApiProperty({
    example: "Lot vendu apres tri",
    required: false,
    nullable: true,
  })
  remarque?: string | null;
}
