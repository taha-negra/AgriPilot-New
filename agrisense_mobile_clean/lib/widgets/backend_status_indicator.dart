import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_api.dart';
import '../theme/app_colors.dart';

/// Petit indicateur (pastille colore + tooltip) qui montre si le backend est
/// joignable. Ping toutes les `interval` secondes via `GET /api-docs`.
///
/// - Vert  = backend repond (statusCode 200)
/// - Rouge = backend injoignable (timeout ou erreur reseau)
/// - Gris  = etat initial avant le premier ping
///
/// Utilisable dans n'importe quel header :
/// ```dart
/// const BackendStatusIndicator()
/// ```
class BackendStatusIndicator extends StatefulWidget {
  const BackendStatusIndicator({
    super.key,
    this.interval = const Duration(seconds: 30),
    this.size = 10,
  });

  final Duration interval;
  final double size;

  @override
  State<BackendStatusIndicator> createState() => _BackendStatusIndicatorState();
}

class _BackendStatusIndicatorState extends State<BackendStatusIndicator> {
  Timer? _timer;
  _BackendStatus _status = _BackendStatus.unknown;
  DateTime? _lastCheck;

  @override
  void initState() {
    super.initState();
    _ping();
    _timer = Timer.periodic(widget.interval, (_) => _ping());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _ping() async {
    try {
      final response = await http
          .get(Uri.parse('${AuthApi.baseUrl}/api-docs'))
          .timeout(const Duration(seconds: 3));
      if (!mounted) return;
      setState(() {
        _status = response.statusCode >= 200 && response.statusCode < 500
            ? _BackendStatus.online
            : _BackendStatus.offline;
        _lastCheck = DateTime.now();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = _BackendStatus.offline;
        _lastCheck = DateTime.now();
      });
    }
  }

  Color get _color {
    switch (_status) {
      case _BackendStatus.online:
        return AppColors.success;
      case _BackendStatus.offline:
        return AppColors.error;
      case _BackendStatus.unknown:
        return AppColors.muted;
    }
  }

  String get _label {
    switch (_status) {
      case _BackendStatus.online:
        return 'Serveur joignable';
      case _BackendStatus.offline:
        return 'Serveur injoignable. Vérifiez votre connexion.';
      case _BackendStatus.unknown:
        return 'Vérification du serveur...';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: _lastCheck == null
          ? _label
          : '$_label\nDernier check: ${_lastCheck!.hour.toString().padLeft(2, '0')}:${_lastCheck!.minute.toString().padLeft(2, '0')}',
      child: GestureDetector(
        onTap: _ping,
        child: Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: _color,
            shape: BoxShape.circle,
            boxShadow: _status == _BackendStatus.online
                ? [
                    BoxShadow(
                      color: _color.withValues(alpha: 0.5),
                      blurRadius: 4,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}

enum _BackendStatus { unknown, online, offline }
