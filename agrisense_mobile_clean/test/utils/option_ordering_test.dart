import 'package:agrisense_mobile_clean/utils/option_ordering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('withOtherChoicesLast place Autre en fin de liste', () {
    final ordered = withOtherChoicesLast([
      'Autre',
      'Fertilisation',
      'Irrigation',
      'Autre matériel',
    ], labelOf: (item) => item);

    expect(ordered, ['Fertilisation', 'Irrigation', 'Autre', 'Autre matériel']);
  });

  test(
    'mapEntriesWithOtherChoicesLast conserve les cles et place autre en bas',
    () {
      final ordered = mapEntriesWithOtherChoicesLast({
        'autre': 'Autre',
        'kg': 'kg',
        'sac': 'sac',
      });

      expect(ordered.map((entry) => entry.key), ['kg', 'sac', 'autre']);
    },
  );
}
