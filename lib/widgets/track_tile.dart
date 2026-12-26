import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/track.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class TrackTile extends StatelessWidget {
  final Track track;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback? onMoreTap;
  final Widget? trailing;
  final bool showDuration;

  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.isCurrent = false,
    this.isPlaying = false,
    this.onMoreTap,
    this.trailing,
    this.showDuration = true,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CachedNetworkImage(
                    imageUrl: track.highResThumbnail,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(
                      width: 52,
                      height: 52,
                      color: AppTheme.surfaceElevated,
                      child: const Icon(Icons.music_note, color: AppTheme.textSecondary, size: 22),
                    ),
                    errorWidget: (_, __, ___) => Container(
                      width: 52,
                      height: 52,
                      color: AppTheme.surfaceElevated,
                      child: const Icon(Icons.music_note, color: AppTheme.textSecondary, size: 22),
                    ),
                  ),
                  if (isCurrent)
                    Container(
                      width: 52,
                      height: 52,
                      color: Colors.black54,
                      child: Icon(
                        isPlaying ? Icons.graphic_eq : Icons.pause,
                        color: AppTheme.accent,
                        size: 24,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isCurrent ? AppTheme.accent : AppTheme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                        ),
                      ),
                      if (showDuration && track.duration > Duration.zero) ...[
                        const Text(' • ', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
                        Text(
                          Formatters.formatDuration(track.duration),
                          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onMoreTap != null)
              IconButton(
                onPressed: onMoreTap,
                icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary, size: 22),
                splashRadius: 20,
              ),
          ],
        ),
      ),
    );
  }
}
