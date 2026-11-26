import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../books/domain/book.dart';
import '../domain/audio_book_data.dart';

final librivoxProvider = Provider<LibrivoxClient>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return LibrivoxClient(
    client,
    loadSuggestedCatalog: () {
      return rootBundle.loadString('assets/audio/librivox_suggestions.json');
    },
  );
});

final audioPositionCacheProvider = Provider<AudioPositionCache>(
  (_) => AudioPositionCache(SharedPreferencesAsync()),
);

class AudioPositionCache {
  AudioPositionCache(this._preferences);

  final SharedPreferencesAsync _preferences;

  String _key(String uid, String bookId) =>
      'readora.audio.position/${Uri.encodeComponent(uid)}/${Uri.encodeComponent(bookId)}';

  Future<AudioPosition?> load(String uid, String bookId) async {
    final value = await _preferences.getString(_key(uid, bookId));
    if (value == null) return null;
    try {
      final data = jsonDecode(value) as Map<String, dynamic>;
      return AudioPosition(
        data['track'] as int,
        Duration(seconds: data['seconds'] as int),
        (data['speed'] as num).toDouble(),
        DateTime.fromMillisecondsSinceEpoch(data['savedAt'] as int),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> save(String uid, String bookId, AudioPosition position) =>
      _preferences.setString(
        _key(uid, bookId),
        jsonEncode({
          'track': position.track,
          'seconds': position.position.inSeconds,
          'speed': position.speed,
          'savedAt': position.savedAt.millisecondsSinceEpoch,
        }),
      );
}

class AudioPosition {
  const AudioPosition(this.track, this.position, this.speed, this.savedAt);
  final int track;
  final Duration position;
  final double speed;
  final DateTime savedAt;

  bool isNewerThan(AudioBookData cloud) =>
      cloud.lastPlayedAt == null || savedAt.isAfter(cloud.lastPlayedAt!);
}

final audioProgressRepositoryProvider = Provider<AudioProgressRepository>((
  ref,
) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null) throw const AppException(AppStrings.setupPending);
  return AudioProgressRepository(FirebaseFirestore.instance, uid);
});

class LibrivoxClient {
  LibrivoxClient(
    this._client, {
    this.parseRss = _parseRss,
    this.loadSuggestedCatalog,
  });
  final http.Client _client;
  final Future<List<Map<Object?, Object?>>> Function(String) parseRss;
  final Future<String> Function()? loadSuggestedCatalog;

  static Future<List<Map<Object?, Object?>>> _parseRss(String body) async {
    const channel = MethodChannel('readora/librivox_rss');
    return (await channel.invokeListMethod<Map<Object?, Object?>>(
          'parse',
          body,
        )) ??
        const [];
  }

  static const suggestedTitles = [
    'War and Peace',
    'Crime and Punishment',
    'The Brothers Karamazov',
    'The Idiot',
    'White Nights and Other Stories',
    'Wuthering Heights',
    "Nobody's Boy",
  ];

  Future<List<BookDraft>> suggestions() async {
    if (loadSuggestedCatalog case final load?) {
      return _decodeBooks(await load());
    }
    final results = await Future.wait(
      suggestedTitles.map((title) async {
        try {
          final matches = await search(title);
          final exact = matches.where(
            (book) => book.title.trim().toLowerCase() == title.toLowerCase(),
          );
          return (
            book: exact.firstOrNull ?? matches.firstOrNull,
            failed: false,
          );
        } on Exception {
          return (book: null, failed: true);
        }
      }),
    );
    if (results.every((result) => result.failed)) {
      throw const AppException(AppStrings.audioNetworkError);
    }
    final distinct = <String?>{};
    return [
      for (final result in results)
        if (result.book case final book?)
          if (distinct.add(book.audio?.librivoxId)) book,
    ];
  }

  Future<List<BookDraft>> search(String query, {bool author = false}) async {
    final term = query.trim();
    Future<http.Response> request(String filter) => _client
        .get(
          Uri.https('librivox.org', '/api/feed/audiobooks/', {
            'format': 'json',
            'extended': '1',
            'coverart': '1',
            'limit': '25',
            if (filter.isNotEmpty) (author ? 'author' : 'title'): filter,
          }),
        )
        .timeout(const Duration(seconds: 15));
    var response = await request(term);
    String? fullAuthor;
    if (response.statusCode == 404 && author && !term.startsWith('^')) {
      final words = term.split(RegExp(r'\s+'));
      if (words.length > 1) {
        fullAuthor = normalizeVi(words.join(' '));
        response = await request(words.last);
      }
    }
    if (response.statusCode == 404 &&
        !author &&
        term.isNotEmpty &&
        !term.startsWith('^')) {
      // LibriVox stores some editions with suffixes or omits initial articles.
      final articleless = term.replaceFirst(
        RegExp(r'^(the|an?)\s+', caseSensitive: false),
        '',
      );
      final ampersand = term.replaceAll(
        RegExp(r'\s+and\s+', caseSensitive: false),
        ' & ',
      );
      for (final prefix in {term, articleless, ampersand}) {
        response = await request('^$prefix');
        if (response.statusCode != 404) break;
      }
    }
    if (response.statusCode == 404) return const [];
    if (response.statusCode != 200) {
      throw const AppException(AppStrings.audioNetworkError);
    }
    return _decodeBooks(
      utf8.decode(response.bodyBytes),
      fullAuthor: fullAuthor,
    );
  }

