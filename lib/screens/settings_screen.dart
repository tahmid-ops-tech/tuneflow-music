import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/device_signin_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _openSystemEqualizer() async {
    try {
      const intent = AndroidIntent(
        action: 'android.media.action.DISPLAY_AUDIO_EFFECT_CONTROL_PANEL',
        arguments: {
          'android.media.extra.AUDIO_SESSION': 0,
          'android.media.extra.CONTENT_TYPE': 0, // CONTENT_TYPE_MUSIC
        },
      );
      await intent.launch();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No system equalizer app found on this device.'),
          ),
        );
      }
    }
  }

  Future<void> _editApiKeyDialog() async {
    final auth = context.read<AuthProvider>();
    final ctrl = TextEditingController(text: auth.apiKey);
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('YouTube Data API v3 Key'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Optional: Add your own YouTube Data API v3 key to search YouTube music even without Google Sign-In.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              decoration: const InputDecoration(hintText: 'AIzaSy...'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              await auth.setApiKey(ctrl.text);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('YouTube API Key saved')),
              );
            },
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _showSetupGuide() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Google Sign-In Setup Guide'),
        content: const SingleChildScrollView(
          child: Text(
            'METHOD 1 — Browser Code (Recommended, No SHA-1!):\n'
            '1. Open console.cloud.google.com & create a project.\n'
            '2. Enable "YouTube Data API v3".\n'
            '3. OAuth consent screen → add your Google email as a Test user.\n'
            '4. Credentials → Create OAuth client ID → type: "TVs and Limited Input devices".\n'
            '5. Tap "Sign in with Browser Code" in Settings, paste Client ID & Secret, and approve in browser!\n\n'
            'METHOD 2 — Native Sign-In (Optional):\n'
            'Create an Android OAuth Client ID for package com.tahmid.tuneflow using the SHA-1 printed on the GitHub Release page.\n\n'
            'METHOD 3 — Quick Search Only:\n'
            'Paste a YouTube Data API v3 Key in Settings.',
            style: TextStyle(fontSize: 13, height: 1.45, color: AppTheme.textSecondary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it', style: TextStyle(color: AppTheme.accent)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final library = context.watch<LibraryProvider>();
    final player = context.watch<PlayerProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          _sectionHeader('Account & YouTube Sync'),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.accent,
              backgroundImage: auth.photoUrl != null ? NetworkImage(auth.photoUrl!) : null,
              child: auth.photoUrl == null
                  ? const Icon(Icons.person, color: Colors.black)
                  : null,
            ),
            title: Text(auth.displayName, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(auth.email, style: const TextStyle(color: AppTheme.textSecondary)),
            trailing: auth.isSignedIn
                ? OutlinedButton(
                    onPressed: auth.signOut,
                    child: const Text('Sign out'),
                  )
                : ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accent,
                      foregroundColor: Colors.black,
                    ),
                    onPressed: auth.isLoading
                        ? null
                        : () async {
                            final ok = await auth.signIn();
                            if (ok) {
                              final t = await auth.getAccessToken();
                              if (t != null) await library.syncFromYouTube(accessToken: t);
                            } else if (auth.error != null && mounted) {
                              showDeviceSignInDialog(context);
                            }
                          },
                    child: const Text('Sign in', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
          ),
          if (auth.error != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.danger.withValues(alpha: 0.45)),
              ),
              child: Text(
                auth.error!,
                style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.4),
              ),
            ),
          if (!auth.isSignedIn)
            ListTile(
              leading: const Icon(Icons.qr_code_2_rounded, color: AppTheme.accent),
              title: const Text(
                'Sign in with Browser Code (Recommended)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Works without SHA-1 or rebuilding the APK',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right, color: AppTheme.accent),
              onTap: () => showDeviceSignInDialog(context),
            ),
          ListTile(
            leading: const Icon(Icons.key_outlined),
            title: const Text('YouTube Data API v3 Key'),
            subtitle: Text(
              auth.apiKey.isEmpty ? 'Not configured (optional)' : 'Configured ••••••••',
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editApiKeyDialog,
          ),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: const Text('OAuth & API Setup Guide'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showSetupGuide,
          ),

          const Divider(height: 24),
          _sectionHeader('Audio & Equalizer'),
          ListTile(
            leading: const Icon(Icons.equalizer_rounded, color: AppTheme.accent),
            title: const Text('System Equalizer'),
            subtitle: const Text('Open Android audio effects / bass boost panel',
                style: TextStyle(color: AppTheme.textSecondary)),
            trailing: const Icon(Icons.open_in_new, size: 18),
            onTap: _openSystemEqualizer,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Player Volume', style: TextStyle(fontSize: 15)),
                    Text('${player.volume}%', style: const TextStyle(color: AppTheme.textSecondary)),
                  ],
                ),
                Slider(
                  value: player.volume.toDouble(),
                  min: 0,
                  max: 100,
                  activeColor: AppTheme.accent,
                  onChanged: (v) => player.setVolume(v.round()),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.speed_rounded),
            title: const Text('Playback Speed'),
            trailing: DropdownButton<double>(
              value: player.playbackSpeed,
              dropdownColor: AppTheme.surfaceElevated,
              underline: const SizedBox.shrink(),
              items: const [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]
                  .map((s) => DropdownMenuItem(value: s, child: Text('${s}x')))
                  .toList(),
              onChanged: (v) {
                if (v != null) player.setPlaybackSpeed(v);
              },
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.skip_next_rounded),
            title: const Text('Autoplay next song'),
            subtitle: const Text('Automatically advance queue when track ends',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            value: player.autoPlayNext,
            activeColor: AppTheme.accent,
            onChanged: player.setAutoPlayNext,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.smart_display_outlined),
            title: const Text('Default to video mode'),
            subtitle: const Text('Show YouTube video instead of album art on Now Playing',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            value: player.preferVideoMode,
            activeColor: AppTheme.accent,
            onChanged: player.setPreferVideoMode,
          ),

          const Divider(height: 24),
          _sectionHeader('Offline Metadata Cache'),
          ListTile(
            leading: const Icon(Icons.offline_pin_outlined),
            title: const Text('Cached YouTube Data'),
            subtitle: Text(
              '${library.ytPlaylists.length} playlists • ${library.ytLiked.length} liked • Last sync: ${Formatters.relativeTime(library.lastSync)}',
              style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            trailing: TextButton(
              onPressed: () async {
                await library.clearYoutubeCache();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Cleared YouTube metadata cache')),
                  );
                }
              },
              child: const Text('Clear', style: TextStyle(color: AppTheme.danger)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Clear listening history'),
            subtitle: Text('${library.history.length} saved tracks',
                style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            onTap: () async {
              await library.clearHistory();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('History cleared')),
                );
              }
            },
          ),

          const Divider(height: 24),
          _sectionHeader('About TuneFlow'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('TuneFlow v1.1.0'),
            subtitle: Text(
              'Uses official Google OAuth, YouTube Data API v3, embedded YouTube IFrame Player, and LRCLIB synced lyrics.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
            color: AppTheme.accent,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.0,
          ),
        ),
      );
}
