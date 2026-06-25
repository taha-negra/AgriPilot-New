import 'package:flutter/material.dart';

/// Gère l'index actif de la navigation principale à 5 onglets.
///
/// Fourni via [ChangeNotifierProvider] au-dessus de [MaterialApp]
/// pour que n'importe quel écran puisse changer d'onglet.
class MainNavigationState extends ChangeNotifier {
  static const int _maxHistoryLength = 24;

  int _currentIndex = 0;
  final List<int> _history = [];

  int get currentIndex => _currentIndex;

  bool get canGoBack => _history.isNotEmpty;

  void setIndex(int index, {bool remember = true}) {
    if (_currentIndex == index) {
      if (!remember && _history.isNotEmpty) {
        _history.clear();
        notifyListeners();
      }
      return;
    }

    if (remember) {
      _history.add(_currentIndex);
      if (_history.length > _maxHistoryLength) {
        _history.removeAt(0);
      }
    } else {
      _history.clear();
    }

    _currentIndex = index;
    notifyListeners();
  }

  bool goBack() {
    if (_history.isEmpty) return false;

    _currentIndex = _history.removeLast();
    notifyListeners();
    return true;
  }

  void clearHistory() {
    if (_history.isEmpty) return;
    _history.clear();
    notifyListeners();
  }
}
