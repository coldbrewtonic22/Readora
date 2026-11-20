import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/application/auth_providers.dart';

final recentSearchesProvider =
    AsyncNotifierProvider<RecentSearches, List<String>>(RecentSearches.new);

class RecentSearches extends AsyncNotifier<List<String>> {
  final _storage = SharedPreferencesAsync();
  String get _key =>
      'readora.recent_searches.${ref.read(currentUidProvider) ?? "preview"}';
  Future<void> _pending = Future.value();

  @override
  Future<List<String>> build() async {
    ref.watch(currentUidProvider);
    try {
      return await _storage.getStringList(_key) ?? const [];
    } on Exception {
      return const [];
    }
  }

  Future<void> record(String query) {
    final term = query.trim();
    if (term.isEmpty) return Future.value();
    final key = _key;
    _pending = _pending.then((_) async {
      if (!ref.mounted || key != _key) return;
      final previous = state.value ?? await future;
      if (!ref.mounted || key != _key) return;
      final next = [
        term,
        ...previous.where((e) => e.toLowerCase() != term.toLowerCase()),
      ].take(10).toList();
      state = AsyncData(next);
      try {
        await _storage.setStringList(key, next);
      } on Exception {
        // Keep this session's searches usable if device storage is unavailable.
      }
    });
    return _pending;
  }
}
