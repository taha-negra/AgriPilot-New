import '../utils/french_text.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.exploitationName,
    required this.activeCampaign,
    required this.kpis,
    required this.operations,
    required this.economy,
    required this.parcels,
    required this.stocks,
    required this.sales,
    required this.alerts,
    required this.weather,
    required this.equipment,
    required this.workforce,
  });

  final String exploitationName;
  final String? activeCampaign;
  final DashboardKpis kpis;
  final List<DashboardOperation> operations;
  final DashboardEconomy economy;
  final DashboardParcels parcels;
  final DashboardStocks stocks;
  final DashboardSales sales;
  final List<DashboardAlert> alerts;
  final DashboardWeather? weather;
  final DashboardEquipment equipment;
  final DashboardWorkforce workforce;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    final exploitation = _map(json['exploitation']);
    final operations = _map(json['operations']);
    final economy = _map(json['economique']);
    final parcels = _map(json['parcelles']);
    final stocks = _map(json['stocks']);
    final sales = _map(json['ventes']);

    return DashboardSummary(
      exploitationName: _text(
        exploitation['nom_exploitation'] ?? exploitation['nom'],
        'Exploitation',
      ),
      activeCampaign: _optionalText(exploitation['campagne_active']),
      kpis: DashboardKpis.fromJson(_map(json['kpis'])),
      operations: _list(
        operations['prevues'],
      ).map(DashboardOperation.fromJson).toList(),
      economy: DashboardEconomy.fromJson(economy),
      parcels: DashboardParcels.fromJson(parcels),
      stocks: DashboardStocks.fromJson(stocks),
      sales: DashboardSales.fromJson(sales),
      alerts: _list(json['alertes']).map(DashboardAlert.fromJson).toList(),
      weather: DashboardWeather.fromNullable(_map(json['meteo'])['latest']),
      equipment: DashboardEquipment.fromJson(_map(json['equipements'])),
      workforce: DashboardWorkforce.fromJson(_map(json['main_oeuvre'])),
    );
  }
}

class DashboardKpis {
  const DashboardKpis({
    required this.parcelsTotal,
    required this.activeParcels,
    required this.activeCultures,
    required this.operationsToday,
    required this.overdueOperations,
    required this.operationsThisWeek,
    required this.realizedOperationsThisMonth,
    required this.monthCosts,
    required this.monthRevenue,
    required this.provisionalMargin,
    required this.activeAlerts,
  });

  final int parcelsTotal;
  final int activeParcels;
  final int activeCultures;
  final int operationsToday;
  final int overdueOperations;
  final int operationsThisWeek;
  final int realizedOperationsThisMonth;
  final double monthCosts;
  final double monthRevenue;
  final double provisionalMargin;
  final int activeAlerts;

  factory DashboardKpis.fromJson(Map<String, dynamic> json) {
    return DashboardKpis(
      parcelsTotal: _int(json['parcelles_total']),
      activeParcels: _int(json['parcelles_actives']),
      activeCultures: _int(json['cultures_en_cours']),
      operationsToday: _int(json['operations_prevues_aujourdhui']),
      overdueOperations: _int(json['operations_en_retard']),
      operationsThisWeek: _int(json['operations_prevues_semaine']),
      realizedOperationsThisMonth: _int(json['operations_realisees_mois']),
      monthCosts: _double(json['couts_mois']),
      monthRevenue: _double(json['recettes_mois']),
      provisionalMargin: _double(json['marge_provisoire']),
      activeAlerts: _int(json['alertes_actives']),
    );
  }
}

class DashboardOperation {
  const DashboardOperation({
    required this.id,
    required this.name,
    required this.parcel,
    required this.culture,
    required this.category,
    required this.status,
    required this.plannedDate,
    this.instruction,
  });

  final int id;
  final String name;
  final String parcel;
  final String culture;
  final String category;
  final String status;
  final DateTime? plannedDate;
  final String? instruction;

  factory DashboardOperation.fromJson(Map<String, dynamic> json) {
    return DashboardOperation(
      id: _int(json['id_operation_planifiee']),
      name: withAccents(_text(json['nom_operation'], 'Opération planifiée')),
      parcel: _text(json['nom_parcelle'], 'Parcelle'),
      culture: _text(json['culture'], 'Culture'),
      category: _text(json['categorie_operation'], 'Opération'),
      status: _text(json['statut_dashboard'], 'A_VENIR'),
      plannedDate: _date(json['date_prevue']),
      instruction: _optionalText(json['instruction_courte']),
    );
  }
}

