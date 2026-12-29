import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import 'exploitation_api.dart';

class AppSessionStorage {
  static const _sessionKey = 'agrisense.resume.session';
  static const _rememberKey = 'agrisense.resume.remember_connected';
  static const resumeDelay = Duration(hours: 2);
  static const rememberDelay = Duration(days: 30);

  Future<bool> readStayConnectedPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_rememberKey) ?? false;
    } catch (e, st) {
      debugPrint('AppSessionStorage: read remember failed (ignored): $e\n$st');
      return false;
    }
  }

  Future<void> setStayConnectedPreference(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_rememberKey, value);
    } catch (e, st) {
      debugPrint('AppSessionStorage: save remember failed (ignored): $e\n$st');
    }
  }

  Future<void> saveMainSession({
    required AppUser user,
    required CreatedExploitation exploitation,
    required int activeIndex,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stayConnected = prefs.getBool(_rememberKey) ?? false;
      final now = DateTime.now();
      final expiresAt = now.add(stayConnected ? rememberDelay : resumeDelay);
      await prefs.setString(
        _sessionKey,
        jsonEncode({
          'savedAt': now.millisecondsSinceEpoch,
          'expiresAt': expiresAt.millisecondsSinceEpoch,
          'stayConnected': stayConnected,
          'activeIndex': activeIndex,
          'user': {
            'id_exploitant': user.id,
            'nom': user.nom,
            'prenom': user.prenom,
            'email': user.email,
            'telephone': user.telephone,
            'adresse': user.adresse,
            'pays': user.country.code,
          },
          'exploitation': {
            'id_exploitation': exploitation.id,
            'nom_exploitation': exploitation.name,
            'nombre_parcelle': exploitation.parcelCount,
            'latitude': exploitation.latitude,
            'longitude': exploitation.longitude,
          },
        }),
      );
    } catch (e, st) {
      debugPrint('AppSessionStorage: save failed (ignored): $e\n$st');
    }
  }

  Future<AppResumeSession?> readValidSession({Duration? maxAge}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_sessionKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;

      final savedAtMs = int.tryParse('${decoded['savedAt'] ?? ''}');
      if (savedAtMs == null) {
        await clear();
        return null;
      }

      final savedAt = DateTime.fromMillisecondsSinceEpoch(savedAtMs);
      final stayConnected =
          decoded['stayConnected'] == true ||
          (decoded['stayConnected'] == null &&
              (prefs.getBool(_rememberKey) ?? false));
      final expiresAtMs = int.tryParse('${decoded['expiresAt'] ?? ''}');
      if (expiresAtMs != null) {
        final expiresAt = DateTime.fromMillisecondsSinceEpoch(expiresAtMs);
        if (DateTime.now().isAfter(expiresAt)) {
          await clear();
          return null;
        }
      }

      final effectiveMaxAge =
          maxAge ?? (stayConnected ? rememberDelay : resumeDelay);
      if (DateTime.now().difference(savedAt) > effectiveMaxAge) {
        await clear();
        return null;
      }

      final userJson = decoded['user'];
      final exploitationJson = decoded['exploitation'];
      if (userJson is! Map<String, dynamic> ||
          exploitationJson is! Map<String, dynamic>) {
        return null;
      }

      final activeIndex = int.tryParse('${decoded['activeIndex'] ?? ''}') ?? 0;
      return AppResumeSession(
        user: AppUser.fromJson(userJson),
        exploitation: CreatedExploitation.fromJson(exploitationJson),
        activeIndex: activeIndex.clamp(0, 5).toInt(),
        savedAt: savedAt,
        stayConnected: stayConnected,
      );
    } catch (e, st) {
      debugPrint('AppSessionStorage: restore failed (ignored): $e\n$st');
      return null;
    }
  }

  Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_sessionKey);
    } catch (e, st) {
      debugPrint('AppSessionStorage: clear failed (ignored): $e\n$st');
    }
  }
}

class AppResumeSession {
  const AppResumeSession({
    required this.user,
    required this.exploitation,
    required this.activeIndex,
    required this.savedAt,
    required this.stayConnected,
  });

  final AppUser user;
  final CreatedExploitation exploitation;
  final int activeIndex;
  final DateTime savedAt;
  final bool stayConnected;
}
