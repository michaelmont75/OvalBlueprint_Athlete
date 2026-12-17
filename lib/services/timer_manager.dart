import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum ActiveTimerPhase { ready, running, paused, resting, restPaused, finished }

/// One timed exercise in a workout session.
class WorkoutExerciseTimer {
  const WorkoutExerciseTimer({
    required this.name,
    required this.targetSeconds,
    required this.sets,
    required this.reps,
    required this.restSeconds,
  });

  final String name;
  final double targetSeconds;
  final int sets;
  final int reps;
  final double restSeconds;
}

/// A running workout session: one clock at a time, flowing exercise -> set ->
/// rep in order, with rest starting automatically between reps and sets.
class ActiveTimer {
  ActiveTimer({
    required this.id,
    required this.workoutName,
    required this.exercises,
  }) : phase = ActiveTimerPhase.ready,
       readyTicks = 30 {
    _loadExercise();
  }

  final String id;
  final String workoutName;
  final List<WorkoutExerciseTimer> exercises;

  int exerciseIndex = 0;
  int currentSet = 1;
  int currentRep = 1;

  ActiveTimerPhase phase;
  int readyTicks;
  int totalTicks = 0;
  int remainingTicks = 0;
  int restTotalTicks = 0;
  int restRemainingTicks = 0;
  int lastBeepSecond = 0;
  int restLastBeepSecond = 0;

  WorkoutExerciseTimer get exercise => exercises[exerciseIndex];
  double get remaining => remainingTicks / 10;
  double get restRemaining => restRemainingTicks / 10;
  bool get isResting =>
      phase == ActiveTimerPhase.resting || phase == ActiveTimerPhase.restPaused;
  bool get isRunning =>
      phase == ActiveTimerPhase.ready || phase == ActiveTimerPhase.running;
  bool get isPaused =>
      phase == ActiveTimerPhase.paused || phase == ActiveTimerPhase.restPaused;
  bool get isFinished => phase == ActiveTimerPhase.finished;

  void _loadExercise() {
    final current = exercise;
    totalTicks = math.max(1, (current.targetSeconds * 10).round());
    remainingTicks = totalTicks;
    restTotalTicks = math.max(0, (current.restSeconds * 10).round());
    restRemainingTicks = restTotalTicks;
    lastBeepSecond = 0;
    restLastBeepSecond = 0;
  }
}

/// App-wide manager for the active workout timer. Only one timer can run at a
/// time; starting a workout replaces any previous timer.
class TimerManager extends ChangeNotifier {
  TimerManager({this.onBeep, this.autoTick = true});

  static final TimerManager instance = TimerManager();

  final VoidCallback? onBeep;
  final bool autoTick;

  ActiveTimer? _timer;
  Timer? _ticker;
  AudioPlayer? _player;
  int _nextId = 1;

  ActiveTimer? get activeTimer => _timer;

  List<ActiveTimer> get timers =>
      _timer == null ? const [] : <ActiveTimer>[_timer!];

  ActiveTimer? startWorkout({
    required String workoutName,
    required List<WorkoutExerciseTimer> exercises,
  }) {
    if (exercises.isEmpty) {
      return null;
    }

    clearAll(silent: true);

    final timer = ActiveTimer(
      id: 'timer-${_nextId++}',
      workoutName: workoutName,
      exercises: List<WorkoutExerciseTimer>.unmodifiable(exercises),
    );

    _timer = timer;
    _beep();
    if (autoTick) {
      _ensureTicker();
    }
    notifyListeners();

    return timer;
  }

  void pause([String? id]) {
    final timer = _timer;
    if (timer == null || (id != null && timer.id != id)) {
      return;
    }

    if (timer.phase == ActiveTimerPhase.running ||
        timer.phase == ActiveTimerPhase.ready) {
      timer.phase = ActiveTimerPhase.paused;
    } else if (timer.phase == ActiveTimerPhase.resting) {
      timer.phase = ActiveTimerPhase.restPaused;
    }

    _syncTicker();
    notifyListeners();
  }

  void resume([String? id]) {
    final timer = _timer;
    if (timer == null || (id != null && timer.id != id)) {
      return;
    }

    if (timer.phase == ActiveTimerPhase.paused) {
      timer.phase = ActiveTimerPhase.running;
    } else if (timer.phase == ActiveTimerPhase.restPaused) {
      timer.phase = ActiveTimerPhase.resting;
    }

    if (autoTick) {
      _ensureTicker();
    }
    notifyListeners();
  }

  void remove([String? id]) {
    final timer = _timer;
    if (timer == null || (id != null && timer.id != id)) {
      return;
    }

    _timer = null;
    _stopTicker();
    notifyListeners();
  }

  void clearFinished() {
    if (_timer?.isFinished == true) {
      _timer = null;
      notifyListeners();
    }
  }

  /// Stop and remove the timer, for example on logout or session expiry.
  void clearAll({bool silent = false}) {
    _stopTicker();
    _timer = null;
    if (!silent) {
      notifyListeners();
    }
  }

  bool get hasActiveTimers => _timer != null && !_timer!.isFinished;

