import 'package:scheduling_engine/scheduling_engine.dart';
import 'package:test/test.dart';

void main() {
  const calendar = WorkingDayCalendar();

  test('one-day task starts and ends on the same day', () {
    final monday = DateTime(2026, 9, 7);

    expect(
      calendar.endDate(start: monday, durationDays: 1),
      DateTime(2026, 9, 7),
    );
  });

  test('task duration skips weekends', () {
    final friday = DateTime(2026, 9, 11);

    expect(
      calendar.endDate(start: friday, durationDays: 2),
      DateTime(2026, 9, 14),
    );
  });

  test('successor starts on the next working day', () {
    final friday = DateTime(2026, 9, 11);

    expect(calendar.nextWorkingDay(friday), DateTime(2026, 9, 14));
  });

  test('negative working-day offsets are rejected', () {
    expect(
      () => calendar.addWorkingDays(DateTime(2026, 9, 7), -1),
      throwsArgumentError,
    );
  });
}
