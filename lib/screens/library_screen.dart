import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/playlist_model.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/create_playlist_dialog.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'playlist_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  String _tab = 'Playlists';

  void _openPlaylist(PlaylistModel playlist) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: playlist)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your Library',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Sync YouTube',
                    onPressed: () async {
                      if (!auth.isSignedIn) {
                        final ok = await auth.signIn();
                        if (!ok) {
                          if (mounted && auth.error != null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Sign-In needs SHA-1 setup in Settings (or Browser Code).'),
                              ),
                            );
                          }
                          return;
                        }
                      }
                      final token = await auth.getAccessToken();
                      if (token != null) {
                        await library.syncFromYouTube(accessToken: token);
                      }
                    },
                    icon: library.isSyncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent),
                          )
                        : const Icon(Icons.sync_rounded),
                  ),
                  IconButton(
                    tooltip: 'Create Playlist',
                    onPressed: () => showCreatePlaylistDialog(context),
                    icon: const Icon(Icons.add, size: 28),
                  ),
                ],
              ),
            ),

            // Sync / offline metadata cache status
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                auth.isSignedIn
                    ? 'Cached offline • Last sync: ${Formatters.relativeTime(library.lastSync)}'
                    : 'Local library active • Sign in to sync YouTube playlists',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),

            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: ['Playlists', 'Favorites', 'YouTube Liked', 'History', 'Artists']
                    .map((label) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _tab == label,
                      onSelected: (_) => setState(() => _tab = label),
                      showCheckmark: false,
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: _buildTabContent(library, player),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent(LibraryProvider library, PlayerProvider player) {
    switch (_tab) {
      case 'Favorites':
        if (library.favorites.isEmpty) {
          return _emptyState(Icons.favorite_border, 'No favorites yet',
              'Tap the heart icon on any track to save it here.');
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 130),
          itemCount: library.favorites.length,
          itemBuilder: (_, idx) {
            final t = library.favorites[idx];
            return TrackTile(
              track: t,
              isCurrent: player.currentTrack?.id == t.id,
              isPlaying: player.isPlaying,
              onTap: () => player.playTrack(t, queue: library.favorites, index: idx),
              onMoreTap: () => showTrackOptionsSheet(context, t),
            );
          },
        );

      case 'YouTube Liked':
        if (library.ytLiked.isEmpty) {
          return _emptyState(Icons.thumb_up_outlined, 'No YouTube liked music synced',
              'Sign in with your Google account and tap the sync icon.');
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 130),
          itemCount: library.ytLiked.length,
          itemBuilder: (_, idx) {
            final t = library.ytLiked[idx];
            return TrackTile(
              track: t,
              isCurrent: player.currentTrack?.id == t.id,
              isPlaying: player.isPlaying,
              onTap: () => player.playTrack(t, queue: library.ytLiked, index: idx),
              onMoreTap: () => showTrackOptionsSheet(context, t),
            );
          },
        );

      case 'History':
        if (library.history.isEmpty) {
          return _emptyState(Icons.history, 'No listening history yet',
              'Songs you play will show up here.');
        }
        return Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: library.clearHistory,
                icon: const Icon(Icons.delete_sweep, size: 18, color: AppTheme.textSecondary),
                label: const Text('Clear history', style: TextStyle(color: AppTheme.textSecondary)),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 130),
                itemCount: library.history.length,
                itemBuilder: (_, idx) {
                  final t = library.history[idx];
                  return TrackTile(
                    track: t,
                    isCurrent: player.currentTrack?.id == t.id,
                    isPlaying: player.isPlaying,
                    onTap: () => player.playTrack(t, queue: library.history, index: idx),
                    onMoreTap: () => showTrackOptionsSheet(context, t),
                  );
                },
              ),
            ),
          ],
        );

      case 'Artists':
        if (library.ytSubs.isEmpty) {
          return _emptyState(Icons.subscriptions_outlined, 'No subscribed channels synced',
              'Sign in with Google to view your YouTube subscriptions.');
        }
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 130),
          itemCount: library.ytSubs.length,
          itemBuilder: (_, idx) {
            final ch = library.ytSubs[idx];
            return ListTile(
              leading: CircleAvatar(
                radius: 26,
                backgroundColor: AppTheme.surfaceElevated,
                backgroundImage:
                    ch.thumbnailUrl.isNotEmpty ? NetworkImage(ch.thumbnailUrl) : null,
                child: ch.thumbnailUrl.isEmpty
                    ? const Icon(Icons.person, color: AppTheme.textSecondary)
                    : null,
              ),
              title: Text(ch.title, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('YouTube Subscription',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              onTap: () => _openPlaylist(PlaylistModel(
                id: 'channel_${ch.id}',
                title: ch.title,
                description: ch.description,
                thumbnailUrl: ch.thumbnailUrl,
                source: PlaylistSource.system,
              )),
            );
          },
        );

      default: // Playlists
        final combined = [
          PlaylistModel(
            id: 'sys_favorites',
            title: 'Favorites',
            description: 'Your saved favorite tracks',
            source: PlaylistSource.system,
            accentColorValue: 0xFF450AF5,
            tracks: library.favorites,
          ),
          if (library.ytLiked.isNotEmpty)
            PlaylistModel(
              id: 'sys_yt_liked',
              title: 'YouTube Liked Music',
              description: 'Synced from YouTube',
              source: PlaylistSource.system,
              accentColorValue: 0xFFE91429,
              tracks: library.ytLiked,
            ),
          ...library.customPlaylists,
          ...library.ytPlaylists,
        ];
        return ListView.builder(
          padding: const EdgeInsets.only(bottom: 130),
          itemCount: combined.length + 1,
          itemBuilder: (_, idx) {
            if (idx == combined.length) {
              return ListTile(
                leading: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.add, color: AppTheme.textPrimary, size: 28),
                ),
                title: const Text('Create new playlist', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Custom local collection',
                    style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                onTap: () => showCreatePlaylistDialog(context),
              );
            }
            final p = combined[idx];
            final thumb = p.thumbnailUrl.isNotEmpty
                ? p.thumbnailUrl
                : (p.tracks.isNotEmpty ? p.tracks.first.highResThumbnail : '');
            return ListTile(
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: thumb.isNotEmpty && p.id != 'sys_favorites'
                    ? CachedNetworkImage(
                        imageUrl: thumb,
                        width: 54,
                        height: 54,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _playlistBadge(p),
                      )
                    : _playlistBadge(p),
              ),
              title: Text(p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                '${p.source == PlaylistSource.youtube ? "YouTube Playlist" : p.source == PlaylistSource.local ? "Custom Playlist" : "Collection"} • ${p.effectiveCount} tracks',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
              trailing: p.source == PlaylistSource.local
                  ? IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppTheme.textSecondary),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete playlist?'),
                            content: Text('Delete "${p.title}" from this device?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete', style: TextStyle(color: AppTheme.danger)),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await library.deleteCustomPlaylist(p.id);
                        }
                      },
                    )
                  : null,
              onTap: () => _openPlaylist(p),
            );
          },
        );
    }
  }

  Widget _playlistBadge(PlaylistModel p) {
    final icon = p.id == 'sys_favorites'
        ? Icons.favorite
        : p.id == 'sys_yt_liked'
            ? Icons.thumb_up
            : Icons.music_note;
    return Container(
      width: 54,
      height: 54,
      color: Color(p.accentColorValue),
      child: Icon(icon, color: Colors.white),
    );
  }

  Widget _emptyState(IconData icon, String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 54, color: AppTheme.textSecondary),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
