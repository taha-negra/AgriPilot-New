export type TriggerType =
  | "avant_j0"
  | "a_j0"
  | "apres_j0"
  | "liee_a_un_stade"
  | "fenetre_etendue";

export type ImportanceLevel = "élevée" | "moyenne" | "informative";

export interface SetupWindowTemplate {
  label: string;
  startMonth: number;
  startDay: number;
  endMonth: number;
  endDay: number;
  scenario?: string;
}

export interface PlannedOperationTemplate {
  operationCode: string;
  name: string;
  category: string;
  trigger: TriggerType;
  targetOffset: number;
  startOffset?: number;
  endOffset?: number;
  stage?: string;
  objective: string;
  shortInstruction: string;
  detailedInstruction: string;
  checks: string[];
  warning?: string;
  importance?: ImportanceLevel;
  multiDays?: boolean;
  visibleHome?: boolean;
}

export interface PlannedStageTemplate {
  name: string;
  startOffset: number;
  endOffset: number;
  description: string;
  importance?: ImportanceLevel;
}

export interface TechnicalItineraryTemplate {
  key: string;
  cultureLabel: string;
  aliases: string[];
  j0Label: string;
  setupWindows: SetupWindowTemplate[];
  operations: PlannedOperationTemplate[];
  stages: PlannedStageTemplate[];
  note?: string;
}

const commonChecks = [
  "La parcelle est accessible.",
  "Les moyens nécessaires sont disponibles.",
  "Les conditions de sol et de météo permettent l'intervention.",
];

