enum OperationPriorityLevel { low, medium, high, critical }

enum OperationInfoQuality { specific, fallback }

class OperationAdvisory {
  const OperationAdvisory({
    required this.operationCode,
    required this.iconKey,
    required this.operationExplanation,
    required this.beforeStartInstruction,
    required this.fieldChecks,
    required this.vigilanceNote,
    this.doNotStartIf = const [],
    this.priorityLevel = OperationPriorityLevel.medium,
    this.infoQuality = OperationInfoQuality.specific,
  });

  final String operationCode;
  final String iconKey;
  final String operationExplanation;
  final String beforeStartInstruction;
  final List<String> fieldChecks;
  final String vigilanceNote;
  final List<String> doNotStartIf;
  final OperationPriorityLevel priorityLevel;
  final OperationInfoQuality infoQuality;
}

const fallbackOperationAdvisory = OperationAdvisory(
  operationCode: 'FALLBACK',
  iconKey: 'task',
  operationExplanation:
      'Cette opération fait partie du programme technique prévu pour cette culture.',
  beforeStartInstruction:
      'Vérifiez la parcelle sur le terrain puis lancez l’opération si les conditions sont favorables.',
  fieldChecks: [
    'La parcelle est accessible et le sol est praticable.',
    'La culture est au stade attendu pour cette intervention.',
    'Le matériel, les intrants et la main-d’œuvre sont disponibles.',
  ],
  vigilanceNote:
      'Cette opération doit être adaptée aux conditions réelles observées sur la parcelle.',
  infoQuality: OperationInfoQuality.fallback,
);

OperationAdvisory advisoryForOperationCode(String? operationCode) {
  final code = operationCode?.trim().toUpperCase();
  if (code == null || code.isEmpty) return fallbackOperationAdvisory;
  return operationAdvisoryCatalog[code] ?? fallbackOperationAdvisory;
}

