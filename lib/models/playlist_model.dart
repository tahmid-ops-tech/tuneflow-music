import 'dart:convert';
import 'track.dart';

enum PlaylistSource { youtube, local, system }

class PlaylistModel {
  final String id;
  final String title;
  final String description;
  final String thumbnailUrl;
  final int itemCount;
  final PlaylistSource source;
  final int accentColorValue;
  final List<Track> tracks;
  final DateTime? updatedAt;

  const PlaylistModel({
    required this.id,
    required this.title,
    this.description = '',
    this.thumbnailUrl = '',
    this.itemCount = 0,
    this.source = PlaylistSource.local,
    this.accentColorValue = 0xFF1DB954,
    this.tracks = const [],
    this.updatedAt,
  });

  int get effectiveCount => tracks.isNotEmpty ? tracks.length : itemCount;

  PlaylistModel copyWith({
    String? id,
    String? title,
    String? description,
    String? thumbnailUrl,
    int? itemCount,
    PlaylistSource? source,
    int? accentColorValue,
    List<Track>? tracks,
    DateTime? updatedAt,
  }) {
    return PlaylistModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      itemCount: itemCount ?? this.itemCount,
      source: source ?? this.source,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      tracks: tracks ?? this.tracks,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'description': description,
        'thumbnailUrl': thumbnailUrl,
        'itemCount': itemCount,
        'source': source.name,
        'accentColorValue': accentColorValue,
        'tracks': tracks.map((t) => t.toMap()).toList(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory PlaylistModel.fromMap(Map<String, dynamic> map) {
    final sourceStr = map['source']?.toString() ?? 'local';
    final source = PlaylistSource.values.firstWhere(
      (e) => e.name == sourceStr,
      orElse: () => PlaylistSource.local,
    );
    final rawTracks = map['tracks'];
    return PlaylistModel(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Untitled Playlist',
      description: map['description']?.toString() ?? '',
      thumbnailUrl: map['thumbnailUrl']?.toString() ?? '',
      itemCount: (map['itemCount'] as num?)?.toInt() ?? 0,
      source: source,
      accentColorValue: (map['accentColorValue'] as num?)?.toInt() ?? 0xFF1DB954,
      tracks: rawTracks is List
          ? rawTracks
              .whereType<Map>()
              .map((e) => Track.fromMap(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString())
          : null,
    );
  }

  String toJson() => jsonEncode(toMap());
}
