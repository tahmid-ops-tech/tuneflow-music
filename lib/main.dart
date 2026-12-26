import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/library_provider.dart';
import 'providers/player_provider.dart';
import 'screens/main_shell.dart';
import 'services/audio_notification_handler.dart';
import 'services/auth_service.dart';
import 'services/storage_service.dart';
import 'services/youtube_api_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: AppTheme.background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  final storage = await StorageService.init();
  final authService = AuthService();
  final apiService = YouTubeApiService();

  AudioNotificationHandler? audioHandler;
  try {
    audioHandler = await AudioService.init(
      builder: () => AudioNotificationHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.tahmid.tuneflow.audio',
        androidNotificationChannelName: 'TuneFlow Music Playback',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
      ),
    );
  } catch (_) {
    // Gracefully continue if foreground media service cannot initialize on device.
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider(authService, storage)),
        ChangeNotifierProvider(create: (_) => LibraryProvider(storage, apiService)),
        ChangeNotifierProxyProvider<LibraryProvider, PlayerProvider>(
          create: (ctx) => PlayerProvider(
            storage,
            ctx.read<LibraryProvider>(),
            audioHandler,
          ),
          update: (_, __, previous) => previous!,
        ),
      ],
      child: const TuneFlowApp(),
    ),
  );
}

class TuneFlowApp extends StatelessWidget {
  const TuneFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TuneFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainShell(),
    );
  }
}