const operationAdvisoryCatalog = <String, OperationAdvisory>{
  'POTATO_SEED_TUBER_PREPARATION': OperationAdvisory(
    operationCode: 'POTATO_SEED_TUBER_PREPARATION',
    iconKey: 'inventory',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à contrôler les tubercules-semences avant la plantation afin de ne conserver que des semences saines et adaptées.',
    beforeStartInstruction:
        'Vérifiez l’état des tubercules-semences et écartez ceux qui sont abîmés, pourris ou anormalement germés.',
    fieldChecks: [
      'Les tubercules sont sains et fermes.',
      'Les germes sont présents mais pas excessivement allongés.',
      'Aucun tubercule ne présente de pourriture visible.',
      'La quantité prévue est suffisante pour la parcelle.',
    ],
    vigilanceNote:
        'Ne préparez pas des tubercules douteux, car cela peut compromettre la régularité de la plantation.',
    doNotStartIf: [
      'Les tubercules sont fortement altérés.',
      'La quantité de semences disponible est insuffisante.',
    ],
  ),
  'POTATO_SOIL_PREPARATION_AND_BASE_FERTILIZATION': OperationAdvisory(
    operationCode: 'POTATO_SOIL_PREPARATION_AND_BASE_FERTILIZATION',
    iconKey: 'tractor',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération regroupe la préparation du sol avant plantation et l’incorporation des apports de fond nécessaires au démarrage de la culture.',
    beforeStartInstruction:
        'Préparez un sol ameubli, bien drainé et débarrassé des obstacles pouvant gêner le développement des tubercules.',
    fieldChecks: [
      'La parcelle est accessible et le sol est praticable.',
      'Le sol n’est ni gorgé d’eau ni trop compact.',
      'Les grosses mottes sont limitées.',
      'Le matériel et les apports prévus sont disponibles.',
    ],
    vigilanceNote:
        'Évitez d’intervenir sur un sol très humide, car cela peut dégrader sa structure.',
    doNotStartIf: [
      'Le sol est détrempé.',
      'Le matériel nécessaire n’est pas disponible.',
    ],
  ),
  'POTATO_PLANTING': OperationAdvisory(
    operationCode: 'POTATO_PLANTING',
    iconKey: 'planting',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à installer les tubercules-semences au champ selon un espacement régulier pour démarrer la culture.',
    beforeStartInstruction:
        'Tracez les sillons et placez les tubercules de manière régulière afin d’obtenir un peuplement homogène.',
    fieldChecks: [
      'Les sillons sont prêts.',
      'Les tubercules triés sont disponibles.',
      'Le sol est suffisamment meuble.',
      'Les espacements de plantation peuvent être respectés.',
    ],
    vigilanceNote:
        'La plantation doit être régulière pour éviter des zones trop denses ou trop vides.',
    doNotStartIf: [
      'Le sol est impraticable.',
      'Les tubercules n’ont pas été triés.',
      'La date planifiée de cette opération sort de la fenêtre technique calculée à partir de J0.',
    ],
  ),
  'POTATO_FIRST_HOEING': OperationAdvisory(
    operationCode: 'POTATO_FIRST_HOEING',
    iconKey: 'hoe',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à travailler superficiellement le sol entre les rangs pour limiter les mauvaises herbes et améliorer l’aération.',
    beforeStartInstruction:
        'Intervenez pour casser la croûte superficielle, limiter les mauvaises herbes et améliorer l’aération du sol.',
    fieldChecks: [
      'Des adventices commencent à apparaître.',
      'Le sol est assez ressuyé pour être travaillé.',
      'Les jeunes plants sont bien visibles.',
      'L’intervention ne risque pas d’endommager les plants.',
    ],
    vigilanceNote: 'Évitez un passage trop agressif près des plants.',
    doNotStartIf: [
      'Le sol est trop humide.',
      'Les plants risquent d’être blessés par le passage du matériel.',
    ],
  ),
  'POTATO_MID_GROWTH_IRRIGATION': OperationAdvisory(
    operationCode: 'POTATO_MID_GROWTH_IRRIGATION',
    iconKey: 'water_drop',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Il s’agit d’un apport d’eau réalisé pendant une phase importante de croissance végétative afin d’éviter un stress hydrique.',
    beforeStartInstruction:
        'Vérifiez l’état hydrique de la parcelle et réalisez l’irrigation si la culture montre un besoin en eau.',
    fieldChecks: [
      'Le sol commence à sécher en surface.',
      'Les plants restent actifs et bien installés.',
      'Aucune pluie significative n’est attendue immédiatement.',
      'Le système d’irrigation est fonctionnel.',
    ],
    vigilanceNote:
        'Cette irrigation est importante pour maintenir une croissance régulière.',
    doNotStartIf: [
      'Une pluie significative est prévue à très court terme.',
      'Le sol est déjà suffisamment humide.',
    ],
  ),
  'POTATO_FIRST_HILLING': OperationAdvisory(
    operationCode: 'POTATO_FIRST_HILLING',
    iconKey: 'terrain',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à ramener de la terre autour des plants afin de former une butte protectrice.',
    beforeStartInstruction:
        'Ramenez la terre autour des plants pour former une butte régulière et protéger la zone de formation des tubercules.',
    fieldChecks: [
      'Les plants sont suffisamment développés.',
      'Le sol est meuble et facile à déplacer.',
      'Les lignes de plantation sont bien visibles.',
      'Le matériel permet un passage régulier.',
    ],
    vigilanceNote:
        'Un buttage trop tardif ou mal réalisé peut réduire l’efficacité de la protection des tubercules.',
    doNotStartIf: [
      'Le sol est trop humide.',
      'Les lignes sont difficilement identifiables.',
    ],
  ),
  'POTATO_FIRST_TOP_DRESSING': OperationAdvisory(
    operationCode: 'POTATO_FIRST_TOP_DRESSING',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération correspond à un apport fertilisant réalisé en cours de culture pour soutenir la croissance active des plants.',
    beforeStartInstruction:
        'Réalisez l’apport prévu lorsque la culture est bien installée et que les conditions du sol permettent une bonne valorisation.',
    fieldChecks: [
      'Les plants sont bien répartis et vigoureux.',
      'Le sol n’est pas excessivement sec.',
      'Une pluie forte immédiate n’est pas prévue.',
      'Les engrais prévus sont disponibles.',
    ],
    vigilanceNote:
        'L’apport doit être fait dans une fenêtre favorable pour éviter une mauvaise efficacité.',
    doNotStartIf: [
      'Une forte pluie immédiate risque de lessiver l’apport.',
      'Les intrants nécessaires ne sont pas disponibles.',
    ],
  ),
  'POTATO_SECOND_HOEING': OperationAdvisory(
    operationCode: 'POTATO_SECOND_HOEING',
    iconKey: 'hoe',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à poursuivre l’entretien du sol et à limiter la concurrence des mauvaises herbes avant les phases plus sensibles de la culture.',
    beforeStartInstruction:
        'Réduisez les mauvaises herbes restantes et maintenez un sol suffisamment aéré avant l’entrée dans les phases les plus sensibles du cycle.',
    fieldChecks: [
      'Les adventices sont présentes entre les rangs.',
      'Le passage du matériel reste possible.',
      'Le sol est praticable.',
      'Les plants ne risquent pas d’être blessés.',
    ],
    vigilanceNote:
        'Ne réalisez pas cette opération pendant une phase trop avancée de tubérisation.',
    doNotStartIf: [
      'La culture est déjà entrée dans une phase avancée où le passage peut endommager les organes en formation.',
    ],
  ),
  'POTATO_TUBERIZATION_IRRIGATION': OperationAdvisory(
    operationCode: 'POTATO_TUBERIZATION_IRRIGATION',
    iconKey: 'water_drop',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Il s’agit d’un apport d’eau réalisé pendant la phase de formation des tubercules, période particulièrement sensible au déficit hydrique.',
    beforeStartInstruction:
        'Apportez de l’eau si nécessaire, car cette période est critique pour la formation des tubercules.',
    fieldChecks: [
      'Le sol n’est pas suffisamment humide.',
      'Les plants sont en bon état général.',
      'Aucune pluie importante n’est prévue à très court terme.',
      'Le système d’irrigation est prêt.',
    ],
    vigilanceNote:
        'Un stress hydrique pendant cette phase peut pénaliser fortement le potentiel de production.',
    doNotStartIf: [
      'Le sol est déjà suffisamment humide.',
      'Une pluie significative est prévue immédiatement.',
    ],
  ),
  'POTATO_SECOND_HILLING': OperationAdvisory(
    operationCode: 'POTATO_SECOND_HILLING',
    iconKey: 'terrain',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à renforcer les buttes déjà constituées pour maintenir une bonne couverture des tubercules.',
    beforeStartInstruction:
        'Renforcez les buttes déjà formées afin de maintenir une bonne couverture des tubercules.',
    fieldChecks: [
      'Le premier buttage est déjà en place.',
      'Les buttes ont besoin d’être consolidées.',
      'Le sol reste meuble.',
      'Le passage du matériel est possible.',
    ],
    vigilanceNote: 'Évitez de découvrir les tubercules lors de l’intervention.',
    doNotStartIf: [
      'Le sol est trop humide.',
      'L’intervention risque d’endommager les plants.',
    ],
  ),
  'POTATO_BULKING_IRRIGATION': OperationAdvisory(
    operationCode: 'POTATO_BULKING_IRRIGATION',
    iconKey: 'water_drop',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Il s’agit d’un apport d’eau effectué au démarrage de la phase de grossissement des tubercules afin d’accompagner la mise en calibre.',
    beforeStartInstruction:
        'Vérifiez que la culture ne subit pas de déficit hydrique au début de la phase de grossissement.',
    fieldChecks: [
      'Le sol commence à s’assécher.',
      'La végétation est encore active.',
      'Les conditions météo ne rendent pas l’irrigation inutile.',
      'La ressource en eau est disponible.',
    ],
    vigilanceNote:
        'Cette irrigation soutient la mise en calibre des tubercules.',
    doNotStartIf: [
      'Le sol est déjà humide.',
      'Une pluie utile est attendue très prochainement.',
    ],
  ),
  'POTATO_POTASSIUM_TOP_DRESSING': OperationAdvisory(
    operationCode: 'POTATO_POTASSIUM_TOP_DRESSING',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à apporter du potassium pendant la phase de grossissement afin d’accompagner la formation et la qualité des tubercules.',
    beforeStartInstruction:
        'Effectuez l’apport prévu pour accompagner le grossissement des tubercules.',
    fieldChecks: [
      'La culture est entrée dans sa phase de grossissement.',
      'Le sol permet une bonne valorisation de l’apport.',
      'Les intrants sont disponibles.',
      'La météo ne prévoit pas de forte pluie immédiate.',
    ],
    vigilanceNote:
        'Cet apport doit rester cohérent avec le calendrier et la conduite fertilisante choisie.',
    doNotStartIf: [
      'La culture n’est pas encore dans la phase concernée.',
      'Une forte pluie immédiate est prévue.',
    ],
  ),
  'POTATO_STOP_IRRIGATION': OperationAdvisory(
    operationCode: 'POTATO_STOP_IRRIGATION',
    iconKey: 'water_off',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à suspendre les irrigations en fin de cycle pour préparer la maturation des tubercules et la récolte.',
    beforeStartInstruction:
        'Suspendez l’irrigation afin de favoriser la maturation des tubercules et de préparer la récolte.',
    fieldChecks: [
      'La récolte approche.',
      'Le calendrier indique la fin de cycle.',
      'Les tubercules sont proches de leur maturité commerciale.',
      'Aucune opération justifiant un nouvel apport d’eau n’est prévue.',
    ],
    vigilanceNote:
        'Ne maintenez pas l’irrigation jusqu’à la récolte si le calendrier prévoit son arrêt.',
  ),
  'POTATO_HARVEST': OperationAdvisory(
    operationCode: 'POTATO_HARVEST',
    iconKey: 'harvest',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à arracher les tubercules parvenus à maturité et à les manipuler avec précaution pour préserver leur qualité.',
    beforeStartInstruction:
        'Vérifiez la maturité de la culture et préparez les moyens de récolte pour limiter les blessures sur les tubercules.',
    fieldChecks: [
      'La peau des tubercules est suffisamment formée.',
      'Les conditions de sol permettent l’arrachage.',
      'Les caisses ou contenants sont prêts.',
      'La main-d’œuvre et le matériel sont disponibles.',
    ],
    vigilanceNote:
        'Évitez de récolter sur un sol très humide ou de manipuler brutalement les tubercules.',
  ),

  'BEET_SOIL_PREPARATION': OperationAdvisory(
    operationCode: 'BEET_SOIL_PREPARATION',
    iconKey: 'tractor',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à préparer un lit de culture régulier et fertile avant le semis ou la plantation de la betterave.',
    beforeStartInstruction:
        'Préparez un sol fin, régulier et suffisamment meuble pour assurer une bonne levée ou une bonne reprise des plants.',
    fieldChecks: [
      'Le sol est bien nivelé.',
      'Les grosses mottes sont réduites.',
      'La parcelle est praticable.',
      'Les apports de fond sont prêts.',
    ],
    vigilanceNote:
        'Une mauvaise préparation du sol pénalise l’homogénéité du peuplement.',
  ),
  'BEET_SEED_SOAKING': OperationAdvisory(
    operationCode: 'BEET_SEED_SOAKING',
    iconKey: 'water_seed',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à humidifier les glomérules avant le semis afin de favoriser une levée plus régulière.',
    beforeStartInstruction:
        'Préparez les semences juste avant le semis afin de favoriser une levée plus régulière.',
    fieldChecks: [
      'Les semences prévues sont disponibles.',
      'Le matériel de trempage est prêt.',
      'Le semis peut être réalisé juste après.',
      'La parcelle est prête à recevoir les semences.',
    ],
    vigilanceNote:
        'Évitez de préparer les semences trop tôt si le semis ne peut pas suivre.',
  ),
  'BEET_DIRECT_SOWING': OperationAdvisory(
    operationCode: 'BEET_DIRECT_SOWING',
    iconKey: 'planting',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à déposer directement les semences au champ sur un lit de semence bien préparé.',
    beforeStartInstruction:
        'Réalisez le semis sur un sol préparé et veillez à la régularité de la répartition.',
    fieldChecks: [
      'Le lit de semence est bien affiné.',
      'Les rangs sont prêts.',
      'Les semences sont disponibles.',
      'Les conditions de terrain sont favorables.',
    ],
    vigilanceNote:
        'Un semis mal réparti rendra l’éclaircissage plus difficile.',
  ),
  'BEET_ROLLING_AFTER_SOWING': OperationAdvisory(
    operationCode: 'BEET_ROLLING_AFTER_SOWING',
    iconKey: 'terrain',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à rappuyer légèrement le sol après le semis pour améliorer le contact entre les semences et la terre.',
    beforeStartInstruction:
        'Réalisez un roulage léger pour favoriser le contact entre les semences et le sol.',
    fieldChecks: [
      'Le semis est terminé.',
      'Le sol n’est pas trop humide.',
      'Le passage du rouleau est possible.',
      'Aucun risque de tassement excessif n’est observé.',
    ],
    vigilanceNote:
        'Le roulage doit améliorer le contact sol-semence sans compacter exagérément.',
  ),
  'BEET_FIRST_THINNING': OperationAdvisory(
    operationCode: 'BEET_FIRST_THINNING',
    iconKey: 'hoe',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à retirer une partie des jeunes plants trop rapprochés afin de réduire la concurrence entre eux.',
    beforeStartInstruction:
        'Réduisez la densité lorsque les jeunes plants sont suffisamment visibles pour être distingués.',
    fieldChecks: [
      'Les plantules sont bien visibles.',
      'Le stade attendu est atteint.',
      'La densité est réellement excessive.',
      'L’intervention peut être faite sans arracher inutilement les plants conservés.',
    ],
    vigilanceNote:
        'L’éclaircissage est indispensable en semis direct, car chaque glomérule peut donner plusieurs plantules.',
  ),
  'BEET_SECOND_THINNING': OperationAdvisory(
    operationCode: 'BEET_SECOND_THINNING',
    iconKey: 'hoe',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à finaliser l’espacement entre les plants afin de laisser à chaque racine un volume suffisant pour se développer.',
    beforeStartInstruction:
        'Ajustez l’espacement final afin de laisser suffisamment de place au développement des racines.',
    fieldChecks: [
      'Les plants sont bien établis.',
      'Le second stade de référence est atteint.',
      'Les plantes sont encore trop rapprochées.',
      'L’espacement final peut être corrigé.',
    ],
    vigilanceNote:
        'Une densité trop forte peut réduire la qualité commerciale des racines.',
  ),
  'BEET_TOP_DRESSING_NK': OperationAdvisory(
    operationCode: 'BEET_TOP_DRESSING_NK',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération correspond à un apport fertilisant en cours de culture pour soutenir le développement actif de la betterave.',
    beforeStartInstruction:
        'Appliquez l’apport prévu lorsque le stade de développement recommandé est atteint.',
    fieldChecks: [
      'La culture est suffisamment développée.',
      'Le sol est légèrement humide ou peut valoriser l’apport.',
      'La météo ne prévoit pas de forte pluie immédiate.',
      'Les intrants sont disponibles.',
    ],
    vigilanceNote:
        'L’apport doit être réalisé dans la bonne fenêtre pour soutenir efficacement la croissance.',
  ),
  'BEET_HOEING_OR_HILLING': OperationAdvisory(
    operationCode: 'BEET_HOEING_OR_HILLING',
    iconKey: 'hoe',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à entretenir le sol autour de la culture, réduire les adventices et améliorer les conditions de développement des racines.',
    beforeStartInstruction:
        'Intervenez pour éliminer les mauvaises herbes, aérer le sol et améliorer les conditions de développement des racines.',
    fieldChecks: [
      'Des mauvaises herbes sont visibles.',
      'Le sol est praticable.',
      'Les rangs sont bien identifiables.',
      'L’intervention ne risque pas de déraciner les plants.',
    ],
    vigilanceNote:
        'Cette opération peut aussi aider temporairement à préserver l’humidité utile du sol.',
  ),
  'BEET_POTASSIUM_ROOT_ENLARGEMENT': OperationAdvisory(
    operationCode: 'BEET_POTASSIUM_ROOT_ENLARGEMENT',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à apporter du potassium au début de la phase de grossissement des racines pour soutenir leur développement.',
    beforeStartInstruction:
        'Réalisez l’apport potassique lorsque la culture entre dans la phase de grossissement des racines.',
    fieldChecks: [
      'Les racines commencent à se développer activement.',
      'La culture est homogène.',
      'Le sol permet une bonne valorisation de l’apport.',
      'Les conditions météorologiques sont favorables.',
    ],
    vigilanceNote:
        'Cet apport doit accompagner le grossissement, pas arriver trop tard.',
  ),
  'BEET_HARVEST': OperationAdvisory(
    operationCode: 'BEET_HARVEST',
    iconKey: 'harvest',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à arracher les racines de betterave lorsqu’elles ont atteint le calibre commercial recherché.',
    beforeStartInstruction:
        'Préparez l’arrachage avec soin afin d’éviter les blessures sur les racines.',
    fieldChecks: [
      'Le calibre recherché est atteint.',
      'Le sol n’est pas trop dur ou a été légèrement humidifié si nécessaire.',
      'Les contenants de récolte sont prêts.',
      'La main-d’œuvre est disponible.',
    ],
    vigilanceNote: 'Évitez les outils qui risquent de blesser les racines.',
  ),

  'ONION_SOIL_PREPARATION': OperationAdvisory(
    operationCode: 'ONION_SOIL_PREPARATION',
    iconKey: 'tractor',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à préparer une parcelle bien structurée et fertile pour accueillir les plants d’oignon à repiquer.',
    beforeStartInstruction:
        'Préparez une parcelle bien travaillée, nivelée et apte à recevoir les plants repiqués.',
    fieldChecks: [
      'Le sol est ameubli en profondeur.',
      'Les lignes ou billons sont prêts.',
      'Le passage dans la parcelle est facile.',
      'Les apports de fond sont disponibles.',
    ],
    vigilanceNote:
        'Un travail du sol insuffisant peut gêner le développement des bulbes.',
  ),
  'ONION_TRANSPLANTING': OperationAdvisory(
    operationCode: 'ONION_TRANSPLANTING',
    iconKey: 'planting',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à installer au champ les jeunes plants d’oignon issus de la pépinière.',
    beforeStartInstruction:
        'Installez les jeunes plants de manière régulière afin de favoriser une bonne reprise.',
    fieldChecks: [
      'Les plants sont prêts à être repiqués.',
      'Le sol est suffisamment frais pour favoriser la reprise.',
      'Les lignes de plantation sont tracées.',
      'Les espacements peuvent être respectés.',
    ],
    vigilanceNote: 'Un repiquage irrégulier entraîne une culture hétérogène.',
  ),
  'ONION_ESTABLISHMENT_IRRIGATION': OperationAdvisory(
    operationCode: 'ONION_ESTABLISHMENT_IRRIGATION',
    iconKey: 'water_drop',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à apporter de l’eau juste après le repiquage afin de favoriser la reprise des plants.',
    beforeStartInstruction:
        'Apportez l’eau nécessaire pour aider les plants à reprendre après leur installation.',
    fieldChecks: [
      'Les plants viennent d’être repiqués.',
      'Le sol commence à manquer d’humidité.',
      'Le système d’irrigation est opérationnel.',
      'Aucune pluie suffisante n’est attendue.',
    ],
    vigilanceNote:
        'La reprise des plants dépend fortement de la disponibilité en eau juste après repiquage.',
  ),
  'ONION_FRACTIONATED_NK_APPLICATION': OperationAdvisory(
    operationCode: 'ONION_FRACTIONATED_NK_APPLICATION',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération correspond à un apport partiel d’azote et de potassium intégré à un programme de fertilisation fractionné.',
    beforeStartInstruction:
        'Réalisez l’apport programmé dans le cadre du fractionnement de la fertilisation.',
    fieldChecks: [
      'La culture est bien reprise.',
      'Les plants continuent leur développement.',
      'Le sol peut valoriser l’apport.',
      'La météo ne favorise pas un lessivage immédiat.',
    ],
    vigilanceNote:
        'Cette opération doit rester cohérente avec le programme de fertilisation prévu et les besoins de la culture.',
  ),
  'ONION_STOP_IRRIGATION_BEFORE_HARVEST': OperationAdvisory(
    operationCode: 'ONION_STOP_IRRIGATION_BEFORE_HARVEST',
    iconKey: 'water_off',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à interrompre les apports d’eau en fin de cycle, notamment pour les oignons destinés à la conservation.',
    beforeStartInstruction:
        'Stoppez les irrigations lorsque la culture approche de sa phase finale, surtout pour l’oignon destiné à la conservation.',
    fieldChecks: [
      'La récolte est proche.',
      'Les bulbes ont atteint un bon développement.',
      'Le calendrier indique la fenêtre d’arrêt.',
      'Aucune nécessité exceptionnelle d’irrigation n’est signalée.',
    ],
    vigilanceNote:
        'Maintenir l’irrigation trop tardivement peut perturber la bonne préparation à la récolte.',
  ),
  'ONION_HARVEST': OperationAdvisory(
    operationCode: 'ONION_HARVEST',
    iconKey: 'harvest',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à arracher les bulbes d’oignon lorsqu’ils atteignent le niveau de maturité recherché.',
    beforeStartInstruction:
        'Arrachez les bulbes avec précaution lorsque la culture arrive à maturité.',
    fieldChecks: [
      'Les bulbes sont suffisamment développés.',
      'La parcelle est praticable.',
      'Le matériel et la main-d’œuvre sont prêts.',
      'Les conditions météo permettent un bon déroulement de la récolte.',
    ],
    vigilanceNote: 'Manipulez les bulbes avec soin pour limiter les blessures.',
  ),
  'ONION_CURING': OperationAdvisory(
    operationCode: 'ONION_CURING',
    iconKey: 'drying',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à laisser sécher les bulbes après récolte afin de préparer leur conservation ou leur commercialisation.',
    beforeStartInstruction:
        'Laissez les bulbes sécher correctement après arrachage avant toute mise en conservation.',
    fieldChecks: [
      'Les bulbes ont été récoltés.',
      'Le lieu de séchage est disponible.',
      'Les produits sont protégés des conditions défavorables.',
      'Le retournement ou l’aération peut être assuré.',
    ],
    vigilanceNote:
        'Un ressuyage insuffisant réduit la qualité de conservation.',
  ),
  'ONION_STORAGE': OperationAdvisory(
    operationCode: 'ONION_STORAGE',
    iconKey: 'storage',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à stocker les bulbes seulement après un ressuyage suffisant et un tri préalable.',
    beforeStartInstruction:
        'Stockez les bulbes seulement lorsqu’ils sont suffisamment ressuyés.',
    fieldChecks: [
      'Les bulbes sont secs.',
      'Les lots abîmés ont été retirés.',
      'Le local de conservation est propre et aéré.',
      'Le produit est prêt à être stocké.',
    ],
    vigilanceNote:
        'La conservation est plus fiable si le tri est réalisé avant stockage.',
  ),

  'CARROT_DEEP_SOIL_PREPARATION': OperationAdvisory(
    operationCode: 'CARROT_DEEP_SOIL_PREPARATION',
    iconKey: 'tractor',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à ameublir profondément le sol afin de permettre le bon développement rectiligne des racines de carotte.',
    beforeStartInstruction:
        'Préparez un sol meuble, profond et bien aéré afin de favoriser la formation de racines régulières.',
    fieldChecks: [
      'Les mottes importantes sont réduites.',
      'Les obstacles grossiers ont été retirés.',
      'Le sol n’est pas trop compact.',
      'La parcelle est praticable.',
    ],
    vigilanceNote:
        'Une mauvaise structure du sol augmente le risque de racines déformées ou fourchues.',
  ),
  'CARROT_BASE_FERTILIZATION': OperationAdvisory(
    operationCode: 'CARROT_BASE_FERTILIZATION',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à apporter les éléments nutritifs prévus avant le semis afin de préparer le démarrage de la culture.',
    beforeStartInstruction:
        'Apportez la fumure prévue avant le semis, en veillant à ne pas surcharger inutilement le sol.',
    fieldChecks: [
      'Le sol a été correctement préparé.',
      'Les apports sont disponibles.',
      'L’application peut être faite de manière homogène.',
      'La parcelle ne présente pas d’excès d’humidité.',
    ],
    vigilanceNote: 'Un excès d’azote peut nuire à la qualité de la racine.',
  ),
  'CARROT_PRE_SOWING_SOIL_WETTING': OperationAdvisory(
    operationCode: 'CARROT_PRE_SOWING_SOIL_WETTING',
    iconKey: 'water_drop',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à apporter une humidité suffisante au lit de semences avant le semis lorsque le sol est trop sec.',
    beforeStartInstruction:
        'Humidifiez le sol si nécessaire afin de favoriser une bonne installation de la semence.',
    fieldChecks: [
      'Le sol est trop sec pour un semis régulier.',
      'La préparation du lit de semences est terminée.',
      'La météo n’annonce pas une pluie suffisante.',
      'Le système d’irrigation est disponible si besoin.',
    ],
    vigilanceNote:
        'L’objectif est d’obtenir une humidité favorable sans créer d’excès d’eau.',
  ),
  'CARROT_DIRECT_SOWING': OperationAdvisory(
    operationCode: 'CARROT_DIRECT_SOWING',
    iconKey: 'planting',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à semer directement les graines de carotte en place, sans passage par une pépinière ni transplantation.',
    beforeStartInstruction:
        'Semez directement au champ, car la carotte ne doit pas être transplantée.',
    fieldChecks: [
      'Le lit de semences est fin et régulier.',
      'Les semences sont prêtes.',
      'Les lignes sont correctement tracées.',
      'Le sol garde une humidité favorable.',
    ],
    vigilanceNote:
        'La transplantation est à éviter, car elle favorise les racines fourchues.',
  ),
  'CARROT_ROLLING_AFTER_SOWING': OperationAdvisory(
    operationCode: 'CARROT_ROLLING_AFTER_SOWING',
    iconKey: 'terrain',
    priorityLevel: OperationPriorityLevel.medium,
    operationExplanation:
        'Cette opération consiste à rappuyer légèrement le sol après le semis pour améliorer le contact entre la graine et la terre.',
    beforeStartInstruction:
        'Effectuez un roulage léger pour améliorer le contact entre la semence et le sol.',
    fieldChecks: [
      'Le semis est terminé.',
      'Le sol peut être légèrement rappuyé.',
      'Le roulage ne risque pas de compacter fortement la surface.',
      'Les lignes restent bien identifiables.',
    ],
    vigilanceNote:
        'Un roulage trop appuyé sur sol humide peut dégrader la structure superficielle.',
  ),
  'CARROT_TOP_DRESSING_NK': OperationAdvisory(
    operationCode: 'CARROT_TOP_DRESSING_NK',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération correspond à un apport fertilisant réalisé pendant le développement de la culture pour accompagner sa croissance.',
    beforeStartInstruction:
        'Réalisez l’apport prévu lorsque la culture atteint le bon stade de développement.',
    fieldChecks: [
      'La culture présente un développement homogène.',
      'Le stade visé est atteint.',
      'Le sol peut valoriser l’apport.',
      'La météo est favorable.',
    ],
    vigilanceNote:
        'Ne pas anticiper excessivement l’intervention par rapport au stade de la culture.',
  ),
  'CARROT_POTASSIUM_ROOT_ENLARGEMENT': OperationAdvisory(
    operationCode: 'CARROT_POTASSIUM_ROOT_ENLARGEMENT',
    iconKey: 'fertilizer',
    priorityLevel: OperationPriorityLevel.high,
    operationExplanation:
        'Cette opération consiste à apporter du potassium au moment où les racines commencent leur phase de grossissement.',
    beforeStartInstruction:
        'Accompagnez la phase de grossissement racinaire avec l’apport prévu.',
    fieldChecks: [
      'Les racines commencent à prendre du volume.',
      'La végétation reste active.',
      'Le sol est en état de valoriser l’apport.',
      'Les intrants sont disponibles.',
    ],
    vigilanceNote:
        'Cette opération doit suivre l’évolution réelle de la culture.',
  ),
  'CARROT_HARVEST': OperationAdvisory(
    operationCode: 'CARROT_HARVEST',
    iconKey: 'harvest',
    priorityLevel: OperationPriorityLevel.critical,
    operationExplanation:
        'Cette opération consiste à arracher les racines de carotte lorsqu’elles ont atteint le calibre souhaité.',
    beforeStartInstruction:
        'Récoltez lorsque le calibre recherché est atteint et que les conditions permettent une manipulation soigneuse.',
    fieldChecks: [
      'Le calibre des racines est satisfaisant.',
      'La parcelle est accessible.',
      'Le sol permet l’arrachage.',
      'Les moyens de conditionnement sont prêts.',
    ],
    vigilanceNote:
        'Les racines doivent être manipulées avec précaution pour éviter les blessures.',
  ),
};
