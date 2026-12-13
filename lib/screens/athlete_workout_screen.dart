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
          final timers = TimerManager.instance.timers;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _headerCard(context, eventName, workout),
              if (timers.isNotEmpty) ...[
                const SizedBox(height: 16),
                _timersCard(context, timers),
              ],
              const SizedBox(height: 16),
              if (exercises.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No exercises are attached to this workout.'),
                  ),
                )
              else
                ...exercises
                    .map((exercise) => _exerciseCard(context, exercise)),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _headerCard(
      BuildContext context, String eventName, Map<String, dynamic> workout) {
    final theme = Theme.of(context);
    final exercises = _list(workout['exercises']);
    final first = exercises.isNotEmpty ? exercises.first : null;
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
              onPressed: target == null ? null : () => _startExercise(first),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start Workout'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _timersCard(BuildContext context, List<ActiveTimer> timers) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Active Timers',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ...timers.map((timer) {
              final remaining = timer.phase == ActiveTimerPhase.resting ||
                      timer.phase == ActiveTimerPhase.restPaused
                  ? timer.restRemaining
                  : timer.remaining;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            timer.exerciseName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${_phaseLabel(timer.phase)} · ${_clock(remaining)}'
                            '${timer.restTotalTicks > 0 ? ' · rest ${_clock(timer.restSeconds)}' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (timer.phase == ActiveTimerPhase.running ||
                        timer.phase == ActiveTimerPhase.resting)
                      IconButton(
                        tooltip: 'Pause timer',
                        onPressed: () => TimerManager.instance.pause(timer.id),
                        icon: const Icon(Icons.pause),
                      )
                    else if (timer.phase == ActiveTimerPhase.paused ||
                        timer.phase == ActiveTimerPhase.restPaused)
                      IconButton(
                        tooltip: 'Resume timer',
                        onPressed: () => TimerManager.instance.resume(timer.id),
                        icon: const Icon(Icons.play_arrow),
                      )
                    else
                      IconButton(
                        tooltip: 'Remove timer',
                        onPressed: () => TimerManager.instance.remove(timer.id),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _exerciseCard(BuildContext context, Map<String, dynamic> exercise) {
    final theme = Theme.of(context);
    final target = _number(exercise['targetTime']);
    final rest = _number(exercise['restMinutes']);
    final sets = _text(exercise['sets']);
    final reps = _text(exercise['reps']);
    final distance = _text(exercise['distance']);
    final notes = _text(exercise['notes']);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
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
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(notes, style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed:
                    target == null ? null : () => _startExercise(exercise),
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Start'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _startExercise(Map<String, dynamic> exercise) {
    final target = _number(exercise['targetTime']);
    if (target == null || target <= 0) {
      return;
    }
    final restMinutes = _number(exercise['restMinutes']);
    TimerManager.instance.start(
      label: _text(exercise['name'], fallback: 'Exercise'),
      workoutName: _text(workout['name'], fallback: 'Workout'),
      exerciseName: _text(exercise['name'], fallback: 'Exercise'),
      seconds: target,
      restSeconds: restMinutes == null ? null : restMinutes * 60,
    );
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
        return 'Working';
      case ActiveTimerPhase.paused:
        return 'Paused';
      case ActiveTimerPhase.resting:
        return 'Resting';
      case ActiveTimerPhase.restPaused:
        return 'Rest paused';
      case ActiveTimerPhase.finished:
        return 'Finished';
    }
  }

  static String _clock(double? seconds) {
    if (seconds == null || seconds <= 0) {
      return '—';
    }
    final whole = seconds.floor();
    final minutes = whole ~/ 60;
    final remaining = whole % 60;
    final hundredths = ((seconds - whole) * 100).round();
    return '$minutes:${remaining.toString().padLeft(2, '0')}'
        '${hundredths > 0 ? '.${hundredths.toString().padLeft(2, '0')}' : ''}';
  }
}
