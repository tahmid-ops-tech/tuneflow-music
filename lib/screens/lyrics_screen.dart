import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/lyric_line.dart';
import '../providers/player_provider.dart';
import '../services/lyrics_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class LyricsScreen extends StatefulWidget {
  const LyricsScreen({super.key});

  @override
  State<LyricsScreen> createState() => _LyricsScreenState();
}

class _LyricsScreenState extends State<LyricsScreen> {
  final LyricsService _lyricsService = LyricsService();
  final ScrollController _scrollController = ScrollController();

  String? _loadedTrackId;
  bool _loading = false;
  LyricsResult? _result;
  int _lastActiveIndex = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _ensureLyrics(String trackId, String title, String artist, Duration dur) async {
    if (_loadedTrackId == trackId) return;
    _loadedTrackId = trackId;
    _lastActiveIndex = -1;
    setState(() {
      _loading = true;
      _result = null;
    });
    final res = await _lyricsService.fetchLyrics(
      rawTitle: title,
      rawArtist: artist,
      duration: dur,
    );
    if (!mounted || _loadedTrackId != trackId) return;
    setState(() {
      _loading = false;
      _result = res;
    });
  }

  int _findActiveIndex(List<LyricLine> lines, Duration pos) {
    int idx = -1;
    for (int i = 0; i < lines.length; i++) {
      if (lines[i].timestamp <= pos) {
        idx = i;
      } else {
        break;
      }
    }
    return idx;
  }

  void _autoScroll(int activeIdx) {
    if (activeIdx < 0 || activeIdx == _lastActiveIndex || !_scrollController.hasClients) return;
    _lastActiveIndex = activeIdx;
    final targetOffset = (activeIdx * 54.0 - 160.0).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final track = player.currentTrack;

    if (track != null && _loadedTrackId != track.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _ensureLyrics(track.id, track.title, track.artist, player.duration);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF142A1E),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track?.title ?? 'Lyrics',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (track != null)
              Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          if (track != null)
            IconButton(
              tooltip: 'Reload lyrics',
              onPressed: () {
                _loadedTrackId = null;
                _ensureLyrics(track.id, track.title, track.artist, player.duration);
              },
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: track == null
          ? const Center(child: Text('Play a song to view synced lyrics.'))
          : _loading
              ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
              : _result == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lyrics_outlined, size: 58, color: Colors.white38),
                            const SizedBox(height: 12),
                            const Text(
                              'No lyrics found for this track',
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Powered by LRCLIB. Try another song or reload.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white60, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _result!.instrumental
                      ? const Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.music_note_rounded, size: 60, color: AppTheme.accent),
                              SizedBox(height: 10),
                              Text('Instrumental Track',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        )
                      : _result!.hasSynced
                          ? _buildSyncedView(_result!.syncedLines, player)
                          : _buildPlainView(_result!.plainLyrics),
    );
  }

  Widget _buildSyncedView(List<LyricLine> lines, PlayerProvider player) {
    final activeIdx = _findActiveIndex(lines, player.position);
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoScroll(activeIdx));

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 120),
      itemCount: lines.length,
      itemBuilder: (_, idx) {
        final line = lines[idx];
        final isActive = idx == activeIdx;
        final isPast = idx < activeIdx;
        return GestureDetector(
          onTap: () => player.seek(line.timestamp),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    style: TextStyle(
                      fontSize: isActive ? 22 : 18,
                      height: 1.35,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      color: isActive
                          ? Colors.white
                          : (isPast ? Colors.white54 : Colors.white38),
                    ),
                    child: Text(line.text),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  Formatters.formatDuration(line.timestamp),
                  style: TextStyle(
                    fontSize: 11,
                    color: isActive ? AppTheme.accent : Colors.white24,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlainView(String plain) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Unsynced Lyrics',
              style: TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            plain,
            style: const TextStyle(
              fontSize: 19,
              height: 1.65,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
