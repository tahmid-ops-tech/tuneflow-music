import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/track_tile.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final player = context.watch<PlayerProvider>();
    final queue = player.queue;

    return Scaffold(
      appBar: AppBar(
        title: Text('Queue (${queue.length})'),
        actions: [
          if (queue.length > 1)
            TextButton(
              onPressed: player.clearUpcoming,
              child: const Text('Clear upcoming', style: TextStyle(color: AppTheme.accent)),
            ),
        ],
      ),
      body: queue.isEmpty
          ? const Center(
              child: Text(
                'Your queue is empty.\nPick a song to start listening!',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
            )
          : ReorderableListView.builder(
              padding: const EdgeInsets.only(bottom: 40),
              itemCount: queue.length,
              onReorder: player.reorderQueue,
              itemBuilder: (_, idx) {
                final track = queue[idx];
                final isCurrent = idx == player.currentIndex;
                return Dismissible(
                  key: ValueKey('q_${track.id}_$idx'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    color: AppTheme.danger,
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  onDismissed: (_) => player.removeFromQueue(idx),
                  child: TrackTile(
                    track: track,
                    isCurrent: isCurrent,
                    isPlaying: player.isPlaying,
                    onTap: () => player.playTrack(track, queue: queue, index: idx),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (queue.length > 1)
                          IconButton(
                            onPressed: () => player.removeFromQueue(idx),
                            icon: const Icon(Icons.close, size: 18, color: AppTheme.textSecondary),
                          ),
                        const Icon(Icons.drag_handle, color: AppTheme.textSecondary),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
