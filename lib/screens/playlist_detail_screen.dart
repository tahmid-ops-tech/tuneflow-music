import 'dart:math';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/playlist_model.dart';
import '../models/track.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class PlaylistDetailScreen extends StatefulWidget {
  final PlaylistModel playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  State<PlaylistDetailScreen> createState() => _PlaylistDetailScreenState();
}

class _PlaylistDetailScreenState extends State<PlaylistDetailScreen> {
  List<Track> _tracks = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tracks = widget.playlist.tracks;
    _fetchTracks();
  }

  Future<void> _fetchTracks({bool forceRefresh = false}) async {
    final p = widget.playlist;
    if (p.id.startsWith('channel_')) {
      final channelId = p.id.replaceFirst('channel_', '');
      setState(() {
        _loading = true;
        _error = null;
      });
      try {
        final auth = context.read<AuthProvider>();
        final library = context.read<LibraryProvider>();
        final token = auth.isSignedIn ? await auth.getAccessToken() : null;
        final items = await library.api.fetchChannelUploads(
          channelId: channelId,
          accessToken: token,
          apiKey: auth.apiKey,
        );
        if (mounted) setState(() => _tracks = items);
      } catch (e) {
        if (mounted) setState(() => _error = e.toString());
      } finally {
        if (mounted) setState(() => _loading = false);
      }
      return;
    }

    if (p.source != PlaylistSource.youtube) return;
    if (!forceRefresh && _tracks.isNotEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final library = context.read<LibraryProvider>();
      final token = auth.isSignedIn ? await auth.getAccessToken() : null;
      final items = await library.loadPlaylistTracks(
        p,
        accessToken: token,
        apiKey: auth.apiKey,
        forceRefresh: forceRefresh,
      );
      if (mounted) setState(() => _tracks = items);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();

    // Reflect live edits for local custom playlists & system lists
    List<Track> liveTracks = _tracks;
    if (widget.playlist.source == PlaylistSource.local) {
      final found = library.customPlaylists.where((p) => p.id == widget.playlist.id);
      if (found.isNotEmpty) liveTracks = found.first.tracks;
    } else if (widget.playlist.id == 'sys_favorites') {
      liveTracks = library.favorites;
    } else if (widget.playlist.id == 'sys_history') {
      liveTracks = library.history;
    } else if (widget.playlist.id == 'sys_yt_liked') {
      liveTracks = library.ytLiked;
    }

    final thumb = widget.playlist.thumbnailUrl.isNotEmpty
        ? widget.playlist.thumbnailUrl
        : (liveTracks.isNotEmpty ? liveTracks.first.highResThumbnail : '');

    final accent = Color(widget.playlist.accentColorValue);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppTheme.background,
            actions: [
              if (widget.playlist.source == PlaylistSource.youtube)
                IconButton(
                  tooltip: 'Refresh from YouTube',
                  onPressed: () => _fetchTracks(forceRefresh: true),
                  icon: const Icon(Icons.refresh),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [accent.withValues(alpha: 0.75), AppTheme.background],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: SafeArea(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: thumb.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: thumb,
                                width: 150,
                                height: 150,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => _fallbackArt(accent),
                              )
                            : _fallbackArt(accent),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          widget.playlist.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${liveTracks.length} tracks',
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Action Row
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: liveTracks.isEmpty
                          ? null
                          : () => player.playTrack(liveTracks.first, queue: liveTracks, index: 0),
                      icon: const Icon(Icons.play_arrow_rounded, size: 26),
                      label: const Text('Play All', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textPrimary,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: liveTracks.isEmpty
                          ? null
                          : () {
                              final shuffled = List<Track>.from(liveTracks)..shuffle(Random());
                              player.playTrack(shuffled.first, queue: shuffled, index: 0);
                            },
                      icon: const Icon(Icons.shuffle_rounded),
                      label: const Text('Shuffle', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_loading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: AppTheme.accent)),
            )
          else if (_error != null)
            SliverFillRemaining(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: AppTheme.danger, size: 42),
                      const SizedBox(height: 10),
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textSecondary)),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: () => _fetchTracks(forceRefresh: true),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else if (liveTracks.isEmpty)
            const SliverFillRemaining(
              child: Center(
                child: Text(
                  'No tracks in this playlist yet.',
                  style: TextStyle(color: AppTheme.textSecondary),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(bottom: 110),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, idx) {
                    final track = liveTracks[idx];
                    return TrackTile(
                      track: track,
                      isCurrent: player.currentTrack?.id == track.id,
                      isPlaying: player.isPlaying,
                      onTap: () => player.playTrack(track, queue: liveTracks, index: idx),
                      onMoreTap: () => showTrackOptionsSheet(
                        context,
                        track,
                        removeFromPlaylistId: widget.playlist.source == PlaylistSource.local
                            ? widget.playlist.id
                            : null,
                      ),
                    );
                  },
                  childCount: liveTracks.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fallbackArt(Color accent) {
    return Container(
      width: 150,
      height: 150,
      decoration: BoxDecoration(
        color: accent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.library_music, size: 60, color: Colors.white70),
    );
  }
}
