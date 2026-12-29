import {
  PlannedOperationTemplate,
  PlannedStageTemplate,
  SetupWindowTemplate,
  TechnicalItineraryTemplate,
} from "./technical-itinerary.templates";

/** Jours apres la mise en place : date cible, debut et fin de la fenetre. */
type Days = [target: number, start: number, end: number];

interface FrenchItinerary {
  window: SetupWindowTemplate;
  /** Nom de la date de depart, quand il change. */
  j0Label?: string;
  days: Record<string, Days>;
  /** Operations propres a cette conduite, absentes du modele marocain. */
  added?: PlannedOperationTemplate[];
  /** Textes qui changent, par exemple un semis a la place d'un repiquage. */
  texts?: Record<string, Partial<PlannedOperationTemplate>>;
  stages: PlannedStageTemplate[];
}

interface FrenchCrop {
  source: string;
  itineraries: FrenchItinerary[];
}

const stage = (
  name: string,
  startOffset: number,
  endOffset: number,
  description: string,
): PlannedStageTemplate => ({ name, startOffset, endOffset, description });

const window = (
  label: string,
  [startMonth, startDay]: [number, number],
  [endMonth, endDay]: [number, number],
): SetupWindowTemplate => ({
  label,
  scenario: label,
  startMonth,
  startDay,
  endMonth,
  endDay,
});

const haulmKilling = (days: Days): PlannedOperationTemplate => ({
  operationCode: "POTATO_HAULM_KILLING",
  name: "Défanage",
  category: "entretien_cultural",
  trigger: "apres_j0",
  targetOffset: days[0],
  startOffset: days[1],
  endOffset: days[2],
  objective: "Arrêter le grossissement et durcir la peau des tubercules.",
  shortInstruction: "Détruire les fanes environ trois semaines avant récolte.",
  detailedInstruction:
    "Détruire les fanes quand le calibre recherché est atteint, puis attendre environ trois semaines pour que la peau des tubercules se renforce avant l'arrachage.",
  checks: ["Calibre recherché atteint", "Fanes saines", "Sol portant"],
  warning:
    "Ne pas dépasser trois à quatre semaines entre le défanage et la récolte.",
  importance: "élevée",
});

const potatoStages = (
  emergence: number,
  tubers: number,
  bulking: number,
  maturity: number,
  harvest: number,
) => [
  stage(
    "Plantation et levée",
    0,
    emergence,
    "Les tubercules germent et les plants émergent.",
  ),
  stage(
    "Croissance végétative",
    emergence,
    tubers,
    "Le feuillage se développe et prépare la tubérisation.",
  ),
  stage(
    "Tubérisation",
    tubers,
    bulking,
    "Les tubercules se forment, l'eau est importante à partir d'ici.",
  ),
  stage(
    "Grossissement des tubercules",
    bulking,
    maturity,
    "Les tubercules grossissent et déterminent le calibre final.",
  ),
  stage(
    "Maturation",
    maturity,
    harvest,
    "La culture termine son cycle avant la récolte.",
  ),
];

const lifting = (days: Days): PlannedOperationTemplate => ({
  operationCode: "ONION_LIFTING",
  name: "Soulevage à la tombaison",
  category: "entretien_cultural",
  trigger: "liee_a_un_stade",
  stage: "tombaison",
  targetOffset: days[0],
  startOffset: days[1],
  endOffset: days[2],
  objective: "Couper les racines pour bien conserver les bulbes.",
  shortInstruction:
    "Passer la lame sous les bulbes quand les feuilles se couchent.",
  detailedInstruction:
    "Quand les feuilles se couchent et qu'il en reste au moins deux vertes, couper les racines avec une lame, puis laisser sécher quelques jours au champ avant de ramasser.",
  checks: ["Feuilles couchées", "Au moins deux feuilles vertes", "Temps sec"],
  warning: "Un soulevage tardif laisse les bulbes reprendre de l'eau.",
  importance: "élevée",
});

