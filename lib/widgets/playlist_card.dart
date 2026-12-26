import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/playlist_model.dart';
import '../theme/app_theme.dart';

class PlaylistCard extends StatelessWidget {
  final PlaylistModel playlist;
  final VoidCallback onTap;
  final double width;

  const PlaylistCard({
    super.key,
    required this.playlist,
    required this.onTap,
    this.width = 148,
  });

  @override
  Widget build(BuildContext context) {
    final thumb = playlist.thumbnailUrl.isNotEmpty
        ? playlist.thumbnailUrl
        : (playlist.tracks.isNotEmpty ? playlist.tracks.first.highResThumbnail : '');

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: thumb.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: thumb,
                      width: width,
                      height: width,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => _placeholder(),
                      errorWidget: (_, __, ___) => _placeholder(),
                    )
                  : _placeholder(),
            ),
            const SizedBox(height: 8),
            Text(
              playlist.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              playlist.source == PlaylistSource.youtube
                  ? 'YouTube • ${playlist.effectiveCount} tracks'
                  : playlist.source == PlaylistSource.local
                      ? 'Playlist • ${playlist.effectiveCount} tracks'
                      : '${playlist.effectiveCount} tracks',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: width,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(playlist.accentColorValue),
            Color(playlist.accentColorValue).withValues(alpha: 0.4),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Icon(Icons.library_music, color: Colors.white70, size: 46),
    );
  }
}