export const potatoTemplate: TechnicalItineraryTemplate = {
  key: "pomme_de_terre",
  cultureLabel: "Pomme de terre",
  aliases: ["pomme de terre", "patate"],
  j0Label: "Date de plantation des tubercules au champ",
  setupWindows: [
    {
      label: "Culture de saison",
      scenario: "Saison",
      startMonth: 2,
      startDay: 1,
      endMonth: 3,
      endDay: 31,
    },
    {
      label: "Vraie saison",
      scenario: "Vraie saison",
      startMonth: 5,
      startDay: 1,
      endMonth: 5,
      endDay: 31,
    },
    {
      label: "Arrière-saison",
      scenario: "Arrière-saison",
      startMonth: 8,
      startDay: 1,
      endMonth: 8,
      endDay: 31,
    },
    {
      label: "Primeur",
      scenario: "Primeur",
      startMonth: 10,
      startDay: 1,
      endMonth: 10,
      endDay: 31,
    },
  ],
  operations: [
    {
      operationCode: "POTATO_SOIL_PREPARATION",
      name: "Préparation du sol",
      category: "préparation_sol",
      trigger: "avant_j0",
      targetOffset: -30,
      startOffset: -35,
      endOffset: -20,
      objective: "Obtenir un sol meuble et bien structuré avant la plantation.",
      shortInstruction:
        "Préparer un sol meuble et bien structuré avant plantation.",
      detailedInstruction:
        "Travailler le sol suffisamment tôt pour faciliter la mise en place des tubercules et limiter les grosses mottes.",
      checks: [
        "Sol accessible",
        "Sol non excessivement humide",
        "Matériel disponible",
      ],
      warning:
        "Éviter d'intervenir sur un sol détrempé pour ne pas dégrader sa structure.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_BASE_FERTILIZATION",
      name: "Fumure de fond",
      category: "fertilisation",
      trigger: "avant_j0",
      targetOffset: -30,
      startOffset: -35,
      endOffset: -20,
      objective: "Mettre à disposition les éléments nutritifs de départ.",
      shortInstruction:
        "Incorporer la fumure de fond prévue avant la plantation.",
      detailedInstruction:
        "Réaliser l'apport de fond puis l'incorporer de manière homogène avant la plantation des tubercules.",
      checks: [
        "Intrants disponibles",
        "Dose préparée",
        "Sol prêt pour incorporation",
      ],
      warning: "Ne pas appliquer avant une forte pluie immédiate.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_PLANTING",
      name: "Plantation des tubercules",
      category: "semis_plantation",
      trigger: "a_j0",
      targetOffset: 0,
      objective: "Installer les tubercules au champ.",
      shortInstruction: "Mettre en place les tubercules au champ.",
      detailedInstruction:
        "Planter les tubercules triés sur des lignes régulières en respectant l'espacement prévu.",
      checks: ["Tubercules triés", "Sillons prêts", "Sol suffisamment meuble"],
      warning:
        "Une plantation irrégulière crée des zones trop denses ou trop vides.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_EMERGENCE_MONITORING",
      name: "Surveillance de la levée",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 15,
      startOffset: 10,
      endOffset: 25,
      objective: "Vérifier l'homogénéité de la levée.",
      shortInstruction: "Vérifier la régularité de la levée.",
      detailedInstruction:
        "Observer plusieurs zones de la parcelle pour repérer les manques, les zones mal levées ou les problèmes de démarrage.",
      checks: [
        "Zones mal levées",
        "Trous dans les rangs",
        "Plants faibles ou absents",
      ],
      importance: "moyenne",
    },
    {
      operationCode: "POTATO_INITIAL_WEEDING",
      name: "Binage / désherbage initial",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 25,
      startOffset: 20,
      endOffset: 35,
      objective: "Limiter les adventices au début du cycle.",
      shortInstruction: "Limiter les adventices au début du cycle.",
      detailedInstruction:
        "Intervenir superficiellement lorsque les adventices apparaissent et que le passage ne risque pas d'abîmer les jeunes plants.",
      checks: [
        "Adventices visibles",
        "Sol ressuyé",
        "Plants bien identifiables",
      ],
      warning: "Éviter un passage trop agressif près des plants.",
    },
    {
      operationCode: "POTATO_FIRST_HILLING",
      name: "Premier buttage",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 35,
      startOffset: 30,
      endOffset: 45,
      objective: "Renforcer les buttes autour des plants.",
      shortInstruction: "Renforcer les buttes autour des plants.",
      detailedInstruction:
        "Ramener de la terre autour des plants pour protéger la zone de formation des tubercules.",
      checks: [
        "Plants suffisamment développés",
        "Sol meuble",
        "Lignes visibles",
      ],
      warning:
        "Un buttage tardif ou irrégulier protège moins bien les tubercules.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_FIRST_TOP_DRESSING",
      name: "Apport de couverture N + K2O",
      category: "fertilisation",
      trigger: "apres_j0",
      targetOffset: 35,
      startOffset: 30,
      endOffset: 45,
      objective: "Soutenir la croissance à mi-cycle.",
      shortInstruction:
        "Réaliser l'apport de couverture associé à la mi-croissance.",
      detailedInstruction:
        "Appliquer l'apport prévu lorsque la culture est installée et que le sol peut valoriser la fertilisation.",
      checks: [
        "Plants vigoureux",
        "Intrants disponibles",
        "Pas de forte pluie immédiate",
      ],
      warning: "Un apport lessivé ou trop tardif perd en efficacité.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_MID_GROWTH_IRRIGATION",
      name: "Irrigation d'appoint à mi-croissance",
      category: "irrigation",
      trigger: "apres_j0",
      targetOffset: 40,
      startOffset: 35,
      endOffset: 45,
      objective: "Éviter le stress hydrique pendant la croissance.",
      shortInstruction:
        "Vérifier le besoin hydrique et irriguer si nécessaire.",
      detailedInstruction:
        "Observer l'humidité du sol et déclencher l'irrigation seulement si la culture présente un besoin réel.",
      checks: [
        "Sol qui sèche",
        "Système fonctionnel",
        "Pas de pluie utile immédiate",
      ],
      importance: "élevée",
    },
    {
      operationCode: "POTATO_SECOND_HILLING",
      name: "Deuxième buttage",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 49,
      startOffset: 45,
      endOffset: 55,
      objective: "Compléter la protection des tubercules.",
      shortInstruction: "Compléter le buttage pour protéger les tubercules.",
      detailedInstruction:
        "Renforcer les buttes sans découvrir les tubercules ni blesser les plants.",
      checks: [
        "Premier buttage en place",
        "Buttes à consolider",
        "Passage possible",
      ],
      warning: "Ne pas découvrir les tubercules pendant l'intervention.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_TUBERIZATION_IRRIGATION",
      name: "Irrigation à la tubérisation",
      category: "irrigation",
      trigger: "apres_j0",
      targetOffset: 57,
      startOffset: 55,
      endOffset: 60,
      objective:
        "Sécuriser l'alimentation en eau pendant la formation des tubercules.",
      shortInstruction:
        "Maintenir une bonne alimentation hydrique pendant la tubérisation.",
      detailedInstruction:
        "Contrôler l'humidité du sol pendant cette période sensible et irriguer si nécessaire.",
      checks: [
        "Sol insuffisamment humide",
        "Plants actifs",
        "Ressource en eau disponible",
      ],
      warning: "Un stress hydrique à ce stade pénalise fortement le potentiel.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_SANITARY_WATER_MONITORING",
      name: "Surveillance sanitaire et hydrique",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 60,
      startOffset: 55,
      endOffset: 70,
      objective: "Contrôler l'état sanitaire et l'humidité du sol.",
      shortInstruction:
        "Contrôler l'état sanitaire général et l'humidité du sol.",
      detailedInstruction:
        "Observer les feuilles, les rangs et le sol pour détecter précocement un problème sanitaire ou hydrique.",
      checks: [
        "Taches foliaires",
        "Plants affaiblis",
        "Sol trop sec ou trop humide",
      ],
      importance: "moyenne",
    },
    {
      operationCode: "POTATO_BULKING_IRRIGATION",
      name: "Irrigation au début du grossissement",
      category: "irrigation",
      trigger: "apres_j0",
      targetOffset: 77,
      startOffset: 75,
      endOffset: 85,
      objective: "Accompagner la mise en calibre des tubercules.",
      shortInstruction:
        "Assurer l'alimentation en eau pendant le grossissement des tubercules.",
      detailedInstruction:
        "Vérifier que la culture ne subit pas de déficit hydrique au début du grossissement.",
      checks: [
        "Sol qui s'assèche",
        "Végétation active",
        "Pas de pluie utile immédiate",
      ],
      warning: "Cette irrigation soutient la mise en calibre.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_POTASSIUM_TOP_DRESSING",
      name: "Apport potassique de grossissement",
      category: "fertilisation",
      trigger: "apres_j0",
      targetOffset: 77,
      startOffset: 75,
      endOffset: 85,
      objective: "Accompagner le grossissement et la qualité des tubercules.",
      shortInstruction:
        "Réaliser l'apport potassique prévu au début du grossissement.",
      detailedInstruction:
        "Apporter le potassium dans la fenêtre prévue, en cohérence avec le programme de fertilisation.",
      checks: [
        "Phase de grossissement atteinte",
        "Intrants disponibles",
        "Météo favorable",
      ],
      warning: "Ne pas attendre la fin du cycle pour réaliser cet apport.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_STOP_IRRIGATION",
      name: "Arrêt de l'irrigation",
      category: "irrigation",
      trigger: "apres_j0",
      targetOffset: 100,
      startOffset: 95,
      endOffset: 110,
      objective: "Préparer la maturation et la récolte.",
      shortInstruction: "Suspendre l'irrigation avant la récolte.",
      detailedInstruction:
        "Réduire puis arrêter les apports d'eau lorsque la récolte approche et que le calendrier le prévoit.",
      checks: [
        "Récolte proche",
        "Fin de cycle atteinte",
        "Aucun besoin exceptionnel d'eau",
      ],
      warning: "Maintenir l'irrigation trop tard peut compliquer la récolte.",
      importance: "élevée",
    },
    {
      operationCode: "POTATO_HARVEST",
      name: "Récolte",
      category: "récolte",
      trigger: "fenetre_etendue",
      targetOffset: 115,
      startOffset: 100,
      endOffset: 130,
      objective: "Récolter à maturité en limitant les blessures.",
      shortInstruction:
        "Organiser la récolte lorsque la culture atteint la maturité attendue.",
      detailedInstruction:
        "Préparer les moyens de récolte et manipuler les tubercules avec soin.",
      checks: [
        "Maturité atteinte",
        "Sol praticable",
        "Contenants et main-d'œuvre prêts",
      ],
      warning: "Éviter la récolte sur sol très humide.",
      importance: "élevée",
      multiDays: true,
    },
  ],
  stages: [
    {
      name: "Installation et levée",
      startOffset: 0,
      endOffset: 20,
      description: "La culture s'installe et les plants émergent.",
    },
    {
      name: "Croissance végétative",
      startOffset: 20,
      endOffset: 50,
      description: "Le feuillage se développe et prépare la tubérisation.",
    },
    {
      name: "Tubérisation",
      startOffset: 50,
      endOffset: 70,
      description: "Les tubercules commencent à se former.",
    },
    {
      name: "Grossissement des tubercules",
      startOffset: 70,
      endOffset: 100,
      description:
        "Les tubercules grossissent et déterminent le calibre final.",
    },
    {
      name: "Maturation",
      startOffset: 100,
      endOffset: 120,
      description: "La culture termine son cycle avant la récolte.",
    },
  ],
};

