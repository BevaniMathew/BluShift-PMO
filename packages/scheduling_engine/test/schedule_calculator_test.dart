import 'package:scheduling_engine/scheduling_engine.dart';
import 'package:test/test.dart';

void main() {
  const calculator = ScheduleCalculator();

  test('successor starts after dependency finishes', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'build',
        durationDays: 5,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'test',
        durationDays: 2,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['build'],
      ),
    ]);

    expect(result.tasks['build']!.end, DateTime(2026, 9, 25));
    expect(result.tasks['test']!.start, DateTime(2026, 9, 28));
    expect(result.tasks['test']!.end, DateTime(2026, 9, 29));
    expect(result.projectEnd, DateTime(2026, 9, 29));
  });

  test('latest of multiple dependencies controls start', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'short',
        durationDays: 2,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'long',
        durationDays: 4,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'merge',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['short', 'long'],
      ),
    ]);

    expect(result.tasks['merge']!.start, DateTime(2026, 9, 25));
  });

  test('dependency cycles are rejected', () {
    expect(
      () => calculator.calculate([
        ScheduleTaskInput(
          id: 'a',
          durationDays: 1,
          manualStart: DateTime(2026, 9, 21),
          dependencyIds: const ['b'],
        ),
        ScheduleTaskInput(
          id: 'b',
          durationDays: 1,
          manualStart: DateTime(2026, 9, 21),
          dependencyIds: const ['a'],
        ),
      ]),
      throwsA(isA<ScheduleValidationException>()),
    );
  });

  test('parent rolls up children and can be a dependency', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'build',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'frontend',
        parentId: 'build',
        durationDays: 3,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'integration',
        parentId: 'build',
        durationDays: 2,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['frontend'],
      ),
      ScheduleTaskInput(
        id: 'uat',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['build'],
      ),
    ]);

    expect(result.tasks['build']!.start, DateTime(2026, 9, 21));
    expect(result.tasks['build']!.end, DateTime(2026, 9, 25));
    expect(result.tasks['uat']!.start, DateTime(2026, 9, 28));
  });

  test('milestone has the same start and end', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'go-live',
        durationDays: 0,
        manualStart: DateTime(2026, 10, 1),
        isMilestone: true,
      ),
    ]);

    expect(result.tasks['go-live']!.start, DateTime(2026, 10, 1));
    expect(result.tasks['go-live']!.end, DateTime(2026, 10, 1));
  });

  test('effective completion moves dependent work', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'build',
        durationDays: 5,
        manualStart: DateTime(2026, 9, 21),
        effectiveEnd: DateTime(2026, 9, 30),
      ),
      ScheduleTaskInput(
        id: 'uat',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['build'],
      ),
    ]);

    expect(result.tasks['build']!.end, DateTime(2026, 9, 30));
    expect(result.tasks['uat']!.start, DateTime(2026, 10, 1));
  });

  test('effective early completion can pull dependent work forward', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'build',
        durationDays: 5,
        manualStart: DateTime(2026, 9, 21),
        effectiveEnd: DateTime(2026, 9, 23),
      ),
      ScheduleTaskInput(
        id: 'uat',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['build'],
      ),
    ]);

    expect(result.tasks['uat']!.start, DateTime(2026, 9, 24));
  });

  test('another later dependency masks an early finish', () {
    final result = calculator.calculate([
      ScheduleTaskInput(
        id: 'early',
        durationDays: 5,
        manualStart: DateTime(2026, 9, 21),
        effectiveEnd: DateTime(2026, 9, 23),
      ),
      ScheduleTaskInput(
        id: 'later',
        durationDays: 7,
        manualStart: DateTime(2026, 9, 21),
      ),
      ScheduleTaskInput(
        id: 'merge',
        durationDays: 1,
        manualStart: DateTime(2026, 9, 21),
        dependencyIds: const ['early', 'later'],
      ),
    ]);

    expect(result.tasks['merge']!.start, DateTime(2026, 9, 30));
  });
}
