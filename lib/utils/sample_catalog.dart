import 'package:flutter/material.dart';
import '../models/track.dart';
import '../models/playlist_model.dart';

class GenreCategory {
  final String title;
  final String query;
  final Color color;
  final IconData icon;

  const GenreCategory({
    required this.title,
    required this.query,
    required this.color,
    required this.icon,
  });
}

class SampleCatalog {
  static const List<Track> featuredTracks = [
    Track(
      id: '60ItHLz5WEA',
      title: 'Faded',
      artist: 'Alan Walker',
      thumbnailUrl: 'https://i.ytimg.com/vi/60ItHLz5WEA/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 32),
      source: 'sample',
    ),
    Track(
      id: 'K4DyBUG242c',
      title: 'On & On',
      artist: 'Cartoon, Jéja feat. Daniel Levi',
      thumbnailUrl: 'https://i.ytimg.com/vi/K4DyBUG242c/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 28),
      source: 'sample',
    ),
    Track(
      id: '3nQNiWdeH2Q',
      title: 'Heroes Tonight',
      artist: 'Janji feat. Johnning',
      thumbnailUrl: 'https://i.ytimg.com/vi/3nQNiWdeH2Q/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 28),
      source: 'sample',
    ),
    Track(
      id: 'yJg-Y5byMMw',
      title: 'Mortals',
      artist: 'Warriyo feat. Laura Brehm',
      thumbnailUrl: 'https://i.ytimg.com/vi/yJg-Y5byMMw/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 50),
      source: 'sample',
    ),
    Track(
      id: 'TW9d8vYrVFQ',
      title: 'Sky High',
      artist: 'Elektronomia',
      thumbnailUrl: 'https://i.ytimg.com/vi/TW9d8vYrVFQ/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 58),
      source: 'sample',
    ),
    Track(
      id: 'AOeY-nDp7hI',
      title: 'Invincible',
      artist: 'DEAF KEV',
      thumbnailUrl: 'https://i.ytimg.com/vi/AOeY-nDp7hI/hqdefault.jpg',
      duration: Duration(minutes: 4, seconds: 33),
      source: 'sample',
    ),
    Track(
      id: 'J2X5mJ3HDYE',
      title: 'Blank',
      artist: 'Disfigure',
      thumbnailUrl: 'https://i.ytimg.com/vi/J2X5mJ3HDYE/hqdefault.jpg',
      duration: Duration(minutes: 3, seconds: 29),
      source: 'sample',
    ),
    Track(
      id: 'bM7SZ5SBzyY',
      title: 'Fade',
      artist: 'Alan Walker',
      thumbnailUrl: 'https://i.ytimg.com/vi/bM7SZ5SBzyY/hqdefault.jpg',
      duration: Duration(minutes: 4, seconds: 24),
      source: 'sample',
    ),
  ];

  static List<PlaylistModel> get featuredMixes => [
        PlaylistModel(
          id: 'mix_edm',
          title: 'Electronic & Chill',
          description: 'Curated embeddable electronic & NCS favorites',
          thumbnailUrl: 'https://i.ytimg.com/vi/K4DyBUG242c/hqdefault.jpg',
          itemCount: 4,
          source: PlaylistSource.system,
          accentColorValue: 0xFF1DB954,
          tracks: featuredTracks.sublist(0, 4),
        ),
        PlaylistModel(
          id: 'mix_workout',
          title: 'Energy Boost',
          description: 'High-energy beats for workouts & coding sessions',
          thumbnailUrl: 'https://i.ytimg.com/vi/TW9d8vYrVFQ/hqdefault.jpg',
          itemCount: 4,
          source: PlaylistSource.system,
          accentColorValue: 0xFFE8115B,
          tracks: featuredTracks.sublist(4, 8),
        ),
        PlaylistModel(
          id: 'mix_discover',
          title: 'Starter Mix',
          description: 'Ready to play while you connect your YouTube account',
          thumbnailUrl: 'https://i.ytimg.com/vi/60ItHLz5WEA/hqdefault.jpg',
          itemCount: featuredTracks.length,
          source: PlaylistSource.system,
          accentColorValue: 0xFF503750,
          tracks: featuredTracks,
        ),
      ];

  static const List<GenreCategory> genres = [
    GenreCategory(title: 'Bangla Hits', query: 'bangla hit songs', color: Color(0xFF148A08), icon: Icons.music_note),
    GenreCategory(title: 'Pop', query: 'top pop music', color: Color(0xFFE8115B), icon: Icons.star),
    GenreCategory(title: 'Lo-Fi Chill', query: 'lofi chill beats', color: Color(0xFF477D95), icon: Icons.headphones),
    GenreCategory(title: 'Bollywood', query: 'bollywood hits music', color: Color(0xFFFF6437), icon: Icons.album),
    GenreCategory(title: 'Hip-Hop', query: 'hip hop music', color: Color(0xFFDC148C), icon: Icons.mic),
    GenreCategory(title: 'Rock', query: 'classic rock songs', color: Color(0xFFE91429), icon: Icons.electric_bolt),
    GenreCategory(title: 'Electronic', query: 'electronic dance music ncs', color: Color(0xFF006450), icon: Icons.graphic_eq),
    GenreCategory(title: 'Focus', query: 'instrumental focus study music', color: Color(0xFF503750), icon: Icons.self_improvement),
    GenreCategory(title: 'Workout', query: 'workout gym music', color: Color(0xFF777777), icon: Icons.fitness_center),
    GenreCategory(title: 'Acoustic', query: 'acoustic guitar cover songs', color: Color(0xFF8D67AB), icon: Icons.audiotrack),
    GenreCategory(title: 'Indie', query: 'indie music playlist', color: Color(0xFF608108), icon: Icons.radio),
    GenreCategory(title: 'Podcasts', query: 'bangla tech podcast', color: Color(0xFF006450), icon: Icons.podcasts),
  ];

  static const List<int> playlistColors = [
    0xFF1DB954,
    0xFFE8115B,
    0xFF477D95,
    0xFFFF6437,
    0xFF8D67AB,
    0xFF503750,
    0xFF148A08,
    0xFFE91429,
    0xFF2D46B9,
  ];
}
