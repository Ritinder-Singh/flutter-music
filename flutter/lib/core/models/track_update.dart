class TrackUpdate {
  final String? title;
  final String? artist;
  final String? album;
  final int? year;
  final String? isrc;

  const TrackUpdate({
    this.title,
    this.artist,
    this.album,
    this.year,
    this.isrc,
  });

  Map<String, dynamic> toJson() => {
        if (title != null) 'title': title,
        if (artist != null) 'artist': artist,
        if (album != null) 'album': album,
        if (year != null) 'year': year,
        if (isrc != null) 'isrc': isrc,
      };
}