  @visibleForTesting
  void tick() {
    final timer = _timer;
    if (timer == null) {
      _stopTicker();
      return;
    }

    _advance(timer);
    _syncTicker();
    notifyListeners();
  }

  void _advance(ActiveTimer timer) {
    switch (timer.phase) {
      case ActiveTimerPhase.ready:
        if (timer.readyTicks > 0) {
          timer.readyTicks--;
          if (timer.readyTicks == 20 || timer.readyTicks == 10) {
            _beep();
          }
          if (timer.readyTicks == 0) {
            timer.phase = ActiveTimerPhase.running;
            timer.remainingTicks = timer.totalTicks;
            timer.lastBeepSecond = 0;
          }
        }
      case ActiveTimerPhase.running:
        if (timer.remainingTicks > 0) {
          timer.remainingTicks--;
          final second = (timer.remainingTicks / 10).ceil();
          if (timer.remainingTicks > 0 &&
              second <= 5 &&
              second != timer.lastBeepSecond) {
            timer.lastBeepSecond = second;
            _beep();
          }
        }
        if (timer.remainingTicks <= 0) {
          _beep();
          if (timer.restTotalTicks > 0) {
            timer.phase = ActiveTimerPhase.resting;
            timer.restRemainingTicks = timer.restTotalTicks;
            timer.restLastBeepSecond = 0;
          } else {
            _advanceToNextRep(timer);
          }
        }
      case ActiveTimerPhase.resting:
        if (timer.restRemainingTicks > 0) {
          timer.restRemainingTicks--;
          final second = (timer.restRemainingTicks / 10).ceil();
          if (timer.restRemainingTicks > 0 &&
              second <= 5 &&
              second != timer.restLastBeepSecond) {
            timer.restLastBeepSecond = second;
            _beep();
          }
        }
        if (timer.restRemainingTicks <= 0) {
          _beep();
          _advanceToNextRep(timer);
        }
      case ActiveTimerPhase.paused:
      case ActiveTimerPhase.restPaused:
      case ActiveTimerPhase.finished:
        break;
    }
  }

  void _advanceToNextRep(ActiveTimer timer) {
    final exercise = timer.exercise;
    final sets = math.max(1, exercise.sets);
    final reps = math.max(1, exercise.reps);

    if (timer.currentRep < reps) {
      timer.currentRep++;
      _beginWork(timer);
      return;
    }

    if (timer.currentSet < sets) {
      timer.currentSet++;
      timer.currentRep = 1;
      _beginWork(timer);
      return;
    }

    if (timer.exerciseIndex < timer.exercises.length - 1) {
      timer.exerciseIndex++;
      timer.currentSet = 1;
      timer.currentRep = 1;
      timer._loadExercise();
      _beginWork(timer);
      return;
    }

    timer.phase = ActiveTimerPhase.finished;
    timer.remainingTicks = 0;
    timer.restRemainingTicks = 0;
  }

  void _beginWork(ActiveTimer timer) {
    timer.phase = ActiveTimerPhase.running;
    timer.remainingTicks = timer.totalTicks;
    timer.lastBeepSecond = 0;
  }

  void _ensureTicker() {
    _ticker ??= Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => tick(),
    );
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  void _syncTicker() {
    final timer = _timer;
    final needsTick =
        timer != null &&
        (timer.phase == ActiveTimerPhase.ready ||
            timer.phase == ActiveTimerPhase.running ||
            timer.phase == ActiveTimerPhase.resting);

    if (needsTick && autoTick) {
      _ensureTicker();
    } else if (!needsTick) {
      _stopTicker();
    }
  }

  void _beep() {
    if (onBeep != null) {
      onBeep!();
      return;
    }

    unawaited(_playBeep());
    unawaited(_haptic());
  }

  Future<void> _playBeep() async {
    try {
      final player = await _ensurePlayer();
      await player.play(AssetSource('beep.wav'), volume: 1.0);
    } catch (error) {
      debugPrint('Timer beep failed: $error');
    }
  }

  Future<AudioPlayer> _ensurePlayer() async {
    final existing = _player;
    if (existing != null) {
      return existing;
    }

    final player = AudioPlayer();
    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playback,
            options: const {AVAudioSessionOptions.mixWithOthers},
          ),
        ),
      );
    } catch (_) {
      // Use the platform default when the context cannot be set.
    }

    _player = player;
    return player;
  }

  Future<void> _haptic() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {
      // Haptics are optional.
    }
  }

  @override
  void dispose() {
    _stopTicker();
    final player = _player;
    if (player != null) {
      unawaited(_disposePlayer(player));
    }
    super.dispose();
  }

  Future<void> _disposePlayer(AudioPlayer player) async {
    try {
      await player.dispose();
    } catch (_) {
      // Audio is unavailable (for example, in widget tests).
    }
  }
}

String formatTimerSeconds(double value) {
  final safe = math.max(0, value);
  final minutes = safe ~/ 60;
  final seconds = safe - (minutes * 60);

  if (minutes > 0) {
    return '$minutes:${seconds.toStringAsFixed(2).padLeft(5, '0')}';
  }

  return seconds.toStringAsFixed(2);
}
