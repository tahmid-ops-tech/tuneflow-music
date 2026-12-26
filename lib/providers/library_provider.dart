import 'package:flutter/material.dart';
import '../models/track.dart';
import '../models/playlist_model.dart';
import '../models/channel_model.dart';
import '../services/storage_service.dart';
import '../services/youtube_api_service.dart';
import '../utils/sample_catalog.dart';

class LibraryProvider extends ChangeNotifier {
  final StorageService _storage;
  final YouTubeApiService _api;

  List<Track> _favorites = [];
  List<Track> _history = [];
  List<PlaylistModel> _customPlaylists = [];
  List<PlaylistModel> _ytPlaylists = [];
  List<Track> _ytLiked = [];
  List<ChannelModel> _ytSubs = [];
  List<String> _recentSearches = [];
  DateTime? _lastSync;

  bool _isSyncing = false;
  String? _syncError;

  LibraryProvider(this._storage, this._api) {
    _favorites = _storage.loadFavorites();
    _history = _storage.loadHistory();
    _customPlaylists = _storage.loadCustomPlaylists();
    _ytPlaylists = _storage.loadCachedYtPlaylists();
    _ytLiked = _storage.loadCachedYtLiked();
    _ytSubs = _storage.loadCachedYtSubs();
    _recentSearches = _storage.loadRecentSearches();
    _lastSync = _storage.loadLastSync();
  }

  List<Track> get favorites => _favorites;
  List<Track> get history => _history;
  List<PlaylistModel> get customPlaylists => _customPlaylists;
  List<PlaylistModel> get ytPlaylists => _ytPlaylists;
  List<Track> get ytLiked => _ytLiked;
  List<ChannelModel> get ytSubs => _ytSubs;
  List<String> get recentSearches => _recentSearches;
  DateTime? get lastSync => _lastSync;
  bool get isSyncing => _isSyncing;
  String? get syncError => _syncError;
  YouTubeApiService get api => _api;

  bool isFavorite(String trackId) => _favorites.any((t) => t.id == trackId);

  Future<void> toggleFavorite(Track track) async {
    final idx = _favorites.indexWhere((t) => t.id == track.id);
    if (idx >= 0) {
      _favorites.removeAt(idx);
    } else {
      _favorites.insert(0, track);
    }
    notifyListeners();
    await _storage.saveFavorites(_favorites);
  }

  Future<void> addToHistory(Track track) async {
    _history.removeWhere((t) => t.id == track.id);
    _history.insert(0, track.copyWith(playedAt: DateTime.now()));
    if (_history.length > 100) {
      _history = _history.sublist(0, 100);
    }
    notifyListeners();
    await _storage.saveHistory(_history);
  }

  Future<void> clearHistory() async {
    _history = [];
    notifyListeners();
    await _storage.saveHistory(_history);
  }

  Future<PlaylistModel> createPlaylist({
    required String title,
    String description = '',
    int? colorValue,
  }) async {
    final color = colorValue ??
        SampleCatalog.playlistColors[_customPlaylists.length % SampleCatalog.playlistColors.length];
    final playlist = PlaylistModel(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      title: title.trim(),
      description: description.trim(),
      source: PlaylistSource.local,
      accentColorValue: color,
      tracks: const [],
      updatedAt: DateTime.now(),
    );
    _customPlaylists.insert(0, playlist);
    notifyListeners();
    await _storage.saveCustomPlaylists(_customPlaylists);
    return playlist;
  }

  Future<void> deleteCustomPlaylist(String playlistId) async {
    _customPlaylists.removeWhere((p) => p.id == playlistId);
    notifyListeners();
    await _storage.saveCustomPlaylists(_customPlaylists);
  }

  Future<void> renameCustomPlaylist(String playlistId, String newTitle, String newDesc) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    _customPlaylists[idx] = _customPlaylists[idx].copyWith(
      title: newTitle.trim(),
      description: newDesc.trim(),
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _storage.saveCustomPlaylists(_customPlaylists);
  }

  Future<bool> addTrackToPlaylist(String playlistId, Track track) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return false;
    final current = _customPlaylists[idx];
    if (current.tracks.any((t) => t.id == track.id)) return false;
    final updatedTracks = [...current.tracks, track];
    _customPlaylists[idx] = current.copyWith(
      tracks: updatedTracks,
      itemCount: updatedTracks.length,
      thumbnailUrl: current.thumbnailUrl.isEmpty ? track.highResThumbnail : current.thumbnailUrl,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _storage.saveCustomPlaylists(_customPlaylists);
    return true;
  }

