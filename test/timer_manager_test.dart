import 'package:flutter_test/flutter_test.dart';
import 'package:ob_athlete/services/timer_manager.dart';

void main() {
  TimerManager createManager() => TimerManager(onBeep: () {}, autoTick: false);

  void advance(TimerManager manager, int ticks) {
    for (var i = 0; i < ticks; i++) {
      manager.tick();
    }
  }

  test('only one timer can run at a time', () {
    final manager = createManager();
    manager.startWorkout(
      workoutName: 'First',
      exercises: const [
        WorkoutExerciseTimer(
          name: 'Sprint',
          targetSeconds: 2,
          sets: 1,
          reps: 1,
          restSeconds: 1,
        ),
      ],
    );
    final first = manager.activeTimer;
    expect(first, isNotNull);

    manager.startWorkout(
      workoutName: 'Second',
      exercises: const [
        WorkoutExerciseTimer(
          name: 'Hurdles',
          targetSeconds: 3,
          sets: 1,
          reps: 1,
          restSeconds: 1,
        ),
      ],
    );

    expect(manager.timers.length, 1);
    expect(manager.activeTimer!.id, isNot(first!.id));
    expect(manager.activeTimer!.workoutName, 'Second');
  });

  test('rest starts automatically between reps and sets then finishes', () {
    final manager = createManager();
    manager.startWorkout(
      workoutName: 'Session',
      exercises: const [
        WorkoutExerciseTimer(
          name: 'Sprint',
          targetSeconds: 1,
          sets: 2,
          reps: 2,
          restSeconds: 1,
        ),
      ],
    );
    final timer = manager.activeTimer!;

    expect(timer.phase, ActiveTimerPhase.ready);
    expect(timer.currentSet, 1);
    expect(timer.currentRep, 1);

    advance(manager, 30);
    expect(timer.phase, ActiveTimerPhase.running);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.resting);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.running);
    expect(timer.currentSet, 1);
    expect(timer.currentRep, 2);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.resting);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.running);
    expect(timer.currentSet, 2);
    expect(timer.currentRep, 1);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.resting);
    advance(manager, 10);
    expect(timer.currentSet, 2);
    expect(timer.currentRep, 2);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.resting);
    advance(manager, 10);

    expect(timer.phase, ActiveTimerPhase.finished);
    expect(timer.isFinished, isTrue);
  });

  test('workout flows to the next exercise in order', () {
    final manager = createManager();
    manager.startWorkout(
      workoutName: 'Session',
      exercises: const [
        WorkoutExerciseTimer(
          name: 'First',
          targetSeconds: 1,
          sets: 1,
          reps: 1,
          restSeconds: 1,
        ),
        WorkoutExerciseTimer(
          name: 'Second',
          targetSeconds: 2,
          sets: 1,
          reps: 2,
          restSeconds: 0,
        ),
      ],
    );
    final timer = manager.activeTimer!;

    advance(manager, 30 + 10);
    expect(timer.phase, ActiveTimerPhase.resting);

    advance(manager, 10);
    expect(timer.phase, ActiveTimerPhase.running);
    expect(timer.exerciseIndex, 1);
    expect(timer.exercise.name, 'Second');
    expect(timer.currentSet, 1);
    expect(timer.currentRep, 1);

    advance(manager, 20);
    expect(timer.currentRep, 2);
    expect(timer.phase, ActiveTimerPhase.running);

    advance(manager, 20);
    expect(timer.phase, ActiveTimerPhase.finished);
  });

  test('pause and resume keep progress', () {
    final manager = createManager();
    manager.startWorkout(
      workoutName: 'Session',
      exercises: const [
        WorkoutExerciseTimer(
          name: 'Sprint',
          targetSeconds: 2,
          sets: 1,
          reps: 2,
          restSeconds: 1,
        ),
      ],
    );
    final timer = manager.activeTimer!;

    advance(manager, 30 + 5);
    managementCheck(timer);
    manager.pause();
    expect(timer.phase, ActiveTimerPhase.paused);

    final before = timer.remainingTicks;
    advance(manager, 10);
    expect(timer.remainingTicks, before);

    manager.resume();
    expect(timer.phase, ActiveTimerPhase.running);
  });
}

void managementCheck(ActiveTimer timer) {
  expect(timer.phase, ActiveTimerPhase.running);
}
