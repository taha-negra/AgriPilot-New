import 'package:agrisense_mobile_clean/screens/margins_screen.dart';
import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:flutter_test/flutter_test.dart';

EconomicParcelMargin _margin({
  required double sales,
  required double costs,
  required double salesCharges,
  required double? fixedCosts,
}) {
  return EconomicParcelMargin.fromJson({
    'recettes': sales,
    'coutsDirects': costs,
    'chargesVente': salesCharges,
    'coutsFixesImputes': fixedCosts,
    'margeBrute': sales - costs,
    'margeComplete': fixedCosts == null
        ? null
        : sales - costs - salesCharges - fixedCosts,
  });
}

void main() {
  test('les charges affichées expliquent toujours la marge affichée', () {
    final net = _margin(
      sales: 246700,
      costs: 100000,
      salesCharges: 9800,
      fixedCosts: 13464,
    );
    expect(net.deductedCharges, 123264);
    expect(net.revenue - net.deductedCharges, net.completeMargin);

    final gross = _margin(
      sales: 1000,
      costs: 400,
      salesCharges: 50,
      fixedCosts: null,
    );
    expect(gross.revenue - gross.deductedCharges, gross.grossMargin);
  });

  test('la marge de la ferme est la somme des marges des parcelles', () {
    final parcels = [
      _margin(sales: 1000, costs: 400, salesCharges: 50, fixedCosts: 100),
      _margin(sales: 500, costs: 300, salesCharges: 20, fixedCosts: 30),
    ];
    final farm = combineParcelMargins(parcels)!;
    expect(farm.chargesVente, 70);
    expect(farm.completeMargin, 450 + 150);
    expect(farm.revenue - farm.deductedCharges, farm.completeMargin);
  });
}
