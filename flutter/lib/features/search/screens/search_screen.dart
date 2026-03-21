import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/models/track.dart';
import '../../../core/providers/api_client_provider.dart';
import '../../library/widgets/track_tile.dart';

final _searchResultsProvider =
    StateProvider<AsyncValue<List<Track>>>((ref) => const AsyncData([]));

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _controller.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String query) {
    _debounce?.cancel();
    if (query.isEmpty) {
      ref.read(_searchResultsProvider.notifier).state = const AsyncData([]);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      ref.read(_searchResultsProvider.notifier).state = const AsyncLoading();
      try {
        final tracks = await ref.read(apiClientProvider).searchTracks(query);
        ref.read(_searchResultsProvider.notifier).state = AsyncData(tracks);
      } catch (e, st) {
        ref.read(_searchResultsProvider.notifier).state = AsyncError(e, st);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(_searchResultsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: false,
              onChanged: _onChanged,
              decoration: const InputDecoration(
                hintText: 'Search tracks, artists, albums…',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: results.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text('Error: $e', style: const TextStyle(color: Colors.grey)),
              ),
              data: (tracks) {
                if (_controller.text.isEmpty) {
                  return const Center(
                    child: Text('Type to search', style: TextStyle(color: Colors.grey)),
                  );
                }
                if (tracks.isEmpty) {
                  return const Center(
                    child: Text('No results', style: TextStyle(color: Colors.grey)),
                  );
                }
                return ListView.separated(
                  itemCount: tracks.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                  itemBuilder: (_, i) => TrackTile(
                    track: tracks[i],
                    queue: tracks,
                    queueIndex: i,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
