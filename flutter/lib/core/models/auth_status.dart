class AuthStatus {
  final bool spotifyConnected;
  final bool youtubeCookiesPresent;

  const AuthStatus({
    required this.spotifyConnected,
    required this.youtubeCookiesPresent,
  });

  factory AuthStatus.fromJson(Map<String, dynamic> j) => AuthStatus(
        spotifyConnected: j['spotify_connected'] as bool? ?? false,
        youtubeCookiesPresent: j['youtube_cookies_present'] as bool? ?? false,
      );
}
