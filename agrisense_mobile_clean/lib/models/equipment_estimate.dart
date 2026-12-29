import 'dart:math' as math;

import '../services/equipement_api.dart';

/// Valeurs proposées pour un matériel, et son coût horaire.
///
/// Une machine d'occasion a déjà servi : il lui reste moins d'années et ses
/// réparations coûtent plus cher que celles d'une machine neuve.
class EquipmentEstimate {
  const EquipmentEstimate({
    required this.reference,
    required this.isUsed,
    required this.state,
    required this.price,
    required this.purchaseYear,
    required this.currentYear,
    this.builtYear,
    this.hoursBeforePurchase = 0,
    this.repairIncreasePct = 0,
    this.reconditioning = 0,
  });

  final MaterialReference? reference;
  final bool isUsed;

  /// « tres_bon », « bon », « moyen » ou « a_reparer ».
  final String state;
  final double price;
  final int purchaseYear;
  final int currentYear;
  final int? builtYear;
  final double hoursBeforePurchase;

  /// Supplément retenu pour les réparations d'une machine d'occasion.
  final double repairIncreasePct;
  final double reconditioning;

  double get _usualLife => math.max(1, reference?.defaultLifeYears ?? 10);
  double get _usualHours => math.max(1, reference?.suggestedAnnualHours ?? 150);

  /// Années d'usage à prévoir dans l'exploitation.
  double get suggestedLife {
    if (!isUsed) return _usualLife;
    final years = math.max(0, purchaseYear - (builtYear ?? purchaseYear));
    final spent = math.max(years, hoursBeforePurchase / _usualHours);
    return (_usualLife - spent).clamp(1, _usualLife).toDouble();
  }

  double get suggestedRepairIncreasePct {
    if (!isUsed) return 0;
    final age = math.max(0, currentYear - (builtYear ?? purchaseYear));
    final byAge = math.min(1.0, age / _usualLife);
    final byHours = math.min(
      1.0,
      hoursBeforePurchase / (_usualLife * _usualHours),
    );
    final forState = switch (state) {
      'tres_bon' => -5,
      'moyen' => 10,
      'a_reparer' => 25,
      _ => 0,
    };
    final wear = [byAge, byHours, 0.2].reduce(math.max);
    return (15 + wear * 60 + forState).clamp(10, 100).toDouble();
  }

  /// Entretien annuel proposé, si le catalogue donne un taux de réparation.
  double? get suggestedMaintenance {
    final rate = reference?.repairRatePct;
    if (rate == null || price <= 0) return null;
    final usual = price * rate / 100;
    if (!isUsed) return usual;
    // La remise en état se paie l'année de l'achat ou la suivante.
    final isRecent = currentYear - purchaseYear <= 1;
    return usual * (1 + repairIncreasePct / 100) +
        (isRecent ? reconditioning : 0);
  }

  /// Perte de valeur par heure. Une machine amortie ne coûte plus rien ici.
  double depreciationPerHour({
    required double life,
    required double hours,
    required double resaleRate,
  }) => life <= 0 || hours <= 0 || currentYear - purchaseYear > life
      ? 0
      : price * (1 - resaleRate) / life / hours;
}
