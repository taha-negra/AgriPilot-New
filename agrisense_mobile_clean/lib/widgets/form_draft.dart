import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/form_draft_storage.dart';
import 'agri_notice.dart';

/// Garde une saisie en cours : si la fenêtre se ferme, elle revient à la
/// prochaine ouverture.
mixin FormDraft<T extends StatefulWidget> on State<T> {
  static const _storage = FormDraftStorage();

  /// Nom du brouillon. `null` quand on corrige une fiche existante.
  String? get draftKey;
  Map<String, TextEditingController> get draftFields;

  /// Réponses qui ne sont pas du texte tapé, prêtes pour du JSON.
  Map<String, Object?> get draftChoices;
  void restoreChoices(Map<String, dynamic> choices);

  late final String _blank = _snapshot();
  Timer? _timer;
  bool _isRestored = false;
  bool _isClosed = false;

  String _snapshot() => jsonEncode({
    for (final entry in draftFields.entries) entry.key: entry.value.text,
    ...draftChoices,
  });

  /// À appeler à la fin de `initState`, une fois les réponses de départ posées.
  Future<void> startDraft() async {
    final key = draftKey;
    if (key == null) return;
    final blank = _blank;
    final draft = await _storage.read(key);
    if (!mounted) return;
    // Une saisie déjà commencée ne doit pas être remplacée.
    if (draft != null && _snapshot() == blank) {
      _fill({...jsonDecode(blank) as Map<String, dynamic>, ...draft});
      _isRestored = _snapshot() != blank;
    }
    for (final field in draftFields.values) {
      field.addListener(saveDraftSoon);
    }
  }

  void _fill(Map<String, dynamic> values) => setState(() {
    for (final entry in draftFields.entries) {
      entry.value.text = '${values[entry.key] ?? ''}';
    }
    restoreChoices(values);
  });

  /// Change une réponse et met le brouillon à jour.
  void answer(VoidCallback change) {
    setState(change);
    saveDraftSoon();
  }

  void saveDraftSoon() {
    if (draftKey == null || _isClosed) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 350), _saveDraft);
  }

  void _saveDraft() {
    final now = _snapshot();
    unawaited(
      now == _blank
          ? _storage.clear(draftKey!)
          : _storage.save(draftKey!, jsonDecode(now) as Map<String, dynamic>),
    );
  }

  /// La fiche est enregistrée : le brouillon ne sert plus.
  Future<void> closeDraft() async {
    _isClosed = true;
    _timer?.cancel();
    if (draftKey case final key?) await _storage.clear(key);
  }

  /// Prévient que la saisie précédente est revenue, et permet de l'effacer.
  Widget? buildDraftNotice() => !_isRestored
      ? null
      : AgriNotice(
          'Votre saisie précédente a été gardée.',
          action: TextButton(
            onPressed: () {
              _isRestored = false;
              _fill(jsonDecode(_blank) as Map<String, dynamic>);
            },
            child: const Text('Recommencer à zéro'),
          ),
        );

  @override
  void dispose() {
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
      _saveDraft();
    }
    super.dispose();
  }
}
