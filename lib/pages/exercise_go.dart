import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:a_dysfagie/models/exercise.dart';
import 'package:a_dysfagie/models/exercise_telemetry.dart';
import 'package:a_dysfagie/models/daily_session.dart';
import 'package:a_dysfagie/data/stats_service.dart';

class ExerciseGo extends StatefulWidget {
  final List<Exercise> chosenExercises;
  const ExerciseGo({super.key, required this.chosenExercises});

  @override
  State<ExerciseGo> createState() => _ExerciseGoState();
}

class _ExerciseGoState extends State<ExerciseGo> {
  int currentIndex = 0;
  VideoPlayerController? _videoController;
  bool _hasVideoError = false;

  late final DateTime _sessionStartTime;
  final List<ExerciseTelemetry> _completedExercises = [];
  final Set<int> _checkedSteps = {};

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
    final currentExercise = widget.chosenExercises[currentIndex];

    final oldController = _videoController;
    _videoController = null;
    if (mounted) {
      setState(() {});
    }

    oldController?.removeListener(_videoListener);
    await oldController?.dispose();

    // Reset telemetrie a zaškrtnutých kroků pro nový cvik
    _watchStopwatch.reset();
    _screenStopwatch.reset();
    _screenStopwatch.start();
    _seekForwardCount = 0;
    _seekBackwardCount = 0;
    _seekForwardTotalSec = 0;
    _seekBackwardTotalSec = 0;
    _replayCount = 0;
    _seekEvents.clear();
    _checkedSteps.clear();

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

  void _toggleStep(int stepIndex) {
    setState(() {
      if (_checkedSteps.contains(stepIndex)) {
        _checkedSteps.remove(stepIndex);
      } else {
        _checkedSteps.add(stepIndex);
      }
    });
  }

  /// Sestaví telemetrický objekt pro aktuálně otevřený cvik
  ExerciseTelemetry _createCurrentExerciseTelemetry() {
    if (_watchStopwatch.isRunning) _watchStopwatch.stop();
    if (_screenStopwatch.isRunning) _screenStopwatch.stop();

    final targetSec = _videoController?.value.duration.inSeconds ?? 0;
    final currentExercise = widget.chosenExercises[currentIndex];

    final telemetry = ExerciseTelemetry(
      exerciseName: currentExercise.name,
      targetDurationSec: targetSec > 0 ? targetSec : 30,
      actualWatchtimeSec: _watchStopwatch.elapsed.inSeconds,
      screenTimeSec: _screenStopwatch.elapsed.inSeconds,
      seekForwardCount: _seekForwardCount,
      seekBackwardCount: _seekBackwardCount,
      replayCount: _replayCount,
      seekForwardTotalSec: _seekForwardTotalSec,
      seekBackwardTotalSec: _seekBackwardTotalSec,
      seekEvents: List.from(_seekEvents),
    );

    debugPrint("=== TELEMETRIE PRO CVIK: ${telemetry.exerciseName} ===");
    debugPrint("Reálný Watchtime: ${telemetry.actualWatchtimeSec} s / Cíl: ${telemetry.targetDurationSec} s");
    debugPrint("Čas na obrazovce: ${telemetry.screenTimeSec} s (Ošetřený: ${telemetry.sanitizedScreenTimeSec} s)");
    debugPrint("Přetočení: +${telemetry.seekForwardCount}x / -${telemetry.seekBackwardCount}x | Replay: ${telemetry.replayCount}x");
    debugPrint("Adherence poměr: ${(telemetry.adherenceRatio * 100).toStringAsFixed(1)} %");
    debugPrint("Klinický status: ${telemetry.status.name}");
    debugPrint("=====================================================");

    return telemetry;
  }

  Future<void> _nextExercise() async {
    if (_isFullScreen) {
      await _toggleFullScreen();
    }

    final telemetry = _createCurrentExerciseTelemetry();
    _completedExercises.add(telemetry);

    if (currentIndex < widget.chosenExercises.length - 1) {
      setState(() {
        currentIndex++;
      });
      await _initializeVideo();
    } else {
      final currentUserId =
          FirebaseAuth.instance.currentUser?.uid ?? 'demo_patient';

      final session = DailySession.fromExercises(
        patientId: currentUserId,
        startTime: _sessionStartTime,
        endTime: DateTime.now(),
        totalPrescribed: widget.chosenExercises.length,
        exercises: _completedExercises,
      );

      await StatsService.saveSession(session);

      debugPrint("=== SOUHRNNÁ RELACE ULOŽENA ===");
      debugPrint(session.toJson().toString());
      debugPrint("===============================");

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Cvičení dokončeno! Splněno ${session.overallAdherencePercent.toStringAsFixed(1)} %. Gratuluji!',
            ),
            backgroundColor: Colors.teal[800],
          ),
        );
      }
    }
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
                                        color: Colors.white, size: 22),
                                    SizedBox(width: 6),
                                    Text(
                                      'Zpět',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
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
            style: const TextStyle(color: Colors.white, fontSize: 28),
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Kategorie cviku
                        Text(
                          currentExercise.category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 14,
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
                            fontSize: 26,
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

                        // Karta s číslovaným a zaškrtávacím postupem cvičení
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
                                  fontSize: 20,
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
                                    final isChecked =
                                    _checkedSteps.contains(stepIndex);

                                    return Padding(
                                      padding:
                                      const EdgeInsets.only(bottom: 8),
                                      child: InkWell(
                                        onTap: () => _toggleStep(stepIndex),
                                        borderRadius:
                                        BorderRadius.circular(10),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isChecked
                                                ? Colors.teal[50]
                                                : Colors.grey[50],
                                            borderRadius:
                                            BorderRadius.circular(10),
                                            border: Border.all(
                                              color: isChecked
                                                  ? Colors.teal[600]!
                                                  : Colors.grey[300]!,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                            children: [
                                              SizedBox(
                                                width: 28,
                                                height: 28,
                                                child: Checkbox(
                                                  value: isChecked,
                                                  activeColor:
                                                  Colors.teal[700],
                                                  onChanged: (_) =>
                                                      _toggleStep(stepIndex),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  '${stepIndex + 1}. $stepText',
                                                  style: TextStyle(
                                                    fontSize: 20,
                                                    height: 1.4,
                                                    color: isChecked
                                                        ? Colors.teal[900]
                                                        : Colors.black87,
                                                    decoration: isChecked
                                                        ? TextDecoration
                                                        .lineThrough
                                                        : TextDecoration.none,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }),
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
                                  width: 1.5),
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
                                      fontSize: 18,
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
                ElevatedButton(
                  onPressed: _nextExercise,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.teal[700],
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    currentIndex == widget.chosenExercises.length - 1
                        ? 'Dokončit cvičení'
                        : 'Další cvik',
                    style: const TextStyle(
                        fontSize: 20, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}