export const tomatoTemplate: TechnicalItineraryTemplate = {
  key: "tomate",
  cultureLabel: "Tomate",
  aliases: ["tomate", "tomato"],
  j0Label: "Date de transplantation au champ",
  setupWindows: [
    {
      label: "Zone littorale estimée",
      scenario: "Zone littorale",
      startMonth: 2,
      startDay: 20,
      endMonth: 4,
      endDay: 30,
    },
    {
      label: "Zone intérieure / continentale estimée",
      scenario: "Zone intérieure",
      startMonth: 4,
      startDay: 20,
      endMonth: 5,
      endDay: 15,
    },
  ],
  operations: [
    {
      operationCode: "TOMATO_SOIL_PREPARATION",
      name: "Préparation du sol",
      category: "préparation_sol",
      trigger: "avant_j0",
      targetOffset: -25,
      startOffset: -35,
      endOffset: -15,
      objective: "Préparer la parcelle avant transplantation.",
      shortInstruction: "Préparer la parcelle avant transplantation.",
      detailedInstruction:
        "Travailler et niveler le sol pour faciliter la reprise des plants.",
      checks: commonChecks,
      importance: "élevée",
    },
    {
      operationCode: "TOMATO_BASE_FERTILIZATION",
      name: "Fumure de fond",
      category: "fertilisation",
      trigger: "avant_j0",
      targetOffset: -15,
      startOffset: -25,
      endOffset: -7,
      objective: "Installer la nutrition de départ.",
      shortInstruction: "Réaliser l'apport de fond avant la mise en place.",
      detailedInstruction:
        "Apporter et incorporer la fumure de fond avant la transplantation.",
      checks: ["Intrants disponibles", "Sol préparé", "Dose vérifiée"],
      importance: "élevée",
    },
    {
      operationCode: "TOMATO_TRANSPLANTING",
      name: "Transplantation au champ",
      category: "semis_plantation",
      trigger: "a_j0",
      targetOffset: 0,
      objective: "Installer les plants de tomate au champ.",
      shortInstruction: "Installer les plants de tomate au champ.",
      detailedInstruction:
        "Repiquer les plants de manière régulière et limiter le stress de reprise.",
      checks: ["Plants vigoureux", "Lignes prêtes", "Irrigation disponible"],
      importance: "élevée",
    },
    {
      operationCode: "TOMATO_ESTABLISHMENT_IRRIGATION",
      name: "Irrigation de reprise",
      category: "irrigation",
      trigger: "a_j0",
      targetOffset: 0,
      startOffset: 0,
      endOffset: 1,
      objective: "Favoriser la reprise juste après transplantation.",
      shortInstruction: "Irriguer immédiatement après transplantation.",
      detailedInstruction:
        "Apporter l'eau nécessaire pour limiter le stress et aider les plants à reprendre.",
      checks: ["Plants repiqués", "Système prêt", "Sol pas déjà saturé"],
      importance: "élevée",
    },
    {
      operationCode: "TOMATO_ESTABLISHMENT_MONITORING",
      name: "Surveillance de la reprise",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 7,
      startOffset: 5,
      endOffset: 12,
      objective: "Vérifier l'état des plants après transplantation.",
      shortInstruction: "Vérifier l'état des plants après transplantation.",
      detailedInstruction:
        "Observer la reprise, les plants flétris et les zones à corriger.",
      checks: ["Plants flétris", "Manquants", "Humidité du sol"],
    },
    {
      operationCode: "TOMATO_MISSING_PLANTS_REPLACEMENT",
      name: "Remplacement des manquants",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 8,
      startOffset: 5,
      endOffset: 12,
      objective: "Maintenir un peuplement homogène.",
      shortInstruction: "Remplacer les plants non repris si nécessaire.",
      detailedInstruction:
        "Remplacer uniquement les plants absents ou non repris après vérification.",
      checks: ["Manquants identifiés", "Plants de remplacement disponibles"],
    },
    {
      operationCode: "TOMATO_HOEING",
      name: "Binage / entretien du sol",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 20,
      startOffset: 15,
      endOffset: 30,
      objective: "Limiter les adventices et entretenir le sol.",
      shortInstruction: "Limiter les adventices et entretenir le sol.",
      detailedInstruction:
        "Intervenir entre les rangs si les adventices ou la croûte superficielle le justifient.",
      checks: [
        "Adventices visibles",
        "Sol praticable",
        "Plants bien installés",
      ],
    },
    {
      operationCode: "TOMATO_TOP_DRESSING_1",
      name: "Apport de couverture 1",
      category: "fertilisation",
      trigger: "liee_a_un_stade",
      stage: "mi-croissance",
      targetOffset: 25,
      startOffset: 20,
      endOffset: 35,
      objective: "Soutenir la croissance végétative.",
      shortInstruction: "Réaliser le premier apport de couverture.",
      detailedInstruction:
        "Appliquer l'apport lorsque les plants sont bien repris et en croissance.",
      checks: ["Culture reprise", "Intrants disponibles", "Météo favorable"],
    },
    {
      operationCode: "TOMATO_FIRST_FLOWER_CLUSTER_MONITORING",
      name: "Surveillance du premier bouquet floral",
      category: "surveillance",
      trigger: "liee_a_un_stade",
      stage: "apparition du premier bouquet",
      targetOffset: 40,
      startOffset: 35,
      endOffset: 50,
      objective: "Vérifier l'apparition du premier bouquet floral.",
      shortInstruction: "Vérifier l'apparition du premier bouquet floral.",
      detailedInstruction:
        "Observer l'apparition du bouquet et l'état sanitaire avant les apports suivants.",
      checks: [
        "Premier bouquet visible",
        "Plants vigoureux",
        "Absence de symptômes graves",
      ],
    },
    {
      operationCode: "TOMATO_TOP_DRESSING_2",
      name: "Apport de couverture 2",
      category: "fertilisation",
      trigger: "liee_a_un_stade",
      stage: "premier bouquet visible",
      targetOffset: 42,
      startOffset: 35,
      endOffset: 50,
      objective: "Accompagner l'apparition du premier bouquet.",
      shortInstruction:
        "Réaliser l'apport associé à l'apparition du premier bouquet.",
      detailedInstruction:
        "Apporter la fertilisation prévue lorsque le stade est bien confirmé.",
      checks: [
        "Stade confirmé",
        "Sol valorisant l'apport",
        "Intrants disponibles",
      ],
    },
    {
      operationCode: "TOMATO_FLOWERING_FRUIT_SET_MONITORING",
      name: "Surveillance floraison / nouaison",
      category: "surveillance",
      trigger: "liee_a_un_stade",
      stage: "floraison et nouaison",
      targetOffset: 55,
      startOffset: 45,
      endOffset: 65,
      objective: "Contrôler la floraison, la nouaison et l'état sanitaire.",
      shortInstruction:
        "Contrôler la floraison, la nouaison et l'état sanitaire général.",
      detailedInstruction:
        "Observer les fleurs, les jeunes fruits et les symptômes sanitaires sur plusieurs zones.",
      checks: [
        "Fleurs présentes",
        "Nouaison visible",
        "Absence de ravageurs importants",
      ],
    },
    {
      operationCode: "TOMATO_TOP_DRESSING_3",
      name: "Apport de couverture 3",
      category: "fertilisation",
      trigger: "liee_a_un_stade",
      stage: "maturation du premier bouquet",
      targetOffset: 65,
      startOffset: 55,
      endOffset: 75,
      objective: "Soutenir la maturation du premier bouquet.",
      shortInstruction: "Réaliser le troisième apport de couverture.",
      detailedInstruction:
        "Appliquer l'apport prévu pour accompagner le développement des fruits.",
      checks: [
        "Fruits en développement",
        "Intrants disponibles",
        "Météo favorable",
      ],
    },
    {
      operationCode: "TOMATO_FRUIT_SANITARY_MONITORING",
      name: "Surveillance des fruits et de l'état sanitaire",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 75,
      startOffset: 65,
      endOffset: 90,
      objective: "Suivre l'évolution des fruits et l'état sanitaire.",
      shortInstruction:
        "Suivre l'évolution des fruits et l'état sanitaire de la culture.",
      detailedInstruction:
        "Contrôler la croissance des fruits, les symptômes et la pression des ravageurs.",
      checks: [
        "Fruits sains",
        "Feuillage actif",
        "Aucun foyer sanitaire important",
      ],
    },
    {
      operationCode: "TOMATO_HARVEST",
      name: "Récolte",
      category: "récolte",
      trigger: "fenetre_etendue",
      targetOffset: 90,
      startOffset: 80,
      endOffset: 120,
      objective: "Organiser les premières récoltes et les passages successifs.",
      shortInstruction:
        "Prévoir les premières récoltes puis les cueillettes sur plusieurs jours.",
      detailedInstruction:
        "Planifier la récolte selon la maturité des fruits et la destination commerciale.",
      checks: [
        "Fruits au stade recherché",
        "Main-d'œuvre prête",
        "Caisses disponibles",
      ],
      multiDays: true,
      importance: "élevée",
    },
  ],
  stages: [
    {
      name: "Reprise après transplantation",
      startOffset: 0,
      endOffset: 10,
      description: "Les plants reprennent après leur mise en place.",
    },
    {
      name: "Croissance végétative",
      startOffset: 10,
      endOffset: 35,
      description: "La plante développe son feuillage et sa structure.",
    },
    {
      name: "Apparition du premier bouquet",
      startOffset: 35,
      endOffset: 50,
      description: "Le premier bouquet floral apparaît.",
    },
    {
      name: "Floraison et nouaison",
      startOffset: 45,
      endOffset: 65,
      description: "Les fleurs s'ouvrent et les premiers fruits se forment.",
    },
    {
      name: "Grossissement des fruits",
      startOffset: 60,
      endOffset: 85,
      description: "Les fruits prennent du volume.",
    },
    {
      name: "Entrée en récolte",
      startOffset: 80,
      endOffset: 120,
      description: "La culture entre progressivement en période de récolte.",
    },
  ],
};

