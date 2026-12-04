import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/ai_guardrails.dart';

/// Menyimpan cache respons AI lokal dan kuota harian di SharedPreferences
/// untuk menghemat biaya API dan mengurangi request berulang.
class AiCacheAndQuotaStore {
  static const _quotaDateKey = 'ai_quota_date';
  static const _quotaCountKey = 'ai_quota_count';
  static const _cacheKey = 'ai_response_cache';
  static const int _maxCachedEntries = 25;

  Future<int> getUsedToday({DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _formatDate(now ?? DateTime.now());
    final savedDate = prefs.getString(_quotaDateKey);
    if (savedDate != today) {
      await prefs.setString(_quotaDateKey, today);
      await prefs.setInt(_quotaCountKey, 0);
      return 0;
    }
    return prefs.getInt(_quotaCountKey) ?? 0;
  }

  Future<int> incrementUsage({DateTime? now}) async {
    final current = await getUsedToday(now: now);
    final next = current + 1;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_quotaDateKey, _formatDate(now ?? DateTime.now()));
    await prefs.setInt(_quotaCountKey, next);
    return next;
  }

  Future<String?> getCachedAnswer(String prompt) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;

    final map = jsonDecode(raw) as Map<String, dynamic>;
    final key = normalizeAiCacheKey(prompt);
    final value = map[key];
    return value is String ? value : null;
  }

  Future<void> saveCachedAnswer(String prompt, String answer) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    final Map<String, dynamic> map = raw != null && raw.isNotEmpty
        ? jsonDecode(raw) as Map<String, dynamic>
        : {};

    final key = normalizeAiCacheKey(prompt);
    map.remove(key);
    map[key] = answer;

    while (map.length > _maxCachedEntries) {
      map.remove(map.keys.first);
    }

    await prefs.setString(_cacheKey, jsonEncode(map));
  }

  String _formatDate(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }
}
