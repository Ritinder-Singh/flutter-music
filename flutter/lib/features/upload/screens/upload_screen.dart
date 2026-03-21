import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../library/providers/library_provider.dart';

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key});

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  PlatformFile? _picked;
  bool _uploading = false;
  String? _result;
  bool _success = false;

  Future<void> _pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3', 'flac', 'm4a', 'ogg', 'wav', 'aac'],
    );
    if (result == null || result.files.isEmpty) return;
    setState(() {
      _picked = result.files.first;
      _result = null;
    });
  }

  Future<void> _upload() async {
    final file = _picked;
    if (file == null) return;

    final path = file.path;
    if (path == null) {
      setState(() => _result = 'File path unavailable on this platform.');
      return;
    }

    setState(() {
      _uploading = true;
      _result = null;
      _success = false;
    });

    try {
      final track = await ref.read(apiClientProvider).uploadTrack(path, file.name);
      // Invalidate library so the new track appears on refresh
      ref.invalidate(libraryProvider);
      setState(() {
        _result = 'Uploaded: ${track.title} by ${track.artist}';
        _success = true;
        _picked = null;
      });
    } catch (e) {
      setState(() {
        _result = 'Upload failed: $e';
        _success = false;
      });
    } finally {
      setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload Track')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.upload_file_outlined, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Add a track to your library',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: 8),
            const Text(
              'Supported formats: MP3, FLAC, M4A, OGG, WAV, AAC',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 32),
            OutlinedButton.icon(
              onPressed: _uploading ? null : _pick,
              icon: const Icon(Icons.folder_open_outlined),
              label: Text(_picked == null ? 'Choose file' : _picked!.name),
            ),
            if (_picked != null) ...[
              const SizedBox(height: 8),
              Text(
                '${(_picked!.size / (1024 * 1024)).toStringAsFixed(2)} MB',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: (_picked == null || _uploading) ? null : _upload,
              icon: _uploading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.cloud_upload_outlined),
              label: Text(_uploading ? 'Uploading…' : 'Upload to Library'),
            ),
            if (_result != null) ...[
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (_success ? Colors.green : Colors.red).withAlpha(38),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (_success ? Colors.green : Colors.red).withAlpha(100),
                  ),
                ),
                child: Text(
                  _result!,
                  style: TextStyle(color: _success ? Colors.green : Colors.red),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
