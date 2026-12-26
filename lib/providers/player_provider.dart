import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../models/track.dart';
import '../services/audio_notification_handler.dart';
import '../services/storage_service.dart';
import 'library_provider.dart';

enum RepeatMode { off, all, one }

class PlayerProvider extends ChangeNotifier {
  final StorageService _storage;
  final LibraryProvider _library;
  final AudioNotificationHandler? _audioHandler;

  late final YoutubePlayerController ytController;

  List<Track> _queue = [];
  int _currentIndex = -1;
  bool _isPlaying = false;
  bool _isBuffering = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _shuffle = false;
  RepeatMode _repeatMode = RepeatMode.off;
  double _playbackSpeed = 1.0;
  bool _autoPlayNext = true;
  bool _preferVideoMode = false;
  int _volume = 100;
  String? _lastError;
  int _consecutiveErrors = 0;

  // Sleep timer
  Timer? _sleepTimer;
  DateTime? _sleepEndTime;
  bool _sleepEndOfTrack = false;

  StreamSubscription<YoutubeVideoState>? _videoStateSub;
  StreamSubscription<YoutubePlayerValue>? _playerValueSub;
  final Random _random = Random();
  bool _hasHandledTrackEnd = false;

  PlayerProvider(this._storage, this._library, this._audioHandler) {
    _shuffle = _storage.loadShuffle();
    _repeatMode = RepeatMode.values[_storage.loadRepeatMode().clamp(0, 2)];
    _playbackSpeed = _storage.loadDefaultSpeed();
    _autoPlayNext = _storage.loadAutoPlayNext();
    _preferVideoMode = _storage.loadPreferVideoMode();
    _volume = _storage.loadVolume();

    ytController = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: false,
        showFullscreenButton: false,
        playsInline: true,
        strictRelatedVideos: true,
        enableCaption: false,
        mute: false,
      ),
    );

    _bindStreams();
    _bindAudioHandler();
  }

  // Getters
  List<Track> get queue => List.unmodifiable(_queue);
  int get currentIndex => _currentIndex;
  Track? get currentTrack =>
      (_currentIndex >= 0 && _currentIndex < _queue.length) ? _queue[_currentIndex] : null;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get shuffle => _shuffle;
  RepeatMode get repeatMode => _repeatMode;
  double get playbackSpeed => _playbackSpeed;
  bool get autoPlayNext => _autoPlayNext;
  bool get preferVideoMode => _preferVideoMode;
  int get volume => _volume;
  String? get lastError => _lastError;
  bool get hasSleepTimer => _sleepEndTime != null || _sleepEndOfTrack;
  bool get sleepEndOfTrack => _sleepEndOfTrack;

  Duration? get sleepRemaining {
    if (_sleepEndTime == null) return null;
    final rem = _sleepEndTime!.difference(DateTime.now());
    return rem.isNegative ? Duration.zero : rem;
  }

  void _bindStreams() {
    _videoStateSub = ytController.videoStateStream.listen((state) {
      _position = state.position;
      if (_duration == Duration.zero && currentTrack != null && currentTrack!.duration > Duration.zero) {
        _duration = currentTrack!.duration;
      }
      _syncNotification();
      notifyListeners();
    });

    _playerValueSub = ytController.listen((value) async {
      final pState = value.playerState;
      if (value.error != YoutubeError.none) {
        _lastError = _describeError(value.error);
        _isBuffering = false;
        _isPlaying = false;
        _consecutiveErrors++;
        notifyListeners();
        // Auto-skip once or twice if a video blocks embedding
        if (_autoPlayNext && _queue.length > 1 && _consecutiveErrors < 3) {
          Future.delayed(const Duration(seconds: 2), () {
            if (_lastError != null) next();
          });
        }
        return;
      }

      if (pState == PlayerState.playing) {
        _isPlaying = true;
        _isBuffering = false;
        _lastError = null;
        _consecutiveErrors = 0;
        _hasHandledTrackEnd = false;
        try {
          final dur = await ytController.duration;
          if (dur > 0) {
            _duration = Duration(milliseconds: (dur * 1000).round());
          }
        } catch (_) {}
      } else if (pState == PlayerState.paused) {
        _isPlaying = false;
        _isBuffering = false;
      } else if (pState == PlayerState.buffering) {
        _isBuffering = true;
      } else if (pState == PlayerState.ended) {
        _isPlaying = false;
        _isBuffering = false;
        if (!_hasHandledTrackEnd) {
          _hasHandledTrackEnd = true;
          _onTrackEnded();
        }
      }
      _syncNotification();
      notifyListeners();
    });
  }

  void _bindAudioHandler() {
    if (_audioHandler == null) return;
    _audioHandler.onPlayCallback = resume;
    _audioHandler.onPauseCallback = pause;
    _audioHandler.onNextCallback = next;
    _audioHandler.onPreviousCallback = previous;
    _audioHandler.onSeekCallback = seek;
    _audioHandler.onStopCallback = stop;
  }

  void _syncNotification() {
    final track = currentTrack;
    if (_audioHandler == null || track == null) return;
    _audioHandler.updatePlayback(
      playing: _isPlaying,
      position: _position,
      buffering: _isBuffering,
      speed: _playbackSpeed,
    );
  }

  String _describeError(YoutubeError error) {
    switch (error) {
      case YoutubeError.notEmbeddable:
      case YoutubeError.sameAsNotEmbeddable:
        return 'This YouTube video disables in-app embedding. Try another track or open in YouTube.';
      case YoutubeError.videoNotFound:
        return 'Track not found or removed from YouTube.';
      case YoutubeError.html5Error:
        return 'Playback error in embedded player.';
      case YoutubeError.invalidParam:
        return 'Invalid YouTube video ID.';
      default:
        return 'Could not play this track.';
    }
  }

  Future<void> playTrack(Track track, {List<Track>? queue, int? index}) async {
    if (queue != null && queue.isNotEmpty) {
      _queue = List<Track>.from(queue);
      _currentIndex = index ?? _queue.indexWhere((t) => t.id == track.id);
      if (_currentIndex < 0) {
        _queue.insert(0, track);
        _currentIndex = 0;
      }
    } else {
      final existingIdx = _queue.indexWhere((t) => t.id == track.id);
      if (existingIdx >= 0) {
        _currentIndex = existingIdx;
      } else {
        _queue.insert(_currentIndex + 1, track);
        _currentIndex = _currentIndex + 1;
      }
    }

    _lastError = null;
    _isBuffering = true;
    _position = Duration.zero;
    _duration = track.duration;
    _hasHandledTrackEnd = false;
    notifyListeners();

    _audioHandler?.updateTrack(track);
    unawaited(_library.addToHistory(track));

    try {
      await ytController.loadVideoById(videoId: track.id);
      if (_playbackSpeed != 1.0) {
        await ytController.setPlaybackRate(_playbackSpeed);
      }
      if (_volume != 100) {
        await ytController.setVolume(_volume);
      }
    } catch (e) {
      _lastError = 'Failed to load track: $e';
      _isBuffering = false;
      notifyListeners();
    }
  }

  Future<void> _onTrackEnded() async {
    if (_sleepEndOfTrack) {
      cancelSleepTimer();
      await pause();
      return;
    }
    if (_repeatMode == RepeatMode.one && currentTrack != null) {
      await seek(Duration.zero);
      await resume();
      return;
    }
    if (_autoPlayNext) {
      await next(auto: true);
    }
  }

  Future<void> togglePlayPause() async {
    if (currentTrack == null) return;
    if (_isPlaying) {
      await pause();
    } else {
      await resume();
    }
  }

  Future<void> pause() async {
    try {
      await ytController.pauseVideo();
      _isPlaying = false;
      _syncNotification();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> resume() async {
    try {
      await ytController.playVideo();
      _isPlaying = true;
      _syncNotification();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> seek(Duration target) async {
    final safeSeconds = target.inSeconds.clamp(
      0,
      _duration.inSeconds > 0 ? _duration.inSeconds : 36000,
    );
    _position = Duration(seconds: safeSeconds);
    notifyListeners();
    try {
      await ytController.seekTo(seconds: safeSeconds.toDouble(), allowSeekAhead: true);
    } catch (_) {}
  }

  Future<void> next({bool auto = false}) async {
    if (_queue.isEmpty) return;
    if (_shuffle && _queue.length > 1) {
      int nextIdx = _currentIndex;
      while (nextIdx == _currentIndex) {
        nextIdx = _random.nextInt(_queue.length);
      }
      _currentIndex = nextIdx;
    } else if (_currentIndex + 1 < _queue.length) {
      _currentIndex++;
    } else if (_repeatMode == RepeatMode.all || !auto) {
      _currentIndex = 0;
    } else {
      return;
    }
    await playTrack(_queue[_currentIndex], queue: _queue, index: _currentIndex);
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (_position.inSeconds > 4) {
      await seek(Duration.zero);
      return;
    }
    if (_currentIndex > 0) {
      _currentIndex--;
    } else {
      _currentIndex = _queue.length - 1;
    }
    await playTrack(_queue[_currentIndex], queue: _queue, index: _currentIndex);
  }

  Future<void> stop() async {
    await pause();
    _position = Duration.zero;
    notifyListeners();
  }

  void addToQueue(Track track) {
    if (_queue.any((t) => t.id == track.id)) return;
    _queue.add(track);
    if (_currentIndex == -1) _currentIndex = 0;
    notifyListeners();
  }

  void playNextInQueue(Track track) {
    _queue.removeWhere((t) => t.id == track.id);
    if (_currentIndex < 0) {
      _queue.add(track);
      _currentIndex = 0;
    } else {
      _queue.insert(_currentIndex + 1, track);
    }
    notifyListeners();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _queue.length) return;
    if (index == _currentIndex) {
      _queue.removeAt(index);
      if (_queue.isEmpty) {
        _currentIndex = -1;
        unawaited(pause());
      } else {
        _currentIndex = index.clamp(0, _queue.length - 1);
        unawaited(playTrack(_queue[_currentIndex], queue: _queue, index: _currentIndex));
      }
    } else {
      _queue.removeAt(index);
      if (index < _currentIndex) _currentIndex--;
    }
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < newIndex) newIndex--;
    if (oldIndex == newIndex) return;
    final currentId = currentTrack?.id;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (currentId != null) {
      _currentIndex = _queue.indexWhere((t) => t.id == currentId);
    }
    notifyListeners();
  }

  void clearUpcoming() {
    if (_currentIndex < 0 || _currentIndex >= _queue.length) return;
    final current = _queue[_currentIndex];
    _queue = [current];
    _currentIndex = 0;
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    _shuffle = !_shuffle;
    notifyListeners();
    await _storage.saveShuffle(_shuffle);
  }

  Future<void> cycleRepeatMode() async {
    final nextIdx = (_repeatMode.index + 1) % RepeatMode.values.length;
    _repeatMode = RepeatMode.values[nextIdx];
    notifyListeners();
    await _storage.saveRepeatMode(nextIdx);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    _playbackSpeed = speed;
    notifyListeners();
    await _storage.saveDefaultSpeed(speed);
    try {
      await ytController.setPlaybackRate(speed);
    } catch (_) {}
  }

  Future<void> setAutoPlayNext(bool val) async {
    _autoPlayNext = val;
    notifyListeners();
    await _storage.saveAutoPlayNext(val);
  }

  Future<void> setPreferVideoMode(bool val) async {
    _preferVideoMode = val;
    notifyListeners();
    await _storage.savePreferVideoMode(val);
  }

  Future<void> setVolume(int val) async {
    _volume = val.clamp(0, 100);
    notifyListeners();
    await _storage.saveVolume(_volume);
    try {
      await ytController.setVolume(_volume);
    } catch (_) {}
  }

  void startSleepTimer(Duration duration) {
    cancelSleepTimer(notify: false);
    _sleepEndTime = DateTime.now().add(duration);
    _sleepEndOfTrack = false;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_sleepEndTime == null || DateTime.now().isAfter(_sleepEndTime!)) {
        cancelSleepTimer();
        unawaited(pause());
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void startSleepEndOfTrack() {
    cancelSleepTimer(notify: false);
    _sleepEndOfTrack = true;
    notifyListeners();
  }

  void cancelSleepTimer({bool notify = true}) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEndTime = null;
    _sleepEndOfTrack = false;
    if (notify) notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    _videoStateSub?.cancel();
    _playerValueSub?.cancel();
    ytController.close();
    super.dispose();
  }
}
