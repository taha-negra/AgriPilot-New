import 'package:agrisense_mobile_clean/services/intrants_stock_api.dart';
import 'package:flutter_test/flutter_test.dart';

IntrantStockMovement _movement(Map<String, dynamic> values) =>
    IntrantStockMovement.fromJson({
      'id_mouvement': 1,
      'date_mouvement': '2026-12-08',
      'quantite': 181.8,
      'prix_unitaire': 5.45,
      ...values,
    });

void main() {
  test('une utilisation dit pour quel travail et sur quelle parcelle', () {
    final movement = _movement({
      'type_mouvement': 'sortie_operation',
      'nom_operation': 'Fertilisation de couverture',
      'nom_parcelle': 'Parcelle du Puits',
      'note': 'Utilisation automatique dans une operation agricole',
    });
    expect(movement.typeLabel, 'Utilisation');
    expect(movement.isPositive, isFalse);
    expect(movement.origin, 'Fertilisation de couverture, Parcelle du Puits');
  });

  test('les notes du serveur ne s’affichent pas, celles des gens oui', () {
    expect(
      _movement({
        'type_mouvement': 'sortie_operation',
        'source_module': 'operations',
        'note': 'Utilisation automatique dans une operation agricole',
      }).origin,
      isNull,
    );
    expect(
      _movement({'type_mouvement': 'perte', 'note': 'Sac déchiré'}).origin,
      'Sac déchiré',
    );
    expect(
      _movement({
        'type_mouvement': 'entree',
        'fournisseur': 'Comptoir agricole régional',
        'lot': 'A12',
      }).origin,
      'Comptoir agricole régional, lot A12',
    );
  });

  test('une opération supprimée rend ce qu’elle avait pris', () {
    final movement = _movement({
      'type_mouvement': 'annulation_sortie_operation',
    });
    expect(movement.typeLabel, 'Retour en stock');
    expect(movement.isPositive, isTrue);
  });
}
