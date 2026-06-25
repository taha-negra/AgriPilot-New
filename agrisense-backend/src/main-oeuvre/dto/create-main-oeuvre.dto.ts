import { ApiProperty } from "@nestjs/swagger";

export class CreateMainOeuvreDto {
  @ApiProperty({ example: "AB123456", required: false, nullable: true })
  cin?: string | null;

  @ApiProperty({ example: 1 })
  id_exploitation: number;

  @ApiProperty({ example: "permanent", required: false, nullable: true })
  type_main_oeuvre?: string | null;

  @ApiProperty({
    example: "ouvriers_qualifies",
    required: false,
    nullable: true,
    description:
      "Categorie metier du permanent: ingenieurs_cadres, techniciens, ouvriers_qualifies, ouvriers_non_qualifies_saisonniers ou autre.",
  })
  categorie_main_oeuvre?: string | null;

  @ApiProperty({ example: "Ait Ali", required: false, nullable: true })
  nom?: string | null;

  @ApiProperty({ example: "Youssef", required: false, nullable: true })
  prenom?: string | null;

  @ApiProperty({ example: "Youssef Ait Ali", required: false, nullable: true })
  nom_mo?: string | null;

  @ApiProperty({ example: "journalier", required: false, nullable: true })
  type_mo?: string | null;

  @ApiProperty({ example: "ouvrier agricole", required: false, nullable: true })
  poste?: string | null;

  @ApiProperty({ example: "ouvrier agricole", required: false, nullable: true })
  poste_ou_role?: string | null;

  @ApiProperty({
    example: "Ouvrier polyvalent",
    required: false,
    nullable: true,
  })
  fonction?: string | null;

  @ApiProperty({ example: "Chef de serre", required: false, nullable: true })
  fonction_autre?: string | null;

  @ApiProperty({ example: "+212600000000", required: false, nullable: true })
  telephone?: string | null;

  @ApiProperty({ example: "2026-01-15", required: false, nullable: true })
  date_debut?: string | null;

  @ApiProperty({ example: "2026-01-15", required: false, nullable: true })
  date_entree?: string | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  declare_cnss?: boolean | null;

  @ApiProperty({ example: "123456789", required: false, nullable: true })
  numero_cnss?: string | null;

  @ApiProperty({ example: "2026-01-15", required: false, nullable: true })
  date_affiliation_cnss?: string | null;

  @ApiProperty({ example: 3000, required: false, nullable: true })
  salaire_mensuel?: number | null;

  @ApiProperty({ example: 3000, required: false, nullable: true })
  salaire_mensuel_mad?: number | null;

  @ApiProperty({ example: 620, required: false, nullable: true })
  cotisations_sociales_mensuelles_mad?: number | null;

  @ApiProperty({ example: "automatique", required: false, nullable: true })
  mode_calcul_cout_horaire?: string | null;

  @ApiProperty({ example: 176, required: false, nullable: true })
  heures_mensuelles_reference?: number | null;

  @ApiProperty({ example: 18, required: false, nullable: true })
  cout_horaire_direct?: number | null;

  @ApiProperty({ example: 17.05, required: false, nullable: true })
  cout_horaire_calcule?: number | null;

  @ApiProperty({ example: 17.4, required: false, nullable: true })
  cout_horaire_calcule_mad_h?: number | null;

  @ApiProperty({ example: 25, required: false, nullable: true })
  cout_horaire_personnalise_mad_h?: number | null;

  @ApiProperty({ example: 17.4, required: false, nullable: true })
  cout_horaire_retenu_mad_h?: number | null;

  @ApiProperty({ example: "journalier", required: false, nullable: true })
  mode_remuneration_defaut?: string | null;

  @ApiProperty({ example: 150, required: false, nullable: true })
  tarif_defaut?: number | null;

  @ApiProperty({ example: "Cueilleur", required: false, nullable: true })
  tache_habituelle?: string | null;

  @ApiProperty({ example: 35, required: false, nullable: true })
  cout?: number | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  actif?: boolean | null;

  @ApiProperty({
    example: "Disponible toute la semaine",
    required: false,
    nullable: true,
  })
  remarque?: string | null;

  @ApiProperty({
    example: "data:image/jpeg;base64,/9j/4AAQSkZJRg...",
    required: false,
    nullable: true,
  })
  photo_url?: string | null;
}
