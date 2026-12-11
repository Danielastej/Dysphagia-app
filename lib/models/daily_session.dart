import 'package:a_dysfagie/models/exercise_telemetry.dart';

class DailySession {
  final String sessionId;
  final String patientId;
  final String date; // YYYY-MM-DD
  final DateTime startTime;
  final DateTime endTime;
  final int totalPrescribedExercises;
  final int completedExercisesCount;
  final int validExercisesCount;
  final int totalTargetDurationSec;
  final int totalActualWatchtimeSec; // Aktivní započtený čas cvičení na obrazovce (s)
  final int totalVideoWatchtimeSec;  // Čistý čas přehrávání videí (s)
  final double overallAdherencePercent;
  final bool isSyncedToFirebase;
  final List<ExerciseTelemetry> exercises;

  DailySession({
    required this.sessionId,
    required this.patientId,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.totalPrescribedExercises,
    required this.completedExercisesCount,
    required this.validExercisesCount,
    required this.totalTargetDurationSec,
    required this.totalActualWatchtimeSec,
    this.totalVideoWatchtimeSec = 0,
    required this.overallAdherencePercent,
    this.isSyncedToFirebase = false,
    required this.exercises,
  });

  /// Tovární konstruktor, který spočítá metriky ze seznamu dokončených cviků
  factory DailySession.fromExercises({
    required String patientId,
    required DateTime startTime,
    required DateTime endTime,
    required int totalPrescribed,
    required List<ExerciseTelemetry> exercises,
  }) {
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    final dateStr = '${now.year}-$month-$day';
    final sessionId = 'session_${now.millisecondsSinceEpoch}';

    int totalTarget = 0;
    int totalCreditedScreenTime = 0;
    int totalRawVideoTime = 0;
    int validCount = 0;
    double sumAdherenceRatios = 0.0;

    for (final ex in exercises) {
      totalTarget += ex.targetDurationSec;
      totalCreditedScreenTime += ex.creditedScreenTimeSec;
      totalRawVideoTime += ex.actualWatchtimeSec;
      sumAdherenceRatios += ex.adherenceRatio;

      if (ex.status == AdherenceStatus.validCompleted) {
        validCount++;
      }
    }

    // Celková adherence relace = průměr adherencí všech předepsaných cviků (v %)
    final double adherence = totalPrescribed > 0
        ? (sumAdherenceRatios / totalPrescribed) * 100.0
        : 0.0;

    return DailySession(
      sessionId: sessionId,
      patientId: patientId,
      date: dateStr,
      startTime: startTime,
      endTime: endTime,
      totalPrescribedExercises: totalPrescribed,
      completedExercisesCount: exercises.length,
      validExercisesCount: validCount,
      totalTargetDurationSec: totalTarget,
      totalActualWatchtimeSec: totalCreditedScreenTime,
      totalVideoWatchtimeSec: totalRawVideoTime,
      overallAdherencePercent: adherence.clamp(0.0, 100.0),
      isSyncedToFirebase: false,
      exercises: exercises,
    );
  }
  /// Validace a sanitizace relace podle rámce Kahn et al. (2016) – kontext Verification
  DailySession validateAndSanitize() {
    // 1. COMPLETENESS: ověření povinných identifikátorů a přítomnosti záznamů
    final validSessionId = sessionId.trim().isNotEmpty
        ? sessionId.trim()
        : 'session_${DateTime.now().millisecondsSinceEpoch}';
    final validPatientId =
    patientId.trim().isNotEmpty ? patientId.trim() : 'unknown_patient';

    // 2. CONFORMANCE (Value & Computational): formát data YYYY-MM-DD, nezáporné hodnoty a interval <0, 100>
    final dateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    final validDate = dateRegex.hasMatch(date)
        ? date
        : '${startTime.year}-${startTime.month.toString().padLeft(2, '0')}-${startTime.day.toString().padLeft(2, '0')}';

    final safePrescribed =
    totalPrescribedExercises < 0 ? 0 : totalPrescribedExercises;
    final safeCompleted =
    completedExercisesCount.clamp(0, safePrescribed == 0 ? exercises.length : safePrescribed);
    final safeValidCount = validExercisesCount.clamp(0, safeCompleted);
    final safeTargetSec = totalTargetDurationSec < 0 ? 0 : totalTargetDurationSec;
    final safeCreditedSec =
    totalActualWatchtimeSec.clamp(0, safeTargetSec > 0 ? safeTargetSec : totalActualWatchtimeSec);
    final safeVideoSec = totalVideoWatchtimeSec < 0 ? 0 : totalVideoWatchtimeSec;
    final safeAdherence = overallAdherencePercent.clamp(0.0, 100.0);

    // 3. PLAUSIBILITY (Temporal & Atemporal): časová posloupnost startTime <= endTime
    final safeEndTime = endTime.isBefore(startTime) ? startTime : endTime;

    return DailySession(
      sessionId: validSessionId,
      patientId: validPatientId,
      date: validDate,
      startTime: startTime,
      endTime: safeEndTime,
      totalPrescribedExercises: safePrescribed,
      completedExercisesCount: safeCompleted,
      validExercisesCount: safeValidCount,
      totalTargetDurationSec: safeTargetSec,
      totalActualWatchtimeSec: safeCreditedSec,
      totalVideoWatchtimeSec: safeVideoSec,
      overallAdherencePercent: safeAdherence,
      isSyncedToFirebase: isSyncedToFirebase,
      exercises: exercises,
    );
  }
  Map<String, dynamic> toJson() => {
    'sessionId': sessionId,
    'patientId': patientId,
    'date': date,
    'startTime': startTime.toIso8601String(),
    'endTime': endTime.toIso8601String(),
    'totalPrescribedExercises': totalPrescribedExercises,
    'completedExercisesCount': completedExercisesCount,
    'validExercisesCount': validExercisesCount,
    'totalTargetDurationSec': totalTargetDurationSec,
    'totalActualWatchtimeSec': totalActualWatchtimeSec,
    'totalVideoWatchtimeSec': totalVideoWatchtimeSec,
    'overallAdherencePercent': double.parse(overallAdherencePercent.toStringAsFixed(1)),
    'isSyncedToFirebase': isSyncedToFirebase,
    'exercises': exercises.map((e) => e.toJson()).toList(),
  };

  factory DailySession.fromJson(Map<String, dynamic> json) {
    return DailySession(
      sessionId: json['sessionId'] as String,
      patientId: json['patientId'] as String,
      date: json['date'] as String,
      startTime: DateTime.parse(json['startTime'] as String),
      endTime: DateTime.parse(json['endTime'] as String),
      totalPrescribedExercises: json['totalPrescribedExercises'] as int,
      completedExercisesCount: json['completedExercisesCount'] as int,
      validExercisesCount: json['validExercisesCount'] as int,
      totalTargetDurationSec: json['totalTargetDurationSec'] as int,
      totalActualWatchtimeSec: json['totalActualWatchtimeSec'] as int,
      totalVideoWatchtimeSec: json['totalVideoWatchtimeSec'] as int? ?? 0,
      overallAdherencePercent: (json['overallAdherencePercent'] as num).toDouble(),
      isSyncedToFirebase: json['isSyncedToFirebase'] as bool? ?? false,
      exercises: [],
    );
  }
}