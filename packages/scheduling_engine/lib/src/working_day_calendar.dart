class WorkingDayCalendar {
  const WorkingDayCalendar();

  bool isWorkingDay(DateTime date) {
    return date.weekday >= DateTime.monday && date.weekday <= DateTime.friday;
  }

  DateTime normalize(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime nextWorkingDay(DateTime date) {
    var candidate = normalize(date).add(const Duration(days: 1));
    while (!isWorkingDay(candidate)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  DateTime addWorkingDays(DateTime start, int days) {
    if (days < 0) {
      throw ArgumentError.value(days, 'days', 'Must be zero or greater');
    }
    var result = normalize(start);
    var remaining = days;
    while (remaining > 0) {
      result = result.add(const Duration(days: 1));
      if (isWorkingDay(result)) remaining--;
    }
    return result;
  }

  DateTime endDate({required DateTime start, required int durationDays}) {
    if (durationDays < 1) {
      throw ArgumentError.value(
        durationDays,
        'durationDays',
        'A non-milestone task must last at least one day',
      );
    }
    return addWorkingDays(start, durationDays - 1);
  }

  int workingDaysInclusive(DateTime start, DateTime end) {
    final normalizedStart = normalize(start);
    final normalizedEnd = normalize(end);
    if (normalizedEnd.isBefore(normalizedStart)) {
      throw ArgumentError('End must not be before start');
    }
    var cursor = normalizedStart;
    var count = 0;
    while (!cursor.isAfter(normalizedEnd)) {
      if (isWorkingDay(cursor)) count++;
      cursor = cursor.add(const Duration(days: 1));
    }
    return count;
  }
}
