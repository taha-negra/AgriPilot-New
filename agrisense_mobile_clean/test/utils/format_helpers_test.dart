import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_mobile_clean/utils/format_helpers.dart';

void main() {
  group('formatNumber', () {
    test('insere des espaces tous les 3 chiffres', () {
      expect(formatNumber(1234.5, decimals: 1), '1 234,5');
      expect(formatNumber(1234567.89, decimals: 2), '1 234 567,89');
    });
    test('retourne -- pour null', () {
      expect(formatNumber(null), '--');
    });
    test('respecte le nombre de decimales', () {
      expect(formatNumber(10, decimals: 0), '10');
      expect(formatNumber(10, decimals: 3), '10,000');
    });
  });

  group('formatCurrencyMad', () {
    test('ajoute le suffixe MAD', () {
      expect(formatCurrencyMad(1234.5), '1 234,50 MAD');
      expect(formatCurrencyMad(0), '0,00 MAD');
    });
    test('retourne -- pour null', () {
      expect(formatCurrencyMad(null), '--');
    });
  });

  group('formatCostPerHour', () {
    test('ajoute MAD/h', () {
      expect(formatCostPerHour(76.625), '76,63 MAD/h');
    });
  });

  group('formatHectares', () {
    test('ajoute ha', () {
      expect(formatHectares(2.12), '2,12 ha');
      expect(formatHectares(null), '--');
    });
  });

  group('formatDateFr', () {
    test('convertit YYYY-MM-DD en JJ/MM/AAAA', () {
      expect(formatDateFr('2026-05-17'), '17/05/2026');
    });
    test('gere les ISO complets', () {
      expect(formatDateFr('2026-05-17T15:42:00.000Z'), '17/05/2026');
    });
    test('retourne -- pour null/vide', () {
      expect(formatDateFr(null), '--');
      expect(formatDateFr(''), '--');
    });
    test('retourne la chaine d\'origine si format inattendu', () {
      expect(formatDateFr('hier'), 'hier');
    });
  });

  group('formatDateTimeFr', () {
    test('formate un DateTime en JJ/MM/AAAA', () {
      expect(formatDateTimeFr(DateTime(2026, 5, 17)), '17/05/2026');
      expect(formatDateTimeFr(DateTime(2026, 12, 1)), '01/12/2026');
    });
    test('retourne -- pour null', () {
      expect(formatDateTimeFr(null), '--');
    });
  });
}
