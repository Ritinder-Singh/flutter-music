import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../library/providers/library_provider.dart';
import '../../playlists/providers/playlists_provider.dart';
import '../providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _urlController;
  bool _testing = false;
  String? _testResult;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: ref.read(serverUrlProvider));
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;
    await ref.read(serverUrlProvider.notifier).setUrl(url);
    // Invalidate data so it reloads against the new server
    ref.invalidate(libraryProvider);
    ref.invalidate(playlistsProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Server URL saved')),
      );
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final client = ref.read(apiClientProvider);
      await client.getTracks(limit: 1);
      setState(() => _testResult = '✓ Connected');
    } catch (e) {
      setState(() => _testResult = '✗ ${e.toString()}');
    } finally {
      setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Server',
            style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _urlController,
            decoration: const InputDecoration(
              labelText: 'Server URL',
              hintText: 'http://raspberrypi.local:8000',
              prefixIcon: Icon(Icons.dns_outlined),
            ),
            keyboardType: TextInputType.url,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _testing ? null : _testConnection,
                  icon: _testing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering),
                  label: const Text('Test'),
                ),
              ),
            ],
          ),
          if (_testResult != null) ...[
            const SizedBox(height: 8),
            Text(
              _testResult!,
              style: TextStyle(
                color: _testResult!.startsWith('✓') ? Colors.green : Colors.red,
              ),
            ),
          ],
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'Music',
            style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.download_outlined),
            title: const Text('Music Import'),
            subtitle: const Text('Import from Spotify, YouTube Music, Apple Music'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/import'),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.storage_outlined),
            title: const Text('Storage'),
            subtitle: const Text('Disk usage, library stats, iPod capacity'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/storage'),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'Streaming Services',
            style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          _SpotifyTile(),
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 16),
          const Text(
            'About',
            style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_outline),
            title: Text('PixelPod'),
            subtitle: Text('v0.2.0 — Modern companion app for iPod'),
          ),
        ],
      ),
    );
  }
}

class _SpotifyTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStatusProvider);
    return auth.when(
      loading: () => const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.music_note_outlined),
        title: Text('Spotify'),
        trailing: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, __) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.music_note_outlined),
        title: const Text('Spotify'),
        subtitle: const Text('Tap to connect', style: TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _openSpotifyAuth(context, ref),
      ),
      data: (status) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.music_note_outlined),
        title: const Text('Spotify'),
        subtitle: Text(
          status.spotifyConnected ? 'Connected' : 'Not connected — tap to authorize',
          style: TextStyle(
            fontSize: 12,
            color: status.spotifyConnected ? Colors.green : Colors.grey,
          ),
        ),
        trailing: status.spotifyConnected
            ? const Icon(Icons.check_circle_outline, color: Colors.green)
            : const Icon(Icons.chevron_right),
        onTap: status.spotifyConnected ? null : () => _openSpotifyAuth(context, ref),
      ),
    );
  }

  Future<void> _openSpotifyAuth(BuildContext context, WidgetRef ref) async {
    try {
      final url = await ref.read(apiClientProvider).getSpotifyAuthUrl();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Open this URL in a browser:\n$url'),
            duration: const Duration(seconds: 10),
            action: SnackBarAction(label: 'Copy', onPressed: () {}),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to get auth URL: $e')));
      }
    }
  }
}
