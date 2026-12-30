// Parcours de A à Z avec les vrais services de l'application et un vrai
// serveur, sur une base jetable. Se lance depuis le dossier du serveur :
//
//   npm run test:a-a-z
//
// Rien n'est lu ni écrit dans la base réelle.
import 'package:agrisense_mobile_clean/models/app_user.dart';
import 'package:agrisense_mobile_clean/models/country.dart';
import 'package:agrisense_mobile_clean/models/farm_parcel.dart';
import 'package:agrisense_mobile_clean/models/operation_costs.dart';
import 'package:agrisense_mobile_clean/services/api_client.dart';
import 'package:agrisense_mobile_clean/services/auth_api.dart';
import 'package:agrisense_mobile_clean/services/chatbot_api.dart';
import 'package:agrisense_mobile_clean/services/dashboard_service.dart';
import 'package:agrisense_mobile_clean/services/economic_analysis_api.dart';
import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:agrisense_mobile_clean/services/equipement_api.dart';
import 'package:agrisense_mobile_clean/services/exploitation_api.dart';
import 'package:agrisense_mobile_clean/services/home_api.dart';
import 'package:agrisense_mobile_clean/services/intrants_stock_api.dart';
import 'package:agrisense_mobile_clean/services/main_oeuvre_api.dart';
import 'package:agrisense_mobile_clean/services/operation_api.dart';
import 'package:agrisense_mobile_clean/services/parcelle_api.dart';
import 'package:agrisense_mobile_clean/services/planning_api.dart';
import 'package:agrisense_mobile_clean/services/recolte_api.dart';
import 'package:agrisense_mobile_clean/services/sensor_api_source_api.dart';
import 'package:agrisense_mobile_clean/services/vente_api.dart';
import 'package:agrisense_mobile_clean/utils/form_input.dart';
import 'package:agrisense_mobile_clean/utils/json_read.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

const _password = 'Essai-local-2026';

final _today = DateTime.now();
DateTime _ago(int days) =>
    DateTime(_today.year, _today.month, _today.day - days);
String _day(int daysAgo) => apiDate(_ago(daysAgo))!;

/// Le serveur doit refuser, avec un message lisible.
Matcher _refuses([Pattern? message]) => throwsA(
  predicate<Object>((error) {
    final text = switch (error) {
      AuthApiException(:final message) => message,
      OperationApiException(:final message) => message,
      ParcelleApiException(:final message) => message,
      ExploitationApiException(:final message) => message,
      VenteApiException(:final message) => message,
      IntrantsStockApiException(:final message) => message,
      EquipementApiException(:final message) => message,
      MainOeuvreApiException(:final message) => message,
      PlanningApiException(:final message) => message,
      EconomicMarginApiException(:final message) => message,
      ChatbotApiException(:final message) => message,
      _ => null,
    };
    return text != null &&
        text.isNotEmpty &&
        !text.contains('Internal server error') &&
        (message == null || text.contains(message));
  }, 'un refus expliqué'),
);

Matcher _about(num value) => closeTo(value, 0.02);

FarmParcel _parcel(
  String name, {
  required String crop,
  required String variety,
  double area = 2,
  double shift = 0,
}) => FarmParcel(
  id: name,
  name: name,
  areaHa: area,
  isSaved: false,
  points: [
    LatLng(33.89 + shift, -5.55),
    LatLng(33.89 + shift, -5.548),
    LatLng(33.891 + shift, -5.548),
    LatLng(33.891 + shift, -5.55),
  ],
  details: ParcelDetails(
    culture: crop,
    variety: variety,
    soilType: 'Argileux',
    irrigationMethod: 'Goutte à goutte',
  ),
);

/// Avertissement du bilan quand une donnée a bougé après la clôture.
bool _saysChanged(String warning) => warning.contains('ont changé');

