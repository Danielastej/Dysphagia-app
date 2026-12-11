import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:a_dysfagie/models/daily_session.dart';
import 'package:flutter/foundation.dart';

class StatsService {
  static final _prefs = SharedPreferencesAsync();
  static final _firestore = FirebaseFirestore.instance;

  /// Uloží validovanou relaci DailySession lokálně a pokusí se ji odeslat do Firestore
  static Future<void> saveSession(DailySession rawSession) async {
    // Validace vstupních dat podle rámce Kahn et al. (2016)
    final session = rawSession.validateAndSanitize();

    final list = await _prefs.getStringList('sessions_history') ?? [];

    // Uniqueness Plausibility: zabránění duplicitnímu uložení téže relace
    final alreadyExists = list.any((item) {
      try {
        final decoded = jsonDecode(item) as Map<String, dynamic>;
        return decoded['sessionId'] == session.sessionId;
      } catch (_) {
        return false;
      }
    });
    if (alreadyExists) {
      debugPrint('Relace ${session.sessionId} již existuje, duplicitní uložení přeskočeno.');
      return;
    }

    final sessionMap = session.toJson();

    // Pokus o odeslání do Firestore (ignorujeme demo režim lékaře)
    if (session.patientId != 'demo_patient' &&
        session.patientId != 'unknown_patient') {
      try {
        sessionMap['isSyncedToFirebase'] = true;
        await _firestore
            .collection('rehab_sessions')
            .doc(session.sessionId)
            .set(sessionMap);
      } catch (e) {
        sessionMap['isSyncedToFirebase'] = false;
        debugPrint('Relace uložena pouze lokálně (offline): $e');
      }
    }

    list.add(jsonEncode(sessionMap));
    await _prefs.setStringList('sessions_history', list);

    // Aktualizujeme i jednoduchý čas cvičení pro dnešní den
    final key = _todayKey();
    final existing = await _prefs.getInt(key) ?? 0;
    await _prefs.setInt(key, existing + session.totalActualWatchtimeSec);
  }

  /// Dosynchronizuje případné neodeslané offline relace do Firestore
  static Future<void> syncPendingSessions() async {
    try {
      final list = await _prefs.getStringList('sessions_history') ?? [];
      if (list.isEmpty) return;

      bool changed = false;
      final updatedList = <String>[];

      for (final item in list) {
        final map = jsonDecode(item) as Map<String, dynamic>;
        final isSynced = map['isSyncedToFirebase'] as bool? ?? false;
        final patientId = map['patientId'] as String? ?? '';
        final sessionId = map['sessionId'] as String? ?? '';

        if (!isSynced &&
            patientId != 'demo_patient' &&
            patientId.isNotEmpty &&
            sessionId.isNotEmpty) {
          try {
            map['isSyncedToFirebase'] = true;
            await _firestore
                .collection('rehab_sessions')
                .doc(sessionId)
                .set(map);
            changed = true;
          } catch (_) {
            map['isSyncedToFirebase'] = false;
          }
        }
        updatedList.add(jsonEncode(map));
      }

      if (changed) {
        await _prefs.setStringList('sessions_history', updatedList);
      }
    } catch (e) {
      debugPrint('Chyba při synchronizaci relací: $e');
    }
  }

  /// Načte všechny relace z lokální paměti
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

  /// Vypočítá denní a týdenní adherenci (v %) – z každého dne bere nejlepší průchod (maximum)
  static Future getAdherence() async {
    final relaceList = await loadAllSessions();

    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final monday = todayMidnight.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final weekLabel =
        '${monday.day}. ${monday.month}. – ${sunday.day}. ${sunday.month}.';

    if (relaceList.isEmpty) {
      return {
        'denniAdherence': 0.0,
        'tydenniAdherence': 0.0,
        'tydenPopisek': weekLabel,
      };
    }

    // Pro každý den (YYYY-MM-DD) uložíme nejvyšší dosaženou adherenci
    final Map<String, double> bestAdherenceByDate = {};

    for (final json in relaceList) {
      final dateStr = json['date'] as String? ?? '';
      final adherence =
          (json['overallAdherencePercent'] as num?)?.toDouble() ?? 0.0;

      if (dateStr.isNotEmpty) {
        final currentBest = bestAdherenceByDate[dateStr];
        if (currentBest == null || adherence > currentBest) {
          bestAdherenceByDate[dateStr] = adherence;
        }
      }
    }

    // 1. Denní adherence = nejlepší průchod dnešního dne
    final double dailyBest = bestAdherenceByDate[todayStr] ?? 0.0;

    // 2. Týdenní adherence = průměr nejlepších denních výkonů v aktuálním týdnu (Po–Ne)
    double sumWeekBest = 0.0;
    int activeWeekDays = 0;

    bestAdherenceByDate.forEach((dateStr, bestVal) {
      final dateRelace = DateTime.tryParse(dateStr);
      if (dateRelace != null) {
        final dateMidnight =
        DateTime(dateRelace.year, dateRelace.month, dateRelace.day);
        if (!dateMidnight.isBefore(monday) && !dateMidnight.isAfter(sunday)) {
          sumWeekBest += bestVal;
          activeWeekDays++;
        }
      }
    });

    return {
      'denniAdherence': dailyBest,
      'tydenniAdherence':
      activeWeekDays > 0 ? (sumWeekBest / activeWeekDays) : 0.0,
      'tydenPopisek': weekLabel,
    };
  }

