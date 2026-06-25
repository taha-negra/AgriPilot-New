import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FormDraftStorage {
  static const draftMaxAge = Duration(hours: 2);
  static const _prefix = 'agrisense.formDraft.';

  const FormDraftStorage();

  Future<void> save(String key, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefix$key',
        jsonEncode({
          'savedAt': DateTime.now().millisecondsSinceEpoch,
          'data': data,
        }),
      );
    } catch (e, st) {
      debugPrint('FormDraftStorage: save failed for $key (ignored): $e\n$st');
    }
  }

  Future<Map<String, dynamic>?> read(
    String key, {
    Duration maxAge = draftMaxAge,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storageKey = '$_prefix$key';
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        await prefs.remove(storageKey);
        return null;
      }

      final savedAtMs = int.tryParse('${decoded['savedAt'] ?? ''}');
      if (savedAtMs == null) {
        await prefs.remove(storageKey);
        return null;
      }

      final savedAt = DateTime.fromMillisecondsSinceEpoch(savedAtMs);
      if (DateTime.now().difference(savedAt) > maxAge) {
        await prefs.remove(storageKey);
        return null;
      }

      final data = decoded['data'];
      if (data is! Map<String, dynamic>) return null;
      return data;
    } catch (e, st) {
      debugPrint('FormDraftStorage: read failed for $key (ignored): $e\n$st');
      return null;
    }
  }

  Future<void> clear(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefix$key');
    } catch (e, st) {
      debugPrint('FormDraftStorage: clear failed for $key (ignored): $e\n$st');
    }
  }
}