  Future<List<BookDraft>> _decodeBooks(
    String body, {
    String? fullAuthor,
  }) async {
    final data = jsonDecode(body);
    if (data is! Map<String, dynamic> || data['books'] is! List) {
      return const [];
    }
    final books = <BookDraft>[];
    for (final raw
        in (data['books'] as List).whereType<Map<String, dynamic>>()) {
      if (fullAuthor != null &&
          !_authorNames(raw).any((name) => normalizeVi(name) == fullAuthor)) {
        continue;
      }
      if (await _book(raw) case final book?) books.add(book);
    }
    return books;
  }

  static List<Map<String, dynamic>> _rows(Object? value) => switch (value) {
    List values => values.whereType<Map<String, dynamic>>().toList(),
    Map values => values.values.whereType<Map<String, dynamic>>().toList(),
    _ => [],
  };

  static Iterable<String> _authorNames(Map<String, dynamic> raw) =>
      _rows(raw['authors'])
          .map(
            (person) => [
              person['first_name'],
              person['last_name'],
            ].whereType<String>().join(' ').trim(),
          )
          .where((name) => name.isNotEmpty);

  Future<BookDraft?> _book(Map<String, dynamic> raw) async {
    final id = raw['id']?.toString();
    final title = raw['title'];
    if (id == null || title is! String || title.trim().isEmpty) return null;
    final sections = _rows(raw['sections']);
    int? sectionNumber(Map<String, dynamic> row) =>
        int.tryParse(row['section_number']?.toString() ?? '');
    if (sections.every((section) => sectionNumber(section) != null)) {
      sections.sort((a, b) => sectionNumber(a)!.compareTo(sectionNumber(b)!));
    }
    var tracks = [
      for (final (index, section) in sections.indexed)
        if (_secure(section['listen_url']) case final url?)
          AudioTrack(
            title: _trackTitle(section['title'], index),
            durationSec: _duration(section['playtime']),
            url: url,
          ),
    ];
    if (tracks.isEmpty || tracks.length != sections.length) {
      final rss = _secure(raw['url_rss']);
      if (rss != null) {
        final fallback = await _rssTracks(Uri.parse(rss));
        if (fallback.isNotEmpty) tracks = fallback;
      }
    }
    if (tracks.isEmpty || tracks.length > 500) return null;
    return BookDraft(
      title: title,
      authors: _authorNames(raw).toList(),
      coverUrl: _secure(raw['coverart_thumbnail'] ?? raw['coverart_jpg']),
      language: raw['language'] as String?,
      format: BookFormat.audio,
      source: BookSource.librivox,
      audio: AudioBookData(source: 'librivox', librivoxId: id, tracks: tracks),
    );
  }

  Future<List<AudioTrack>> _rssTracks(Uri start) async {
    try {
      var uri = start;
      for (var redirects = 0; redirects <= 3; redirects++) {
        final request = http.Request('GET', uri)..followRedirects = false;
        final response = await _client
            .send(request)
            .timeout(const Duration(seconds: 10));
        final location = response.headers['location'];
        if (response.statusCode >= 300 &&
            response.statusCode < 400 &&
            location != null) {
          await response.stream.drain<void>().timeout(
            const Duration(seconds: 10),
          );
          uri = uri.resolve(location);
          if (!uri.isScheme('https') || !uri.hasAuthority) return const [];
          continue;
        }
        if (response.statusCode != 200) {
          await response.stream.drain<void>().timeout(
            const Duration(seconds: 10),
          );
          return const [];
        }
        final body = await response.stream
            .timeout(const Duration(seconds: 10))
            .fold<List<int>>([], (bytes, chunk) {
              if (bytes.length + chunk.length > 4 * 1024 * 1024) {
                throw const FormatException('LibriVox feed exceeds size limit');
              }
              return bytes..addAll(chunk);
            });
        final items = await parseRss(utf8.decode(body));
        return [
          for (final (index, item) in items.indexed)
            if (_secure(item['url']) case final url?)
              AudioTrack(
                title: _trackTitle(item['title'], index),
                durationSec: _duration(item['duration']),
                url: url,
              ),
        ];
      }
    } on Exception {
      // API sections can still be used when an individual feed is unavailable.
    }
    return const [];
  }

  static String _trackTitle(Object? value, int index) =>
      value is String && value.trim().isNotEmpty
      ? value.trim()
      : '${AppStrings.audioTrack} ${index + 1}';