class DashboardEconomy {
  const DashboardEconomy({
    required this.monthCosts,
    required this.monthRevenue,
    required this.grossMargin,
    required this.status,
    this.bestParcel,
    this.mostExpensiveParcel,
    this.bestCulture,
  });

  final double monthCosts;
  final double monthRevenue;
  final double grossMargin;
  final String status;
  final DashboardEconomyHighlight? bestParcel;
  final DashboardEconomyHighlight? mostExpensiveParcel;
  final DashboardEconomyHighlight? bestCulture;

  factory DashboardEconomy.fromJson(Map<String, dynamic> json) {
    return DashboardEconomy(
      monthCosts: _double(json['couts_mois']),
      monthRevenue: _double(json['recettes_mois']),
      grossMargin: _double(json['marge_brute_provisoire']),
      status: _text(json['statut'], 'PROVISOIRE'),
      bestParcel: DashboardEconomyHighlight.fromNullable(
        json['parcelle_plus_rentable'],
      ),
      mostExpensiveParcel: DashboardEconomyHighlight.fromNullable(
        json['parcelle_plus_couteuse'],
      ),
      bestCulture: DashboardEconomyHighlight.fromNullable(
        json['culture_plus_rentable'],
      ),
    );
  }
}

class DashboardEconomyHighlight {
  const DashboardEconomyHighlight({
    required this.label,
    required this.margin,
    required this.costs,
  });

  final String label;
  final double margin;
  final double costs;

  static DashboardEconomyHighlight? fromNullable(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    return DashboardEconomyHighlight(
      label: _text(
        value['nom_parcelle'] ??
            value['nom_culture'] ??
            value['culture_actuelle'],
        'Non disponible',
      ),
      margin: _double(value['marge_mois']),
      costs: _double(value['couts_mois']),
    );
  }
}

class DashboardParcels {
  const DashboardParcels({
    required this.total,
    required this.active,
    required this.items,
  });

  final int total;
  final int active;
  final List<DashboardParcel> items;

  factory DashboardParcels.fromJson(Map<String, dynamic> json) {
    return DashboardParcels(
      total: _int(json['total']),
      active: _int(json['actives']),
      items: _list(json['items']).map(DashboardParcel.fromJson).toList(),
    );
  }
}

class DashboardParcel {
  const DashboardParcel({
    required this.id,
    required this.name,
    required this.culture,
    required this.status,
    required this.areaHa,
    this.lastOperation,
    this.lastOperationDate,
    this.nextOperation,
    this.nextOperationDate,
  });

  final int id;
  final String name;
  final String culture;
  final String status;
  final double areaHa;
  final String? lastOperation;
  final DateTime? lastOperationDate;
  final String? nextOperation;
  final DateTime? nextOperationDate;

  factory DashboardParcel.fromJson(Map<String, dynamic> json) {
    return DashboardParcel(
      id: _int(json['id_parcelle']),
      name: _text(json['nom_parcelle'], 'Parcelle'),
      culture: _text(json['culture_actuelle'], 'Culture non définie'),
      status: _text(json['statut'], 'Statut non disponible'),
      areaHa: _double(json['superficie_parcelle']),
      lastOperation: _optionalText(json['derniere_operation']),
      lastOperationDate: _date(json['derniere_operation_date']),
      nextOperation: _optionalText(json['prochaine_operation']),
      nextOperationDate: _date(json['prochaine_operation_date']),
    );
  }
}

class DashboardStocks {
  const DashboardStocks({
    required this.articles,
    required this.lowStock,
    required this.outOfStock,
    required this.fuelAvailable,
    required this.criticalItems,
  });

  final int articles;
  final int lowStock;
  final int outOfStock;
  final double fuelAvailable;
  final List<DashboardStockItem> criticalItems;

  factory DashboardStocks.fromJson(Map<String, dynamic> json) {
    return DashboardStocks(
      articles: _int(json['articles']),
      lowStock: _int(json['stock_faible']),
      outOfStock: _int(json['rupture']),
      fuelAvailable: _double(json['carburant_disponible']),
      criticalItems: _list(
        json['intrants_critiques'],
      ).map(DashboardStockItem.fromJson).toList(),
    );
  }
}

