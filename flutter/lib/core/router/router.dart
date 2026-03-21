import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/providers/auth_token_provider.dart';
import '../../features/import/screens/import_screen.dart';
import '../../features/library/screens/library_screen.dart';
import '../../features/library/screens/track_detail_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/playlists/screens/playlists_screen.dart';
import '../../features/playlists/screens/playlist_detail_screen.dart';
import '../../features/player/screens/now_playing_screen.dart';
import '../../features/search/screens/search_screen.dart';
import '../../features/settings/screens/settings_screen.dart';
import '../../features/storage/screens/storage_screen.dart';
import '../../features/sync/screens/sync_screen.dart';
import '../../features/upload/screens/upload_screen.dart';
import '../../shared/widgets/app_shell.dart';
import '../models/track.dart';
import '../providers/settings_provider.dart';

final _routerProvider = Provider<GoRouter>((ref) {
  final serverUrl = ref.watch(serverUrlProvider);
  final authState = ref.watch(authTokenProvider);
  return _buildRouter(serverUrl, authState);
});

GoRouter buildRouter(WidgetRef ref) => ref.watch(_routerProvider);

GoRouter _buildRouter(String serverUrl, AsyncValue<String?> authState) {
  return GoRouter(
    initialLocation: '/',
    redirect: (ctx, state) {
      // While the token is loading from SharedPreferences, don't redirect
      if (authState.isLoading) return null;

      final token = authState.valueOrNull;
      final onLogin = state.matchedLocation == '/login';
      final onOnboarding = state.matchedLocation == '/onboarding';

      if (token == null && !onLogin && !onOnboarding) return '/login';
      if (token != null && onLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/now-playing',
        pageBuilder: (ctx, state) => CustomTransitionPage(
          child: const NowPlayingScreen(),
          transitionsBuilder: (ctx, animation, _, child) => SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
            child: child,
          ),
        ),
      ),
      GoRoute(
        path: '/upload',
        builder: (_, __) => const UploadScreen(),
      ),
      GoRoute(
        path: '/import',
        builder: (_, __) => const ImportScreen(),
      ),
      GoRoute(
        path: '/storage',
        builder: (_, __) => const StorageScreen(),
      ),
      GoRoute(
        path: '/library/track',
        builder: (ctx, state) {
          final track = state.extra as Track;
          return TrackDetailScreen(track: track);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (ctx, state, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/', builder: (_, __) => const LibraryScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/playlists',
              builder: (_, __) => const PlaylistsScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, state) =>
                      PlaylistDetailScreen(playlistId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/sync', builder: (_, __) => const SyncScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          ]),
        ],
      ),
    ],
  );
}