  static int _duration(Object? value) {
    final items = value
        ?.toString()
        .trim()
        .split(':')
        .map(int.tryParse)
        .toList();
    if (items == null ||
        items.length > 3 ||
        items.any((item) => item == null || item < 0)) {
      return 0;
    }
    return items.fold(0, (seconds, item) => seconds * 60 + item!);
  }

  static String? _secure(Object? value) {
    if (value is! String) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        !uri.hasAuthority ||
        !['http', 'https'].contains(uri.scheme)) {
      return null;
    }
    return uri.replace(scheme: 'https').toString();
  }
}

class AudioProgressRepository {
  AudioProgressRepository(FirebaseFirestore firestore, String uid)
    : _books = firestore.collection(FirestorePaths.books(uid));
  final CollectionReference<Map<String, dynamic>> _books;

  Future<void> attachLocal(String bookId, AudioBookData replacement) =>
      _books.firestore.runTransaction((tx) async {
        final reference = _books.doc(bookId);
        final stored = (await tx.get(reference)).data();
        final raw = stored?['audio'];
        if (stored?['format'] != 'audio' ||
            raw is! Map<String, dynamic> ||
            raw['source'] != 'local' ||
            replacement.source != 'local' ||
            replacement.tracks.length != (raw['tracks'] as List).length) {
          throw const AppException(AppStrings.audioRelinkCount);
        }
        tx.update(reference, {
          'audio.tracks': replacement.tracks.indexed
              .map((item) => item.$2.toMap(item.$1))
              .toList(),
          'audio.localDeviceId': replacement.localDeviceId,
          'audio.totalSec': replacement.tracks.fold<int>(
            0,
            (total, track) => total + track.durationSec,
          ),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

  Future<void> save(
    String bookId,
    int track,
    Duration position,
    double speed,
  ) => _books.doc(bookId).update({
    'audio.currentTrack': track,
    'audio.positionSec': position.inSeconds,
    'audio.playbackSpeed': speed,
    'audio.lastPlayedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });
}

final localAudioImporterProvider = Provider<LocalAudioImporter>(
  (ref) => LocalAudioImporter(),
);

class LocalAudioImporter {
  Future<List<PlatformFile>> pick() async => FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['mp3', 'm4a', 'm4b', 'aac', 'ogg', 'wav'],
  );

  Future<int> duration(PlatformFile file) async {
    if (file.path case final path?) {
      const metadata = MethodChannel('readora/audio_metadata');
      return ((await metadata.invokeMethod<int>('durationMs', path)) ?? 0) ~/
          1000;
    }
    return 0;
  }

  Future<AudioBookData> copy(
    List<PlatformFile> files,
    List<String> names, {
    void Function(int completed, int total)? onProgress,
  }) async {
    if (files.isEmpty || files.length != names.length) {
      throw const AppException(AppStrings.catalogInvalid);
    }
    final root = await getApplicationDocumentsDirectory();
    final device = await deviceId();
    final caseId = _id();
    final folder = Directory('${root.path}/audio/$caseId');
    await folder.create(recursive: true);
    final tracks = <AudioTrack>[];
    const metadata = MethodChannel('readora/audio_metadata');
    try {
      for (final (index, file) in files.indexed) {
        final extension =
            RegExp(r'^[a-zA-Z0-9]{1,8}$').hasMatch(file.extension ?? '')
            ? '.${file.extension}'
            : '';
        final relative = '$caseId/$index$extension';
        final target = '${root.path}/audio/$relative';
        final copied = File(target);
        final sink = copied.openWrite();
        try {
          await sink.addStream(file.readAsByteStream());
        } finally {
          await sink.close();
        }
        if (await copied.length() == 0) {
          throw const AppException(AppStrings.audioUnavailable);
        }
        final durationMs = await metadata.invokeMethod<int>(
          'durationMs',
          target,
        );
        tracks.add(
          AudioTrack(
            title: names[index],
            fileName: relative,
            durationSec: (durationMs ?? 0) ~/ 1000,
          ),
        );
        onProgress?.call(index + 1, files.length);
      }
      return AudioBookData(
        source: 'local',
        localDeviceId: device,
        tracks: tracks,
      );
    } on Exception {
      await folder.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> discard(AudioBookData data, {bool strict = false}) async {
    final parent = data.tracks.firstOrNull?.fileName?.split('/').first;
    if (parent == null || !RegExp(r'^[a-f0-9]{24}$').hasMatch(parent)) return;
    try {
      final root = await getApplicationDocumentsDirectory();
      final folder = Directory('${root.path}/audio/$parent');
      if (await folder.exists()) await folder.delete(recursive: true);
    } on Exception {
      if (strict) rethrow;
    }
  }

  Future<String> deviceId() async {
    final preferences = SharedPreferencesAsync();
    final previous = await preferences.getString('readora.audio.device');
    if (previous != null) return previous;
    final id = _id();
    await preferences.setString('readora.audio.device', id);
    return id;
  }

  String _id() {
    final random = Random.secure();
    return List.generate(
      24,
      (_) => random.nextInt(16).toRadixString(16),
    ).join();
  }
}
