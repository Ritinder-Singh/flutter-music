class Track {
  final String id;
  final String title;
  final String artist;
  final String album;
  final double duration;
  final String filePath;
  final String format;
  final int? trackNumber;
  final int? year;
  final String? isrc;

  const Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.duration,
    required this.filePath,
    required this.format,
    this.trackNumber,
    this.year,
    this.isrc,
  });

  factory Track.fromJson(Map<String, dynamic> json) => Track(
        id: json['id'] as String,
        title: json['title'] as String,
        artist: json['artist'] as String,
        album: json['album'] as String,
        duration: (json['duration'] as num).toDouble(),
        filePath: json['file_path'] as String,
        format: json['format'] as String,
        trackNumber: json['track_number'] as int?,
        year: json['year'] as int?,
        isrc: json['isrc'] as String?,
      );

  String get durationFormatted {
    final m = duration ~/ 60;
    final s = (duration % 60).toInt().toString().padLeft(2, '0');
    return '$m:$s';
  }
}
