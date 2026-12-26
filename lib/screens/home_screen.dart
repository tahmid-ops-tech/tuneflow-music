import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/playlist_model.dart';
import '../models/track.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/sample_catalog.dart';
import '../widgets/playlist_card.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';
import 'playlist_detail_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _filter = 'All';

  void _openPlaylist(PlaylistModel playlist) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PlaylistDetailScreen(playlist: playlist)),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _signInAndSync() async {
    final auth = context.read<AuthProvider>();
    final library = context.read<LibraryProvider>();
    final ok = await auth.signIn();
    if (ok) {
      final token = await auth.getAccessToken();
      if (token != null) {
        await library.syncFromYouTube(accessToken: token);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signed in & synced with YouTube!')),
        );
      }
      return;
    }
    if (!mounted || auth.error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Add SHA-1 in Google Cloud Console or use Browser Code Sign-In.'),
        action: SnackBarAction(
          label: 'Setup',
          textColor: AppTheme.accent,
          onPressed: _openSettings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();

    final quickPicks = <_QuickPick>[
      _QuickPick(
        title: 'Liked Songs',
        color: const Color(0xFF450AF5),
        icon: Icons.favorite,
        onTap: () => _openPlaylist(PlaylistModel(
          id: 'sys_favorites',
          title: 'Favorites',
          description: 'Your saved favorite tracks on this device',
          source: PlaylistSource.system,
          accentColorValue: 0xFF450AF5,
          tracks: library.favorites,
        )),
      ),
      if (library.ytLiked.isNotEmpty)
        _QuickPick(
          title: 'YouTube Liked',
          color: const Color(0xFFE91429),
          icon: Icons.thumb_up_rounded,
          onTap: () => _openPlaylist(PlaylistModel(
            id: 'sys_yt_liked',
            title: 'YouTube Liked Music',
            description: 'Synced from your Google / YouTube account',
            source: PlaylistSource.system,
            accentColorValue: 0xFFE91429,
            tracks: library.ytLiked,
          )),
        ),
      if (library.history.isNotEmpty)
        _QuickPick(
          title: 'Recently Played',
          color: const Color(0xFF006450),
          icon: Icons.history_rounded,
          onTap: () => _openPlaylist(PlaylistModel(
            id: 'sys_history',
            title: 'Recently Played',
            description: 'Your listening history',
            source: PlaylistSource.system,
            accentColorValue: 0xFF006450,
            tracks: library.history,
          )),
        ),
      ...library.customPlaylists.take(2).map((p) => _QuickPick(
            title: p.title,
            imageUrl: p.thumbnailUrl.isNotEmpty
                ? p.thumbnailUrl
                : (p.tracks.isNotEmpty ? p.tracks.first.highResThumbnail : ''),
            color: Color(p.accentColorValue),
            icon: Icons.queue_music,
            onTap: () => _openPlaylist(p),
          )),
      ...library.ytPlaylists.take(2).map((p) => _QuickPick(
            title: p.title,
            imageUrl: p.thumbnailUrl,
            color: const Color(0xFF282828),
            icon: Icons.playlist_play,
            onTap: () => _openPlaylist(p),
          )),
      ...SampleCatalog.featuredMixes.take(2).map((p) => _QuickPick(
            title: p.title,
            imageUrl: p.thumbnailUrl,
            color: Color(p.accentColorValue),
            icon: Icons.graphic_eq,
            onTap: () => _openPlaylist(p),
          )),
    ].take(6).toList();

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1E3A28), AppTheme.background, AppTheme.background],
            stops: [0.0, 0.22, 1.0],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: RefreshIndicator(
            color: AppTheme.accent,
            backgroundColor: AppTheme.surfaceElevated,
            onRefresh: () async {
              if (auth.isSignedIn) {
                final token = await auth.getAccessToken();
                if (token != null) {
                  await library.syncFromYouTube(accessToken: token);
                }
              }
            },
            child: ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                // Top bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: _openSettings,
                        child: CircleAvatar(
                          radius: 19,
                          backgroundColor: AppTheme.accent,
                          backgroundImage:
                              auth.photoUrl != null ? NetworkImage(auth.photoUrl!) : null,
                          child: auth.photoUrl == null
                              ? Text(
                                  auth.displayName.isNotEmpty
                                      ? auth.displayName[0].toUpperCase()
                                      : 'T',
                                  style: const TextStyle(
                                    color: Colors.black,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          Formatters.greeting(),
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          if (auth.isSignedIn) {
                            auth.getAccessToken().then((t) {
                              if (t != null) library.syncFromYouTube(accessToken: t);
                            });
                          } else {
                            _signInAndSync();
                          }
                        },
                        tooltip: auth.isSignedIn ? 'Sync YouTube' : 'Sign in with Google',
                        icon: library.isSyncing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.accent,
                                ),
                              )
                            : const Icon(Icons.sync_rounded),
                      ),
                      IconButton(
                        onPressed: _openSettings,
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                ),

                // Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: ['All', 'Music', 'Playlists', 'History'].map((label) {
                      final active = _filter == label;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: active,
                          onSelected: (_) => setState(() => _filter = label),
                          showCheckmark: false,
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Sign in CTA Banner if not signed in
                if (!auth.isSignedIn && _filter == 'All')
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1DB954), Color(0xFF0E6B31)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.play_circle_fill, color: Colors.black, size: 38),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Connect YouTube Account',
                                style: TextStyle(
                                  color: Colors.black,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Sign in with Google to sync liked music, playlists & subscriptions.',
                                style: TextStyle(color: Colors.black87, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.black,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          onPressed: auth.isLoading ? null : _signInAndSync,
                          child: const Text('Sign In', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),

                // Quick Picks 2-column grid
                if (_filter == 'All' || _filter == 'Playlists') ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: quickPicks.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 3.1,
                      ),
                      itemBuilder: (_, idx) {
                        final q = quickPicks[idx];
                        return InkWell(
                          onTap: q.onTap,
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceElevated.withValues(alpha: 0.9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(6)),
                                  child: q.imageUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: q.imageUrl,
                                          width: 54,
                                          height: double.infinity,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) => _iconBox(q.color, q.icon),
                                        )
                                      : _iconBox(q.color, q.icon),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    q.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // Your YouTube Playlists Carousel
                if ((_filter == 'All' || _filter == 'Playlists') &&
                    library.ytPlaylists.isNotEmpty) ...[
                  _sectionTitle('Your YouTube Playlists'),
                  _horizontalPlaylists(library.ytPlaylists),
                ],

                // Custom Playlists Carousel
                if ((_filter == 'All' || _filter == 'Playlists') &&
                    library.customPlaylists.isNotEmpty) ...[
                  _sectionTitle('Your Mixes & Custom Playlists'),
                  _horizontalPlaylists(library.customPlaylists),
                ],

                // Featured Mixes
                if (_filter == 'All' || _filter == 'Playlists') ...[
                  _sectionTitle('Made For You'),
                  _horizontalPlaylists(SampleCatalog.featuredMixes),
                ],

                // Subscribed Channels
                if (_filter == 'All' && library.ytSubs.isNotEmpty) ...[
                  _sectionTitle('Your Subscribed Artists'),
                  SizedBox(
                    height: 132,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: library.ytSubs.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (_, idx) {
                        final ch = library.ytSubs[idx];
                        return GestureDetector(
                          onTap: () => _openPlaylist(PlaylistModel(
                            id: 'channel_${ch.id}',
                            title: ch.title,
                            description: ch.description,
                            thumbnailUrl: ch.thumbnailUrl,
                            source: PlaylistSource.system,
                            tracks: const [],
                          )),
                          child: SizedBox(
                            width: 90,
                            child: Column(
                              children: [
                                CircleAvatar(
                                  radius: 42,
                                  backgroundColor: AppTheme.surfaceElevated,
                                  backgroundImage: ch.thumbnailUrl.isNotEmpty
                                      ? NetworkImage(ch.thumbnailUrl)
                                      : null,
                                  child: ch.thumbnailUrl.isEmpty
                                      ? const Icon(Icons.person, size: 36, color: AppTheme.textSecondary)
                                      : null,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  ch.title,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                // Recently Played list
                if ((_filter == 'All' || _filter == 'History') &&
                    library.history.isNotEmpty) ...[
                  _sectionTitle('Recently Played'),
                  ...library.history.take(_filter == 'History' ? 25 : 5).map(
                        (track) => TrackTile(
                          track: track,
                          isCurrent: player.currentTrack?.id == track.id,
                          isPlaying: player.isPlaying,
                          onTap: () => player.playTrack(track, queue: library.history),
                          onMoreTap: () => showTrackOptionsSheet(context, track),
                        ),
                      ),
                ],

                // Music Picks
                if (_filter == 'All' || _filter == 'Music') ...[
                  _sectionTitle(
                    library.ytLiked.isNotEmpty ? 'Liked on YouTube' : 'Quick Play Tracks',
                  ),
                  ...(_trackList(library.ytLiked.isNotEmpty
                          ? library.ytLiked
                          : SampleCatalog.featuredTracks))
                      .map((track) {
                    final list = library.ytLiked.isNotEmpty
                        ? library.ytLiked
                        : SampleCatalog.featuredTracks;
                    return TrackTile(
                      track: track,
                      isCurrent: player.currentTrack?.id == track.id,
                      isPlaying: player.isPlaying,
                      onTap: () => player.playTrack(track, queue: list),
                      onMoreTap: () => showTrackOptionsSheet(context, track),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Track> _trackList(List<Track> source) => source.take(8).toList();

  Widget _iconBox(Color color, IconData icon) => Container(
        width: 54,
        height: double.infinity,
        color: color,
        child: Icon(icon, color: Colors.white, size: 24),
      );

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 10),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }

  Widget _horizontalPlaylists(List<PlaylistModel> items) {
    return SizedBox(
      height: 198,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, idx) {
          final p = items[idx];
          return PlaylistCard(playlist: p, onTap: () => _openPlaylist(p));
        },
      ),
    );
  }
}

class _QuickPick {
  final String title;
  final String imageUrl;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  _QuickPick({
    required this.title,
    this.imageUrl = '',
    required this.color,
    required this.icon,
    required this.onTap,
  });
}
