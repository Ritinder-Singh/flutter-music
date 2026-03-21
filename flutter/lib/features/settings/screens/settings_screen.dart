import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/providers/api_client_provider.dart';
import '../../auth/providers/auth_token_provider.dart';
import '../../library/providers/library_provider.dart';
import '../providers/auth_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  // Retag state
  bool _retagRunning = false;
  String _retagLabel = '';
  Timer? _retagPollTimer;

  @override
  void initState() {
    super.initState();
    _checkRetagStatus();
  }

  @override
  void dispose() {
    _retagPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkRetagStatus() async {
    try {
      final s = await ref.read(apiClientProvider).getRetagStatus();
      if (!mounted) return;
      final status = s['status'] as String? ?? 'idle';
      if (status == 'running') {
        _startRetagPolling();
      }
    } catch (_) {}
  }

  Future<void> _startRetag() async {
    try {
      await ref.read(apiClientProvider).startRetag();
      _startRetagPolling();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Retag failed to start: $e')));
      }
    }
  }

  void _startRetagPolling() {
    setState(() => _retagRunning = true);
    _retagPollTimer?.cancel();
    _retagPollTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      try {
        final s = await ref.read(apiClientProvider).getRetagStatus();
        if (!mounted) return;
        final status = s['status'] as String? ?? 'idle';
        final processed = s['processed'] as int? ?? 0;
        final total = s['total'] as int? ?? 0;
        final pct = total > 0 ? (processed / total * 100).toStringAsFixed(0) : '0';
        if (status == 'running') {
          setState(() => _retagLabel = '$processed / $total ($pct%)');
        } else {
          _retagPollTimer?.cancel();
          setState(() {
            _retagRunning = false;
            _retagLabel = status == 'completed'
                ? 'Done — ${s['updated']} tracks updated'
                : status == 'error'
                    ? 'Error: ${s['current_track']}'
                    : '';
          });
          // Refresh library so new tags show immediately
          if (status == 'completed') {
            ref.read(libraryProvider.notifier).refresh();
          }
        }
      } catch (_) {}
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Music ─────────────────────────────────────────────────────────
          const _SectionLabel('Music'),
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

          // ── Fix Metadata ──────────────────────────────────────────────────
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const _SectionLabel('Library Metadata'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1C1C1E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Fix Track Metadata',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Look up artist, album, and album art from Spotify + MusicBrainz for all tracks.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 12),
                if (_retagRunning) ...[
                  Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFFFF9500),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _retagLabel.isEmpty ? 'Starting…' : _retagLabel,
                        style: const TextStyle(color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                ] else ...[
                  if (_retagLabel.isNotEmpty) ...[
                    Text(
                      _retagLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: _retagLabel.startsWith('Done')
                            ? Colors.green
                            : Colors.red,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _startRetag,
                      icon: const Icon(Icons.auto_fix_high_outlined),
                      label: const Text('Fix Metadata + Album Art'),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── Streaming Services ────────────────────────────────────────────
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const _SectionLabel('Streaming Services'),
          const SizedBox(height: 8),
          _SpotifyTile(),

          // ── About ─────────────────────────────────────────────────────────
          const SizedBox(height: 32),
          const Divider(),
          const SizedBox(height: 16),
          const _SectionLabel('About'),
          const SizedBox(height: 8),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.info_outline),
            title: Text('PixelPod'),
            subtitle: Text('v0.2.0 — Modern companion app for iPod'),
          ),

          // ── Account ───────────────────────────────────────────────────────
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const _SectionLabel('Account'),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Sign Out', style: TextStyle(color: Colors.red)),
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text('You will need to sign in again to use the app.'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Sign Out', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
              if (confirmed == true && mounted) {
                await ref.read(authTokenProvider.notifier).logout();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Colors.grey,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      );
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
        trailing: SizedBox(
            width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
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
      final urlStr = await ref.read(apiClientProvider).getSpotifyAuthUrl();
      final uri = Uri.tryParse(urlStr);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        // Fallback: copy to clipboard
        await Clipboard.setData(ClipboardData(text: urlStr));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Auth URL copied — open it in your browser')),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get auth URL: $e')),
        );
      }
    }
  }
}