export const onionTemplate: TechnicalItineraryTemplate = {
  key: "oignon",
  cultureLabel: "Oignon",
  aliases: ["oignon", "onion"],
  j0Label: "Date de repiquage au champ",
  note: "Périodes généralement favorables à adapter selon la variété et le contexte local.",
  setupWindows: [
    {
      label: "Fenêtre août à octobre",
      startMonth: 8,
      startDay: 1,
      endMonth: 10,
      endDay: 31,
    },
    {
      label: "Fenêtre décembre à février",
      startMonth: 12,
      startDay: 1,
      endMonth: 2,
      endDay: 28,
    },
  ],
  operations: [
    {
      operationCode: "ONION_SOIL_PREPARATION",
      name: "Préparation du sol",
      category: "préparation_sol",
      trigger: "avant_j0",
      targetOffset: -25,
      startOffset: -35,
      endOffset: -15,
      objective: "Préparer la parcelle avant repiquage.",
      shortInstruction: "Préparer la parcelle avant repiquage.",
      detailedInstruction:
        "Préparer une parcelle bien travaillée, nivelée et apte à recevoir les plants repiqués.",
      checks: [
        "Sol ameubli",
        "Lignes ou billons prêts",
        "Apports de fond disponibles",
      ],
      warning:
        "Un travail du sol insuffisant gêne le développement des bulbes.",
      importance: "élevée",
    },
    {
      operationCode: "ONION_BASE_FERTILIZATION",
      name: "Fumure de fond",
      category: "fertilisation",
      trigger: "avant_j0",
      targetOffset: -15,
      startOffset: -25,
      endOffset: -7,
      objective: "Préparer la nutrition de départ.",
      shortInstruction: "Réaliser la fumure de fond avant la mise en place.",
      detailedInstruction:
        "Apporter et incorporer la fumure de fond avant le repiquage.",
      checks: ["Intrants disponibles", "Sol prêt", "Dose vérifiée"],
      importance: "élevée",
    },
    {
      operationCode: "ONION_TRANSPLANTING",
      name: "Repiquage au champ",
      category: "semis_plantation",
      trigger: "a_j0",
      targetOffset: 0,
      objective: "Installer les plants d'oignon au champ.",
      shortInstruction: "Repiquer les plants d'oignon au champ.",
      detailedInstruction:
        "Installer les plants de manière régulière afin de favoriser une bonne reprise.",
      checks: ["Plants prêts", "Sol frais", "Espacements respectables"],
      warning: "Un repiquage irrégulier entraîne une culture hétérogène.",
      importance: "élevée",
    },
    {
      operationCode: "ONION_ESTABLISHMENT_IRRIGATION",
      name: "Irrigation de reprise",
      category: "irrigation",
      trigger: "a_j0",
      targetOffset: 0,
      startOffset: 0,
      endOffset: 2,
      objective: "Assurer une bonne humidité après repiquage.",
      shortInstruction: "Assurer une bonne humidité après le repiquage.",
      detailedInstruction:
        "Apporter l'eau nécessaire juste après le repiquage si la pluie ne suffit pas.",
      checks: ["Plants repiqués", "Sol frais", "Système d'irrigation prêt"],
      importance: "élevée",
    },
    {
      operationCode: "ONION_ESTABLISHMENT_MONITORING",
      name: "Surveillance de la reprise",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 8,
      startOffset: 5,
      endOffset: 12,
      objective: "Vérifier la reprise des plants.",
      shortInstruction: "Vérifier la reprise des plants.",
      detailedInstruction:
        "Observer l'état des plants, les manquants et l'humidité de la parcelle.",
      checks: ["Plants repris", "Peu de manquants", "Humidité correcte"],
    },
    {
      operationCode: "ONION_FIRST_WEEDING",
      name: "Premier désherbage / binage",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 30,
      startOffset: 20,
      endOffset: 40,
      objective: "Réduire la concurrence des adventices.",
      shortInstruction: "Réduire la concurrence des adventices.",
      detailedInstruction:
        "Intervenir si les adventices commencent à concurrencer les jeunes plants.",
      checks: ["Adventices visibles", "Sol praticable", "Rangs identifiables"],
    },
    {
      operationCode: "ONION_TOP_DRESSING_1",
      name: "Première fertilisation de couverture",
      category: "fertilisation",
      trigger: "apres_j0",
      targetOffset: 35,
      startOffset: 25,
      endOffset: 45,
      objective: "Soutenir le démarrage de la croissance active.",
      shortInstruction: "Réaliser le premier apport de couverture.",
      detailedInstruction:
        "Appliquer l'apport lorsque la culture est bien reprise.",
      checks: [
        "Culture bien reprise",
        "Intrants disponibles",
        "Météo favorable",
      ],
      importance: "élevée",
    },
    {
      operationCode: "ONION_SANITARY_WATER_MONITORING",
      name: "Surveillance sanitaire et hydrique",
      category: "surveillance",
      trigger: "apres_j0",
      targetOffset: 45,
      startOffset: 35,
      endOffset: 60,
      objective: "Contrôler l'état sanitaire et l'alimentation hydrique.",
      shortInstruction:
        "Contrôler l'état sanitaire et l'alimentation hydrique.",
      detailedInstruction:
        "Observer le feuillage, l'humidité du sol et les premiers signes de stress.",
      checks: [
        "Feuillage sain",
        "Sol ni trop sec ni saturé",
        "Absence de foyers sanitaires",
      ],
    },
    {
      operationCode: "ONION_TOP_DRESSING_2",
      name: "Deuxième fertilisation de couverture",
      category: "fertilisation",
      trigger: "apres_j0",
      targetOffset: 65,
      startOffset: 55,
      endOffset: 80,
      objective:
        "Accompagner la croissance active et la préparation de la bulbaison.",
      shortInstruction: "Réaliser le second apport de couverture.",
      detailedInstruction:
        "Réaliser l'apport dans la fenêtre prévue, sans excès tardif.",
      checks: ["Croissance active", "Intrants disponibles", "Météo favorable"],
      importance: "élevée",
    },
    {
      operationCode: "ONION_SECOND_WEEDING",
      name: "Deuxième désherbage / entretien du rang",
      category: "entretien_cultural",
      trigger: "apres_j0",
      targetOffset: 65,
      startOffset: 55,
      endOffset: 80,
      objective: "Maintenir le rang propre pendant la croissance active.",
      shortInstruction:
        "Maintenir le rang propre pendant la phase active de croissance.",
      detailedInstruction:
        "Supprimer les adventices restantes et préserver la structure du rang.",
      checks: ["Adventices présentes", "Rangs accessibles", "Sol praticable"],
    },
    {
      operationCode: "ONION_BULBING_MONITORING",
      name: "Surveillance du début de bulbaison",
      category: "surveillance",
      trigger: "liee_a_un_stade",
      stage: "début de bulbaison",
      targetOffset: 85,
      startOffset: 70,
      endOffset: 100,
      objective: "Vérifier l'entrée en bulbaison.",
      shortInstruction: "Vérifier l'entrée en bulbaison.",
      detailedInstruction:
        "Observer le début de formation des bulbes et l'état hydrique de la parcelle.",
      checks: [
        "Bulbes en formation",
        "Feuillage actif",
        "Pas de stress hydrique marqué",
      ],
    },
    {
      operationCode: "ONION_STOP_IRRIGATION_BEFORE_HARVEST",
      name: "Arrêt progressif de l'irrigation",
      category: "irrigation",
      trigger: "apres_j0",
      targetOffset: 120,
      startOffset: 110,
      endOffset: 135,
      objective: "Préparer la maturité et la récolte.",
      shortInstruction:
        "Réduire puis suspendre l'irrigation à l'approche de la maturité.",
      detailedInstruction:
        "Réduire les apports d'eau lorsque la culture approche de la maturité.",
      checks: [
        "Récolte proche",
        "Bulbes développés",
        "Aucun besoin exceptionnel d'eau",
      ],
      importance: "élevée",
    },
    {
      operationCode: "ONION_HARVEST",
      name: "Récolte / arrachage",
      category: "récolte",
      trigger: "fenetre_etendue",
      targetOffset: 140,
      startOffset: 120,
      endOffset: 160,
      objective: "Organiser l'arrachage à maturité.",
      shortInstruction:
        "Organiser l'arrachage des bulbes lorsque la maturité est atteinte.",
      detailedInstruction:
        "Arracher les bulbes avec précaution lorsque la maturité et les conditions de sol sont favorables.",
      checks: ["Bulbes mûrs", "Parcelle praticable", "Moyens de récolte prêts"],
      multiDays: true,
      importance: "élevée",
    },
  ],
  stages: [
    {
      name: "Reprise après repiquage",
      startOffset: 0,
      endOffset: 15,
      description: "Les plants reprennent après leur installation.",
    },
    {
      name: "Croissance végétative",
      startOffset: 15,
      endOffset: 70,
      description: "Le feuillage et le système racinaire se développent.",
    },
    {
      name: "Début de bulbaison",
      startOffset: 70,
      endOffset: 100,
      description: "La formation du bulbe commence.",
    },
    {
      name: "Grossissement du bulbe",
      startOffset: 90,
      endOffset: 130,
      description: "Le bulbe grossit progressivement.",
    },
    {
      name: "Maturation",
      startOffset: 120,
      endOffset: 150,
      description: "La culture évolue vers la récolte.",
    },
  ],
};

