import 'package:agrisense_mobile_clean/services/bilan_pdf.dart';
import 'package:agrisense_mobile_clean/services/economic_margin_api.dart';
import 'package:flutter_test/flutter_test.dart';

EconomicFinalBilan _bilan({
  int operations = 6,
  String name = 'Grand Chemin',
  bool empty = false,
}) => EconomicFinalBilan.fromJson({
  'nomParcelle': name,
  'culture': 'Tomate',
  'variete': 'Roma',
  'surface': empty ? null : 2,
  'dateFin': empty ? null : '2026-09-20',
  'dateCloture': '2026-09-25',
  if (!empty) ...{
    'synthese': {
      'recettesTotales': 100000,
      'coutsDirects': 40000,
      'chargesVente': 5000,
      'coutTotal': 60000,
      'margeBrute': 60000,
      'margeComplete': 40000,
      'nombreVentes': 1,
      'nombreOperations': operations,
    },
    'syntheseCharges': {'intrants': 25000, 'equipements': 15000},
    'production': {'unite': 'kg', 'quantiteRecoltee': 80000},
    'ventes': [
      {
        'date': '2026-09-12',
        'produit': 'Tomate',
        'quantite': 80000,
        'prixUnitaire': 1.25,
        'montantTotal': 100000,
      },
    ],
    'couts': [
      for (var i = 0; i < operations; i += 1)
        {'date': '2026-05-02', 'operation': 'Récolte n° $i', 'coutTotal': 900},
    ],
  },
});

int _pages(List<int> pdf) =>
    RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(pdf)).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un bilan court tient sur une page', () async {
    final pdf = await buildBilanPdf(
      _bilan(operations: 2),
      farmer: 'Compte Essai',
    );
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
    expect(_pages(pdf), 1);
  });

  test('un long bilan continue sur d’autres pages', () async {
    final pdf = await buildBilanPdf(_bilan(operations: 90));
    expect(_pages(pdf), greaterThan(2));
  });

  test('une campagne sans rien donne quand même un document', () async {
    expect(_pages(await buildBilanPdf(_bilan(empty: true))), 1);
  });

  test('une vente sans client laisse un tiret, pas le produit', () {
    EconomicMarginSaleDetail sale(String? client) =>
        EconomicMarginSaleDetail.fromJson({
          'date': '2026-08-10',
          'produit': 'Tomate',
          'quantite': 44000,
          'prixUnitaire': 2.1,
          'montantTotal': 92400,
          'client': client,
        });
    expect(saleCells(sale(null))[1], '–');
    expect(saleCells(sale('Marché de gros'))[1], 'Marché de gros');
  });

  test('le nom du fichier est accepté partout', () {
    expect(bilanFileName(_bilan()), 'Bilan Grand Chemin 2026.pdf');
    expect(
      bilanFileName(_bilan(name: 'Nord/Sud : "A?"')),
      'Bilan Nord Sud A 2026.pdf',
    );
  });
}
