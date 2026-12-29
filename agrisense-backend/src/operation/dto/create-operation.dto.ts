import { ApiProperty } from "@nestjs/swagger";

export class OperationIntrantDto {
  @ApiProperty({ example: "fertilisant" })
  type_intrant: string;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_semence?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_fertilisant?: number | null;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_produit_phyto?: number | null;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_carburant?: number | null;

  @ApiProperty({ example: null, required: false, nullable: true })
  id_article_autre?: number | null;

  @ApiProperty({ example: 12 })
  quantite_utilisee: number;
}

export class OperationMainOeuvreLineDto {
  @ApiProperty({
    example: "occasionnelle_globale",
    description:
      "main-d'oeuvre occasionnelle uniquement dans une operation; les permanents sont traites plus tard comme cout fixe de campagne",
  })
  type_intervenant: string;

  @ApiProperty({ example: "PERM-001", required: false, nullable: true })
  cin?: string | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  enregistrer_intervenant?: boolean | null;

  @ApiProperty({ example: "Alaoui", required: false, nullable: true })
  nom?: string | null;

  @ApiProperty({ example: "Youssef", required: false, nullable: true })
  prenom?: string | null;

  @ApiProperty({ example: "+212600000000", required: false, nullable: true })
  telephone?: string | null;

  @ApiProperty({ example: "Tractoriste", required: false, nullable: true })
  poste_ou_role?: string | null;

  @ApiProperty({ example: "Applicateur" })
  tache: string;

  @ApiProperty({ example: "horaire" })
  mode_remuneration: string;

  @ApiProperty({ example: 25 })
  tarif: number;

  @ApiProperty({ example: 4, required: false, nullable: true })
  duree_heures_imputee?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  nombre_jours_imputes?: number | null;

  @ApiProperty({ example: 6, required: false, nullable: true })
  nombre_ouvriers?: number | null;

  @ApiProperty({ example: 42, required: false, nullable: true })
  heures_totales_travaillees?: number | null;

  @ApiProperty({ example: 900, required: false, nullable: true })
  montant_total_paye?: number | null;

  @ApiProperty({ example: 2.5, required: false, nullable: true })
  quantite_facturee?: number | null;

  @ApiProperty({
    example: "Equipe de recolte du douar voisin",
    required: false,
    nullable: true,
  })
  remarque?: string | null;
}

export class OperationEquipmentLineDto {
  @ApiProperty({ example: "permanent", description: "permanent ou loue" })
  type_usage: string;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_equipement_permanent?: number | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  id_materiel_reference?: number | null;

  @ApiProperty({ example: 3.5, required: false, nullable: true })
  duree_utilisation_heures?: number | null;

  @ApiProperty({ example: "heure", required: false, nullable: true })
  mode_facturation?: string | null;

  @ApiProperty({ example: 350, required: false, nullable: true })
  tarif_unitaire_mad?: number | null;

  @ApiProperty({ example: 2, required: false, nullable: true })
  quantite_facturee?: number | null;

  @ApiProperty({ example: true, required: false, nullable: true })
  carburant_inclus_location?: boolean | null;

  @ApiProperty({ example: false, required: false, nullable: true })
  operateur_inclus?: boolean | null;

  @ApiProperty({ example: 80, required: false, nullable: true })
  tarif_chauffeur_mad?: number | null;

  @ApiProperty({ example: "horaire", required: false, nullable: true })
  mode_remuneration_chauffeur?: string | null;

  @ApiProperty({ example: 1, required: false, nullable: true })
  nombre_jours_chauffeur?: number | null;

  @ApiProperty({ example: "reelle", required: false, nullable: true })
  quantite_carburant_mode?: string | null;

  @ApiProperty({ example: 12, required: false, nullable: true })
  quantite_carburant_l?: number | null;

  @ApiProperty({
    example: "stock",
    required: false,
    nullable: true,
    description:
      "Le carburant consommé dans une opération doit provenir du stock.",
  })
  origine_carburant?: string | null;

  @ApiProperty({ example: "prix_litre", required: false, nullable: true })
  mode_valorisation_hors_stock?: string | null;

  @ApiProperty({ example: 13.5, required: false, nullable: true })
  prix_litre_hors_stock_mad?: number | null;

  @ApiProperty({ example: 180, required: false, nullable: true })
  cout_total_carburant_hors_stock_mad?: number | null;

  @ApiProperty({ example: 5, required: false, nullable: true })
  id_article_stock_carburant?: number | null;
}

export class CreateOperationDto {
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
    description: "planification ou realisation",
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
    example: [
      {
        type_intrant: "fertilisant",
        id_semence: null,
        id_fertilisant: 1,
        id_produit_phyto: null,
        quantite_utilisee: 12,
      },
    ],
  })
  intrants?: OperationIntrantDto[] | null;
}
