import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/track.dart';
import '../models/playlist_model.dart';
import '../models/channel_model.dart';
import '../utils/formatters.dart';

class YouTubeApiException implements Exception {
  final String message;
  final int? statusCode;

  YouTubeApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class YouTubeApiService {
  static const String _base = 'https://www.googleapis.com/youtube/v3';
  final http.Client _client;

  YouTubeApiService({http.Client? client}) : _client = client ?? http.Client();

  Map<String, String> _headers(String? accessToken) {
    final h = <String, String>{'Accept': 'application/json'};
    if (accessToken != null && accessToken.isNotEmpty) {
      h['Authorization'] = 'Bearer $accessToken';
    }
    return h;
  }

  Uri _buildUri(String path, Map<String, String> params, String? apiKey, String? accessToken) {
    final q = Map<String, String>.from(params);
    if ((accessToken == null || accessToken.isEmpty) && apiKey != null && apiKey.isNotEmpty) {
      q['key'] = apiKey;
    }
    return Uri.parse('$_base$path').replace(queryParameters: q);
  }

  Future<Map<String, dynamic>> _get(
    String path,
    Map<String, String> params, {
    String? accessToken,
    String? apiKey,
  }) async {
    if ((accessToken == null || accessToken.isEmpty) && (apiKey == null || apiKey.isEmpty)) {
      throw YouTubeApiException('Sign in with Google or add a YouTube API Key in Settings.');
    }
    final uri = _buildUri(path, params, apiKey, accessToken);
    final res = await _client.get(uri, headers: _headers(accessToken)).timeout(
          const Duration(seconds: 15),
        );

    final body = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body as Map<String, dynamic>;
    }
    final errMsg = (body is Map && body['error'] is Map)
        ? (body['error']['message']?.toString() ?? 'YouTube API error ${res.statusCode}')
        : 'YouTube API error ${res.statusCode}';
    throw YouTubeApiException(errMsg, statusCode: res.statusCode);
  }

  String _pickThumb(Map<String, dynamic>? thumbs) {
    if (thumbs == null) return '';
    for (final k in ['high', 'medium', 'standard', 'default']) {
      final entry = thumbs[k];
      if (entry is Map && entry['url'] != null) {
        return entry['url'].toString();
      }
    }
    return '';
  }