const squashCommonOperations: PlannedOperationTemplate[] = [
  {
    operationCode: "SQUASH_SOIL_PREPARATION",
    name: "Préparation du sol",
    category: "préparation_sol",
    trigger: "avant_j0",
    targetOffset: -20,
    startOffset: -30,
    endOffset: -10,
    objective: "Préparer le sol avant le semis direct.",
    shortInstruction: "Préparer le sol avant le semis direct.",
    detailedInstruction:
      "Préparer un sol meuble et bien structuré pour favoriser l'installation des racines.",
    checks: commonChecks,
    importance: "élevée",
  },
  {
    operationCode: "SQUASH_POCKET_PREPARATION",
    name: "Confection des poquets / préparation de la ligne",
    category: "préparation_sol",
    trigger: "avant_j0",
    targetOffset: -5,
    startOffset: -10,
    endOffset: 0,
    objective: "Préparer les emplacements de semis.",
    shortInstruction: "Préparer les poquets ou les lignes de semis.",
    detailedInstruction:
      "Préparer les poquets ou lignes avant le semis pour faciliter une implantation régulière.",
    checks: [
      "Poquets prêts",
      "Espacements respectés",
      "Sol suffisamment frais",
    ],
  },
  {
    operationCode: "SQUASH_BASE_FERTILIZATION",
    name: "Fumure de fond",
    category: "fertilisation",
    trigger: "avant_j0",
    targetOffset: -5,
    startOffset: -10,
    endOffset: 0,
    objective: "Apporter la fumure de fond prévue.",
    shortInstruction: "Incorporer la fumure de fond prévue.",
    detailedInstruction:
      "Apporter et incorporer la fumure de fond au niveau de la ligne ou des poquets.",
    checks: [
      "Intrants disponibles",
      "Poquets ou lignes prêts",
      "Dose vérifiée",
    ],
    importance: "élevée",
  },
  {
    operationCode: "SQUASH_DIRECT_SOWING",
    name: "Semis direct au champ",
    category: "semis_plantation",
    trigger: "a_j0",
    targetOffset: 0,
    objective: "Réaliser le semis direct.",
    shortInstruction: "Réaliser le semis direct au champ.",
    detailedInstruction:
      "Semer directement dans les poquets ou lignes préparés, avec une humidité favorable.",
    checks: ["Semences disponibles", "Poquets prêts", "Humidité favorable"],
    importance: "élevée",
  },
  {
    operationCode: "SQUASH_ESTABLISHMENT_IRRIGATION",
    name: "Irrigation de mise en place si nécessaire",
    category: "irrigation",
    trigger: "a_j0",
    targetOffset: 0,
    startOffset: 0,
    endOffset: 1,
    objective: "Assurer l'humidité nécessaire après semis.",
    shortInstruction:
      "Humidifier correctement le sol après semis si nécessaire.",
    detailedInstruction:
      "Irriguer seulement si le sol n'offre pas une humidité suffisante pour la levée.",
    checks: [
      "Sol pas assez humide",
      "Système disponible",
      "Pas de pluie utile immédiate",
    ],
  },
  {
    operationCode: "SQUASH_EMERGENCE_MONITORING",
    name: "Surveillance de la levée",
    category: "surveillance",
    trigger: "apres_j0",
    targetOffset: 10,
    startOffset: 7,
    endOffset: 15,
    objective: "Vérifier la régularité de la levée.",
    shortInstruction: "Vérifier la régularité de la levée.",
    detailedInstruction:
      "Observer les poquets ou lignes pour repérer les manques ou les levées irrégulières.",
    checks: ["Plantules visibles", "Manquants localisés", "Sol pas croûté"],
  },
  {
    operationCode: "SQUASH_THINNING",
    name: "Éclaircissage",
    category: "entretien_cultural",
    trigger: "liee_a_un_stade",
    stage: "2 feuilles",
    targetOffset: 15,
    startOffset: 10,
    endOffset: 20,
    objective: "Conserver les plants les mieux développés.",
    shortInstruction: "Conserver les plants les mieux développés.",
    detailedInstruction:
      "Éclaircir lorsque les jeunes plants sont suffisamment visibles.",
    checks: [
      "Stade 2 feuilles atteint",
      "Plants faibles identifiés",
      "Sol praticable",
    ],
  },
  {
    operationCode: "SQUASH_HOEING_HILLING",
    name: "Binage / buttage",
    category: "entretien_cultural",
    trigger: "apres_j0",
    targetOffset: 25,
    startOffset: 20,
    endOffset: 35,
    objective: "Entretenir le sol et améliorer l'ancrage des plants.",
    shortInstruction: "Entretenir le sol et améliorer l'ancrage des plants.",
    detailedInstruction:
      "Intervenir si les adventices ou l'état du sol justifient un binage ou un léger buttage.",
    checks: [
      "Adventices visibles",
      "Sol praticable",
      "Plants assez développés",
    ],
  },
  {
    operationCode: "SQUASH_TOP_DRESSING",
    name: "Fertilisation de couverture",
    category: "fertilisation",
    trigger: "liee_a_un_stade",
    stage: "mi-croissance",
    targetOffset: 35,
    startOffset: 25,
    endOffset: 45,
    objective: "Soutenir la croissance active.",
    shortInstruction: "Réaliser l'apport de couverture prévu.",
    detailedInstruction:
      "Appliquer l'apport lorsque la culture est suffisamment installée.",
    checks: ["Culture active", "Intrants disponibles", "Météo favorable"],
  },
  {
    operationCode: "SQUASH_FLOWERING_FRUIT_SET_MONITORING",
    name: "Surveillance floraison / nouaison",
    category: "surveillance",
    trigger: "liee_a_un_stade",
    stage: "floraison / nouaison",
    targetOffset: 50,
    startOffset: 40,
    endOffset: 65,
    objective: "Vérifier l'apparition des fleurs et la formation des fruits.",
    shortInstruction:
      "Vérifier l'apparition des fleurs et la formation des fruits.",
    detailedInstruction:
      "Observer les fleurs, les jeunes fruits et l'état sanitaire de la culture.",
    checks: [
      "Fleurs visibles",
      "Nouaison présente",
      "Absence de stress marqué",
    ],
  },
];

