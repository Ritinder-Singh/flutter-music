import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/models/track.dart';
import '../../../core/models/track_update.dart';
import '../providers/library_provider.dart';

class TrackDetailScreen extends ConsumerStatefulWidget {
  final Track track;
  const TrackDetailScreen({super.key, required this.track});

  @override
  ConsumerState<TrackDetailScreen> createState() => _TrackDetailScreenState();
}

class _TrackDetailScreenState extends ConsumerState<TrackDetailScreen> {
  late final TextEditingController _title;
  late final TextEditingController _artist;
  late final TextEditingController _album;
  late final TextEditingController _year;
  late final TextEditingController _isrc;
  bool _saving = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    final t = widget.track;
    _title = TextEditingController(text: t.title);
    _artist = TextEditingController(text: t.artist);
    _album = TextEditingController(text: t.album);
    _year = TextEditingController(text: t.year?.toString() ?? '');
    _isrc = TextEditingController(text: t.isrc ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _artist.dispose();
    _album.dispose();
    _year.dispose();
    _isrc.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(libraryProvider.notifier).updateTrack(
            widget.track.id,
            TrackUpdate(
              title: _title.text.trim().isEmpty ? null : _title.text.trim(),
              artist: _artist.text.trim().isEmpty ? null : _artist.text.trim(),
              album: _album.text.trim().isEmpty ? null : _album.text.trim(),
              year: int.tryParse(_year.text.trim()),
              isrc: _isrc.text.trim().isEmpty ? null : _isrc.text.trim(),
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Metadata saved')));
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Save failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete track'),
        content: Text(
          'Permanently delete "${widget.track.title}" from the library?\nThis cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _deleting = true);
    try {
      await ref.read(libraryProvider.notifier).deleteTrack(widget.track.id);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Delete failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Details'),
        actions: [
          IconButton(
            icon: _deleting
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'Delete track',
            onPressed: _deleting ? null : _delete,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionLabel('Track Info'),
          const SizedBox(height: 8),
          _field(_title, 'Title', Icons.music_note_outlined),
          const SizedBox(height: 12),
          _field(_artist, 'Artist', Icons.person_outline),
          const SizedBox(height: 12),
          _field(_album, 'Album', Icons.album_outlined),
          const SizedBox(height: 12),
          _field(_year, 'Year', Icons.calendar_today_outlined,
              keyboardType: TextInputType.number),
          const SizedBox(height: 12),
          _field(_isrc, 'ISRC', Icons.tag_outlined),
          const SizedBox(height: 32),
          _sectionLabel('File'),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insert_drive_file_outlined),
            title: Text(widget.track.filePath.split('/').last),
            subtitle: Text(
              '${widget.track.format.toUpperCase()} · ${widget.track.durationFormatted}',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
            label: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: const TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
      );

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    TextInputType? keyboardType,
  }) =>
      TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
        ),
      );
}
