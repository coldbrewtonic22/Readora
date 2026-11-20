({int current, int longest}) computeStreak(Set<String> dates, DateTime today) {
  final lastDay = DateTime.utc(today.year, today.month, today.day);
  final sorted =
      dates
          .map(DateTime.tryParse)
          .nonNulls
          .map((date) => DateTime.utc(date.year, date.month, date.day))
          .where((date) => !date.isAfter(lastDay))
          .toList()
        ..sort();
  var longest = 0;
  var run = 0;
  DateTime? previous;
  for (final date in sorted) {
    final day = DateTime.utc(date.year, date.month, date.day);
    run = previous == null || day.difference(previous).inDays != 1
        ? 1
        : run + 1;
    if (run > longest) longest = run;
    previous = day;
  }
  var cursor = DateTime.utc(today.year, today.month, today.day);
  if (!dates.contains(_dateKey(cursor))) {
    cursor = cursor.subtract(const Duration(days: 1));
  }
  var current = 0;
  while (dates.contains(_dateKey(cursor))) {
    current++;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return (current: current, longest: longest);
}

String _dateKey(DateTime day) => day.toIso8601String().split('T').first;