export const squashZucchiniTemplate: TechnicalItineraryTemplate = {
  key: "courgette",
  cultureLabel: "Courge",
  aliases: ["courge", "courgette", "zucchini"],
  j0Label: "Date de semis direct au champ",
  setupWindows: [
    {
      label: "Courgette d'arrière-saison",
      scenario: "Courgette",
      startMonth: 6,
      startDay: 1,
      endMonth: 7,
      endDay: 31,
    },
  ],
  operations: [
    ...squashCommonOperations,
    {
      operationCode: "ZUCCHINI_HARVEST",
      name: "Récolte de courgette",
      category: "récolte",
      trigger: "fenetre_etendue",
      targetOffset: 60,
      startOffset: 45,
      endOffset: 90,
      objective: "Récolter les fruits au stade tendre.",
      shortInstruction:
        "Prévoir les récoltes lorsque les fruits sont au stade tendre.",
      detailedInstruction:
        "Organiser des passages successifs selon la vitesse de grossissement des fruits.",
      checks: [
        "Fruits tendres",
        "Calibre recherché atteint",
        "Moyens de récolte prêts",
      ],
      multiDays: true,
      importance: "élevée",
    },
  ],
  stages: [
    {
      name: "Levée",
      startOffset: 0,
      endOffset: 10,
      description: "Les graines lèvent et les plantules apparaissent.",
    },
    {
      name: "Jeunes plantules",
      startOffset: 10,
      endOffset: 20,
      description: "Les jeunes plants s'installent.",
    },
    {
      name: "Croissance végétative",
      startOffset: 20,
      endOffset: 40,
      description: "La plante développe son feuillage.",
    },
    {
      name: "Floraison",
      startOffset: 35,
      endOffset: 55,
      description: "Les fleurs apparaissent.",
    },
    {
      name: "Nouaison",
      startOffset: 45,
      endOffset: 65,
      description: "Les fruits commencent à se former.",
    },
    {
      name: "Grossissement des fruits",
      startOffset: 55,
      endOffset: 90,
      description: "Les fruits grossissent rapidement.",
    },
    {
      name: "Maturation / période de récolte",
      startOffset: 45,
      endOffset: 90,
      description: "La récolte peut se faire en plusieurs passages.",
    },
  ],
};

