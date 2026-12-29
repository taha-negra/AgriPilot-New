import 'package:flutter/widgets.dart';

/// Prévient la page ou la fenêtre qu'une réponse vient de changer. Elle peut
/// alors demander confirmation avant de se fermer.
class EditScope extends InheritedWidget {
  const EditScope({super.key, required this.onEdited, required super.child});

  final VoidCallback onEdited;

  /// À appeler par chaque champ quand la personne change sa réponse.
  static void mark(BuildContext context) =>
      context.getInheritedWidgetOfExactType<EditScope>()?.onEdited();

  @override
  bool updateShouldNotify(EditScope oldWidget) => false;
}
