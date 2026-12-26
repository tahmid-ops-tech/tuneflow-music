import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_to_playlist_sheet.dart';
import 'lyrics_screen.dart';
import 'queue_screen.dart';

class NowPlayingScreen extends StatefulWidget {
  final bool showVideo;
  final VoidCallback onToggleVideo;
  final VoidCallback onMinimize;

  const NowPlayingScreen({
    super.key,
    required this.showVideo,
    required this.onToggleVideo,
    required this.onMinimize,
  });

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  double? _draggingValue;

  void _showSleepTimerSheet(BuildContext context, PlayerProvider player) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            const Text('Sleep Timer', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...[10, 15, 30, 45, 60].map((m) => ListTile(
                  leading: const Icon(Icons.bedtime_outlined),
                  title: Text('$m minutes'),
                  onTap: () {
                    player.startSleepTimer(Duration(minutes: m));
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Sleep timer set for $m minutes')),
                    );
                  },
                )),
            ListTile(
              leading: const Icon(Icons.skip_next_outlined),
              title: const Text('End of current track'),
              onTap: () {
                player.startSleepEndOfTrack();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Playback will pause after this track')),
                );
              },
            ),
            if (player.hasSleepTimer)
              ListTile(
                leading: const Icon(Icons.cancel_outlined, color: AppTheme.danger),
                title: const Text('Turn off sleep timer', style: TextStyle(color: AppTheme.danger)),
                onTap: () {
                  player.cancelSleepTimer();
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  void _showSpeedSheet(BuildContext context, PlayerProvider player) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 14),
            const Text('Playback Speed', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ...[0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0].map((s) {
              final active = player.playbackSpeed == s;
              return ListTile(
                title: Text(
                  s == 1.0 ? '1.0x (Normal)' : '${s}x',
                  style: TextStyle(
                    color: active ? AppTheme.accent : AppTheme.textPrimary,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                trailing: active ? const Icon(Icons.check, color: AppTheme.accent) : null,
                onTap: () {
                  player.setPlaybackSpeed(s);
                  Navigator.pop(ctx);
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final library = context.watch<LibraryProvider>();
    final track = player.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final isFav = library.isFavorite(track.id);
    final totalSec = player.duration.inSeconds > 0 ? player.duration.inSeconds.toDouble() : 1.0;
    final posSec = (_draggingValue ?? player.position.inSeconds.toDouble()).clamp(0.0, totalSec);

    final screenWidth = MediaQuery.of(context).size.width;
    final videoHeight = (screenWidth - 40) * 9 / 16;

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) > 450) {
          widget.onMinimize();
        }
      },
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1F3B29), Color(0xFF121212), Color(0xFF0A0A0A)],
            stops: [0.0, 0.5, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                // Header bar (height 56)
                SizedBox(
                  height: 56,
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: widget.onMinimize,
                        icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
                      ),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'NOW PLAYING',
                              style: TextStyle(
                                fontSize: 10.5,
                                letterSpacing: 1.4,
                                fontWeight: FontWeight.w700,
                                color: Colors.white70,
                              ),
                            ),
                            Text(
                              track.source == 'sample' ? 'Starter Mix' : 'YouTube Music',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => showAddToPlaylistSheet(context, track),
                        icon: const Icon(Icons.playlist_add),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Audio / Video Toggle Pill (height 36)
                Container(
                  height: 36,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _modeChip('Album Art', !widget.showVideo, () {
                        if (widget.showVideo) widget.onToggleVideo();
                      }),
                      _modeChip('Video', widget.showVideo, () {
                        if (!widget.showVideo) widget.onToggleVideo();
                      }),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Artwork OR reserved slot where MainShell mounts the live YoutubePlayer
                if (widget.showVideo)
                  SizedBox(height: videoHeight, width: double.infinity)
                else
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.55),
                                blurRadius: 28,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: CachedNetworkImage(
                              imageUrl: track.highResThumbnail,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                color: AppTheme.surfaceElevated,
                                child: const Icon(Icons.music_note, size: 80, color: Colors.white54),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                if (widget.showVideo) const Spacer(),

                // Playback error banner if embed blocked
                if (player.lastError != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppTheme.danger.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: AppTheme.danger, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            player.lastError!,
                            style: const TextStyle(fontSize: 12, color: Colors.white),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final uri = Uri.parse(track.youtubeUrl);
                            if (await canLaunchUrl(uri)) {
                              await launchUrl(uri, mode: LaunchMode.externalApplication);
                            }
                          },
                          child: const Text('Open', style: TextStyle(color: AppTheme.accent)),
                        ),
                      ],
                    ),
                  ),

                // Track info + Favorite
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            track.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 15),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => library.toggleFavorite(track),
                      icon: Icon(
                        isFav ? Icons.favorite : Icons.favorite_border,
                        color: isFav ? AppTheme.accent : Colors.white,
                        size: 28,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Seek Slider
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3.5,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white24,
                    thumbColor: Colors.white,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                  ),
                  child: Slider(
                    value: posSec,
                    min: 0,
                    max: totalSec,
                    onChanged: (v) => setState(() => _draggingValue = v),
                    onChangeEnd: (v) {
                      setState(() => _draggingValue = null);
                      player.seek(Duration(seconds: v.round()));
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        Formatters.formatDuration(Duration(seconds: posSec.round())),
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                      ),
                      Text(
                        Formatters.formatDuration(player.duration),
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // Transport controls
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: player.toggleShuffle,
                      icon: Icon(
                        Icons.shuffle_rounded,
                        color: player.shuffle ? AppTheme.accent : Colors.white70,
                        size: 24,
                      ),
                    ),
                    IconButton(
                      onPressed: player.previous,
                      icon: const Icon(Icons.skip_previous_rounded, size: 42),
                    ),
                    GestureDetector(
                      onTap: player.togglePlayPause,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: player.isBuffering
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 3,
                                ),
                              )
                            : Icon(
                                player.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: Colors.black,
                                size: 42,
                              ),
                      ),
                    ),
                    IconButton(
                      onPressed: player.next,
                      icon: const Icon(Icons.skip_next_rounded, size: 42),
                    ),
                    IconButton(
                      onPressed: player.cycleRepeatMode,
                      icon: Icon(
                        player.repeatMode == RepeatMode.one
                            ? Icons.repeat_one_rounded
                            : Icons.repeat_rounded,
                        color: player.repeatMode != RepeatMode.off
                            ? AppTheme.accent
                            : Colors.white70,
                        size: 24,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Secondary row: Lyrics | Sleep Timer | Speed | Share | Queue
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _actionIcon(
                      icon: Icons.lyrics_outlined,
                      label: 'Lyrics',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LyricsScreen()),
                      ),
                    ),
                    _actionIcon(
                      icon: Icons.bedtime_outlined,
                      label: player.sleepEndOfTrack
                          ? 'End'
                          : (player.sleepRemaining != null
                              ? Formatters.formatDuration(player.sleepRemaining!)
                              : 'Timer'),
                      active: player.hasSleepTimer,
                      onTap: () => _showSleepTimerSheet(context, player),
                    ),
                    _actionIcon(
                      icon: Icons.speed_rounded,
                      label: '${player.playbackSpeed}x',
                      active: player.playbackSpeed != 1.0,
                      onTap: () => _showSpeedSheet(context, player),
                    ),
                    _actionIcon(
                      icon: Icons.share_outlined,
                      label: 'Share',
                      onTap: () => Share.share(
                        'Listening to "${track.title}" by ${track.artist}\n${track.youtubeUrl}',
                      ),
                    ),
                    _actionIcon(
                      icon: Icons.queue_music_rounded,
                      label: 'Queue',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const QueueScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppTheme.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.black : Colors.white70,
          ),
        ),
      ),
    );
  }

  Widget _actionIcon({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool active = false,
  }) {
    final color = active ? AppTheme.accent : Colors.white70;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
