class FamilyLink {
  const FamilyLink(
    this.childId,
    this.parentId,
    this.id,
    this.childName,
    this.parentName,
  );

  final String childId;
  final String parentId;
  final String id;
  final String childName;
  final String parentName;
}

class FamilyReminder {
  const FamilyReminder({
    required this.id,
    required this.authorId,
    required this.linkId,
    required this.hour,
    required this.minute,
    required this.days,
    required this.text,
    required this.version,
    required this.ackVersion,
    required this.exact,
  });

  final String id;
  final String authorId;
  final String? linkId;
  final int hour;
  final int minute;
  final int days;
  final String text;
  final int version;
  final int ackVersion;
  final bool? exact;

  bool get synced => version == ackVersion;

  Map<String, Object?> toAlarm() => {
    'id': id,
    'hour': hour,
    'minute': minute,
    'days': days,
    'text': text,
  };
}

enum FamilyReportPeriod { day, month, quarter }

class FamilyReport {
  const FamilyReport({
    required this.seconds,
    required this.count,
    required this.present,
    required this.timeZone,
    required this.days,
    required this.intervals,
  });

  factory FamilyReport.fromJson(Map<String, dynamic> data) => FamilyReport(
    seconds: data['seconds'] as int,
    count: data['visitCount'] as int,
    present: data['current'] as bool,
    timeZone: data['timeZone'] as String,
    days: (data['days'] as List).cast<Map<String, dynamic>>(),
    intervals: (data['intervals'] as List).cast<Map<String, dynamic>>(),
  );

  final int seconds;
  final int count;
  final bool present;
  final String timeZone;
  final List<Map<String, dynamic>> days;
  final List<Map<String, dynamic>> intervals;
}