  /// Načte statistiky konkrétního pacienta z Firestore (pro lékařský režim)
  static Future getPatientStatsFromFirestore(
      String patientId) async {
    final snapshot = await _firestore
        .collection('rehab_sessions')
        .where('patientId', isEqualTo: patientId)
        .get();

    final now = DateTime.now();
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final sevenDaysAgo = todayMidnight.subtract(const Duration(days: 6));
    final monday = todayMidnight.subtract(Duration(days: now.weekday - 1));
    final sunday = monday.add(const Duration(days: 6));
    final weekLabel =
        '${monday.day}. ${monday.month}. – ${sunday.day}. ${sunday.month}.';

    final sessions = snapshot.docs.map((doc) => doc.data()).toList();
    sessions.sort((a, b) {
      final aTime = a['startTime'] as String? ?? '';
      final bTime = b['startTime'] as String? ?? '';
      return bTime.compareTo(aTime);
    });

    int todaySeconds = 0;
    int last7DaysSeconds = 0;
    final Set<String> activeDatesLast7Days = {};

    // Nejlepší dosažená adherence v daném dni (YYYY-MM-DD)
    final Map<String, double> bestAdherenceByDate = {};

    for (final json in sessions) {
      final dateStr = json['date'] as String? ?? '';
      final watchtime = (json['totalActualWatchtimeSec'] as num?)?.toInt() ?? 0;
      final adherence =
          (json['overallAdherencePercent'] as num?)?.toDouble() ?? 0.0;
      final dateRelace = DateTime.tryParse(dateStr);

      if (dateStr.isNotEmpty) {
        final currentBest = bestAdherenceByDate[dateStr];
        if (currentBest == null || adherence > currentBest) {
          bestAdherenceByDate[dateStr] = adherence;
        }
      }

      if (dateStr == todayStr) {
        todaySeconds += watchtime;
      }

      if (dateRelace != null) {
        final dateMidnight =
        DateTime(dateRelace.year, dateRelace.month, dateRelace.day);

        if (!dateMidnight.isBefore(sevenDaysAgo) &&
            !dateMidnight.isAfter(todayMidnight)) {
          last7DaysSeconds += watchtime;
          if (watchtime > 0) {
            activeDatesLast7Days.add(dateStr);
          }
        }
      }
    }

    // Průměr z nejlepších denních výkonů v aktuálním týdnu (Po–Ne)
    double sumWeekBest = 0.0;
    int activeWeekDays = 0;

    bestAdherenceByDate.forEach((dateStr, bestVal) {
      final dateRelace = DateTime.tryParse(dateStr);
      if (dateRelace != null) {
        final dateMidnight =
        DateTime(dateRelace.year, dateRelace.month, dateRelace.day);
        if (!dateMidnight.isBefore(monday) && !dateMidnight.isAfter(sunday)) {
          sumWeekBest += bestVal;
          activeWeekDays++;
        }
      }
    });

    // Sestavení 7 bodů pro dny v aktuálním týdnu (Po–Ne) – z každého dne nejlepší průchod
    const dayNames = ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne'];
    final List weeklyChartDays = [];

    for (int i = 0; i < 7; i++) {
    final dayDate = monday.add(Duration(days: i));
    final dayKey =
    '${dayDate.year}-${dayDate.month.toString().padLeft(2, '0')}-${dayDate.day.toString().padLeft(2, '0')}';
    final isFuture = dayDate.isAfter(todayMidnight);
    final bestDayValue = bestAdherenceByDate[dayKey];

    double? chartValue;
    if (!isFuture) {
    chartValue = bestDayValue ?? 0.0;
    }

    weeklyChartDays.add({
    'dayShort': dayNames[i],
    'dateShort': '${dayDate.day}.${dayDate.month}.',
    'adherence': chartValue, // null pro budoucí dny v týdnu
    });
    }

    return {
    'dnesSekund': todaySeconds,
    'tydenSekund': last7DaysSeconds,
    'aktivniDni': activeDatesLast7Days.length,
    'denniAdherence': bestAdherenceByDate[todayStr] ?? 0.0,
    'tydenniAdherence':
    activeWeekDays > 0 ? (sumWeekBest / activeWeekDays) : 0.0,
    'tydenPopisek': weekLabel,
    'tydenniGraf': weeklyChartDays,
    'relace': sessions,
    };
  }
}