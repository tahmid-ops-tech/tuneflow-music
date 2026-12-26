import 'dart:convert';

class Track {
  final String id;
  final String title;
  final String artist;
  final String thumbnailUrl;
  final Duration duration;
  final String? album;
  final String source; // 'youtube', 'sample', 'local'
  final DateTime? playedAt;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.thumbnailUrl,
    this.duration = Duration.zero,
    this.album,
    this.source = 'youtube',
    this.playedAt,
  });

  String get youtubeUrl => 'https://youtu.be/$id';

  String get highResThumbnail {
    if (thumbnailUrl.isNotEmpty) return thumbnailUrl;
    return 'https://i.ytimg.com/vi/$id/hqdefault.jpg';
  }

  Track copyWith({
    String? id,
    String? title,
    String? artist,
    String? thumbnailUrl,
    Duration? duration,
    String? album,
    String? source,
    DateTime? playedAt,
  }) {
    return Track(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      duration: duration ?? this.duration,
      album: album ?? this.album,
      source: source ?? this.source,
      playedAt: playedAt ?? this.playedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'artist': artist,
        'thumbnailUrl': thumbnailUrl,
        'durationMs': duration.inMilliseconds,
        'album': album,
        'source': source,
        'playedAt': playedAt?.toIso8601String(),
      };

  factory Track.fromMap(Map<String, dynamic> map) => Track(
        id: map['id']?.toString() ?? '',
        title: map['title']?.toString() ?? 'Unknown Track',
        artist: map['artist']?.toString() ?? 'Unknown Artist',
        thumbnailUrl: map['thumbnailUrl']?.toString() ?? '',
        duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
        album: map['album']?.toString(),
        source: map['source']?.toString() ?? 'youtube',
        playedAt: map['playedAt'] != null
            ? DateTime.tryParse(map['playedAt'].toString())
            : null,
      );

  String toJson() => jsonEncode(toMap());

  factory Track.fromJson(String source) =>
      Track.fromMap(jsonDecode(source) as Map<String, dynamic>);

  @override
  bool operator ==(Object other) => identical(this, other) || other is Track && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