  Future<void> removeTrackFromPlaylist(String playlistId, String trackId) async {
    final idx = _customPlaylists.indexWhere((p) => p.id == playlistId);
    if (idx < 0) return;
    final current = _customPlaylists[idx];
    final updatedTracks = current.tracks.where((t) => t.id != trackId).toList();
    _customPlaylists[idx] = current.copyWith(
      tracks: updatedTracks,
      itemCount: updatedTracks.length,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _storage.saveCustomPlaylists(_customPlaylists);
  }

  Future<void> addRecentSearch(String query) async {
    final clean = query.trim();
    if (clean.isEmpty) return;
    _recentSearches.removeWhere((q) => q.toLowerCase() == clean.toLowerCase());
    _recentSearches.insert(0, clean);
    if (_recentSearches.length > 15) {
      _recentSearches = _recentSearches.sublist(0, 15);
    }
    notifyListeners();
    await _storage.saveRecentSearches(_recentSearches);
  }

  Future<void> removeRecentSearch(String query) async {
    _recentSearches.remove(query);
    notifyListeners();
    await _storage.saveRecentSearches(_recentSearches);
  }

  Future<void> clearRecentSearches() async {
    _recentSearches = [];
    notifyListeners();
    await _storage.saveRecentSearches(_recentSearches);
  }

  Future<void> syncFromYouTube({required String accessToken}) async {
    if (_isSyncing) return;
    _isSyncing = true;
    _syncError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _api.fetchLikedVideos(accessToken: accessToken),
        _api.fetchUserPlaylists(accessToken: accessToken),
        _api.fetchSubscriptions(accessToken: accessToken),
      ]);

      _ytLiked = results[0] as List<Track>;
      _ytPlaylists = results[1] as List<PlaylistModel>;
      _ytSubs = results[2] as List<ChannelModel>;
      _lastSync = DateTime.now();

      await Future.wait([
        _storage.saveCachedYtLiked(_ytLiked),
        _storage.saveCachedYtPlaylists(_ytPlaylists),
        _storage.saveCachedYtSubs(_ytSubs),
        _storage.saveLastSync(_lastSync!),
      ]);
    } catch (e) {
      _syncError = e.toString();
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<List<Track>> loadPlaylistTracks(
    PlaylistModel playlist, {
    String? accessToken,
    String? apiKey,
    bool forceRefresh = false,
  }) async {
    if (playlist.source == PlaylistSource.local || playlist.source == PlaylistSource.system) {
      return playlist.tracks;
    }

    if (!forceRefresh && playlist.tracks.isNotEmpty) {
      return playlist.tracks;
    }

    final tracks = await _api.fetchPlaylistItems(
      playlistId: playlist.id,
      accessToken: accessToken,
      apiKey: apiKey,
    );

    final idx = _ytPlaylists.indexWhere((p) => p.id == playlist.id);
    if (idx >= 0) {
      _ytPlaylists[idx] = _ytPlaylists[idx].copyWith(
        tracks: tracks,
        itemCount: tracks.length,
        updatedAt: DateTime.now(),
      );
      await _storage.saveCachedYtPlaylists(_ytPlaylists);
      notifyListeners();
    }
    return tracks;
  }

  Future<void> clearYoutubeCache() async {
    _ytPlaylists = [];
    _ytLiked = [];
    _ytSubs = [];
    _lastSync = null;
    await _storage.clearYoutubeCache();
    notifyListeners();
  }

  List<Track> searchLocal(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final seen = <String>{};
    final results = <Track>[];
    final pool = <Track>[
      ..._favorites,
      ..._ytLiked,
      ..._history,
      ..._customPlaylists.expand((p) => p.tracks),
      ..._ytPlaylists.expand((p) => p.tracks),
      ...SampleCatalog.featuredTracks,
    ];
    for (final t in pool) {
      if (seen.contains(t.id)) continue;
      if (t.title.toLowerCase().contains(q) || t.artist.toLowerCase().contains(q)) {
        seen.add(t.id);
        results.add(t);
      }
    }
    return results;
  }
}
