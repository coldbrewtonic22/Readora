import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/firebase/firestore_paths.dart';
import '../../../core/strings/app_strings.dart';
import '../../../core/utils/vi_normalizer.dart';
import '../../auth/application/auth_providers.dart';
import '../../offline/application/library_outbox.dart';

enum EntryType { quote, note }

enum NoteKind { during, sessionEnd, finalNote }

enum EntrySource { manual, ocr, audio }

class EntryAudioRef {
  const EntryAudioRef(this.trackIndex, this.trackTitle, this.positionSec);
  final int trackIndex, positionSec;
  final String trackTitle;

  Map<String, Object> toMap() => {
    'trackIndex': trackIndex,
    'trackTitle': trackTitle,
    'positionSec': positionSec,
  };

  factory EntryAudioRef.fromMap(Map<String, dynamic> value) => EntryAudioRef(
    value['trackIndex'] as int,
    value['trackTitle'] as String,
    value['positionSec'] as int,
  );
}

class EntryDraft {
  const EntryDraft({
    required this.type,
    required this.bookId,
    required this.content,
    this.noteKind,
    this.audioRef,
    this.reflection,
    this.sessionId,
    this.page,
    this.source = EntrySource.manual,
    this.tags = const [],
  });
  final EntryType type;
  final NoteKind? noteKind;
  final EntryAudioRef? audioRef;
  final String bookId, content;
  final String? reflection, sessionId;
  final int? page;
  final EntrySource source;
  final List<String> tags;

  Map<String, Object?> fields() {
    final text = toNfc(content.trim());
    final comment = toNfc(reflection?.trim() ?? '');
    if ((text.isEmpty && audioRef == null) ||
        text.runes.length > 10000 ||
        comment.runes.length > 4000) {
      throw const AppException(AppStrings.entriesInvalid);
    }
    return {
      'type': type.name,
      'noteKind': type == EntryType.quote
          ? null
          : switch (noteKind) {
              NoteKind.finalNote => 'final',
              NoteKind.sessionEnd => 'session_end',
              _ => 'during',
            },
      'content': text,
      'contentNorm': normalizeVi(text),
      'reflection': comment.isEmpty ? null : comment,
      'reflectionNorm': comment.isEmpty ? null : normalizeVi(comment),
      'page': page,
    };
  }
}

class Entry {
  const Entry({
    required this.id,
    required this.draft,
    required this.bookTitle,
    required this.bookAuthors,
    required this.bookFormat,
    required this.createdAt,
    required this.updatedAt,
    required this.favorite,
    required this.tags,
    this.pendingSync = false,
    this.syncFailed = false,
  });
  final String id, bookTitle, bookFormat;
  final List<String> bookAuthors, tags;
  final bool pendingSync, syncFailed;
  final EntryDraft draft;
  final DateTime createdAt, updatedAt;
  final bool favorite;

  String get bookId => draft.bookId;
  EntryType get type => draft.type;
  String get content => draft.content;
  String? get reflection => draft.reflection;
  int? get page => draft.page;
  bool matches(String query) => normalizeVi(
    '$bookTitle ${bookAuthors.join(' ')} $content ${reflection ?? ''}',
  ).contains(query);
}

final entriesRepositoryProvider = Provider<EntriesRepository>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseEnabledProvider)) {
    throw const AppException(AppStrings.setupPending);
  }
  return EntriesRepository(FirebaseFirestore.instance, uid);
});

final entriesStreamProvider = StreamProvider.autoDispose<List<Entry>>((ref) {
  if (!ref.watch(firebaseEnabledProvider) ||
      ref.watch(currentUidProvider) == null) {
    return Stream.value(const []);
  }
  final queue = pendingLibraryFor(ref).where((row) => !row.isBook);
  return ref.watch(entriesRepositoryProvider).watchAll().map((entries) {
    final existing = entries.map((entry) => entry.id).toSet();
    return [
      for (final row in queue)
        if (!existing.contains(row.id))
          EntriesRepository.fromFields(
            row.id,
            row.fields,
            pendingSync: true,
            syncFailed: row.failed,
          ),
      ...entries,
    ];
  });
});

class EntriesRepository {
  EntriesRepository(this._db, this._uid);
  final FirebaseFirestore _db;
  final String _uid;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _db.collection(FirestorePaths.entries(_uid));

