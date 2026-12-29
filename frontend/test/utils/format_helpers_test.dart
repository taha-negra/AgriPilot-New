import 'package:flutter_test/flutter_test.dart';
import 'package:agrisense_mobile_clean/utils/format_helpers.dart';
import 'package:agrisense_mobile_clean/utils/french_text.dart';

void main() {
  group('formatNumber', () {
    test('insere des espaces tous les 3 chiffres', () {
      expect(formatNumber(1234.5, decimals: 1), '1 234,5');
      expect(formatNumber(1234567.89, decimals: 2), '1 234 567,89');
    });
    test('retourne -- pour null', () {
      expect(formatNumber(null), '--');
    });
    test('respecte le nombre de decimales', () {
      expect(formatNumber(10, decimals: 0), '10');
      expect(formatNumber(10, decimals: 3), '10,000');
    });
  });

  group('formatMoney', () {
    test('ajoute le suffixe MAD', () {
      expect(formatMoney(1234.5), '1 234,50 MAD');
      expect(formatMoney(0), '0 MAD');
      expect(formatMoney(1234), '1 234 MAD');
    });
    test('retourne -- pour null', () {
      expect(formatMoney(null), '--');
    });
  });

  group('formatCostPerHour', () {
    test('ajoute MAD/h', () {
      expect(formatCostPerHour(76.625), '76,63 MAD/h');
    });
  });

  group('formatHectares', () {
    test('ajoute ha', () {
      expect(formatHectares(2.12), '2,12 ha');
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

  group('formatQuantity', () {
    test('garde deux décimales au plus, avec une virgule', () {
      expect(formatQuantity(189.6), '189,6');
      expect(formatQuantity(22.125), '22,13');
      expect(formatQuantity(100), '100');
      expect(formatQuantity(1250), '1 250');
      expect(formatQuantity(0), '0');
      expect(formatQuantity(null), '--');
    });
  });

  group('countLabel', () {
    test('accorde le nom avec le nombre', () {
      expect(countLabel(0, 'article'), '0 article');
      expect(countLabel(1, 'article'), '1 article');
      expect(countLabel(4, 'article'), '4 articles');
      expect(
        countLabel(2, 'valeur ajoutée', 'valeurs ajoutées'),
        '2 valeurs ajoutées',
      );
    });
  });

  group('withAccents', () {
    test('rend ses accents à un texte enregistré sans', () {
      expect(
        withAccents('Ouvrier recolte manuelle specialisee'),
        'Ouvrier récolte manuelle spécialisée',
      );
      expect(withAccents('Engrais azotes (N)'), 'Engrais azotés (N)');
      expect(withAccents('Requete refusee par X'), 'Requête refusée par X');
      expect(withAccents('Équipement récolté'), 'Équipement récolté');
    });

    test('remplace l’apostrophe droite, pas les minutes ni les guillemets', () {
      expect(withAccents("Irrigation d'appoint"), 'Irrigation d’appoint');
      expect(
        withAccents("Aucune vente n'est faite"),
        'Aucune vente n’est faite',
      );
      expect(withAccents("10' de pause"), "10' de pause");
    });
  });

  test(
    'withFrenchNumbers met la virgule et l’espace avant les deux-points',
    () {
      expect(
        withFrenchNumbers('Température minimale prévue: 2.7 °C.'),
        'Température minimale prévue\u00A0: 2,7 °C.',
      );
      expect(withFrenchNumbers('Vent : 30 km/h.'), 'Vent : 30 km/h.');
    },
  );

  test('formatNumber garde le signe moins collé au nombre', () {
    expect(formatNumber(-900, decimals: 0), '−900');
    expect(formatNumber(-1234.5), '−1 234,5');
    expect(formatNumber(-123456, decimals: 0), '−123 456');
    expect(formatNumber(-0.4, decimals: 0), '0');
  });
}
