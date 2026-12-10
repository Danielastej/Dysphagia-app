enum AdherenceStatus {
  validCompleted,      // Poctivě odcvičeno (>= 75 % cílového času)
  partiallyCompleted,  // Částečně odcvičeno (35 % až 75 % cílového času)
  skipped,             // Prokliknuto nebo přeskočeno (< 35 % cílového času)
  idleDetected,        // Detekována dlouhá nečinnost (300 s bez interakce)
}

class SeekEvent {
  final int fromSec;  // Odkud skočil
  final int toSec;    // Kam skočil
  final int diffSec;  // Rozdíl (+25 s dopředu, nebo -10 s zpět)

  SeekEvent({
    required this.fromSec,
    required this.toSec,
    required this.diffSec,
  });

  Map<String, dynamic> toJson() => {
    'fromSec': fromSec,
    'toSec': toSec,
    'diffSec': diffSec,
  };
}

class ExerciseTelemetry {
  final String exerciseName;
  final int videoDurationSec;      // Původní délka samotného instruktážního videa (s)
  final int prescribedRepetitions; // Počet opakování předepsaný lékařem
  final int actualWatchtimeSec;    // Čas, kdy video skutečně běželo (Play)
  final int screenTimeSec;         // Celkový aktivní čas otevřené obrazovky (s)
  final int playCount;             // Kolikrát pacient video spustil (včetně prvního spuštění)
  final int replayCount;           // Kolikrát pustil znovu po dojetí na konec
  final bool isIdleDetected;       // Zda došlo k 300s úplné neaktivitě na obrazovce
  final int seekForwardCount;      // Kolikrát posunul dopředu (> 2 s) - jen pro záznam
  final int seekBackwardCount;     // Kolikrát vrátil zpět (> 2 s) - jen pro záznam
  final int seekForwardTotalSec;
  final int seekBackwardTotalSec;
  final List<SeekEvent> seekEvents;

  ExerciseTelemetry({
    required this.exerciseName,
    required this.videoDurationSec,
    required this.prescribedRepetitions,
    required this.actualWatchtimeSec,
    required this.screenTimeSec,
    required this.playCount,
    required this.replayCount,
    this.isIdleDetected = false,
    required this.seekForwardCount,
    required this.seekBackwardCount,
    required this.seekForwardTotalSec,
    required this.seekBackwardTotalSec,
    required this.seekEvents,
  });

  /// Zda pacient instruktážní video alespoň jednou spustil
  bool get videoPlayed => playCount > 0;

  /// Cílový čas pro splnění cviku = délka videa × počet opakování (minimálně však 15 s)
  int get targetDurationSec {
    final reps = prescribedRepetitions > 0 ? prescribedRepetitions : 1;
    final calculated = videoDurationSec * reps;
    return calculated < 15 ? 15 : calculated;
  }

  /// Započitatelný čas na obrazovce do adherence (zastropován na 100 % cílového času)
  int get creditedScreenTimeSec {
    return screenTimeSec.clamp(0, targetDurationSec);
  }

  /// Procento splnění tohoto konkrétního cviku (0.0 až 1.0) podle času na obrazovce
  double get adherenceRatio {
    if (targetDurationSec <= 0) return 0.0;
    return creditedScreenTimeSec / targetDurationSec;
  }

  /// Klasifikace stavu podle klinických kritérií
  AdherenceStatus get status {
    // 1. Detekována úplná neaktivita po dobu 300 s
    if (isIdleDetected) {
      return AdherenceStatus.idleDetected;
    }
    // 2. Prokliknutí pod 35 % cílového času
    if (adherenceRatio < 0.35) {
      return AdherenceStatus.skipped;
    }
    // 3. Částečné splnění (35 % až 75 %)
    if (adherenceRatio < 0.75) {
      return AdherenceStatus.partiallyCompleted;
    }
    // 4. Plně odcvičeno (>= 75 %)
    return AdherenceStatus.validCompleted;
  }

  Map<String, dynamic> toJson() => {
    'exerciseName': exerciseName,
    'videoDurationSec': videoDurationSec,
    'prescribedRepetitions': prescribedRepetitions,
    'targetDurationSec': targetDurationSec,
    'actualWatchtimeSec': actualWatchtimeSec,
    'screenTimeSec': screenTimeSec,
    'creditedScreenTimeSec': creditedScreenTimeSec,
    'videoPlayed': videoPlayed,
    'playCount': playCount,
    'replayCount': replayCount,
    'isIdleDetected': isIdleDetected,
    'seekForwardCount': seekForwardCount,
    'seekBackwardCount': seekBackwardCount,
    'seekForwardTotalSec': seekForwardTotalSec,
    'seekBackwardTotalSec': seekBackwardTotalSec,
    'seekEvents': seekEvents.map((e) => e.toJson()).toList(),
    'adherenceRatio': double.parse((adherenceRatio * 100).toStringAsFixed(1)),
    'status': status.name,
  };
}