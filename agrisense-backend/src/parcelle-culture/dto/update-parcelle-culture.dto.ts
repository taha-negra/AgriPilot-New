import { ApiProperty } from "@nestjs/swagger";

export class UpdateParcelleCultureDto {
  @ApiProperty({ example: 1, required: false })
  id_parcelle?: number;

  @ApiProperty({ example: 1, required: false })
  id_culture?: number;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_itineraire?: number | null;

  @ApiProperty({ example: "2026-03-01", required: false, nullable: true })
  date_debut?: string | null;

  @ApiProperty({ example: "2026-07-15", required: false, nullable: true })
  date_fin?: string | null;

  @ApiProperty({
    example: "Légumineuses",
    required: false,
    nullable: true,
    description:
      "Culture precedente de la parcelle pour les alertes de rotation",
  })
  precedent_cultural?: string | null;

  @ApiProperty({
    example: "parcelles_distinctes",
    required: false,
    nullable: true,
    description:
      "Choix d'inscription lorsque plusieurs parcelles portent la meme culture",
  })
  mode_traitement_meme_culture?: string | null;

  @ApiProperty({
    example: "exp-1-culture-tomate",
    required: false,
    nullable: true,
    description:
      "Code de groupe pour les parcelles traitees comme un meme bloc cultural",
  })
  groupe_traitement_meme_culture?: string | null;

  @ApiProperty({
    example: "Campagne 2025/2026",
    required: false,
    nullable: true,
    description: "Libelle libre de campagne rattache a cette parcelle-culture",
  })
  campagne?: string | null;
}
