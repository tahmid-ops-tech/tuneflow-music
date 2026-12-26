import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/track.dart';
import '../providers/library_provider.dart';
import '../theme/app_theme.dart';
import 'create_playlist_dialog.dart';

void showAddToPlaylistSheet(BuildContext context, Track track) {
  showModalBottomSheet(
    context: context,
    backgroundColor: AppTheme.surfaceElevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) {
      return Consumer<LibraryProvider>(
        builder: (ctx, library, _) {
          final playlists = library.customPlaylists;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 12),
                const Text(
                  'Add to Playlist',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.accent.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.add, color: AppTheme.accent),
                  ),
                  title: const Text('Create new playlist', style: TextStyle(fontWeight: FontWeight.w600)),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await showCreatePlaylistDialog(context);
                  },
                ),
                const Divider(height: 1),
                if (playlists.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No custom playlists yet. Create one above!',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: playlists.length,
                      itemBuilder: (_, idx) {
                        final p = playlists[idx];
                        final alreadyIn = p.tracks.any((t) => t.id == track.id);
                        return ListTile(
                          leading: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Color(p.accentColorValue),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.music_note, color: Colors.white),
                          ),
                          title: Text(p.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text('${p.tracks.length} tracks',
                              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                          trailing: alreadyIn
                              ? const Icon(Icons.check_circle, color: AppTheme.accent)
                              : null,
                          onTap: () async {
                            final added = await library.addTrackToPlaylist(p.id, track);
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(added
                                    ? 'Added to "${p.title}"'
                                    : 'Already in "${p.title}"'),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          );
        },
      );
    },
  );
}