  Future<List<Track>> fetchLikedVideos({required String accessToken, int maxResults = 50}) async {
    final data = await _get(
      '/videos',
      {
        'part': 'snippet,contentDetails',
        'myRating': 'like',
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
    );

    final items = (data['items'] as List?) ?? [];
    return items.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      final contentDetails = Map<String, dynamic>.from((item['contentDetails'] as Map?) ?? {});
      return Track(
        id: item['id']?.toString() ?? '',
        title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'Unknown'),
        artist: Formatters.unescapeHtml(snippet['channelTitle']?.toString() ?? 'YouTube'),
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
        duration: Formatters.parseIsoDuration(contentDetails['duration']?.toString()),
        source: 'youtube',
      );
    }).where((t) => t.id.isNotEmpty).toList();
  }

  Future<List<PlaylistModel>> fetchUserPlaylists({required String accessToken, int maxResults = 50}) async {
    final data = await _get(
      '/playlists',
      {
        'part': 'snippet,contentDetails',
        'mine': 'true',
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
    );

    final items = (data['items'] as List?) ?? [];
    return items.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      final details = Map<String, dynamic>.from((item['contentDetails'] as Map?) ?? {});
      return PlaylistModel(
        id: item['id']?.toString() ?? '',
        title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'Playlist'),
        description: Formatters.unescapeHtml(snippet['description']?.toString() ?? ''),
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
        itemCount: (details['itemCount'] as num?)?.toInt() ?? 0,
        source: PlaylistSource.youtube,
        updatedAt: DateTime.now(),
      );
    }).where((p) => p.id.isNotEmpty).toList();
  }

  Future<List<Track>> fetchPlaylistItems({
    required String playlistId,
    String? accessToken,
    String? apiKey,
    int maxResults = 50,
  }) async {
    final data = await _get(
      '/playlistItems',
      {
        'part': 'snippet,contentDetails',
        'playlistId': playlistId,
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
      apiKey: apiKey,
    );

    final items = (data['items'] as List?) ?? [];
    final tracks = <Track>[];
    for (final raw in items.whereType<Map>()) {
      final item = Map<String, dynamic>.from(raw);
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      final resource = Map<String, dynamic>.from((snippet['resourceId'] as Map?) ?? {});
      final id = resource['videoId']?.toString() ?? '';
      final title = Formatters.unescapeHtml(snippet['title']?.toString() ?? '');
      if (id.isEmpty || title == 'Private video' || title == 'Deleted video') continue;
      final artist = Formatters.unescapeHtml(
        snippet['videoOwnerChannelTitle']?.toString() ??
            snippet['channelTitle']?.toString() ??
            'YouTube',
      );
      tracks.add(Track(
        id: id,
        title: title,
        artist: artist,
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
        source: 'youtube',
      ));
    }
    return _enrichDurations(tracks, accessToken: accessToken, apiKey: apiKey);
  }

  Future<List<ChannelModel>> fetchSubscriptions({required String accessToken, int maxResults = 40}) async {
    final data = await _get(
      '/subscriptions',
      {
        'part': 'snippet',
        'mine': 'true',
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
    );

    final items = (data['items'] as List?) ?? [];
    return items.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      final res = Map<String, dynamic>.from((snippet['resourceId'] as Map?) ?? {});
      return ChannelModel(
        id: res['channelId']?.toString() ?? item['id']?.toString() ?? '',
        title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'Channel'),
        description: Formatters.unescapeHtml(snippet['description']?.toString() ?? ''),
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
      );
    }).where((c) => c.id.isNotEmpty).toList();
  }

  Future<List<Track>> searchMusic({
    required String query,
    String? accessToken,
    String? apiKey,
    int maxResults = 25,
  }) async {
    final data = await _get(
      '/search',
      {
        'part': 'snippet',
        'q': query,
        'type': 'video',
        'videoCategoryId': '10', // Music category
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
      apiKey: apiKey,
    );

    final items = (data['items'] as List?) ?? [];
    final tracks = items.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);
      final idMap = Map<String, dynamic>.from((item['id'] as Map?) ?? {});
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      return Track(
        id: idMap['videoId']?.toString() ?? '',
        title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'Unknown'),
        artist: Formatters.unescapeHtml(snippet['channelTitle']?.toString() ?? 'YouTube'),
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
        source: 'youtube',
      );
    }).where((t) => t.id.isNotEmpty).toList();

    return _enrichDurations(tracks, accessToken: accessToken, apiKey: apiKey);
  }

  Future<List<Track>> fetchChannelUploads({
    required String channelId,
    String? accessToken,
    String? apiKey,
    int maxResults = 20,
  }) async {
    final data = await _get(
      '/search',
      {
        'part': 'snippet',
        'channelId': channelId,
        'order': 'date',
        'type': 'video',
        'maxResults': maxResults.toString(),
      },
      accessToken: accessToken,
      apiKey: apiKey,
    );

    final items = (data['items'] as List?) ?? [];
    final tracks = items.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);
      final idMap = Map<String, dynamic>.from((item['id'] as Map?) ?? {});
      final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
      return Track(
        id: idMap['videoId']?.toString() ?? '',
        title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'Unknown'),
        artist: Formatters.unescapeHtml(snippet['channelTitle']?.toString() ?? 'YouTube'),
        thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
        source: 'youtube',
      );
    }).where((t) => t.id.isNotEmpty).toList();

    return _enrichDurations(tracks, accessToken: accessToken, apiKey: apiKey);
  }

  Future<Track?> fetchSingleVideo({
    required String videoId,
    String? accessToken,
    String? apiKey,
  }) async {
    try {
      if ((accessToken != null && accessToken.isNotEmpty) || (apiKey != null && apiKey.isNotEmpty)) {
        final data = await _get(
          '/videos',
          {'part': 'snippet,contentDetails', 'id': videoId},
          accessToken: accessToken,
          apiKey: apiKey,
        );
        final items = (data['items'] as List?) ?? [];
        if (items.isNotEmpty) {
          final item = Map<String, dynamic>.from(items.first as Map);
          final snippet = Map<String, dynamic>.from((item['snippet'] as Map?) ?? {});
          final details = Map<String, dynamic>.from((item['contentDetails'] as Map?) ?? {});
          return Track(
            id: videoId,
            title: Formatters.unescapeHtml(snippet['title']?.toString() ?? 'YouTube Track'),
            artist: Formatters.unescapeHtml(snippet['channelTitle']?.toString() ?? 'YouTube'),
            thumbnailUrl: _pickThumb(snippet['thumbnails'] as Map<String, dynamic>?),
            duration: Formatters.parseIsoDuration(details['duration']?.toString()),
            source: 'youtube',
          );
        }
      }
      // Keyless fallback via YouTube oEmbed API
      final oembedUri = Uri.parse('https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=$videoId&format=json');
      final res = await _client.get(oembedUri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        return Track(
          id: videoId,
          title: json['title']?.toString() ?? 'YouTube Track',
          artist: json['author_name']?.toString() ?? 'YouTube',
          thumbnailUrl: json['thumbnail_url']?.toString() ?? 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
          source: 'youtube',
        );
      }
    } catch (_) {}
    return Track(
      id: videoId,
      title: 'YouTube Track ($videoId)',
      artist: 'YouTube',
      thumbnailUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
      source: 'youtube',
    );
  }

  Future<List<Track>> _enrichDurations(
    List<Track> tracks, {
    String? accessToken,
    String? apiKey,
  }) async {
    if (tracks.isEmpty) return tracks;
    try {
      final ids = tracks.map((t) => t.id).take(50).join(',');
      final data = await _get(
        '/videos',
        {'part': 'contentDetails', 'id': ids},
        accessToken: accessToken,
        apiKey: apiKey,
      );
      final durationMap = <String, Duration>{};
      for (final raw in (data['items'] as List?) ?? []) {
        final item = Map<String, dynamic>.from(raw as Map);
        final details = Map<String, dynamic>.from((item['contentDetails'] as Map?) ?? {});
        durationMap[item['id'].toString()] =
            Formatters.parseIsoDuration(details['duration']?.toString());
      }
      return tracks
          .map((t) => durationMap.containsKey(t.id) ? t.copyWith(duration: durationMap[t.id]) : t)
          .toList();
    } catch (_) {
      return tracks;
    }
  }
}
