import 'package:cloud_firestore/cloud_firestore.dart';

class AudioTrack {
  const AudioTrack({
    required this.title,
    this.durationSec = 0,
    this.url,
    this.fileName,
  });
  final String title;
  final int durationSec;
  final String? url, fileName;

  Map<String, Object?> toMap(int index) => {
    'index': index,
    'title': title,
    'durationSec': durationSec,
    'url': url,
    'fileName': fileName,
  };

  factory AudioTrack.fromMap(Map<String, dynamic> data) => AudioTrack(
    title: data['title'] as String? ?? '',
    durationSec: data['durationSec'] as int? ?? 0,
    url: data['url'] as String?,
    fileName: data['fileName'] as String?,
  );
}

class AudioBookData {
  const AudioBookData({
    required this.source,
    required this.tracks,
    this.librivoxId,
    this.localDeviceId,
    this.currentTrack = 0,
    this.positionSec = 0,
    this.playbackSpeed = 1,
    this.lastPlayedAt,
  });

  final String source;
  final String? librivoxId, localDeviceId;
  final List<AudioTrack> tracks;
  final int currentTrack, positionSec;
  final double playbackSpeed;
  final DateTime? lastPlayedAt;

  Map<String, Object?> toMap() => {
    'source': source,
    'librivoxId': librivoxId,
    'localDeviceId': localDeviceId,
    'totalSec': tracks.fold<int>(
      0,
      (total, track) => total + track.durationSec,
    ),
    'tracks': tracks.indexed.map((item) => item.$2.toMap(item.$1)).toList(),
    'currentTrack': currentTrack,
    'positionSec': positionSec,
    'playbackSpeed': playbackSpeed,
    'lastPlayedAt': lastPlayedAt == null
        ? null
        : Timestamp.fromDate(lastPlayedAt!),
  };

  factory AudioBookData.fromMap(Map<String, dynamic> data) => AudioBookData(
    source: data['source'] as String,
    librivoxId: data['librivoxId']?.toString(),
    localDeviceId: data['localDeviceId'] as String?,
    tracks: (data['tracks'] as List)
        .cast<Map<String, dynamic>>()
        .map(AudioTrack.fromMap)
        .toList(),
    currentTrack: data['currentTrack'] as int? ?? 0,
    positionSec: data['positionSec'] as int? ?? 0,
    lastPlayedAt: (data['lastPlayedAt'] as Timestamp?)?.toDate(),
    playbackSpeed: (data['playbackSpeed'] as num?)?.toDouble() ?? 1,
  );
}
