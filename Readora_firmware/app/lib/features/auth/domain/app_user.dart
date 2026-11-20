import 'package:material_ui/material_ui.dart' show ThemeMode;

enum UserRole { user, admin }

enum UserStatus { active, locked }

class UserStats {
  const UserStats({
    this.totalBooks = 0,
    this.finishedBooks = 0,
    this.totalReadingSec = 0,
    this.totalListeningSec = 0,
    this.entryCount = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
  });

  final int totalBooks,
      finishedBooks,
      totalReadingSec,
      totalListeningSec,
      entryCount,
      currentStreak,
      longestStreak;

  factory UserStats.fromMap(Map<String, dynamic> map) => UserStats(
    totalBooks: map['totalBooks'] as int? ?? 0,
    finishedBooks: map['finishedBooks'] as int? ?? 0,
    totalReadingSec: map['totalReadingSec'] as int? ?? 0,
    totalListeningSec: map['totalListeningSec'] as int? ?? 0,
    entryCount: map['entryCount'] as int? ?? 0,
    currentStreak: map['currentStreak'] as int? ?? 0,
    longestStreak: map['longestStreak'] as int? ?? 0,
  );

  Map<String, int> toMap() => {
    'totalBooks': totalBooks,
    'finishedBooks': finishedBooks,
    'totalReadingSec': totalReadingSec,
    'totalListeningSec': totalListeningSec,
    'entryCount': entryCount,
    'currentStreak': currentStreak,
    'longestStreak': longestStreak,
  };
}

class UserSettings {
  const UserSettings({
    this.autoPause = true,
    this.dailyGoalMinutes = 20,
    this.themeMode = ThemeMode.system,
    this.defaultDeviceId,
    this.reminderEnabled = false,
  });

  final bool autoPause, reminderEnabled;
  final int dailyGoalMinutes;
  final ThemeMode themeMode;
  final String? defaultDeviceId;

  factory UserSettings.fromMap(Map<String, dynamic> map) => UserSettings(
    autoPause: map['autoPause'] as bool? ?? true,
    dailyGoalMinutes: map['dailyGoalMinutes'] as int? ?? 20,
    themeMode: ThemeMode.values.byName(map['themeMode'] as String? ?? 'system'),
    defaultDeviceId: map['defaultDeviceId'] as String?,
    reminderEnabled: map['reminderEnabled'] as bool? ?? false,
  );

  Map<String, Object?> toMap() => {
    'autoPause': autoPause,
    'dailyGoalMinutes': dailyGoalMinutes,
    'themeMode': themeMode.name,
    'defaultDeviceId': defaultDeviceId,
    'reminderEnabled': reminderEnabled,
  };
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    this.photoUrl,
    this.lastActiveAt,
    this.createdAt,
    required this.role,
    required this.status,
    this.statusReason,
    required this.stats,
    required this.settings,
  });

  final String uid, displayName, email;
  final String? photoUrl, statusReason;
  final DateTime? lastActiveAt, createdAt;
  final UserRole role;
  final UserStatus status;
  final UserStats stats;
  final UserSettings settings;

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) => AppUser(
    uid: uid,
    displayName: map['displayName'] as String,
    email: map['email'] as String,
    photoUrl: map['photoUrl'] as String?,
    role: UserRole.values.byName(map['role'] as String),
    status: UserStatus.values.byName(map['status'] as String),
    statusReason: map['statusReason'] as String?,
    stats: UserStats.fromMap(map['stats'] as Map<String, dynamic>),
    settings: UserSettings.fromMap(map['settings'] as Map<String, dynamic>),
  );
}
