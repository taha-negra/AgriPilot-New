import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Réponse complète du serveur, qu'on peut donner plusieurs fois.
class ApiAnswer {
  const ApiAnswer(this.status, this.headers, this.body);

  static Future<ApiAnswer> read(http.StreamedResponse response) async =>
      ApiAnswer(
        response.statusCode,
        response.headers,
        await response.stream.toBytes(),
      );

  final int status;
  final Map<String, String> headers;
  final Uint8List body;

  bool get isSuccess => status >= 200 && status < 300;

  http.StreamedResponse toResponse(http.BaseRequest request) =>
      http.StreamedResponse(
        http.ByteStream.fromBytes(body),
        status,
        contentLength: body.length,
        request: request,
        headers: headers,
      );
}

typedef ApiRead = Future<ApiAnswer> Function(String path);

/// Réponses déjà reçues, gardées en mémoire tant que la session dure.
///
/// Une page déjà ouverte s'affiche tout de suite avec sa dernière copie. Quand
/// cette copie a plus de [freshFor], elle est relue derrière, et [updates]
/// annonce l'adresse si le contenu a changé.
class ApiCache {
  ApiCache({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static final instance = ApiCache();

  static const freshFor = Duration(seconds: 30);
  static const _maxPages = 150;

  /// Lectures préparées en même temps, pour laisser passer la page ouverte.
  static const _parallelReads = 3;

  final DateTime Function() _now;

  /// De la moins à la plus récemment lue.
  final _pages = <String, _Page>{};
  final _running = <String, Future<ApiAnswer>>{};
  final _updates = StreamController<String>.broadcast();

  /// Change à chaque enregistrement : une lecture partie avant est périmée.
  int _version = 0;

  Stream<String> get updates => _updates.stream;

  /// Les capteurs donnent des mesures en direct, et cette lecture de la météo
  /// en fait venir une nouvelle : jamais de copie.
  static bool keeps(String path) =>
      !path.startsWith('/pdg-sensors/') &&
      !path.startsWith('/meteo/import/') &&
      !RegExp(r'^/sensor-api-sources/\d+/').hasMatch(path);

  /// Listes communes à toutes les exploitations : aucune saisie ne les change.
  static bool _isReference(String path) =>
      path.startsWith('/equipements/referentiel') ||
      path.startsWith('/stocks/fertilisants/references');

  Future<ApiAnswer> get(String path, ApiRead read) {
    final page = _pages.remove(path);
    if (page == null || !page.isValid) {
      if (page != null) _pages[path] = page;
      return _fetch(path, read);
    }
    _pages[path] = page;
    if (_now().difference(page.receivedAt) > freshFor) {
      unawaited(_fetchQuietly(path, read));
    }
    return Future.value(page.answer);
  }

  Future<ApiAnswer> _fetch(String path, ApiRead read) {
    final running = _running[path];
    if (running != null) return running;
    final version = _version;
    late final Future<ApiAnswer> fetching;
    fetching = read(path)
        .then((answer) {
          if (version == _version) _keep(path, answer);
          return answer;
        })
        .whenComplete(() {
          if (_running[path] == fetching) _running.remove(path);
        });
    return _running[path] = fetching;
  }

  void _keep(String path, ApiAnswer answer) {
    final previous = _pages.remove(path);
    if (!answer.isSuccess) return;
    _pages[path] = _Page(answer, _now());
    if (_pages.length > _maxPages) _pages.remove(_pages.keys.first);
    if (previous != null && !listEquals(previous.answer.body, answer.body)) {
      _updates.add(path);
    }
  }

  Future<void> _fetchQuietly(String path, ApiRead read) async {
    try {
      await _fetch(path, read);
    } catch (_) {
      // La copie affichée reste la meilleure réponse connue.
    }
  }

  /// À appeler après chaque enregistrement réussi ou non : les copies ne sont
  /// plus données, puis elles sont relues derrière pour les prochaines pages.
  Future<void> changed(String path, ApiRead read) async {
    final version = ++_version;
    _running.clear();

    final topic = path.split('/')[1];
    // Ces parties de l'app ne modifient aucune autre donnée.
    final isApart = const {
      'chatbot',
      'meteo',
      'sensor-api-sources',
    }.contains(topic);
    final outdated = <String>[];
    for (final MapEntry(key: other, value: page) in _pages.entries) {
      final sameTopic = other.split('/')[1] == topic;
      if (sameTopic || (!isApart && !_isReference(other))) {
        page.isValid = false;
        outdated.add(other);
      }
    }

    // Une recherche de lieu ou une conversation ne sera pas forcément relue.
    final again = outdated.reversed
        .where((path) => !path.startsWith('/geo/'))
        .take(16)
        .iterator;
    Future<void> readNext() async {
      while (version == _version && again.moveNext()) {
        final path = again.current;
        if (_pages[path]?.isValid == false) await _fetchQuietly(path, read);
      }
    }

    await Future.wait([for (var i = 0; i < _parallelReads; i++) readNext()]);
  }

  /// La prochaine lecture ira jusqu'au serveur : pour « tirer pour actualiser ».
  void expire() {
    for (final page in _pages.values) {
      page.isValid = false;
    }
  }

  void clear() {
    _version += 1;
    _pages.clear();
    _running.clear();
  }
}

class _Page {
  _Page(this.answer, this.receivedAt);

  final ApiAnswer answer;
  final DateTime receivedAt;

  /// Faux après un enregistrement : gardée seulement pour voir ce qui change.
  bool isValid = true;
}
