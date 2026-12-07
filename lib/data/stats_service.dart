import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:a_dysfagie/models/daily_session.dart';
import 'package:flutter/foundation.dart';

class StatsService {
  static final _prefs = SharedPreferencesAsync();

  /// Uloží celou relaci DailySession
  static Future<void> saveSession(DailySession session) async {
    final list = await _prefs.getStringList('sessions_history') ?? [];
    list.add(jsonEncode(session.toJson()));
    await _prefs.setStringList('sessions_history', list);

    // Aktualizujeme i jednoduchý watchtime pro dnešní den
    final key = _todayKey();
    final existing = await _prefs.getInt(key) ?? 0;
    await _prefs.setInt(key, existing + session.totalActualWatchtimeSec);
  }

  /// Načte všechny relace pro generování PDF nebo synchronizaci do Firebase
  static Future<List> loadAllSessions() async {
    try {
      final list = await _prefs.getStringList('sessions_history') ?? [];
      return list
          .map((item) => jsonDecode(item) as Map<String, dynamic>)
          .toList();
    } catch (e) {
      debugPrint('Chyba při načítání relací: $e');
      return [];
    }
  }

  static String _todayKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    final month = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return 'watchtime_${d.year}-$month-$day';
  }

  static Future<int> getTodaySeconds() async {
    return await _prefs.getInt(_todayKey()) ?? 0;
  }

  static Future getWeeklyStats() async {
    int totalSeconds = 0;
    int activeDays = 0;
    final now = DateTime.now();

    for (int i = 0; i < 7; i++) {
      final day = now.subtract(Duration(days: i));
      final key = _todayKey(day);
      final seconds = await _prefs.getInt(key) ?? 0;
      totalSeconds += seconds;
      if (seconds > 0) activeDays++;
    }

    return {
      'celkemSekund': totalSeconds,
      'aktivniDni': activeDays,
    };
  }
  /// Vypočítá průměrnou denní a týdenní adherenci (v %) z uložených relací
  static Future getAdherence() async {
    final relaceList = await loadAllSessions();

    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final todaymidnight = DateTime(now.year, now.month, now.day);
    final monday = todaymidnight.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final weekLabel = '${monday.day}. ${monday.month}. – ${sunday.day}. ${sunday.month}.'; // Formát popisku týdne, např. "9. 11. – 15. 11."

    if (relaceList.isEmpty) {
      return {
        'denniAdherence': 0.0,
        'tydenniAdherence': 0.0,
        'tydenPopisek': weekLabel,
      };
    }

    double sumtoday = 0.0;
    int counttoday = 0;

    double sumWeek = 0.0;
    int countWeek = 0;

    for (final json in relaceList) {
      final dateStr = json['date'] as String? ?? '';
      final adherence = (json['overallAdherencePercent'] as num?)?.toDouble() ?? 0.0;
      final dateRelace = DateTime.tryParse(dateStr);

      // 1. Denní adherence (všechny dnešní relace)
      if (dateStr == todayStr) {
        sumtoday += adherence;
        counttoday++;
      }

      // 2. Týdenní adherence (od pondělí do neděle aktuálního týdne)
      if (dateRelace != null) {
        final datemidnight = DateTime(dateRelace.year, dateRelace.month, dateRelace.day);
        if (!datemidnight.isBefore(monday) && !datemidnight.isAfter(sunday)) {
          sumWeek += adherence;
          countWeek++;
        }
      }
    }

    return {
      'denniAdherence': counttoday > 0 ? (sumtoday / counttoday) : 0.0,
      'tydenniAdherence': countWeek > 0 ? (sumWeek / countWeek) : 0.0,
      'tydenPopisek': weekLabel,
    };
  }
}