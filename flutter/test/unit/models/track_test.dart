import 'package:flutter_test/flutter_test.dart';
import 'package:pixelpod/core/models/track.dart';

void main() {
  group('Track.fromJson', () {
    final json = {
      'id': 'abc123',
      'title': 'Test Song',
      'artist': 'Test Artist',
      'album': 'Test Album',
      'duration': 245.0,
      'file_path': '/music/test.mp3',
      'format': 'mp3',
      'track_number': 3,
      'year': 2024,
    };

    test('parses all fields correctly', () {
      final track = Track.fromJson(json);
      expect(track.id, 'abc123');
      expect(track.title, 'Test Song');
      expect(track.artist, 'Test Artist');
      expect(track.album, 'Test Album');
      expect(track.duration, 245.0);
      expect(track.filePath, '/music/test.mp3');
      expect(track.format, 'mp3');
      expect(track.trackNumber, 3);
      expect(track.year, 2024);
    });

    test('handles null optional fields', () {
      final minimalJson = {
        'id': 'x',
        'title': 'T',
        'artist': 'A',
        'album': 'B',
        'duration': 60.0,
        'file_path': '/f.flac',
        'format': 'flac',
      };
      final track = Track.fromJson(minimalJson);
      expect(track.trackNumber, isNull);
      expect(track.year, isNull);
    });
  });

  group('Track.durationFormatted', () {
    test('formats seconds under one minute', () {
      final track = _makeTrack(duration: 45.0);
      expect(track.durationFormatted, '0:45');
    });

    test('formats minutes and seconds', () {
      final track = _makeTrack(duration: 185.0); // 3:05
      expect(track.durationFormatted, '3:05');
    });

    test('pads single-digit seconds', () {
      final track = _makeTrack(duration: 61.0); // 1:01
      expect(track.durationFormatted, '1:01');
    });
  });
}

Track _makeTrack({double duration = 0}) => Track(
      id: 'id',
      title: 'title',
      artist: 'artist',
      album: 'album',
      duration: duration,
      filePath: '/f.mp3',
      format: 'mp3',
    );
