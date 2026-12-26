import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_provider.dart';
import '../providers/library_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

Future<void> showDeviceSignInDialog(BuildContext context) async {
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _DeviceSignInDialog(),
  );
}

class _DeviceSignInDialog extends StatefulWidget {
  const _DeviceSignInDialog();

  @override
  State<_DeviceSignInDialog> createState() => _DeviceSignInDialogState();
}

class _DeviceSignInDialogState extends State<_DeviceSignInDialog> {
  late final TextEditingController _clientIdCtrl;
  late final TextEditingController _clientSecretCtrl;

  DeviceCodeData? _codeData;
  Timer? _pollTimer;
  bool _loading = false;
  String? _error;
  String _status = '';

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _clientIdCtrl = TextEditingController(text: auth.oauthClientId);
    _clientSecretCtrl = TextEditingController(text: auth.oauthClientSecret);
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _clientIdCtrl.dispose();
    _clientSecretCtrl.dispose();
    super.dispose();
  }

  Future<void> _startDeviceFlow() async {
    final clientId = _clientIdCtrl.text.trim();
    final clientSecret = _clientSecretCtrl.text.trim();
    if (clientId.isEmpty) {
      setState(() => _error = 'Please paste your OAuth Client ID first.');
      return;
    }

    final auth = context.read<AuthProvider>();
    await auth.saveOauthCredentials(clientId: clientId, clientSecret: clientSecret);

    setState(() {
      _loading = true;
      _error = null;
      _status = 'Requesting login code from Google...';
    });

    try {
      final data = await auth.authService.requestDeviceCode(clientId: clientId);
      await Clipboard.setData(ClipboardData(text: data.userCode));
      if (!mounted) return;
      setState(() {
        _loading = false;
        _codeData = data;
        _status = 'Code copied! Enter it in your browser and tap Allow.';
      });
      _startPolling(data, clientId, clientSecret);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
        _status = '';
      });
    }
  }

  void _startPolling(DeviceCodeData data, String clientId, String clientSecret) {
    _pollTimer?.cancel();
    final intervalSec = data.interval < 5 ? 5 : data.interval;
    _pollTimer = Timer.periodic(Duration(seconds: intervalSec), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      try {
        final auth = context.read<AuthProvider>();
        final tokenResult = await auth.authService.pollDeviceToken(
          clientId: clientId,
          clientSecret: clientSecret,
          deviceCode: data.deviceCode,
        );
        if (tokenResult != null) {
          timer.cancel();
          setState(() => _status = 'Signed in! Syncing your YouTube library...');
          await auth.completeDeviceSignIn(tokenResult);
          final library = context.read<LibraryProvider>();
          await library.syncFromYouTube(accessToken: tokenResult.accessToken);
          if (!mounted) return;
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Connected & synced with YouTube!')),
          );
        }
      } catch (e) {
        timer.cancel();
        if (!mounted) return;
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _status = '';
          _codeData = null;
        });
      }
    });
  }

  Future<void> _openVerificationUrl() async {
    final url = _codeData?.verificationUrl ?? 'https://www.google.com/device';
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Browser Code Sign-In'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No SHA-1 or APK rebuild needed! Uses Google\'s official Device Login for YouTube read-only access.',
              style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            if (_codeData == null) ...[
              TextField(
                controller: _clientIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'OAuth Client ID',
                  hintText: 'xxxx.apps.googleusercontent.com',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _clientSecretCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'OAuth Client Secret',
                  hintText: 'GOCSPX-...',
                ),
              ),
              const SizedBox(height: 12),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'How to get Client ID & Secret (2 min)',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.accent, fontWeight: FontWeight.w700),
                ),
                children: const [
                  Text(
                    '1. Open console.cloud.google.com and create a project.\n'
                    '2. Enable "YouTube Data API v3".\n'
                    '3. Configure OAuth consent screen → add your Google email as a Test user.\n'
                    '4. Credentials → Create OAuth client ID → Application type: "TVs and Limited Input devices".\n'
                    '5. Copy the Client ID & Client Secret here — no SHA-1 needed!',
                    style: TextStyle(fontSize: 12, color: AppTheme.textSecondary, height: 1.45),
                  ),
                ],
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.accent, width: 1.5),
                ),
                child: Column(
                  children: [
                    const Text(
                      'ENTER THIS CODE',
                      style: TextStyle(fontSize: 11, letterSpacing: 1.2, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    SelectableText(
                      _codeData!.userCode,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3,
                        color: AppTheme.accent,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: _codeData!.userCode));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Code copied!')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16, color: Colors.white),
                          label: const Text('Copy', style: TextStyle(color: Colors.white)),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accent,
                            foregroundColor: Colors.black,
                          ),
                          onPressed: _openVerificationUrl,
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('Open Google', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _status,
                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: AppTheme.danger, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            _pollTimer?.cancel();
            Navigator.pop(context);
          },
          child: const Text('Cancel', style: TextStyle(color: AppTheme.textSecondary)),
        ),
        if (_codeData == null)
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.black,
            ),
            onPressed: _loading ? null : _startDeviceFlow,
            child: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                  )
                : const Text('Get Code', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}
