import 'package:flutter/material.dart';

import '../services/timer_manager.dart';

class AthleteWorkoutScreen extends StatelessWidget {
  const AthleteWorkoutScreen({
    super.key,
    required this.plan,
    required this.workout,
  });

  final Map<String, dynamic> plan;
  final Map<String, dynamic> workout;

  @override
  Widget build(BuildContext context) {
    final exercises = _list(workout['exercises']);
    final eventName = _text(plan['eventName'], fallback: 'Training');
    final workoutName = _text(workout['name'], fallback: 'Workout');

    return Scaffold(
      appBar: AppBar(title: Text(workoutName)),
      body: AnimatedBuilder(
        animation: TimerManager.instance,
        builder: (context, _) {
          final timer = TimerManager.instance.activeTimer;
          final timedExercises = _timedExercises(exercises);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (timer != null) ...[
                _timerCard(context, timer),
                const SizedBox(height: 16),
              ],
              _headerCard(context, eventName, workout, timedExercises),
              const SizedBox(height: 16),
              if (exercises.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No exercises are attached to this workout.'),
                  ),
                )
              else
                ...exercises.map(
                  (exercise) =>
                      _exerciseCard(context, exercise, timer, timedExercises),
                ),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _timerCard(BuildContext context, ActiveTimer timer) {
    final theme = Theme.of(context);
    final finished = timer.isFinished;
    final remaining = timer.isResting ? timer.restRemaining : timer.remaining;
    final phaseLabel = _phaseLabel(timer.phase);
    final resting = timer.isResting;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  finished ? 'Workout Complete' : 'Workout Timer',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withAlpha(180),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  finished ? 'Done' : (resting ? 'Rest' : phaseLabel),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (finished)
            Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Nice work — all sets and reps are complete.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            )
          else ...[
            Text(
              _clock(remaining),
              style: theme.textTheme.displayLarge?.copyWith(
                fontWeight: FontWeight.bold,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: resting
                    ? theme.colorScheme.onPrimaryContainer.withAlpha(200)
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              resting ? 'Rest · ${timer.exercise.name}' : timer.exercise.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Exercise ${timer.exerciseIndex + 1} of ${timer.exercises.length}'
              ' · Set ${timer.currentSet} of ${timer.exercise.sets < 1 ? 1 : timer.exercise.sets}'
              ' · Rep ${timer.currentRep} of ${timer.exercise.reps < 1 ? 1 : timer.exercise.reps}',
              style: theme.textTheme.bodyMedium,
            ),
            if (resting) ...[
              const SizedBox(height: 4),
              Text(
                'Rest ends in ${_clock(remaining)} — next rep starts automatically.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              if (!finished)
                FilledButton.icon(
                  onPressed: () {
                    if (timer.isPaused) {
                      TimerManager.instance.resume(timer.id);
                    } else {
                      TimerManager.instance.pause(timer.id);
                    }
                  },
                  icon: Icon(timer.isPaused ? Icons.play_arrow : Icons.pause),
                  label: Text(timer.isPaused ? 'Resume' : 'Pause'),
                ),
              if (!finished) const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: () => TimerManager.instance.remove(timer.id),
                icon: Icon(finished ? Icons.close : Icons.stop),
                label: Text(finished ? 'Dismiss' : 'End Workout'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerCard(
    BuildContext context,
    String eventName,
    Map<String, dynamic> workout,
    List<Map<String, dynamic>> timedExercises,
  ) {
    final theme = Theme.of(context);
    final first = timedExercises.isNotEmpty ? timedExercises.first : null;
    final target = _number(first?['targetTime']);
    final rest = _number(first?['restMinutes']);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0B2B52), Color(0xFF0866E7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eventName,
            style: theme.textTheme.labelLarge?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(
            _text(workout['name'], fallback: 'Workout'),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (_text(workout['scheduledDate']).isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Scheduled ${_text(workout['scheduledDate'])}',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          if (first != null) ...[
            const SizedBox(height: 14),
            Text(
              'First set target ${_clock(target)}'
              '${rest == null ? '' : ' · rest ${_formatRest(rest)}'}',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0B2B52),
              ),
              onPressed: timedExercises.isEmpty
                  ? null
                  : () => _startWorkout(timedExercises),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Workout'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _exerciseCard(
    BuildContext context,
    Map<String, dynamic> exercise,
    ActiveTimer? timer,
    List<Map<String, dynamic>> timedExercises,
  ) {
    final theme = Theme.of(context);
    final target = _number(exercise['targetTime']);
    final rest = _number(exercise['restMinutes']);
    final sets = _text(exercise['sets']);
    final reps = _text(exercise['reps']);
    final distance = _text(exercise['distance']);
    final notes = _text(exercise['notes']);

    final timedIndex = timedExercises.indexWhere(
      (item) => identical(item, exercise),
    );
    final isCurrent =
        timer != null && !timer.isFinished && timedIndex == timer.exerciseIndex;
    final isDone =
        timer != null &&
        timedIndex >= 0 &&
        (timer.isFinished || timedIndex < timer.exerciseIndex);
    final currentSet = timer?.currentSet ?? 1;
    final currentRep = timer?.currentRep ?? 1;
    final currentTimer = isCurrent ? timer : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: isCurrent
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
      ),
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (isDone)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(Icons.check_circle, color: Colors.green),
                    ),
                  Expanded(
                    child: Text(
                      _text(exercise['name'], fallback: 'Exercise'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (target != null)
                    Text(
                      _clock(target),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                [
                  if (sets.isNotEmpty) '$sets sets',
                  if (reps.isNotEmpty) '$reps reps',
                  if (distance.isNotEmpty) '$distance m',
                  if (rest != null) 'rest ${_formatRest(rest)}',
                ].join(' · '),
                style: theme.textTheme.bodySmall,
              ),
              if (currentTimer != null) ...[
                const SizedBox(height: 6),
                Text(
                  'In progress · Set $currentSet of ${currentTimer.exercise.sets < 1 ? 1 : currentTimer.exercise.sets}'
                  ' · Rep $currentRep of ${currentTimer.exercise.reps < 1 ? 1 : currentTimer.exercise.reps}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(notes, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _startWorkout(List<Map<String, dynamic>> timedExercises) {
    final sessionExercises = <WorkoutExerciseTimer>[];

    for (final exercise in timedExercises) {
      final target = _number(exercise['targetTime']);
      if (target == null || target <= 0) {
        continue;
      }
      final restMinutes = _number(exercise['restMinutes']) ?? 0;
      sessionExercises.add(
        WorkoutExerciseTimer(
          name: _text(exercise['name'], fallback: 'Exercise'),
          targetSeconds: target,
          sets: _int(exercise['sets']),
          reps: _int(exercise['reps']),
          restSeconds: restMinutes > 0 ? restMinutes * 60 : 0,
        ),
      );
    }

    if (sessionExercises.isEmpty) {
      return;
    }

    TimerManager.instance.startWorkout(
      workoutName: _text(workout['name'], fallback: 'Workout'),
      exercises: sessionExercises,
    );
  }

  static List<Map<String, dynamic>> _timedExercises(
    List<Map<String, dynamic>> exercises,
  ) {
    return exercises.where((exercise) {
      final target = _number(exercise['targetTime']);
      return target != null && target > 0;
    }).toList();
  }

  static int _int(Object? value) {
    final parsed = _number(value);
    if (parsed == null || parsed < 1) {
      return 1;
    }
    return parsed.round();
  }

  static List<Map<String, dynamic>> _list(Object? value) {
    if (value is List) {
      return value
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return [];
  }

  static String _text(Object? value, {String fallback = ''}) {
    final text = value?.toString() ?? '';
    return text.isEmpty ? fallback : text;
  }

  static double? _number(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '');
  }

  static String _formatRest(double minutes) {
    return minutes == minutes.round()
        ? '${minutes.round()} min'
        : '${minutes.toStringAsFixed(1)} min';
  }

  static String _phaseLabel(ActiveTimerPhase phase) {
    switch (phase) {
      case ActiveTimerPhase.ready:
        return 'Ready';
      case ActiveTimerPhase.running:
        return 'Work';
      case ActiveTimerPhase.paused:
        return 'Paused';
      case ActiveTimerPhase.resting:
        return 'Rest';
      case ActiveTimerPhase.restPaused:
        return 'Rest paused';
      case ActiveTimerPhase.finished:
        return 'Done';
    }
  }

  static String _clock(double? seconds) {
    if (seconds == null || seconds <= 0) {
      return '—';
    }
    final tenths = (seconds * 10).round();
    final minutes = tenths ~/ 600;
    final secs = (tenths % 600) / 10;
    return '$minutes:${secs.toStringAsFixed(1).padLeft(4, '0')}';
  }
}