const floweringIrrigation = (days: Days): PlannedOperationTemplate => ({
  operationCode: "SQUASH_FLOWERING_IRRIGATION",
  name: "Irrigation à la floraison",
  category: "irrigation",
  trigger: "liee_a_un_stade",
  stage: "début de floraison",
  targetOffset: days[0],
  startOffset: days[1],
  endOffset: days[2],
  objective: "Éviter le manque d'eau au moment où les fruits se forment.",
  shortInstruction: "Garder le sol frais du début de la floraison aux fruits.",
  detailedInstruction:
    "Contrôler l'humidité du sol dès les premières fleurs. La culture est très sensible au manque d'eau à ce stade.",
  checks: ["Premières fleurs visibles", "Sol qui sèche", "Pas de pluie prévue"],
  warning: "Éviter l'aspersion le matin, quand les fleurs sont ouvertes.",
  importance: "élevée",
});

const frenchCrops: Record<string, FrenchCrop> = {
  pomme_de_terre: {
    source:
      "Chambre d'agriculture de Dordogne (fiche pomme de terre, 2018), CNIPT pour la primeur et Arvalis pour le défanage",
    itineraries: [
      {
        window: window("Primeur", [2, 15], [3, 15]),
        days: {
          POTATO_EMERGENCE_MONITORING: [30, 25, 40],
          POTATO_INITIAL_WEEDING: [35, 30, 45],
          POTATO_FIRST_HILLING: [42, 35, 50],
          POTATO_FIRST_TOP_DRESSING: [45, 38, 55],
          POTATO_MID_GROWTH_IRRIGATION: [45, 40, 50],
          POTATO_SECOND_HILLING: [55, 48, 62],
          POTATO_TUBERIZATION_IRRIGATION: [55, 50, 65],
          POTATO_SANITARY_WATER_MONITORING: [60, 50, 80],
          POTATO_BULKING_IRRIGATION: [72, 65, 85],
          POTATO_POTASSIUM_TOP_DRESSING: [55, 48, 62],
          POTATO_STOP_IRRIGATION: [90, 80, 105],
          POTATO_HARVEST: [100, 90, 120],
        },
        stages: potatoStages(35, 50, 65, 88, 105),
      },
      {
        window: window("Saison", [3, 16], [4, 15]),
        days: {
          POTATO_EMERGENCE_MONITORING: [27, 20, 35],
          POTATO_INITIAL_WEEDING: [32, 26, 42],
          POTATO_FIRST_HILLING: [40, 33, 48],
          POTATO_FIRST_TOP_DRESSING: [48, 40, 58],
          POTATO_MID_GROWTH_IRRIGATION: [45, 40, 50],
          POTATO_SECOND_HILLING: [53, 47, 60],
          POTATO_TUBERIZATION_IRRIGATION: [55, 50, 65],
          POTATO_SANITARY_WATER_MONITORING: [62, 50, 90],
          POTATO_BULKING_IRRIGATION: [80, 70, 100],
          POTATO_POTASSIUM_TOP_DRESSING: [53, 47, 60],
          POTATO_STOP_IRRIGATION: [107, 98, 118],
          POTATO_HARVEST: [133, 120, 165],
        },
        added: [haulmKilling([112, 99, 140])],
        stages: potatoStages(30, 50, 70, 108, 135),
      },
      {
        window: window("Conservation", [4, 1], [5, 31]),
        days: {
          POTATO_EMERGENCE_MONITORING: [22, 15, 30],
          POTATO_INITIAL_WEEDING: [28, 22, 38],
          POTATO_FIRST_HILLING: [37, 30, 45],
          POTATO_FIRST_TOP_DRESSING: [47, 40, 58],
          POTATO_MID_GROWTH_IRRIGATION: [43, 38, 50],
          POTATO_SECOND_HILLING: [50, 45, 58],
          POTATO_TUBERIZATION_IRRIGATION: [55, 50, 65],
          POTATO_SANITARY_WATER_MONITORING: [62, 45, 100],
          POTATO_BULKING_IRRIGATION: [85, 70, 110],
          POTATO_POTASSIUM_TOP_DRESSING: [50, 45, 58],
          POTATO_STOP_IRRIGATION: [118, 110, 125],
          POTATO_HARVEST: [145, 120, 170],
        },
        added: [haulmKilling([124, 99, 148])],
        stages: potatoStages(25, 50, 70, 118, 148),
      },
    ],
  },
  tomate: {
    source:
      "réseau GAB/FRAB de Bretagne (fiche tomate) et essais de plein champ du GRAB dans le Sud-Est",
    itineraries: [
      {
        window: window("Plein champ, après les gelées", [5, 10], [6, 10]),
        days: {
          TOMATO_BASE_FERTILIZATION: [-22, -35, -16],
          TOMATO_HOEING: [20, 14, 28],
          TOMATO_TOP_DRESSING_1: [22, 15, 30],
          TOMATO_FIRST_FLOWER_CLUSTER_MONITORING: [30, 24, 38],
          TOMATO_TOP_DRESSING_2: [35, 28, 42],
          TOMATO_FLOWERING_FRUIT_SET_MONITORING: [42, 34, 55],
          TOMATO_TOP_DRESSING_3: [55, 48, 65],
          TOMATO_FRUIT_SANITARY_MONITORING: [58, 48, 75],
          TOMATO_HARVEST: [72, 65, 110],
        },
        added: [
          {
            operationCode: "TOMATO_MULCHING",
            name: "Pose du paillage et du goutte-à-goutte",
            category: "préparation_sol",
            trigger: "avant_j0",
            targetOffset: -15,
            startOffset: -18,
            endOffset: -8,
            objective: "Réchauffer le sol et limiter le désherbage.",
            shortInstruction:
              "Poser le paillage environ quinze jours avant la plantation.",
            detailedInstruction:
              "Mettre en place le goutte-à-goutte puis le paillage sur un sol frais, environ quinze jours avant la plantation, pour réchauffer le sol.",
            checks: ["Sol frais", "Goutte-à-goutte testé", "Paillage tendu"],
            importance: "moyenne",
          },
          {
            operationCode: "TOMATO_STAKING",
            name: "Palissage",
            category: "entretien_cultural",
            trigger: "liee_a_un_stade",
            stage: "premiers bouquets formés",
            targetOffset: 30,
            startOffset: 24,
            endOffset: 40,
            objective: "Garder les fruits au sec et faciliter la récolte.",
            shortInstruction:
              "Palisser les plants quand les premiers bouquets sont formés.",
            detailedInstruction:
              "Attacher les plants à leur support et retirer les gourmands régulièrement. Inutile pour les variétés d'industrie conduites à plat.",
            checks: [
              "Premiers bouquets formés",
              "Supports en place",
              "Gourmands visibles",
            ],
            importance: "moyenne",
          },
        ],
        stages: [
          stage("Reprise après plantation", 0, 10, "Les plants s'enracinent."),
          stage(
            "Croissance végétative",
            10,
            28,
            "La plante développe ses tiges et ses feuilles.",
          ),
          stage(
            "Apparition du premier bouquet",
            24,
            38,
            "Les premières fleurs se montrent.",
          ),
          stage(
            "Floraison et nouaison",
            34,
            55,
            "Les fleurs se transforment en fruits.",
          ),
          stage(
            "Grossissement des fruits",
            45,
            72,
            "Les fruits grossissent, l'eau doit rester régulière.",
          ),
          stage("Récolte", 65, 110, "Les fruits se récoltent en plusieurs fois."),
        ],
      },
    ],
  },
  oignon: {
    source:
      "AOP Oignon de Roscoff et Chambres d'agriculture de Bretagne (2017), réseau GAB/FRAB (fiche oignon)",
    itineraries: [
      {
        window: window("Semis direct de printemps", [3, 1], [3, 25]),
        j0Label: "Date de semis direct au champ",
        texts: {
          ONION_TRANSPLANTING: {
            name: "Semis direct au champ",
            objective: "Installer la culture par semis direct.",
            shortInstruction: "Semer à faible profondeur sur un sol fin.",
            detailedInstruction:
              "Semer à 1 ou 2 cm de profondeur, sur un sol fin et rappuyé, dès que la terre est ressuyée.",
            checks: ["Sol fin et ressuyé", "Semoir réglé", "Semences prêtes"],
            warning: "Éviter les sols battants, qui gênent la levée.",
          },
          ONION_ESTABLISHMENT_IRRIGATION: {
            name: "Humidité du lit de semences",
            objective: "Garder les premiers centimètres du sol frais.",
            shortInstruction:
              "Humidifier le sol après le semis si la pluie manque.",
            detailedInstruction:
              "Arroser légèrement si le sol sèche, jusqu'à la levée complète.",
          },
          ONION_ESTABLISHMENT_MONITORING: {
            name: "Surveillance de la levée",
            objective: "Vérifier la régularité de la levée.",
            shortInstruction:
              "Observer la levée, qui prend quinze à vingt jours.",
            detailedInstruction:
              "Parcourir plusieurs rangs pour repérer les manques. La levée de l'oignon est lente.",
          },
        },
        days: {
          ONION_SOIL_PREPARATION: [-30, -40, -20],
          ONION_ESTABLISHMENT_MONITORING: [18, 14, 28],
          ONION_FIRST_WEEDING: [40, 30, 50],
          ONION_TOP_DRESSING_1: [60, 50, 75],
          ONION_SANITARY_WATER_MONITORING: [75, 60, 125],
          ONION_SECOND_WEEDING: [70, 58, 85],
          ONION_TOP_DRESSING_2: [90, 80, 100],
          ONION_BULBING_MONITORING: [115, 100, 130],
          ONION_STOP_IRRIGATION_BEFORE_HARVEST: [142, 132, 152],
          ONION_HARVEST: [163, 150, 185],
        },
        added: [lifting([155, 145, 172])],
        stages: [
          stage("Levée", 0, 25, "Les graines lèvent lentement."),
          stage(
            "Développement des feuilles",
            25,
            105,
            "Les feuilles se développent, le désherbage compte beaucoup.",
          ),
          stage("Formation du bulbe", 105, 140, "Le bulbe se forme et grossit."),
          stage(
            "Tombaison",
            140,
            160,
            "Les feuilles se couchent, la maturité est proche.",
          ),
          stage("Récolte et séchage", 150, 185, "Les bulbes sont ramassés secs."),
        ],
      },
      {
        window: window("Plantation de printemps", [3, 26], [5, 10]),
        days: {
          ONION_SOIL_PREPARATION: [-30, -40, -20],
          ONION_FIRST_WEEDING: [25, 18, 35],
          ONION_TOP_DRESSING_1: [30, 22, 40],
          ONION_SANITARY_WATER_MONITORING: [50, 35, 90],
          ONION_SECOND_WEEDING: [50, 40, 65],
          ONION_TOP_DRESSING_2: [55, 45, 70],
          ONION_BULBING_MONITORING: [80, 65, 95],
          ONION_STOP_IRRIGATION_BEFORE_HARVEST: [98, 88, 110],
          ONION_HARVEST: [118, 106, 135],
        },
        added: [lifting([110, 100, 126])],
        stages: [
          stage("Reprise après plantation", 0, 14, "Les plants s'enracinent."),
          stage(
            "Développement des feuilles",
            14,
            70,
            "Les feuilles se développent, le désherbage compte beaucoup.",
          ),
          stage("Formation du bulbe", 70, 100, "Le bulbe se forme et grossit."),
          stage(
            "Tombaison",
            100,
            115,
            "Les feuilles se couchent, la maturité est proche.",
          ),
          stage("Récolte et séchage", 106, 135, "Les bulbes sont ramassés secs."),
        ],
      },
      {
        window: window("Oignon blanc d'automne", [10, 1], [11, 15]),
        days: {
          ONION_SOIL_PREPARATION: [-30, -40, -20],
          ONION_ESTABLISHMENT_MONITORING: [10, 7, 15],
          ONION_FIRST_WEEDING: [35, 25, 50],
          ONION_TOP_DRESSING_1: [125, 112, 140],
          ONION_SECOND_WEEDING: [130, 112, 150],
          ONION_SANITARY_WATER_MONITORING: [150, 130, 190],
          ONION_TOP_DRESSING_2: [152, 142, 165],
          ONION_BULBING_MONITORING: [168, 150, 190],
          ONION_STOP_IRRIGATION_BEFORE_HARVEST: [190, 175, 225],
          ONION_HARVEST: [205, 180, 240],
        },
        stages: [
          stage("Reprise avant l'hiver", 0, 45, "Les plants s'enracinent."),
          stage("Repos hivernal", 45, 110, "La croissance ralentit en hiver."),
          stage(
            "Reprise de printemps",
            110,
            155,
            "Les feuilles repartent avec les beaux jours.",
          ),
          stage("Formation du bulbe", 150, 200, "Le bulbe se forme."),
          stage(
            "Récolte",
            180,
            240,
            "L'oignon blanc se vend en botte, d'avril à juin.",
          ),
        ],
      },
    ],
  },
  courgette: {
    source:
      "Chambre d'agriculture de Dordogne (fiche courgette, 2018) et FNAMS/ITAB (fiche courgette, 2022)",
    itineraries: [
      {
        window: window("Courgette de plein champ", [5, 1], [8, 15]),
        days: {
          SQUASH_EMERGENCE_MONITORING: [8, 6, 13],
          SQUASH_THINNING: [14, 10, 18],
          SQUASH_HOEING_HILLING: [22, 18, 30],
          SQUASH_TOP_DRESSING: [28, 22, 38],
          SQUASH_FLOWERING_FRUIT_SET_MONITORING: [40, 33, 50],
          ZUCCHINI_HARVEST: [55, 48, 110],
        },
        added: [floweringIrrigation([42, 34, 60])],
        stages: [
          stage("Levée", 0, 10, "Les graines lèvent dès que le sol est chaud."),
          stage("Jeunes plantules", 10, 20, "Les jeunes plants s'installent."),
          stage(
            "Croissance végétative",
            18,
            36,
            "La plante développe son feuillage.",
          ),
          stage("Floraison", 33, 50, "Les fleurs apparaissent."),
          stage("Nouaison", 40, 58, "Les fruits commencent à se former."),
          stage(
            "Récolte",
            48,
            110,
            "La récolte se fait en plusieurs passages par semaine.",
          ),
        ],
      },
    ],
  },
  potiron_citrouille: {
    source:
      "Chambre d'agriculture de Dordogne (fiche courges, 2018) et essais de plein champ du GRAB en Provence",
    itineraries: [
      {
        window: window("Courge de plein champ", [5, 15], [7, 15]),
        texts: {
          PUMPKIN_HARVEST: {
            warning: "Rentrer les fruits avant la première gelée.",
          },
        },
        days: {
          SQUASH_FLOWERING_FRUIT_SET_MONITORING: [50, 40, 65],
          PUMPKIN_HARVEST: [115, 95, 140],
        },
        added: [floweringIrrigation([52, 45, 75])],
        stages: [
          stage("Levée", 0, 10, "Les graines lèvent dès que le sol est chaud."),
          stage("Jeunes plantules", 10, 20, "Les jeunes plants s'installent."),
          stage(
            "Croissance végétative",
            20,
            45,
            "La plante couvre rapidement le sol.",
          ),
          stage(
            "Floraison et nouaison",
            40,
            65,
            "Les fleurs se transforment en fruits.",
          ),
          stage(
            "Grossissement des fruits",
            60,
            95,
            "Les fruits grossissent et prennent leur couleur.",
          ),
          stage(
            "Maturation et récolte",
            95,
            140,
            "Les fruits finissent de mûrir avant les gelées.",
          ),
        ],
      },
    ],
  },
};

