import 'api_client.dart';
import 'economic_analysis_api.dart';
import 'economic_margin_api.dart';
import 'equipement_api.dart';
import 'intrants_stock_api.dart';
import 'main_oeuvre_api.dart';
import 'operation_api.dart';
import 'planning_api.dart';
import 'recolte_api.dart';
import 'vente_api.dart';

typedef _Reading = Future<Object?> Function();

/// Lit d'avance ce que les pages du menu afficheront : au premier clic, elles
/// s'ouvrent déjà remplies.
///
/// Les réponses restent en mémoire (`ApiCache`). Une lecture manquée n'est pas
/// signalée : la page la refera et affichera elle-même son erreur.
Future<void> preloadMenuPages({
  required int exploitationId,
  required List<int> parcelIds,
}) {
  final margins = EconomicMarginApi();
  final sales = VenteApi();
  final equipment = EquipementApi();
  final operations = OperationApi();
  final planning = PlanningApi();
  return _readAll([
    for (final id in parcelIds)
      () => planning.findActiveGeneratedPlanByParcel(id),
    () => margins.marginsByParcel(
      exploitationId: exploitationId,
      parcelId: parcelIds.length == 1 ? parcelIds.single : null,
      year: DateTime.now().year,
    ),
    () => IntrantsStockApi().findByExploitation(exploitationId),
    () => operations.findRealizedHistoryByExploitation(exploitationId),
    () => operations.findRealizedByExploitation(exploitationId),
    if (parcelIds.isNotEmpty)
      () => operations.findByParcelle(parcelIds.first, origine: 'realisation'),
    () => sales.findByExploitation(exploitationId),
    () => MainOeuvreApi().findByExploitation(exploitationId),
    equipment.findReferences,
    () => equipment.findByExploitation(exploitationId),
    () => RecolteApi().findByExploitation(exploitationId),
    () => EconomicAnalysisApi().workforceSalaryDistribution(exploitationId),
  ]);
}

/// Lit d'avance le détail des marges affichées.
Future<void> preloadMarginDetails(List<int> parcelIds, int year) {
  final margins = EconomicMarginApi();
  return _readAll([
    for (final id in parcelIds.take(8)) ...[
      () => margins.marginDetails(parcelId: id, year: year),
      () => margins.parcelHistory(parcelId: id),
    ],
  ]);
}

/// Deux lectures à la fois, pour laisser la priorité à la page ouverte.
Future<void> _readAll(List<_Reading> readings) async {
  final session = ApiSession.accessToken;
  if (session == null) return;
  final next = readings.iterator;
  Future<void> readNext() async {
    while (session == ApiSession.accessToken && next.moveNext()) {
      try {
        await next.current();
      } catch (_) {}
    }
  }

  await Future.wait([readNext(), readNext()]);
}
