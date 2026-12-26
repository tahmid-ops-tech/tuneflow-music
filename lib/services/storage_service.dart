import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/track.dart';
import '../models/playlist_model.dart';
import '../models/channel_model.dart';

class StorageService {
  static const _kFavorites = 'tf_favorites';
  static const _kHistory = 'tf_history';
  static const _kCustomPlaylists = 'tf_custom_playlists';
  static const _kCachedYtPlaylists = 'tf_cached_yt_playlists';
  static const _kCachedYtLiked = 'tf_cached_yt_liked';
  static const _kCachedYtSubs = 'tf_cached_yt_subs';
  static const _kRecentSearches = 'tf_recent_searches';
  static const _kLastSync = 'tf_last_sync';
  static const _kApiKey = 'tf_youtube_api_key';
  static const _kDefaultSpeed = 'tf_default_speed';
  static const _kAutoPlayNext = 'tf_autoplay_next';
  static const _kPreferVideoMode = 'tf_prefer_video_mode';
  static const _kVolume = 'tf_volume';
  static const _kShuffle = 'tf_shuffle';
  static const _kRepeatMode = 'tf_repeat_mode';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  List<Track> _readTrackList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => Track.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeTrackList(String key, List<Track> items) async {
    await _prefs.setString(key, jsonEncode(items.map((e) => e.toMap()).toList()));
  }

  List<PlaylistModel> _readPlaylistList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => PlaylistModel.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writePlaylistList(String key, List<PlaylistModel> items) async {
    await _prefs.setString(key, jsonEncode(items.map((e) => e.toMap()).toList()));
  }

  // Favorites
  List<Track> loadFavorites() => _readTrackList(_kFavorites);
  Future<void> saveFavorites(List<Track> tracks) => _writeTrackList(_kFavorites, tracks);

  // History
  List<Track> loadHistory() => _readTrackList(_kHistory);
  Future<void> saveHistory(List<Track> tracks) => _writeTrackList(_kHistory, tracks);

  // Custom local playlists
  List<PlaylistModel> loadCustomPlaylists() => _readPlaylistList(_kCustomPlaylists);
  Future<void> saveCustomPlaylists(List<PlaylistModel> lists) =>
      _writePlaylistList(_kCustomPlaylists, lists);

  // Offline metadata cache for YouTube playlists, liked music, subscriptions
  List<PlaylistModel> loadCachedYtPlaylists() => _readPlaylistList(_kCachedYtPlaylists);
  Future<void> saveCachedYtPlaylists(List<PlaylistModel> lists) =>
      _writePlaylistList(_kCachedYtPlaylists, lists);

  List<Track> loadCachedYtLiked() => _readTrackList(_kCachedYtLiked);
  Future<void> saveCachedYtLiked(List<Track> tracks) =>
      _writeTrackList(_kCachedYtLiked, tracks);

  List<ChannelModel> loadCachedYtSubs() {
    final raw = _prefs.getString(_kCachedYtSubs);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((e) => ChannelModel.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCachedYtSubs(List<ChannelModel> subs) async {
    await _prefs.setString(_kCachedYtSubs, jsonEncode(subs.map((e) => e.toMap()).toList()));
  }

  // Last sync timestamp
  DateTime? loadLastSync() {
    final raw = _prefs.getString(_kLastSync);
    return raw == null ? null : DateTime.tryParse(raw);
  }

  Future<void> saveLastSync(DateTime dt) =>
      _prefs.setString(_kLastSync, dt.toIso8601String());

  // Recent searches
  List<String> loadRecentSearches() => _prefs.getStringList(_kRecentSearches) ?? [];
  Future<void> saveRecentSearches(List<String> items) =>
      _prefs.setStringList(_kRecentSearches, items);

  // Settings
  String loadApiKey() => _prefs.getString(_kApiKey) ?? '';
  Future<void> saveApiKey(String key) => _prefs.setString(_kApiKey, key.trim());

  double loadDefaultSpeed() => _prefs.getDouble(_kDefaultSpeed) ?? 1.0;
  Future<void> saveDefaultSpeed(double v) => _prefs.setDouble(_kDefaultSpeed, v);

  bool loadAutoPlayNext() => _prefs.getBool(_kAutoPlayNext) ?? true;
  Future<void> saveAutoPlayNext(bool v) => _prefs.setBool(_kAutoPlayNext, v);

  bool loadPreferVideoMode() => _prefs.getBool(_kPreferVideoMode) ?? false;
  Future<void> savePreferVideoMode(bool v) => _prefs.setBool(_kPreferVideoMode, v);

  int loadVolume() => _prefs.getInt(_kVolume) ?? 100;
  Future<void> saveVolume(int v) => _prefs.setInt(_kVolume, v);

  bool loadShuffle() => _prefs.getBool(_kShuffle) ?? false;
  Future<void> saveShuffle(bool v) => _prefs.setBool(_kShuffle, v);

  int loadRepeatMode() => _prefs.getInt(_kRepeatMode) ?? 0;
  Future<void> saveRepeatMode(int v) => _prefs.setInt(_kRepeatMode, v);

  Future<void> clearYoutubeCache() async {
    await _prefs.remove(_kCachedYtPlaylists);
    await _prefs.remove(_kCachedYtLiked);
    await _prefs.remove(_kCachedYtSubs);
    await _prefs.remove(_kLastSync);
  }
}
