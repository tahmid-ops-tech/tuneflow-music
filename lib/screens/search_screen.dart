import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/track.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/sample_catalog.dart';
import '../widgets/track_options_sheet.dart';
import '../widgets/track_tile.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _isSearching = false;
  List<Track> _results = [];
  String? _error;
  bool _usedRemote = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      setState(() {
        _results = [];
        _error = null;
        _isSearching = false;
        _usedRemote = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _performSearch(value));
  }

  Future<void> _performSearch(String rawQuery, {bool saveHistory = false}) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return;

    final auth = context.read<AuthProvider>();
    final library = context.read<LibraryProvider>();

    if (saveHistory) {
      await library.addRecentSearch(query);
    }

    // Check if user pasted a direct YouTube URL or 11-char video ID
    final directId = Formatters.extractVideoId(query);
    if (directId != null && (query.contains('http') || query.contains('youtu') || query.length == 11)) {
      setState(() {
        _isSearching = true;
        _error = null;
      });
      final token = auth.isSignedIn ? await auth.getAccessToken() : null;
      final track = await library.api.fetchSingleVideo(
        videoId: directId,
        accessToken: token,
        apiKey: auth.apiKey,
      );
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _usedRemote = true;
        _results = track != null ? [track] : [];
      });
      return;
    }

    final localHits = library.searchLocal(query);

    if (!auth.hasYouTubeAccess) {
      setState(() {
        _isSearching = false;
        _usedRemote = false;
        _results = localHits;
        _error = 'Showing local/cached results. Sign in with Google or add a YouTube API Key in Settings to search all of YouTube.';
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _error = null;
    });

    try {
      final token = auth.isSignedIn ? await auth.getAccessToken() : null;
      final ytResults = await library.api.searchMusic(
        query: query,
        accessToken: token,
        apiKey: auth.apiKey,
      );
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _usedRemote = true;
        _results = ytResults;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSearching = false;
        _usedRemote = false;
        _results = localHits;
        _error = 'YouTube search error: $e';
      });
    }
  }

  void _runChipSearch(String query) {
    _controller.text = query;
    _performSearch(query, saveHistory: true);
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();
    final hasQuery = _controller.text.trim().isNotEmpty;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 130),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text(
                'Search',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.5),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                onChanged: _onQueryChanged,
                onSubmitted: (v) => _performSearch(v, saveHistory: true),
                textInputAction: TextInputAction.search,
                style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'Songs, artists, or paste YouTube URL',
                  hintStyle: const TextStyle(color: Colors.black54, fontWeight: FontWeight.w500),
                  prefixIcon: const Icon(Icons.search, color: Colors.black87),
                  suffixIcon: hasQuery
                      ? IconButton(
                          icon: const Icon(Icons.close, color: Colors.black87),
                          onPressed: () {
                            _controller.clear();
                            _onQueryChanged('');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppTheme.accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            if (_isSearching)
              const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator(color: AppTheme.accent)),
              )
            else if (hasQuery) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  _usedRemote
                      ? 'YouTube Results (${_results.length})'
                      : 'Local Library Results (${_results.length})',
                  style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ),
              if (_results.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No matching tracks found.\nTry pasting a YouTube link or different keywords.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ),
                )
              else
                ..._results.map((track) => TrackTile(
                      track: track,
                      isCurrent: player.currentTrack?.id == track.id,
                      isPlaying: player.isPlaying,
                      onTap: () {
                        library.addRecentSearch(_controller.text);
                        player.playTrack(track, queue: _results);
                      },
                      onMoreTap: () => showTrackOptionsSheet(context, track),
                    )),
            ] else ...[
              // Recent searches
              if (library.recentSearches.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 8, 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Recent Searches',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      TextButton(
                        onPressed: library.clearRecentSearches,
                        child: const Text('Clear', style: TextStyle(color: AppTheme.textSecondary)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: library.recentSearches.map((q) {
                      return InputChip(
                        label: Text(q),
                        onPressed: () => _runChipSearch(q),
                        onDeleted: () => library.removeRecentSearch(q),
                        deleteIconColor: AppTheme.textSecondary,
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(
                  'Browse all',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: SampleCatalog.genres.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.9,
                  ),
                  itemBuilder: (_, idx) {
                    final g = SampleCatalog.genres[idx];
                    return GestureDetector(
                      onTap: () => _runChipSearch(g.query),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: g.color,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Stack(
                          children: [
                            Text(
                              g.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Positioned(
                              right: -4,
                              bottom: -4,
                              child: Transform.rotate(
                                angle: 0.35,
                                child: Icon(
                                  g.icon,
                                  color: Colors.white24,
                                  size: 48,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
