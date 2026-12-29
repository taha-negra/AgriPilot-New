import 'package:agrisense_mobile_clean/utils/sky_label.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('le ciel se dit avec les mots de tous les jours', () {
    expect(skyLabel(0), 'Ensoleillé');
    expect(skyLabel(2, isDay: true), 'Peu nuageux');
    expect(skyLabel(2, isDay: false), 'Nuit peu nuageuse');
    expect(skyLabel(61), 'Pluie');
    expect(skyLabel(null), 'Ciel non renseigné');
  });

  test('sans la réponse de la météo, l’heure dit s’il fait jour', () {
    expect(isDaylight(DateTime(2026, 6, 1, 12), null), isTrue);
    expect(isDaylight(DateTime(2026, 6, 1, 23), null), isFalse);
    expect(isDaylight(DateTime(2026, 6, 1, 23), true), isTrue);
  });
}
