import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:a_dysfagie/models/exercise.dart';
import 'package:a_dysfagie/models/exercise_telemetry.dart';
import 'package:a_dysfagie/models/daily_session.dart';
import 'package:a_dysfagie/data/stats_service.dart';
import 'package:a_dysfagie/pages/statistics.dart'; // Případně uprav cestu/název třídy podle tvého projektu

class ExerciseGo extends StatefulWidget {
  final List<Exercise> chosenExercises;
  final Map<String, int> exerciseRepetitions;
  const ExerciseGo({
    super.key,
    required this.chosenExercises,
    this.exerciseRepetitions = const {},
  });

  @override
  State<ExerciseGo> createState() => _ExerciseGoState();
}

class _ExerciseGoState extends State<ExerciseGo> {
  int currentIndex = 0;
  VideoPlayerController? _videoController;
  bool _hasVideoError = false;
  final ScrollController _scrollController = ScrollController();

  late final DateTime _sessionStartTime;
  final Map<int, ExerciseTelemetry> _telemetryByIndex = {};

  // --- TELEMETRICKÉ PROMĚNNÉ ---
  final Stopwatch _watchStopwatch = Stopwatch();   // Měří čas, kdy video reálně hraje
  final Stopwatch _screenStopwatch = Stopwatch();  // Měří celkový pobyt na obrazovce
  int _seekForwardCount = 0;
  int _seekBackwardCount = 0;
  int _replayCount = 0;
  int _seekForwardTotalSec = 0;   // Celkem přeskočeno dopředu v sekundách
  int _seekBackwardTotalSec = 0;  // Celkem vráceno zpět v sekundách
  Duration _dragStartPosition = Duration.zero;     // Pro detekci směru posunu
  final List<SeekEvent> _seekEvents = [];
  // -----------------------------

  bool _showControls = true;
  Timer? _hideTimer;
  bool _isDragging = false;
  bool _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    _sessionStartTime = DateTime.now();
    _screenStopwatch.start();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    final currentExercise = widget.chosenExercises[currentIndex];

    final oldController = _videoController;
    _videoController = null;
    if (mounted) {
      setState(() {});
    }

    oldController?.removeListener(_videoListener);
    await oldController?.dispose();

    // Reset telemetrie pro aktuálně načítaný cvik
    _watchStopwatch.reset();
    _screenStopwatch.reset();
    _screenStopwatch.start();
    _seekForwardCount = 0;
    _seekBackwardCount = 0;
    _seekForwardTotalSec = 0;
    _seekBackwardTotalSec = 0;
    _replayCount = 0;
    _seekEvents.clear();

    _showControls = true;
    _hideTimer?.cancel();
    _hasVideoError = false;

    final path = currentExercise.videoPath;
    if (path == null || path.isEmpty) {
      if (mounted) {
        setState(() {
          _hasVideoError = true;
        });
      }
      return;
    }