  Stream<List<Entry>> watchAll() => _entries
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(_decode).toList());

  Stream<List<Entry>> watchByBook(String bookId) =>
      _entries.where('bookId', isEqualTo: bookId).snapshots().map((snapshot) {
        final rows = snapshot.docs.map(_decode).toList();
        rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return rows;
      });

  Future<Entry?> latestNoteForBook(String bookId) =>
      _latest(bookId, (entry) => entry.type == EntryType.note);

  Future<Entry?> finalNoteForBook(String bookId) =>
      _latest(bookId, (entry) => entry.draft.noteKind == NoteKind.finalNote);

  Future<Entry?> _latest(String bookId, bool Function(Entry) filter) async =>
      (await watchByBook(bookId).first).where(filter).firstOrNull;

  String reserveId() => _entries.doc().id;

  static Map<String, dynamic> creationFields(EntryDraft draft) => {
    ...draft.fields(),
    'bookId': draft.bookId,
    'sessionId': draft.sessionId,
    'source': draft.source.name,
    'audioRef': draft.audioRef?.toMap(),
    'favorite': false,
    'tags': normalizedEntryTags(draft.tags),
    'createdAt': Timestamp.now(),
    'updatedAt': Timestamp.now(),
  };

  Future<String> create(EntryDraft draft) async {
    final id = reserveId();
    await syncCreation(id, creationFields(draft));
    return id;
  }

  Future<void> syncCreation(String id, Map<String, dynamic> fields) async {
    final document = _entries.doc(id);
    final profile = _db.doc(FirestorePaths.user(_uid));
    final book = _db
        .collection(FirestorePaths.books(_uid))
        .doc(fields['bookId'] as String);
    await _db.runTransaction((tx) async {
      if ((await tx.get(document)).exists) return;
      final value = (await tx.get(book)).data();
      if (value == null || value['deleting'] == true) {
        throw const AppException(AppStrings.entriesInvalid);
      }
      final page = fields['page'] as int?;
      final maxPage = value['pageCount'] as int?;
      if (page != null && (page < 0 || (maxPage != null && page > maxPage))) {
        throw const AppException(AppStrings.sessionInvalidPage);
      }
      final now = FieldValue.serverTimestamp();
      tx.set(document, {
        ...fields,
        'bookTitle': value['title'],
        'bookAuthors': value['authors'],
        'bookFormat': value['format'],
        'createdAt': now,
        'updatedAt': now,
      });
      tx.update(profile, {
        'lastCountedEntryId': document.id,
        'stats.entryCount': FieldValue.increment(1),
        'updatedAt': now,
      });
    });
  }

  Future<void> update(Entry entry) => _entries.doc(entry.id).update({
    ...entry.draft.fields(),
    'tags': normalizedEntryTags(entry.tags),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> setFavorite(String entryId, bool favorite) =>
      _entries.doc(entryId).update({
        'favorite': favorite,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> delete(String entryId) => _db.runTransaction((tx) async {
    final entry = _entries.doc(entryId);
    if (!(await tx.get(entry)).exists) return;
    final profile = _db.doc(FirestorePaths.user(_uid));
    final stats =
        (await tx.get(profile)).data()?['stats'] as Map<String, dynamic>?;
    final count = stats?['entryCount'] as int? ?? 0;
    tx.delete(entry);
    tx.update(profile, {
      'lastDeletedBookEntryId': entryId,
      'stats.entryCount': count > 0 ? count - 1 : 0,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  });

  Future<void> renameBook(String bookId, String newTitle) async {
    final snapshot = await _entries.where('bookId', isEqualTo: bookId).get();
    for (var start = 0; start < snapshot.docs.length; start += 450) {
      final batch = _db.batch();
      for (final doc in snapshot.docs.skip(start).take(450)) {
        batch.update(doc.reference, {
          'bookTitle': toNfc(newTitle.trim()),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
  }

  static Entry _decode(QueryDocumentSnapshot<Map<String, dynamic>> snapshot) {
    return fromFields(snapshot.id, snapshot.data());
  }

  static Entry fromFields(
    String id,
    Map<String, dynamic> data, {
    bool pendingSync = false,
    bool syncFailed = false,
  }) {
    return Entry(
      id: id,
      pendingSync: pendingSync,
      syncFailed: syncFailed,
      bookTitle: data['bookTitle'] as String,
      bookAuthors: (data['bookAuthors'] as List).cast<String>(),
      bookFormat: data['bookFormat'] as String,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      favorite: data['favorite'] as bool? ?? false,
      tags: (data['tags'] as List?)?.cast<String>() ?? const [],
      draft: EntryDraft(
        type: EntryType.values.byName(data['type'] as String),
        tags: (data['tags'] as List?)?.cast<String>() ?? const [],
        noteKind: switch (data['noteKind']) {
          'during' => NoteKind.during,
          'session_end' => NoteKind.sessionEnd,
          'final' => NoteKind.finalNote,
          _ => null,
        },
        bookId: data['bookId'] as String,
        content: data['content'] as String,
        reflection: data['reflection'] as String?,
        sessionId: data['sessionId'] as String?,
        page: data['page'] as int?,
        source: EntrySource.values.byName(data['source'] as String),
        audioRef: data['audioRef'] is Map<String, dynamic>
            ? EntryAudioRef.fromMap(data['audioRef'] as Map<String, dynamic>)
            : null,
      ),
    );
  }
}

List<String> normalizedEntryTags(Iterable<String> values) {
  final unique = <String, String>{};
  for (final value in values) {
    final label = toNfc(value.trim());
    if (label.isEmpty) continue;
    if (label.runes.length > 40) {
      throw const AppException(AppStrings.entryTagLimit);
    }
    unique.putIfAbsent(label.toLowerCase(), () => label);
  }
  if (unique.length > 10) throw const AppException(AppStrings.entryTagLimit);
  return unique.values.toList();
}