const dayMs = 86_400_000;

/** Ecart en jours entre la date et la periode de mise en place, 0 si dedans. */
function distanceToWindow(date: Date, period: SetupWindowTemplate) {
  const year = date.getUTCFullYear();
  return Math.min(
    ...[year - 1, year, year + 1].map((at) => {
      const start = Date.UTC(at, period.startMonth - 1, period.startDay);
      const end = Date.UTC(at, period.endMonth - 1, period.endDay);
      const time = date.getTime();
      if (time < start) return (start - time) / dayMs;
      return time > end ? (time - end) / dayMs : 0;
    }),
  );
}

/**
 * Le meme itineraire, aux dates francaises : la conduite retenue est celle
 * dont la periode de mise en place contient la date, ou la plus proche.
 */
export function frenchTemplate(
  template: TechnicalItineraryTemplate,
  setupDate: Date,
): TechnicalItineraryTemplate {
  const crop = frenchCrops[template.key];
  if (!crop) return template;
  const itinerary = crop.itineraries.reduce((best, item) =>
    distanceToWindow(setupDate, item.window) <
    distanceToWindow(setupDate, best.window)
      ? item
      : best,
  );
  const operations = template.operations.map((operation) => {
    const days = itinerary.days[operation.operationCode];
    return {
      ...operation,
      ...(days && {
        targetOffset: days[0],
        startOffset: days[1],
        endOffset: days[2],
      }),
      ...itinerary.texts?.[operation.operationCode],
    };
  });
  return {
    ...template,
    j0Label: itinerary.j0Label ?? template.j0Label,
    setupWindows: crop.itineraries.map((item) => item.window),
    operations: [...operations, ...(itinerary.added ?? [])].sort(
      (a, b) => a.targetOffset - b.targetOffset,
    ),
    stages: itinerary.stages,
    note: `Calendrier français, d'après ${crop.source}.`,
  };
}