    try {
      final controller = VideoPlayerController.asset(path);
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _videoController = controller;
      _videoController!.addListener(_videoListener);

      setState(() {});
      _startHideTimer();
    } catch (e) {
      debugPrint('Chyba při načítání videa ($path): $e');
      if (mounted) {
        setState(() {
          _hasVideoError = true;
        });
      }
    }
  }

  void _videoListener() {
    if (!mounted || _videoController == null) return;

    // Sledování watchtime: stopky běží pouze při aktivním přehrávání
    if (_videoController!.value.isPlaying && !_watchStopwatch.isRunning) {
      _watchStopwatch.start();
    } else if (!_videoController!.value.isPlaying && _watchStopwatch.isRunning) {
      _watchStopwatch.stop();
    }

    final isFinished =
        _videoController!.value.position >= _videoController!.value.duration &&
            _videoController!.value.duration > Duration.zero;

    if (isFinished && !_showControls) {
      _hideTimer?.cancel();
      setState(() {
        _showControls = true;
      });
    } else {
      setState(() {});
    }
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted && !_isDragging) {
        final isFinished = _videoController != null &&
            _videoController!.value.position >= _videoController!.value.duration;
        if (!isFinished && (_videoController?.value.isPlaying ?? false)) {
          setState(() {
            _showControls = false;
          });
        }
      }
    });
  }

  void _onVideoTap() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startHideTimer();
    }
  }

  Future<void> _togglePlayPause() async {
    if (_videoController == null) return;

    if (_videoController!.value.position >= _videoController!.value.duration) {
      _replayCount++;
      await _videoController!.seekTo(Duration.zero);
      await _videoController!.play();
    } else if (_videoController!.value.isPlaying) {
      await _videoController!.pause();
    } else {
      await _videoController!.play();
    }
    _startHideTimer();
  }

  Future<void> _toggleFullScreen() async {
    setState(() {
      _isFullScreen = !_isFullScreen;
      _showControls = true;
    });

    if (_isFullScreen) {
      // Celá obrazovka zůstává na výšku (portrait), jen se skryjí systémové lišty
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    _startHideTimer();
  }

  /// Uloží (nebo při opakovaném návratu sloučí) telemetrii pro aktuální cvik
  void _saveCurrentExerciseTelemetry() {
    if (_watchStopwatch.isRunning) _watchStopwatch.stop();
    if (_screenStopwatch.isRunning) _screenStopwatch.stop();

    final targetSec = _videoController?.value.duration.inSeconds ?? 0;
    final currentExercise = widget.chosenExercises[currentIndex];
    final existing = _telemetryByIndex[currentIndex];

    final telemetry = ExerciseTelemetry(
      exerciseName: currentExercise.name,
      targetDurationSec:
      targetSec > 0 ? targetSec : (existing?.targetDurationSec ?? 30),
      actualWatchtimeSec:
      (existing?.actualWatchtimeSec ?? 0) + _watchStopwatch.elapsed.inSeconds,
      screenTimeSec:
      (existing?.screenTimeSec ?? 0) + _screenStopwatch.elapsed.inSeconds,
      seekForwardCount: (existing?.seekForwardCount ?? 0) + _seekForwardCount,
      seekBackwardCount:
      (existing?.seekBackwardCount ?? 0) + _seekBackwardCount,
      replayCount: (existing?.replayCount ?? 0) + _replayCount,
      seekForwardTotalSec:
      (existing?.seekForwardTotalSec ?? 0) + _seekForwardTotalSec,
      seekBackwardTotalSec:
      (existing?.seekBackwardTotalSec ?? 0) + _seekBackwardTotalSec,
      seekEvents: [
        ...(existing?.seekEvents ?? []),
        ..._seekEvents,
      ],
    );

    _telemetryByIndex[currentIndex] = telemetry;

    debugPrint("=== TELEMETRIE PRO CVIK: ${telemetry.exerciseName} ===");
    debugPrint("Reálný Watchtime: ${telemetry.actualWatchtimeSec} s / Cíl: ${telemetry.targetDurationSec} s");
    debugPrint("Čas na obrazovce: ${telemetry.screenTimeSec} s (Ošetřený: ${telemetry.sanitizedScreenTimeSec} s)");
    debugPrint("Přetočení: +${telemetry.seekForwardCount}x / -${telemetry.seekBackwardCount}x | Replay: ${telemetry.replayCount}x");
    debugPrint("Adherence poměr: ${(telemetry.adherenceRatio * 100).toStringAsFixed(1)} %");
    debugPrint("Klinický status: ${telemetry.status.name}");
    debugPrint("=====================================================");
  }

  /// Přechod na předchozí cvik
  Future<void> _previousExercise() async {
    if (currentIndex <= 0) return;

    if (_isFullScreen) {
      await _toggleFullScreen();
    }

    _saveCurrentExerciseTelemetry();

    setState(() {
      currentIndex--;
    });
    await _initializeVideo();
  }

  /// Přechod na další cvik nebo dokončení celé relace
  Future<void> _nextExercise() async {
    if (_isFullScreen) {
      await _toggleFullScreen();
    }

    _saveCurrentExerciseTelemetry();

    if (currentIndex < widget.chosenExercises.length - 1) {
      setState(() {
        currentIndex++;
      });
      await _initializeVideo();
    } else {
      final currentUserId =
          FirebaseAuth.instance.currentUser?.uid ?? 'demo_patient';

      final orderedExercises = List.generate(
        widget.chosenExercises.length,
            (index) => _telemetryByIndex[index],
      ).whereType<ExerciseTelemetry>().toList();

      final session = DailySession.fromExercises(
        patientId: currentUserId,
        startTime: _sessionStartTime,
        endTime: DateTime.now(),
        totalPrescribed: widget.chosenExercises.length,
        exercises: orderedExercises,
      );

      await StatsService.saveSession(session);

      debugPrint("=== SOUHRNNÁ RELACE ULOŽENA ===");
      debugPrint(session.toJson().toString());
      debugPrint("===============================");

      if (mounted) {
        await _showCompletionDialog(session.overallAdherencePercent);
      }
    }
  }

  /// Velký gratulační blok uprostřed obrazovky po dokončení cvičení
  Future<void> _showCompletionDialog(double adherencePercent) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: const Color(0xFFE8F5E9), // Jemná světle zelená barva karty
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.teal.shade700, width: 2.5),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Zavírací křížek v pravém horním rohu
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    icon: Icon(
                      Icons.close,
                      color: Colors.teal[900],
                      size: 30,
                    ),
                    tooltip: 'Zavřít',
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      Navigator.of(context).pop();
                    },
                  ),
                ),

                // Gratulační ikona poháru
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.amber[600],
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(35),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    size: 56,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 18),

                Text(
                  'Cvičení dokončeno!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.teal[900],
                  ),
                ),
                const SizedBox(height: 12),

                Text(
                  'Gratulujeme! Dnešní cvičební plán jste splnili na ${adherencePercent.toStringAsFixed(1)} %.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    height: 1.4,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 24),

                // Tlačítko pro přechod na statistiky
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                          builder: (context) => const StatisticsPage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.bar_chart_rounded, size: 28),
                    label: const Text(
                      'Zobrazit statistiky',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal[700],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Tlačítko pro zavření a návrat
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      Navigator.of(context).pop();
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.teal[900],
                      side: BorderSide(color: Colors.teal.shade700, width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Zavřít',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _videoController?.removeListener(_videoListener);
    _videoController?.dispose();
    _scrollController.dispose();
    _hideTimer?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.dispose();
  }

  Widget _buildVideoPlayer(
      bool isInitialized,
      Duration position,
      Duration duration,
      bool isFinished,
      ) {
    if (_hasVideoError) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 40),
              SizedBox(height: 8),
              Text(
                'Video pro tento cvik zatím není k dispozici.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 15),
              ),
            ],
          ),
        ),
      );
    }

    if (!isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    return GestureDetector(
      onTap: _onVideoTap,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _videoController!.value.aspectRatio,
              child: VideoPlayer(_videoController!),
            ),
          ),
          AnimatedOpacity(
            opacity: _showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                color: Colors.black38,
                child: Stack(
                  children: [
                    // Tlačítko Zpět v levém horním rohu při zobrazení na celou obrazovku
                    if (_isFullScreen)
                      Positioned(
                        top: 12,
                        left: 12,
                        child: SafeArea(
                          child: Material(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(24),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              onTap: _toggleFullScreen,
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.arrow_back,
                                        color: Colors.white, size: 24),
                                    SizedBox(width: 6),
                                    Text(
                                      'Zpět',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                    // Středové tlačítko Play / Pauza / Znovu
                    Center(
                      child: IconButton(
                        iconSize: _isFullScreen ? 72 : 56,
                        color: Colors.white,
                        icon: Icon(
                          isFinished
                              ? Icons.replay_rounded
                              : (_videoController!.value.isPlaying
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline),
                        ),
                        onPressed: _togglePlayPause,
                      ),
                    ),

                    // Spodní ovládací lišta (čas, celá obrazovka, posuvník)
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 10),
                              child: Row(
                                mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${_formatDuration(position)} / ${_formatDuration(duration)}',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: _isFullScreen ? 14 : 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: Icon(
                                      _isFullScreen
                                          ? Icons.fullscreen_exit
                                          : Icons.fullscreen,
                                      color: Colors.white,
                                      size: _isFullScreen ? 28 : 22,
                                    ),
                                    onPressed: _toggleFullScreen,
                                  ),
                                ],
                              ),
                            ),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3.0,
                                thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6.0),
                                overlayShape: const RoundSliderOverlayShape(
                                    overlayRadius: 12.0),
                                activeTrackColor: Colors.redAccent,
                                inactiveTrackColor: Colors.white30,
                                thumbColor: Colors.redAccent,
                                overlayColor: Colors.redAccent.withAlpha(50),
                              ),
                              child: Slider(
                                value: position.inMilliseconds
                                    .clamp(0, duration.inMilliseconds)
                                    .toDouble(),
                                min: 0.0,
                                max: duration.inMilliseconds.toDouble() > 0
                                    ? duration.inMilliseconds.toDouble()
                                    : 1.0,
                                onChangeStart: (value) {
                                  _isDragging = true;
                                  _dragStartPosition =
                                      Duration(milliseconds: value.toInt());
                                  _hideTimer?.cancel();
                                },
                                onChanged: (value) {
                                  setState(() {
                                    _videoController?.seekTo(
                                        Duration(milliseconds: value.toInt()));
                                  });
                                },
                                onChangeEnd: (value) {
                                  _isDragging = false;
                                  final startSec = _dragStartPosition.inSeconds;
                                  final endSec =
                                      Duration(milliseconds: value.toInt())
                                          .inSeconds;
                                  final diff = endSec - startSec;

                                  if (diff.abs() > 2) {
                                    if (diff > 0) {
                                      _seekForwardCount++;
                                      _seekForwardTotalSec += diff;
                                    } else {
                                      _seekBackwardCount++;
                                      _seekBackwardTotalSec += diff.abs();
                                    }

                                    _seekEvents.add(
                                      SeekEvent(
                                        fromSec: startSec,
                                        toSec: endSec,
                                        diffSec: diff,
                                      ),
                                    );
                                  }

                                  _startHideTimer();
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentExercise = widget.chosenExercises[currentIndex];
    final isInitialized =
        _videoController != null && _videoController!.value.isInitialized;
    final position =
    isInitialized ? _videoController!.value.position : Duration.zero;
    final duration =
    isInitialized ? _videoController!.value.duration : Duration.zero;
    final isFinished =
        isInitialized && position >= duration && duration > Duration.zero;

    final videoAspectRatio =
    (isInitialized && _videoController!.value.aspectRatio > 0)
        ? _videoController!.value.aspectRatio
        : 9 / 16;

    return PopScope(
      canPop: !_isFullScreen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_isFullScreen) _toggleFullScreen();
      },
      child: Scaffold(
        backgroundColor: _isFullScreen ? Colors.black : Colors.teal[100],
        appBar: _isFullScreen
            ? null
            : AppBar(
          backgroundColor: Colors.teal[700],
          title: Text(
            'Cvik ${currentIndex + 1} z ${widget.chosenExercises.length}',
            style: const TextStyle(color: Colors.white, fontSize: 30),
          ),
          centerTitle: true,
        ),
        body: _isFullScreen
            ? Container(
          color: Colors.black,
          width: double.infinity,
          height: double.infinity,
          child: _buildVideoPlayer(
              isInitialized, position, duration, isFinished),
        )
            : SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Kategorie cviku
                        Text(
                          currentExercise.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                            color: Colors.teal[800],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),

                        // Název cviku
                        Text(
                          currentExercise.name,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal[900],
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 15),

                        // Přehrávač videa na výšku bez černých okrajů po stranách
                        Center(
                          child: Container(
                            height: 310,
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withAlpha(45),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: AspectRatio(
                                aspectRatio: videoAspectRatio,
                                child: _buildVideoPlayer(isInitialized,
                                    position, duration, isFinished),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),

                        // Informační štítek s počtem opakování od lékaře
                        if (widget.exerciseRepetitions[
                        currentExercise.name] !=
                            null) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.teal[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: Colors.teal.shade700,
                                  width: 1.5),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.repeat_rounded,
                                  color: Colors.teal[800],
                                  size: 28,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Počet opakování: ${widget.exerciseRepetitions[currentExercise.name]}×',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal[900],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 15),
                        ],

                        // Karta s čistě očíslovaným postupem cvičení
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Postup cvičení:',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.teal[900],
                                ),
                              ),
                              const SizedBox(height: 10),
                              ...List.generate(
                                currentExercise.steps.length,
                                    (stepIndex) {
                                  final stepText =
                                  currentExercise.steps[stepIndex];

                                  return Padding(
                                    padding:
                                    const EdgeInsets.only(bottom: 8),
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.grey[50],
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        border: Border.all(
                                          color: Colors.grey[300]!,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Text(
                                        '${stepIndex + 1}. $stepText',
                                        style: const TextStyle(
                                          fontSize: 22,
                                          height: 1.4,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),

                        // Karta s pomůckami a upozorněním
                        if (currentExercise.equipment != null &&
                            currentExercise.equipment!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.amber[50],
                              border: Border.all(
                                color: Colors.amber.shade700,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.amber[900],
                                  size: 26,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    currentExercise.equipment!,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.amber[900],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Spodní navigační tlačítka (Předchozí / Další cvik)
                Row(
                  children: [
                    if (currentIndex > 0) ...[
                      Expanded(
                        flex: 2,
                        child: OutlinedButton(
                          onPressed: _previousExercise,
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.teal[900],
                            side: BorderSide(
                              color: Colors.teal.shade700,
                              width: 2,
                            ),
                            padding:
                            const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Předchozí',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: 3,
                      child: ElevatedButton(
                        onPressed: _nextExercise,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.teal[700],
                          padding:
                          const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          currentIndex ==
                              widget.chosenExercises.length - 1
                              ? 'Dokončit cvičení'
                              : 'Další cvik',
                          style: const TextStyle(
                            fontSize: 22,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}