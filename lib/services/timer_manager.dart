import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum ActiveTimerPhase { ready, running, paused, resting, restPaused, finished }

class TimerAssignment {
  final String name;
  final double? targetTime;

  const TimerAssignment({required this.name, this.targetTime});
}

class ActiveTimer {
  final String id;
  final String label;
  final String workoutName;
  final String exerciseName;
  final double seconds;
  final double? restSeconds;
  final List<TimerAssignment> assignments;

  ActiveTimerPhase phase;
  int readyTicks;
  final int totalTicks;
  int remainingTicks;
  final int restTotalTicks;
  int restRemainingTicks;
  int lastBeepSecond = 0;
  int restLastBeepSecond = 0;

  ActiveTimer({
    required this.id,
    required this.label,
    required this.workoutName,
    required this.exerciseName,
    required this.seconds,
    required this.restSeconds,
    required this.totalTicks,
    required this.restTotalTicks,
    this.assignments = const [],
  })  : phase = ActiveTimerPhase.ready,
        readyTicks = 30,
        remainingTicks = totalTicks,
        restRemainingTicks = restTotalTicks;

  double get remaining => remainingTicks / 10;
  double get restRemaining => restRemainingTicks / 10;
  bool get isFinished => phase == ActiveTimerPhase.finished;
}

/// App-wide manager for concurrent work and rest countdown timers.
class TimerManager extends ChangeNotifier {
  TimerManager({this.onBeep, this.autoTick = true});

  static final TimerManager instance = TimerManager();

  final VoidCallback? onBeep;
  final bool autoTick;
  final List<ActiveTimer> timers = [];

  Timer? _ticker;
  AudioPlayer? _player;
  int _nextId = 1;

  ActiveTimer start({
    required String label,
    required String workoutName,
    required String exerciseName,
    required double seconds,
    double? restSeconds,
    List<TimerAssignment> assignments = const [],
  }) {
    final timer = ActiveTimer(
      id: 'timer-${_nextId++}',
      label: label,
      workoutName: workoutName,
      exerciseName: exerciseName,
      seconds: seconds,
      restSeconds: restSeconds,
      assignments: assignments,
      totalTicks: (seconds * 10).round(),
      restTotalTicks: ((restSeconds ?? 0) * 10).round(),
    );

    timers.add(timer);
    _beep();
    if (autoTick) {
      _ensureTicker();
    }
    notifyListeners();

    return timer;
  }

  void pause(String id) {
    final timer = _find(id);
    if (timer == null) {
      return;
    }

    if (timer.phase == ActiveTimerPhase.running) {
      timer.phase = ActiveTimerPhase.paused;
    } else if (timer.phase == ActiveTimerPhase.resting) {
      timer.phase = ActiveTimerPhase.restPaused;
    }

    _syncTicker();
    notifyListeners();
  }

  void resume(String id) {
    final timer = _find(id);
    if (timer == null) {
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

  void remove(String id) {
    timers.removeWhere((timer) => timer.id == id);
    _syncTicker();
    notifyListeners();
  }

  void clearFinished() {
    timers.removeWhere((timer) => timer.isFinished);
    notifyListeners();
  }

  /// Stop and remove every timer, for example on logout or session expiry.
  void clearAll() {
    _stopTicker();
    timers.clear();
    notifyListeners();
  }

  bool get hasActiveTimers =>
      timers.any((timer) => timer.phase != ActiveTimerPhase.finished);

  @visibleForTesting
  void tick() {
    if (timers.isEmpty) {
      _stopTicker();
      return;
    }

    for (final timer in List<ActiveTimer>.of(timers)) {
      _advance(timer);
    }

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
          if (timer.restTotalTicks > 0) {
            timer.phase = ActiveTimerPhase.resting;
            timer.restRemainingTicks = timer.restTotalTicks;
            timer.restLastBeepSecond = 0;
          } else {
            timer.phase = ActiveTimerPhase.finished;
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
          timer.phase = ActiveTimerPhase.finished;
          _beep();
        }
      case ActiveTimerPhase.paused:
      case ActiveTimerPhase.restPaused:
      case ActiveTimerPhase.finished:
        break;
    }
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
    final needsTick = timers.any(
      (timer) =>
          timer.phase == ActiveTimerPhase.ready ||
          timer.phase == ActiveTimerPhase.running ||
          timer.phase == ActiveTimerPhase.resting,
    );

    if (needsTick && autoTick) {
      _ensureTicker();
    } else if (!needsTick) {
      _stopTicker();
    }
  }

  ActiveTimer? _find(String id) {
    for (final timer in timers) {
      if (timer.id == id) {
        return timer;
      }
    }
    return null;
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