void main() {
  final auth = AuthApi();
  final farms = ExploitationApi();
  final parcels = ParcelleApi();
  final stock = IntrantsStockApi();
  final equipment = EquipementApi();
  final workers = MainOeuvreApi();
  final planning = PlanningApi();
  final operations = OperationApi();
  final harvests = RecolteApi();
  final sales = VenteApi();
  final margins = EconomicMarginApi();
  final home = HomeApi();
  final chatbot = ChatbotApi();
  final sensors = SensorApiSourceApi();

  late String tokenOfMorocco;
  late AppUser moroccan;
  late int farmId;
  late FarmParcel tomato;
  late FarmParcel potato;
  late EquipmentItem tractor;
  late int fertilizedId;
  late int lotId;

  Future<AppUser> signIn(String email, String password) async {
    final answer = await auth.login(identifiant: email, password: password);
    ApiSession.accessToken = readText(answer['access_token']);
    return AppUser.fromJson(answer);
  }

  Future<IntrantStockItem> article(StockCategory category) async =>
      (await stock.findByExploitation(
        farmId,
      )).firstWhere((item) => item.category == category);

  Future<int> campaignOf(FarmParcel parcel) async => readInt(
    (await parcels.findParcelleCultures(
      parcel.backendId!,
    )).first['id_parcelle_culture'],
  )!;

  Future<EconomicParcelMargin> marginOf(
    FarmParcel parcel, {
    bool closed = false,
  }) async => (await margins.marginsByParcel(
    exploitationId: farmId,
    campaignClosed: closed,
  )).firstWhere((margin) => margin.parcelId == parcel.backendId);

  Future<Map<String, dynamic>> operate(
    FarmParcel parcel, {
    required String category,
    required String name,
    required int daysAgo,
    double hours = 4,
    double area = 2,
    Map<String, dynamic> details = const {},
    OperationCosts costs = const OperationCosts(),
    int? planned,
    int? permanentWorkers,
    double? permanentHours,
  }) => operations.createRealizedOperation(
    parcelId: parcel.backendId!,
    category: category,
    detailedType: name,
    operationDate: _ago(daysAgo),
    durationHours: hours,
    multiDay: false,
    numberOfDays: null,
    affectedArea: area,
    remarks: '',
    technicalDetails: {'libelle': name, ...details},
    laborLines: [for (final line in costs.labor) line.toPayload()],
    intrantLines: [for (final line in costs.intrants) line.toPayload()],
    equipmentLines: [for (final line in costs.equipment) line.toPayload()],
    plannedOperationId: planned,
    permanentWorkers: permanentWorkers,
    permanentHours: permanentHours,
  );

  int idOf(Map<String, dynamic> created) => readInt(
    created['id_operation'] ?? created['operation']?['id_operation'],
  )!;

  setUpAll(() {
    expect(
      Uri.parse(AuthApi.baseUrl).host,
      '127.0.0.1',
      reason: 'Ce test ne doit parler qu’au serveur jetable.',
    );
  });

  group('Compte', () {
    test('inscription au Maroc puis connexion', () async {
      await auth.register(
        fullName: 'Sami Essai',
        email: 'maroc@essai.test',
        phone: '+212612345678',
        password: _password,
        country: Country.morocco,
      );
      moroccan = await signIn('maroc@essai.test', _password);
      tokenOfMorocco = ApiSession.accessToken!;
      expect(moroccan.country, Country.morocco);
      expect(moroccan.id, isPositive);
      final byName = await auth.login(
        identifiant: 'Sami Essai',
        password: _password,
      );
      expect(AppUser.fromJson(byName).id, moroccan.id);
    });

    test('connexion avec le numéro de téléphone', () async {
      for (final written in [
        '+212612345678',
        '06 12 34 56 78',
        '00212 612-345-678',
      ]) {
        final answer = await auth.login(
          identifiant: written,
          password: _password,
        );
        expect(AppUser.fromJson(answer).id, moroccan.id, reason: written);
      }
      await expectLater(
        auth.login(identifiant: '06 12 34 56 78', password: 'faux-mot'),
        _refuses(),
      );
      await expectLater(
        auth.login(identifiant: '06 12 34 56 79', password: _password),
        _refuses(),
      );
    });

    test('mauvais mot de passe et adresse déjà prise : refusés', () async {
      await expectLater(
        auth.login(identifiant: 'maroc@essai.test', password: 'faux-mot'),
        _refuses(),
      );
      await expectLater(
        auth.register(
          fullName: 'Autre Essai',
          email: 'maroc@essai.test',
          phone: '+212699999999',
          password: _password,
          country: Country.morocco,
        ),
        _refuses(),
      );
    });

    test('profil modifié et mot de passe changé', () async {
      final updated = await auth.updateProfile(
        userId: moroccan.id,
        currentEmail: moroccan.email,
        currentPassword: _password,
        nom: 'Essai',
        prenom: 'Samia',
        email: moroccan.email,
        phone: '+212612345678',
        address: 'Meknès',
        country: Country.morocco,
        newPassword: '$_password-2',
      );
      expect(updated.prenom, 'Samia');
      await expectLater(
        auth.login(identifiant: moroccan.email, password: _password),
        _refuses(),
      );
      ApiSession.accessToken = null;
      moroccan = await signIn(moroccan.email, '$_password-2');
      tokenOfMorocco = ApiSession.accessToken!;
      expect((await auth.findProfile(moroccan.id)).prenom, 'Samia');
    });
  });

  group('Exploitation et parcelles', () {
    test('création de l’exploitation', () async {
      final farm = await farms.createExploitation(
        exploitantId: moroccan.id,
        name: 'Ferme de test',
        area: 12,
        longitude: -5.55,
        latitude: 33.89,
        parcelCount: 3,
      );
      farmId = readInt(farm['id_exploitation'])!;
      final list = await farms.findByExploitant(moroccan.id);
      expect(list.single['nom_exploitation'], 'Ferme de test');
      await farms.updateExploitation(
        exploitationId: farmId,
        exploitantId: moroccan.id,
        name: 'Ferme de l’essai',
        area: 14,
      );
      final renamed = await farms.findByExploitant(moroccan.id);
      expect(renamed.single['nom_exploitation'], 'Ferme de l’essai');
      expect(readDouble(renamed.single['latitude']), _about(33.89));
    });

    test('trois parcelles, une modifiée, une supprimée', () async {
      tomato = await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: _parcel('Tomate nord', crop: 'Tomate', variety: 'Roma VF'),
      );
      potato = await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: _parcel(
          'Pomme de terre',
          crop: 'Pomme de terre',
          variety: 'Spunta',
          area: 3,
          shift: 0.01,
        ),
      );
      final extra = await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: _parcel('En trop', crop: 'Orge', variety: 'Taffa', shift: 0.02),
      );
      await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: tomato.copyWith(name: 'Tomate du nord'),
      );
      await parcels.deleteParcelle(extra.backendId!);
      final rows = await parcels.findByExploitation(farmId);
      expect(
        rows.map((row) => row['nom_parcelle']),
        unorderedEquals(['Tomate du nord', 'Pomme de terre']),
      );
      final campaigns = await parcels.findParcelleCultures(tomato.backendId!);
      expect(campaigns.single['nom_culture'], 'Tomate');
      expect(campaigns.single['variete'], 'Roma VF');
    });

    test('une ferme neuve a bien ses cultures en cours', () async {
      final summary = await DashboardService().summary(farmId);
      expect(summary.parcels.active, 2);
      expect(summary.kpis.activeCultures, 2);
      expect(
        summary.alerts.where((alert) => alert.message.contains('sans culture')),
        isEmpty,
      );
      expect(summary.economy.bestParcel, isNull);
      expect(summary.economy.mostExpensiveParcel, isNull);
    });
  });

  group('Stock, matériel et ouvriers', () {
    test('un achat dans chaque catégorie', () async {
      Future<void> buy(
        StockCategory category,
        String name,
        double quantity,
        String unit,
        double paid, {
        String? fuelType,
        String? crop,
        String? variety,
        String? threshold,
      }) => stock.createPurchase(
        exploitationId: farmId,
        category: category,
        name: name,
        quantity: quantity,
        unit: unit,
        totalPaid: paid,
        purchaseDate: _ago(90),
        supplier: 'Coopérative',
        fuelType: fuelType,
        associatedCulture: crop,
        variety: variety,
        alertThreshold: threshold,
      );
      await buy(StockCategory.fertilizer, 'Ammonitrate', 500, 'kg', 5000);
      await buy(StockCategory.phyto, 'Cuivre', 20, 'L', 1600);
      await buy(
        StockCategory.seedPlant,
        'Plants de tomate',
        1000,
        'unité',
        2000,
        crop: 'Tomate',
        variety: 'Roma VF',
      );
      await buy(
        StockCategory.fuel,
        'Gasoil',
        200,
        'L',
        2400,
        fuelType: 'Gasoil',
      );
      await buy(StockCategory.other, 'Ficelle', 10, 'unité', 300);
      final items = await stock.findByExploitation(farmId);
      expect(
        items.map((item) => item.category).toSet(),
        StockCategory.values.toSet(),
      );
      final fertilizer = await article(StockCategory.fertilizer);
      expect(fertilizer.stockQuantity, _about(500));
      expect(fertilizer.weightedUnitPrice, _about(10));
    });

    test('un second achat ajuste le prix moyen', () async {
      final fertilizer = await article(StockCategory.fertilizer);
      await stock.createPurchase(
        exploitationId: farmId,
        category: StockCategory.fertilizer,
        name: fertilizer.name,
        quantity: 500,
        unit: 'kg',
        totalPaid: 7000,
        purchaseDate: _ago(80),
        supplier: 'Coopérative',
      );
      final updated = await article(StockCategory.fertilizer);
      expect(updated.stockQuantity, _about(1000));
      expect(updated.weightedUnitPrice, _about(12));
      final history = await stock.findMovements(updated);
      expect(history.movements, hasLength(2));
      expect(history.movements.first.supplier, 'Coopérative');
    });

    test('les listes de référence sont remplies', () async {
      expect(await stock.findFertilizerReferences(), isNotEmpty);
      expect(await stock.findCultures(), isNotEmpty);
      expect(await equipment.findReferences(), isNotEmpty);
    });

    test('un tracteur garde sa marque après modification', () async {
      final reference = (await equipment.findReferences()).firstWhere(
        (item) => item.consumesFuel && item.name.contains('Tracteur'),
      );
      Map<String, dynamic> payload(String name) => {
        'id_exploitation': farmId,
        'id_materiel_reference': reference.id,
        'type_em': reference.name,
        'nom_interne': name,
        'marque': 'Massey Ferguson',
        'modele': 'MF 385',
        'etat_acquisition': 'neuf',
        'annee_acquisition': _today.year - 2,
        'cout_remise_etat_initiale_mad': 0,
        'etat_actuel': 'operationnel',
        'actif': true,
        'prix_achat_mad': 300000,
        'cout_annuel_entretien_mad': 6000,
        'duree_vie_retenue_ans': 10,
        'heures_annuelles_retenues': 600,
        'taux_valeur_residuelle_applique': 0.2,
        'type_carburant': 'gasoil',
        'puissance_ch': 85,
        'consommation_moyenne_l_h': 8,
        'remarque': 'Révisé au printemps',
      };
      final created = await equipment.create(payload('Tracteur'));
      tractor = await equipment.update(created.id, payload('Tracteur rouge'));
      expect(tractor.internalName, 'Tracteur rouge');
      expect(tractor.brand, 'Massey Ferguson');
      expect(tractor.model, 'MF 385');
      expect(tractor.power, _about(85));
      expect(tractor.remark, 'Révisé au printemps');
      // (300 000 - 20 %) / 10 ans / 600 h, plus 6 000 / 600 h.
      expect(tractor.hourlyCostWithoutFuel, _about(50));
      await equipment.setActive(tractor.id, false);
      expect(
        (await equipment.findByExploitation(farmId)).single.active,
        isFalse,
      );
      await equipment.setActive(tractor.id, true);
    });

    test('un ouvrier permanent : ajout, modification, départ', () async {
      Map<String, dynamic> payload(double salary) => {
        'id_exploitation': farmId,
        'type_main_oeuvre': 'permanent',
        'categorie_main_oeuvre': 'Ouvrier',
        'nom': 'Test',
        'prenom': 'Ouvrier',
        'telephone': '+212611111111',
        'fonction': 'Irrigation',
        'poste_ou_role': 'Irrigation',
        'poste': 'Irrigation',
        'date_debut': _day(300),
        'date_entree': _day(300),
        'actif': true,
        'declare_cnss': false,
        'salaire_mensuel': salary,
        'salaire_mensuel_mad': salary,
        'cotisations_sociales_mensuelles_mad': 160,
        'heures_mensuelles_reference': 208,
        'mode_calcul_cout_horaire': 'automatique',
      };
      final created = await workers.create(payload(4000));
      expect(created.retainedHourlyCost, _about(20));
      final raised = await workers.update(created.cin, payload(5040));
      expect(raised.retainedHourlyCost, _about(25));
      await workers.setActive(created.cin, false);
      expect(await workers.findByExploitation(farmId, active: true), isEmpty);
      await workers.setActive(created.cin, true);
      expect(
        (await workers.findByExploitation(farmId)).single.phone,
        '+212611111111',
      );
    });
  });

  group('Planning', () {
    test('calendrier proposé, puis enregistré', () async {
      final preview = await planning.generateTechnicalPlan(
        parcelId: tomato.backendId!,
        j0Date: _day(60),
        situationCulture: 'deja_en_place',
        preview: true,
      );
      expect(preview['operations'], isNotEmpty);
      expect(
        await planning.findActiveGeneratedPlanByParcel(tomato.backendId!),
        isNull,
      );
      await planning.generateTechnicalPlan(
        parcelId: tomato.backendId!,
        j0Date: _day(60),
        situationCulture: 'deja_en_place',
      );
      final plan = await planning.findActiveGeneratedPlanByParcel(
        tomato.backendId!,
      );
      expect(plan?['operations'], isNotEmpty);
      expect(await planning.findOperationsToDo(farmId), isNotEmpty);
    });

    test('opération personnelle : catégorie et période gardées', () async {
      final plan = (await planning.findActiveGeneratedPlanByParcel(
        tomato.backendId!,
      ))!;
      final planId = readInt(plan['id_plan'])!;
      expect(await planning.suggestedOperationsForPlan(planId), isNotEmpty);
      Map<String, dynamic> payload(String name, int from, int to) => {
        'operation_code': 'CUSTOM_OPERATION',
        'nom_operation': name,
        'categorie_operation': 'Irrigation',
        'date_planifiee_utilisateur': _day(-from),
        'fenetre_planifiee_debut': _day(-from),
        'fenetre_planifiee_fin': _day(-to),
        'note_utilisateur': 'Vérifier la pompe',
        'instruction_courte': 'Vérifier la pompe',
        'importance': 'moyenne',
        'heures_estimees_utilisateur_par_ha': 3,
        'heures_travail_par_ha': 3,
      };
      final added = await planning.addPlannedOperation(
        planId: planId,
        payload: payload('Purge des lignes', 5, 9),
      );
      final id = readInt(added['id_operation_planifiee'])!;
      expect(added['categorie_operation'], 'Irrigation');
      expect('${added['fenetre_planifiee_fin']}', startsWith(_day(-9)));
      final moved = await planning.updatePlannedOperation(
        operationId: id,
        payload: payload('Purge du réseau', 12, 15),
      );
      expect(moved['nom_operation'], 'Purge du réseau');
      expect('${moved['fenetre_planifiee_debut']}', startsWith(_day(-12)));
      expect('${moved['fenetre_planifiee_fin']}', startsWith(_day(-15)));
      await planning.retirePlannedOperation(id);
      final left = await planning.findActiveGeneratedPlanByParcel(
        tomato.backendId!,
      );
      expect(
        (left?['operations'] as List).map(
          (row) => (row as Map)['id_operation_planifiee'],
        ),
        isNot(contains(id)),
      );
    });

    test('planning vide pour une culture sans modèle', () async {
      final other = await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: _parcel(
          'Orge du sud',
          crop: 'Orge',
          variety: 'Taffa',
          shift: 0.03,
        ),
      );
      await expectLater(
        planning.generateTechnicalPlan(
          parcelId: other.backendId!,
          j0Date: _day(0),
          situationCulture: 'a_planifier',
        ),
        _refuses('prochainement'),
      );
      final manual = await planning.createManualPlanning(
        parcelId: other.backendId!,
      );
      expect(readInt(manual['id_plan']), isPositive);
    });
  });

  group('Opérations', () {
    test('coûts comptés et stock diminué', () async {
      final fertilizer = await article(StockCategory.fertilizer);
      final fuel = await article(StockCategory.fuel);
      final created = await operate(
        tomato,
        category: 'Fertilisation',
        name: 'Apport d’azote',
        daysAgo: 30,
        costs: OperationCosts(
          labor: const [LaborCost(hours: 16, totalPaid: 800, people: 4)],
          intrants: [IntrantCost.fromItem(fertilizer, 100)],
          equipment: [
            EquipmentCost(
              isRented: false,
              id: tractor.id,
              name: tractor.internalName,
              family: tractor.family,
              hours: 4,
              hourlyCost: tractor.hourlyCostWithoutFuel,
              usesStockFuel: true,
              fuelQuantity: 30,
              fuelStockId: fuel.idIntrant,
            ),
          ],
        ),
      );
      fertilizedId = idOf(created);
      final costs = OperationCosts.fromJson(
        await operations.findOne(fertilizedId),
      );
      expect(costs.laborTotal, _about(800));
      expect(costs.intrantTotal, _about(1200));
      // 4 h à 50, et 30 L à 12.
      expect(costs.equipmentTotal, _about(200 + 360));
      expect(
        (await article(StockCategory.fertilizer)).stockQuantity,
        _about(900),
      );
      expect((await article(StockCategory.fuel)).stockQuantity, _about(170));
      expect((await marginOf(tomato)).directCosts, _about(2560));
    });

    test('matériel loué avec conducteur et fournisseur', () async {
      final reference = (await equipment.findReferences()).first;
      final created = await operate(
        tomato,
        category: 'Preparation du sol',
        name: 'Labour',
        daysAgo: 45,
        costs: OperationCosts(
          equipment: [
            EquipmentCost(
              isRented: true,
              id: reference.id,
              name: reference.name,
              family: reference.family,
              hours: 5,
              billingMode: 'hectare',
              rate: 400,
              billedQuantity: 2,
              supplier: 'Travaux du Saïss',
              driverBillingMode: 'heure',
              driverRate: 20,
              driverQuantity: 5,
            ),
          ],
        ),
      );
      final costs = OperationCosts.fromJson(
        await operations.findOne(idOf(created)),
      );
      expect(costs.equipment.single.supplier, 'Travaux du Saïss');
      expect(costs.total, _about(800 + 100));
      expect((await marginOf(tomato)).directCosts, _about(2560 + 900));
    });

    test('modifier corrige le stock et les coûts', () async {
      final fertilizer = await article(StockCategory.fertilizer);
      await operations.updateRealizedOperation(
        operationId: fertilizedId,
        parcelId: tomato.backendId!,
        category: 'Fertilisation',
        detailedType: 'Apport d’azote',
        operationDate: _ago(30),
        durationHours: 4,
        multiDay: false,
        numberOfDays: null,
        affectedArea: 2,
        remarks: 'Dose corrigée',
        technicalDetails: const {'libelle': 'Apport d’azote'},
        intrantLines: [IntrantCost.fromItem(fertilizer, 150).toPayload()],
      );
      final costs = OperationCosts.fromJson(
        await operations.findOne(fertilizedId),
      );
      expect(costs.intrantTotal, _about(1800));
      expect(costs.laborTotal, _about(800), reason: 'non envoyée, non perdue');
      expect(costs.equipmentTotal, _about(560));
      expect(
        (await article(StockCategory.fertilizer)).stockQuantity,
        _about(850),
      );
      expect((await marginOf(tomato)).directCosts, _about(4060));
    });

    test('supprimer rend le stock', () async {
      final phyto = await article(StockCategory.phyto);
      final created = await operate(
        tomato,
        category: 'Traitement phytosanitaire',
        name: 'Traitement par erreur',
        daysAgo: 20,
        costs: OperationCosts(intrants: [IntrantCost.fromItem(phyto, 5)]),
      );
      expect((await article(StockCategory.phyto)).stockQuantity, _about(15));
      await operations.deleteOperation(idOf(created));
      expect((await article(StockCategory.phyto)).stockQuantity, _about(20));
      expect((await marginOf(tomato)).directCosts, _about(4060));
    });

    test('ouvriers permanents : heures gardées, puis corrigées', () async {
      final before = await marginOf(tomato);
      final id = idOf(
        await operate(
          tomato,
          category: 'Irrigation',
          name: 'Tour d’eau',
          daysAgo: 20,
          hours: 3,
          permanentWorkers: 1,
          permanentHours: 3,
        ),
      );
      Future<(int?, double?)> saved() async {
        final row = await operations.findOne(id);
        return (
          readInt(row['nombre_personnes_permanentes']),
          readDouble(row['heures_reelles_main_oeuvre_permanente']),
        );
      }

      expect(await saved(), (1, 3.0));
      // Leur salaire est déjà payé au mois : rien ne s'ajoute à l'opération.
      expect((await marginOf(tomato)).directCosts, _about(before.directCosts));

      Future<void> correct(int? workers, double? hours) =>
          operations.updateRealizedOperation(
            operationId: id,
            parcelId: tomato.backendId!,
            category: 'Irrigation',
            detailedType: 'Tour d’eau',
            operationDate: _ago(20),
            durationHours: 3,
            multiDay: false,
            numberOfDays: null,
            affectedArea: 2,
            remarks: '',
            technicalDetails: const {'libelle': 'Tour d’eau'},
            permanentWorkers: workers,
            permanentHours: hours,
          );
      await correct(1, 2);
      expect(await saved(), (1, 2.0));
      await correct(0, 0);
      expect(await saved(), (0, 0.0), reason: 'personne est une réponse');
      await operations.deleteOperation(id);
    });

    test('plus que le stock : refusé, rien n’est enregistré', () async {
      final phyto = await article(StockCategory.phyto);
      final before = (await operations.findByParcelle(
        tomato.backendId!,
      )).length;
      await expectLater(
        operate(
          tomato,
          category: 'Traitement phytosanitaire',
          name: 'Trop de produit',
          daysAgo: 10,
          costs: OperationCosts(intrants: [IntrantCost.fromItem(phyto, 500)]),
        ),
        _refuses(),
      );
      expect(
        await operations.findByParcelle(tomato.backendId!),
        hasLength(before),
      );
      expect((await article(StockCategory.phyto)).stockQuantity, _about(20));
    });

    test('une opération prévue devient réalisée', () async {
      final todo = (await planning.findOperationsToDo(
        farmId,
      )).firstWhere((row) => readInt(row['id_parcelle']) == tomato.backendId);
      final plannedId = readInt(todo['id_operation_planifiee'])!;
      expect(
        await planning.executionContextForPlannedOperation(plannedId),
        isNotEmpty,
      );
      await operate(
        tomato,
        category: 'Irrigation',
        name: readText(todo['nom_operation'])!,
        daysAgo: 3,
        planned: plannedId,
        costs: const OperationCosts(
          labor: [LaborCost(hours: 2, totalPaid: 40)],
        ),
      );
      expect(
        (await planning.findOperationsToDo(
          farmId,
        )).map((row) => readInt(row['id_operation_planifiee'])),
        isNot(contains(plannedId)),
      );
      expect(
        await operations.findRealizedHistoryByExploitation(farmId),
        hasLength(3),
      );
    });
  });

  group('Récolte, ventes et marges', () {
    test('la récolte crée un lot à vendre', () async {
      await operate(
        tomato,
        category: 'Recolte',
        name: 'Première récolte',
        daysAgo: 2,
        details: const {
          'quantite_recoltee': 4000,
          'unite_recolte': 'kg',
          'mode_recolte': 'Manuelle',
        },
        costs: const OperationCosts(
          labor: [LaborCost(hours: 40, totalPaid: 900, people: 5)],
        ),
      );
      final lot = (await harvests.findLotsByParcel(tomato.backendId!)).single;
      lotId = lot.id;
      expect(lot.remainingQuantity, _about(4000));
      expect(lot.culture, 'Tomate');
      expect(
        (await harvests.findByExploitation(farmId)).single.quantity,
        _about(4000),
      );
    });

    test('vente avec frais, puis reste du lot', () async {
      final sale = await sales.saveSale(
        lotId: lotId,
        saleDate: _day(1),
        quantity: 3000,
        unit: 'kg',
        totalAmountMad: 15000,
        coutTransport: 600,
        coutEmballage: 300,
        buyer: 'Marché de Meknès',
        salesChannel: 'marche_gros',
      );
      expect(sale.unitPriceMad, _about(5));
      expect(sale.totalChargesVente, _about(900));
      expect(
        (await harvests.findLotById(lotId)).remainingQuantity,
        _about(1000),
      );
      await expectLater(
        sales.saveSale(
          lotId: lotId,
          saleDate: _day(1),
          quantity: 2000,
          unit: 'kg',
          totalAmountMad: 9000,
        ),
        _refuses(),
      );
      expect((await sales.findByExploitation(farmId)), hasLength(1));
      expect(
        (await sales.summaryByParcel(tomato.backendId!)).totalAmountMad,
        _about(15000),
      );
      final unit = await sales.getLotUnitCost(lotId);
      expect(unit.coutProductionUnitaire, isPositive);
    });

    test('vente corrigée puis supprimée : le stock suit', () async {
      Future<double> left() async =>
          (await harvests.findLotById(lotId)).remainingQuantity;
      final wrong = await sales.saveSale(
        lotId: lotId,
        saleDate: _day(1),
        quantity: 400,
        unit: 'kg',
        totalAmountMad: 1600,
        coutTransport: 100,
        salesChannel: 'autre',
        otherSalesChannel: 'Cantine',
      );
      expect(await left(), _about(600));
      Future<ParcelSale> correct(double quantity) => sales.saveSale(
        saleId: wrong.id,
        lotId: lotId,
        saleDate: _day(1),
        quantity: quantity,
        unit: 'kg',
        totalAmountMad: 4500,
      );
      await correct(900);
      expect(await left(), _about(100));
      final row = (await sales.findByExploitation(
        farmId,
      )).firstWhere((sale) => sale.id == wrong.id);
      expect(row.lotId, lotId);
      expect(row.unitPriceMad, _about(5));
      expect(row.totalChargesVente, _about(0), reason: 'frais retirés');
      expect(row.otherSalesChannel, isNull);
      await expectLater(correct(1200), _refuses());
      expect(await left(), _about(100));
      await sales.deleteSale(wrong.id);
      expect(await left(), _about(1000));
      expect(await sales.findByExploitation(farmId), hasLength(1));
    });

    test('marge = ventes - charges, partout pareil', () async {
      const costs = 4060.0 + 40 + 900;
      final margin = await marginOf(tomato);
      expect(margin.revenue, _about(15000));
      expect(margin.directCosts, _about(costs));
      expect(margin.chargesVente, _about(900));
      final details = await margins.marginDetails(parcelId: tomato.backendId!);
      expect(details.revenue, _about(15000));
      expect(details.directCosts, _about(costs));
      expect(details.sales, hasLength(1));
      expect(details.costs, hasLength(4));
      expect(details.grossMargin, _about(margin.grossMargin));
      expect(
        details.costs.fold<double>(0, (sum, line) => sum + line.totalCost),
        _about(costs),
      );
      expect(
        await margins.parcelHistory(parcelId: tomato.backendId!),
        isNotEmpty,
      );
      expect(
        await margins.parcelComparison(exploitationId: farmId),
        isNotEmpty,
      );
      expect(
        await EconomicAnalysisApi().workforceSalaryDistribution(farmId),
        isNotNull,
      );
    });

    test('tableau de bord', () async {
      final summary = await DashboardService().summary(farmId);
      expect(summary.exploitationName, 'Ferme de l’essai');
      expect(summary.parcels.total, 3);
      expect(summary.equipment.total, 1);
      expect(summary.workforce.total, 1);
      expect(summary.sales.recent, hasLength(1));
      expect(await home.dashboard(farmId), isNotEmpty);
    });
  });

  group('Clôture de campagne', () {
    test('sans clôture, pas de bilan final', () async {
      await expectLater(
        margins.finalCampaignBilan(parcelId: tomato.backendId!),
        _refuses(),
      );
    });

    test('clôturer donne un bilan final juste', () async {
      final campaign = await campaignOf(tomato);
      final check = await parcels.campaignClosureDiagnostic(campaign);
      expect(check['peutCloturer'], isTrue);
      await parcels.closeCampaign(
        parcelleCultureId: campaign,
        comment: 'Fin de saison',
      );
      final bilan = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
      );
      expect(bilan.warnings.where(_saysChanged), isEmpty);
      expect(bilan.summary.revenue, _about(15000));
      expect(bilan.summary.directCosts, _about(5000));
      expect(bilan.summary.salesCharges, _about(900));
      expect(bilan.summary.grossMargin, _about(10000));
      expect(bilan.summary.marginAfterSalesCharges, _about(9100));
      expect(bilan.production.harvestedQuantity, _about(4000));
      expect(bilan.production.remainingQuantity, _about(1000));
      expect(bilan.summary.operationsCount, 4);
      expect(
        bilan.costs.map((line) => line.operation),
        contains('Récolte manuelle'),
      );
      // Même marge nette dans Marges, dans le détail et dans le bilan.
      final margin = await marginOf(tomato);
      expect(margin.revenue, _about(15000));
      expect(margin.isFinal, isTrue);
      final net = bilan.summary.completeMargin;
      final sameNet = net == null ? isNull : _about(net);
      expect(margin.completeMargin, sameNet);
      final details = await margins.marginDetails(parcelId: tomato.backendId!);
      expect(details.completeMargin, sameNet);
      expect((await marginOf(potato)).isFinal, isFalse);
      // Une campagne clôturée n'est plus « en cours ».
      final summary = await DashboardService().summary(farmId);
      expect(summary.parcels.active, summary.parcels.total - 1);
    });

    test('un changement après la clôture est signalé', () async {
      await sales.saveSale(
        lotId: lotId,
        saleDate: _day(0),
        quantity: 500,
        unit: 'kg',
        totalAmountMad: 2500,
      );
      final bilan = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
      );
      expect(bilan.summary.revenue, _about(17500));
      expect(bilan.warnings.where(_saysChanged), hasLength(1));
    });

    test('rouvrir puis clôturer à nouveau', () async {
      final campaign = await campaignOf(tomato);
      await parcels.reopenCampaign(parcelleCultureId: campaign);
      await expectLater(
        margins.finalCampaignBilan(parcelId: tomato.backendId!),
        _refuses(),
      );
      await parcels.closeCampaign(parcelleCultureId: campaign);
      await parcels.recalculateCampaignResults(campaign);
      final bilan = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
      );
      expect(bilan.warnings.where(_saysChanged), isEmpty);
      final row = (await parcels.findParcelleCultures(tomato.backendId!)).first;
      expect(row['statut_campagne'], 'CLOTUREE');
      final open = (await parcels.findParcelleCultures(
        potato.backendId!,
      )).first;
      expect(open['statut_campagne'], isNot('CLOTUREE'));
    });

    test('la campagne suivante repart de zéro', () async {
      final first = await campaignOf(tomato);
      final before = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
      );

      Future<void> start(FarmParcel parcel, int daysAgo) =>
          parcels.startCampaign(
            parcelId: parcel.backendId!,
            culture: 'Oignon',
            variety: 'Rouge d’Amposta',
            start: _ago(daysAgo),
            previousCrop: 'Tomate',
          );
      await expectLater(start(potato, 0), _refuses('Clôturez'));
      await expectLater(start(tomato, 400), _refuses('doit commencer après'));
      await start(tomato, 1);

      final all = await parcels.findCampaigns(tomato.backendId!);
      expect(all, hasLength(2));
      expect(all.first.culture, 'Oignon');
      expect(all.first.isClosed, isFalse);
      expect(all.last.id, first);
      expect(all.last.isClosed, isTrue);
      final row = (await parcels.findByExploitation(
        farmId,
      )).firstWhere((row) => row['id_parcelle'] == tomato.backendId);
      expect(row['nom_culture'], 'Oignon');
      expect(row['statut_campagne'], isNot('CLOTUREE'));
      expect(row['precedent_cultural'], 'Tomate');

      // Le premier travail de la nouvelle campagne ne touche pas l'ancienne.
      final created = await operate(
        tomato,
        category: 'Preparation du sol',
        name: 'Labour d’oignon',
        daysAgo: 0,
        costs: const OperationCosts(
          labor: [LaborCost(hours: 5, totalPaid: 300, people: 1)],
        ),
      );
      final next = all.first.id;
      final saved = await operations.findOne(idOf(created));
      expect(readInt(saved['id_parcelle_culture']), next);

      EconomicFinalBilan? after;
      after = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
        parcelleCultureId: first,
      );
      expect(after.warnings.where(_saysChanged), isEmpty);
      expect(after.summary.revenue, _about(before.summary.revenue));
      expect(after.summary.directCosts, _about(before.summary.directCosts));
      expect(after.summary.operationsCount, before.summary.operationsCount);
      expect(
        after.production.harvestedQuantity,
        _about(before.production.harvestedQuantity!),
      );

      // Une ancienne campagne ne se rouvre plus.
      await expectLater(
        parcels.reopenCampaign(parcelleCultureId: first),
        _refuses('déjà commencé'),
      );
      await expectLater(
        margins.finalCampaignBilan(
          parcelId: tomato.backendId!,
          parcelleCultureId: next,
        ),
        _refuses(),
      );

      // La deuxième campagne a son propre bilan.
      await parcels.closeCampaign(parcelleCultureId: next);
      final second = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
      );
      expect(second.summary.directCosts, _about(300));
      expect(second.summary.revenue, _about(0));
      expect(second.summary.operationsCount, 1);

      // Un travail daté de l'ancienne campagne lui revient.
      await operations.updateRealizedOperation(
        operationId: idOf(created),
        parcelId: tomato.backendId!,
        category: 'Preparation du sol',
        detailedType: 'Labour d’oignon',
        operationDate: _ago(20),
        durationHours: 4,
        multiDay: false,
        numberOfDays: null,
        affectedArea: 2,
        remarks: '',
        technicalDetails: const {'libelle': 'Labour d’oignon'},
      );
      final moved = await operations.findOne(idOf(created));
      expect(readInt(moved['id_parcelle_culture']), first);
      final touched = await margins.finalCampaignBilan(
        parcelId: tomato.backendId!,
        parcelleCultureId: first,
      );
      expect(
        touched.summary.directCosts,
        _about(before.summary.directCosts + 300),
      );
      expect(touched.warnings.where(_saysChanged), hasLength(1));
      await operations.deleteOperation(idOf(created));
    });

    test('supprimer une parcelle efface tout ce qu’elle porte', () async {
      final extra = await parcels.saveCompleteParcelle(
        exploitationId: farmId,
        parcel: _parcel(
          'À effacer',
          crop: 'Tomate',
          variety: 'Roma VF',
          shift: 0.05,
        ),
      );
      await operate(
        extra,
        category: 'Recolte',
        name: 'Récolte',
        daysAgo: 2,
        details: const {
          'quantite_recoltee': 500,
          'unite_recolte': 'kg',
          'mode_recolte': 'Manuelle',
        },
      );
      expect(
        (await harvests.findByExploitation(
          farmId,
        )).where((harvest) => harvest.parcelId == extra.backendId),
        hasLength(1),
      );
      await parcels.deleteParcelle(extra.backendId!);
      expect(
        (await parcels.findByExploitation(
          farmId,
        )).where((row) => row['id_parcelle'] == extra.backendId),
        isEmpty,
      );
      expect(
        (await operations.findRealizedHistoryByExploitation(
          farmId,
        )).where((row) => row['id_parcelle'] == extra.backendId),
        isEmpty,
      );
      expect(
        (await harvests.findByExploitation(
          farmId,
        )).where((harvest) => harvest.parcelId == extra.backendId),
        isEmpty,
      );
    });
  });

  group('Météo, assistant et capteurs', () {
    test('météo du jour et prévisions', () async {
      final now = await home.importWeather(farmId);
      expect(now, isNotNull);
      expect(await home.latestWeather(farmId), isNotNull);
      expect(await home.forecasts(farmId), hasLength(greaterThan(4)));
      await home.weatherAlerts(farmId);
    });

    test('question, suite, historique et suppression', () async {
      final first = await chatbot.ask(
        exploitantId: moroccan.id,
        exploitationId: farmId,
        question: 'Quelle parcelle rapporte le plus ?',
      );
      expect(first.answer, contains('Réponse d’essai'));
      await chatbot.ask(
        exploitantId: moroccan.id,
        exploitationId: farmId,
        question: 'Et la suivante ?',
        conversationId: first.conversationId,
      );
      final list = await chatbot.conversations(exploitantId: moroccan.id);
      expect(list.single.messageCount, 2);
      expect(
        await chatbot.conversationMessages(
          exploitantId: moroccan.id,
          conversationId: first.conversationId!,
        ),
        hasLength(2),
      );
      await chatbot.deleteConversation(first.conversationId!);
      expect(await chatbot.conversations(exploitantId: moroccan.id), isEmpty);
    });

    test('aucun capteur au départ', () async {
      expect(
        await sensors.findAll(exploitationId: farmId, userId: moroccan.id),
        isEmpty,
      );
    });
  });

  group('Compte français et protection', () {
    late AppUser french;

    test('inscription en France, avec ses propres repères', () async {
      ApiSession.accessToken = null;
      await auth.register(
        fullName: 'Camille Essai',
        email: 'france@essai.test',
        phone: '+33612345678',
        password: _password,
        country: Country.france,
      );
      french = await signIn('france@essai.test', _password);
      expect(french.country, Country.france);
      final farm = await farms.createExploitation(
        exploitantId: french.id,
        name: 'Ferme de Beauce',
        area: 90,
        longitude: 1.6,
        latitude: 48.2,
        parcelCount: 1,
      );
      final id = readInt(farm['id_exploitation'])!;
      final field = await parcels.saveCompleteParcelle(
        exploitationId: id,
        parcel: _parcel(
          'Les Longues Raies',
          crop: 'Pomme de terre',
          variety: 'Charlotte',
          area: 9,
        ),
      );
      final plan = await planning.generateTechnicalPlan(
        parcelId: field.backendId!,
        j0Date: _day(0),
        situationCulture: 'a_planifier',
        preview: true,
      );
      expect(plan['operations'], isNotEmpty);
    });

    test('un compte ne voit ni ne change rien chez un autre', () async {
      final fertilizer = StockCategory.fertilizer;
      final attempts = <String, Future<Object?> Function()>{
        'parcelles': () => parcels.findByExploitation(farmId),
        'opérations': () => operations.findByParcelle(tomato.backendId!),
        'une opération': () => operations.findOne(fertilizedId),
        'supprimer une opération': () async {
          await operations.deleteOperation(fertilizedId);
          return null;
        },
        'supprimer une parcelle': () async {
          await parcels.deleteParcelle(tomato.backendId!);
          return null;
        },
        'stock': () => stock.findByExploitation(farmId),
        'acheter': () async {
          await stock.createPurchase(
            exploitationId: farmId,
            category: fertilizer,
            name: 'Intrus',
            quantity: 1,
            unit: 'kg',
            totalPaid: 1,
            purchaseDate: _ago(1),
          );
          return null;
        },
        'ouvriers': () => workers.findByExploitation(farmId),
        'matériel': () => equipment.findByExploitation(farmId),
        'ventes': () => sales.findByExploitation(farmId),
        'supprimer une vente': () async {
          await sales.deleteSale(1);
          return null;
        },
        'marges': () => margins.marginDetails(parcelId: tomato.backendId!),
        'profil': () => auth.findProfile(moroccan.id),
        'conversations': () => chatbot.conversations(exploitantId: moroccan.id),
      };
      for (final MapEntry(key: what, value: attempt) in attempts.entries) {
        await expectLater(attempt(), throwsA(anything), reason: what);
      }
    });

    test('sans connexion, tout est fermé', () async {
      ApiSession.accessToken = null;
      await expectLater(parcels.findByExploitation(farmId), throwsA(anything));
      await expectLater(auth.findProfile(moroccan.id), throwsA(anything));
    });

    test('après tout cela, les données du premier sont intactes', () async {
      ApiSession.accessToken = tokenOfMorocco;
      expect(await parcels.findByExploitation(farmId), hasLength(3));
      expect((await marginOf(tomato, closed: true)).directCosts, _about(5000));
      expect(
        (await article(StockCategory.fertilizer)).stockQuantity,
        _about(850),
      );
    });

    test(
      'supprimer un compte n’en laisse rien, sans toucher l’autre',
      () async {
        await signIn('france@essai.test', _password);
        await auth.deleteProfile(french.id);
        ApiSession.accessToken = null;
        await expectLater(signIn('france@essai.test', _password), _refuses());

        ApiSession.accessToken = tokenOfMorocco;
        expect(await parcels.findByExploitation(farmId), hasLength(3));
        // Le lanceur vérifie ensuite que la base est redevenue vide.
        await auth.deleteProfile(moroccan.id);
        ApiSession.accessToken = null;
        await expectLater(signIn('maroc@essai.test', _password), _refuses());
      },
    );
  });
}
