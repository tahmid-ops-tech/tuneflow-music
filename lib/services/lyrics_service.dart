import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/lyric_line.dart';
import '../utils/formatters.dart';

class LyricsService {
  static const String _base = 'https://lrclib.net/api';
  static const Map<String, String> _headers = {
    'User-Agent': 'TuneFlow/1.0 (https://github.com/tahmid-ops-tech/tuneflow-music)',
    'Accept': 'application/json',
  };

  final Map<String, LyricsResult?> _cache = {};

  Future<LyricsResult?> fetchLyrics({
    required String rawTitle,
    required String rawArtist,
    Duration? duration,
  }) async {
    final cacheKey = '$rawTitle::$rawArtist';
    if (_cache.containsKey(cacheKey)) return _cache[cacheKey];

    final (cleanTitle, cleanArtist) = Formatters.cleanForLyrics(rawTitle, rawArtist);

    // 1. Try exact match when duration is known
    if (duration != null && duration.inSeconds > 10 && cleanArtist.isNotEmpty) {
      try {
        final uri = Uri.parse('$_base/get').replace(queryParameters: {
          'track_name': cleanTitle,
          'artist_name': cleanArtist,
          'duration': duration.inSeconds.toString(),
        });
        final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final parsed = _parseRecord(jsonDecode(res.body) as Map<String, dynamic>);
          if (parsed != null) {
            _cache[cacheKey] = parsed;
            return parsed;
          }
        }
      } catch (_) {}
    }

    // 2. Try search endpoint with cleaned query
    for (final q in ['$cleanArtist $cleanTitle'.trim(), cleanTitle]) {
      if (q.isEmpty) continue;
      try {
        final uri = Uri.parse('$_base/search').replace(queryParameters: {'q': q});
        final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final list = jsonDecode(res.body);
          if (list is List && list.isNotEmpty) {
            // Prefer entries with syncedLyrics
            Map<String, dynamic>? best;
            for (final item in list.whereType<Map>()) {
              final map = Map<String, dynamic>.from(item);
              if (map['syncedLyrics'] != null && map['syncedLyrics'].toString().trim().isNotEmpty) {
                best = map;
                break;
              }
              best ??= map;
            }
            if (best != null) {
              final parsed = _parseRecord(best);
              if (parsed != null) {
                _cache[cacheKey] = parsed;
                return parsed;
              }
            }
          }
        }
      } catch (_) {}
    }

    _cache[cacheKey] = null;
    return null;
  }

  LyricsResult? _parseRecord(Map<String, dynamic> map) {
    final instrumental = map['instrumental'] == true;
    final syncedRaw = map['syncedLyrics']?.toString() ?? '';
    final plainRaw = map['plainLyrics']?.toString() ?? '';
    final syncedLines = parseLrc(syncedRaw);

    if (!instrumental && syncedLines.isEmpty && plainRaw.trim().isEmpty) {
      return null;
    }

    return LyricsResult(
      trackName: map['trackName']?.toString() ?? '',
      artistName: map['artistName']?.toString() ?? '',
      syncedLines: syncedLines,
      plainLyrics: plainRaw,
      instrumental: instrumental,
    );
  }

  static List<LyricLine> parseLrc(String lrc) {
    if (lrc.trim().isEmpty) return [];
    final lineRegex = RegExp(r'\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)');
    final result = <LyricLine>[];

    for (final line in lrc.split('\n')) {
      final match = lineRegex.firstMatch(line.trim());
      if (match == null) continue;
      final min = int.tryParse(match.group(1)!) ?? 0;
      final sec = int.tryParse(match.group(2)!) ?? 0;
      final fracStr = match.group(3) ?? '0';
      final ms = fracStr.length == 2
          ? (int.tryParse(fracStr) ?? 0) * 10
          : int.tryParse(fracStr.padRight(3, '0').substring(0, 3)) ?? 0;
      final text = match.group(4)?.trim() ?? '';
      result.add(LyricLine(
        timestamp: Duration(minutes: min, seconds: sec, milliseconds: ms),
        text: text.isEmpty ? '♪' : text,
      ));
    }
    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return result;
  }
}
