import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/mini_player.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import 'now_playing_screen.dart';
import 'search_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  bool _nowPlayingOpen = false;
  bool _showVideo = false;

  final List<Widget> _pages = const [
    HomeScreen(),
    SearchScreen(),
    LibraryScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final auth = context.read<AuthProvider>();
      final library = context.read<LibraryProvider>();
      final player = context.read<PlayerProvider>();
      _showVideo = player.preferVideoMode;

      await auth.initSilent();
      if (auth.isSignedIn) {
        final token = await auth.getAccessToken();
        if (token != null) {
          await library.syncFromYouTube(accessToken: token);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final hasTrack = player.currentTrack != null;
    final safeTop = MediaQuery.of(context).padding.top;
    final screenWidth = MediaQuery.of(context).size.width;
    final videoHeight = (screenWidth - 40) * 9 / 16;
    final showVideoStage = _nowPlayingOpen && _showVideo && hasTrack;

    return PopScope(
      canPop: !_nowPlayingOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _nowPlayingOpen) {
          setState(() => _nowPlayingOpen = false);
        }
      },
      child: Stack(
        children: [
          // Layer 1: Primary Tab Scaffold + MiniPlayer + BottomNav
          Scaffold(
            body: Stack(
              children: [
                IndexedStack(
                  index: _tabIndex,
                  children: _pages,
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasTrack)
                        MiniPlayer(
                          onTap: () => setState(() {
                            _nowPlayingOpen = true;
                            _showVideo = player.preferVideoMode;
                          }),
                        ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0x00121212), Color(0xF5121212), Color(0xFF121212)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                        child: BottomNavigationBar(
                          currentIndex: _tabIndex,
                          onTap: (i) => setState(() => _tabIndex = i),
                          backgroundColor: Colors.transparent,
                          items: const [
                            BottomNavigationBarItem(
                              icon: Icon(Icons.home_outlined),
                              activeIcon: Icon(Icons.home_rounded),
                              label: 'Home',
                            ),
                            BottomNavigationBarItem(
                              icon: Icon(Icons.search_outlined),
                              activeIcon: Icon(Icons.search_rounded),
                              label: 'Search',
                            ),
                            BottomNavigationBarItem(
                              icon: Icon(Icons.library_music_outlined),
                              activeIcon: Icon(Icons.library_music_rounded),
                              label: 'Library',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Layer 2: Full Now Playing Overlay (no Navigator push so player stays mounted)
          if (_nowPlayingOpen && hasTrack)
            Positioned.fill(
              child: Material(
                color: AppTheme.background,
                child: NowPlayingScreen(
                  showVideo: _showVideo,
                  onToggleVideo: () => setState(() => _showVideo = !_showVideo),
                  onMinimize: () => setState(() => _nowPlayingOpen = false),
                ),
              ),
            ),

          // Layer 3: Single persistent YoutubePlayer WebView.
          // Stays alive unobtrusively when browsing or in Album Art mode,
          // and smoothly sits in the exact 16:9 stage when Video mode is active.
          Positioned(
            top: showVideoStage ? safeTop + 118 : null,
            bottom: showVideoStage ? null : -400,
            left: showVideoStage ? 20 : 0,
            right: showVideoStage ? 20 : null,
            width: showVideoStage ? null : 220,
            height: showVideoStage ? videoHeight : 124,
            child: IgnorePointer(
              ignoring: !showVideoStage,
              child: Opacity(
                opacity: showVideoStage ? 1.0 : 0.01,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: YoutubePlayer(
                    controller: player.ytController,
                    aspectRatio: 16 / 9,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