class DashboardStockItem {
  const DashboardStockItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.status,
  });

  final String name;
  final double quantity;
  final String unit;
  final String status;

  factory DashboardStockItem.fromJson(Map<String, dynamic> json) {
    return DashboardStockItem(
      name: _text(json['nom_article'], 'Article stock'),
      quantity: _double(json['quantite_stock']),
      unit: _text(json['unite'], ''),
      status: _text(json['statut_stock'], 'OK'),
    );
  }
}

class DashboardSales {
  const DashboardSales({required this.recent, required this.monthTotal});

  final List<DashboardSale> recent;
  final double monthTotal;

  DashboardSale? get lastSale => recent.isEmpty ? null : recent.first;

  factory DashboardSales.fromJson(Map<String, dynamic> json) {
    return DashboardSales(
      recent: _list(json['recentes']).map(DashboardSale.fromJson).toList(),
      monthTotal: _double(json['total_mois']),
    );
  }
}

class DashboardSale {
  const DashboardSale({
    required this.product,
    required this.parcel,
    required this.quantity,
    required this.unit,
    required this.amount,
    this.client,
    this.saleDate,
  });

  final String product;
  final String parcel;
  final double quantity;
  final String unit;
  final double amount;
  final String? client;
  final DateTime? saleDate;

  factory DashboardSale.fromJson(Map<String, dynamic> json) {
    return DashboardSale(
      product: _text(json['produit'], 'Produit'),
      parcel: _text(json['parcelle'], 'Parcelle'),
      quantity: _double(json['quantite_vendue']),
      unit: _text(json['unite_quantite'], ''),
      amount: _double(json['montant_total']),
      client: _optionalText(json['client']),
      saleDate: _date(json['date_vente']),
    );
  }
}

class DashboardAlert {
  const DashboardAlert({
    required this.type,
    required this.message,
    required this.module,
    required this.severity,
  });

  final String type;
  final String message;
  final String module;
  final String severity;

  factory DashboardAlert.fromJson(Map<String, dynamic> json) {
    return DashboardAlert(
      type: _text(json['type'], 'ALERTE'),
      message: _text(json['message'], 'Alerte'),
      module: _text(json['module'], 'dashboard'),
      severity: _text(json['severity'], 'info'),
    );
  }
}

class DashboardWeather {
  const DashboardWeather({
    this.temperature,
    this.humidity,
    this.rain,
    this.wind,
    this.measuredAt,
  });

  final double? temperature;
  final double? humidity;
  final double? rain;
  final double? wind;
  final DateTime? measuredAt;

  static DashboardWeather? fromNullable(dynamic value) {
    if (value is! Map<String, dynamic>) return null;
    return DashboardWeather(
      temperature: _nullableDouble(value['temperature']),
      humidity: _nullableDouble(value['humidite']),
      rain: _nullableDouble(value['pluie'] ?? value['precipitation']),
      wind: _nullableDouble(value['vitesse_vent']),
      measuredAt: _date(value['date_mesure']),
    );
  }
}

class DashboardEquipment {
  const DashboardEquipment({
    required this.total,
    required this.active,
    required this.down,
  });

  final int total;
  final int active;
  final int down;

  factory DashboardEquipment.fromJson(Map<String, dynamic> json) {
    return DashboardEquipment(
      total: _int(json['total']),
      active: _int(json['actifs']),
      down: _int(json['en_panne']),
    );
  }
}

class DashboardWorkforce {
  const DashboardWorkforce({
    required this.total,
    required this.active,
    required this.permanent,
  });

  final int total;
  final int active;
  final int permanent;

  factory DashboardWorkforce.fromJson(Map<String, dynamic> json) {
    return DashboardWorkforce(
      total: _int(json['total']),
      active: _int(json['actifs']),
      permanent: _int(json['permanents']),
    );
  }
}

Map<String, dynamic> _map(dynamic value) {
  return value is Map<String, dynamic> ? value : <String, dynamic>{};
}

List<Map<String, dynamic>> _list(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<Map<String, dynamic>>().toList();
}

int _int(dynamic value) => int.tryParse('${value ?? ''}') ?? 0;

double _double(dynamic value) => double.tryParse('${value ?? ''}') ?? 0;

double? _nullableDouble(dynamic value) => double.tryParse('${value ?? ''}');

String _text(dynamic value, String fallback) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return fallback;
  return text;
}

String? _optionalText(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.isEmpty || text == 'null') return null;
  return text;
}

DateTime? _date(dynamic value) {
  final text = '${value ?? ''}'.trim();
  if (text.length >= 10) return DateTime.tryParse(text.substring(0, 10));
  return DateTime.tryParse(text);
}
