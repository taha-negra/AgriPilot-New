import { ApiProperty } from "@nestjs/swagger";

export class UpdateProduitPhytoDto {
  @ApiProperty({ example: 1, required: false, nullable: true })
  id_stock?: number | null;

  @ApiProperty({
    example: "BioFongicide Cuivre",
    required: false,
    nullable: true,
  })
  nom_produit?: string | null;

  @ApiProperty({ example: "fongicide", required: false, nullable: true })
  type_produit?: string | null;

  @ApiProperty({ example: 2.5, required: false, nullable: true })
  dose_conseillee?: number | null;

  @ApiProperty({ example: 48, required: false, nullable: true })
  prix_unitaire?: number | null;
}