export const squashPumpkinTemplate: TechnicalItineraryTemplate = {
  ...squashZucchiniTemplate,
  key: "potiron_citrouille",
  setupWindows: [
    {
      label: "Potiron / citrouille",
      scenario: "Potiron / citrouille",
      startMonth: 3,
      startDay: 1,
      endMonth: 4,
      endDay: 30,
    },
  ],
  operations: [
    ...squashCommonOperations,
    {
      operationCode: "PUMPKIN_HARVEST",
      name: "Récolte de potiron / citrouille",
      category: "récolte",
      trigger: "fenetre_etendue",
      targetOffset: 110,
      startOffset: 90,
      endOffset: 140,
      objective: "Récolter les fruits à pleine maturité.",
      shortInstruction: "Organiser la récolte à pleine maturité des fruits.",
      detailedInstruction:
        "Récolter lorsque les fruits sont mûrs et que les conditions de terrain permettent une manipulation correcte.",
      checks: ["Fruits mûrs", "Pédoncule sec", "Moyens de récolte disponibles"],
      multiDays: true,
      importance: "élevée",
    },
  ],
  stages: [
    ...squashZucchiniTemplate.stages.slice(0, 6),
    {
      name: "Maturation / période de récolte",
      startOffset: 90,
      endOffset: 140,
      description: "Les fruits terminent leur maturation avant récolte.",
    },
  ],
};

export const technicalItineraryTemplates = [
  potatoTemplate,
  tomatoTemplate,
  onionTemplate,
  squashZucchiniTemplate,
  squashPumpkinTemplate,
];
