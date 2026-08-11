import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/widgets/optimized_image.dart';
import '../../shared/widgets/skeleton_screen.dart';
import '../../shared/providers/platform_providers.dart';
import '../../core/platform/platform_adapter_factory.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  List<UnifiedTrack> _results = [];
  bool _isSearching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = []);
      return;
    }

    setState(() {
      _isSearching = true;
      _query = query;
    });

    // In a real implementation, search across all connected platforms
    // For now, we'll just return empty results
    await Future.delayed(const Duration(milliseconds: 500));
    
    setState(() {
      _isSearching = false;
      _results = [];
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search songs, artists, albums...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _isSearching
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              _performSearch('');
                            },
                          )
                        : null,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: _performSearch,
            ),
          ),
        ),
      ),
      body: _isSearching
          ? ListView.builder(
              itemCount: 5,
              itemBuilder: (context, index) => const SkeletonListTile(),
            )
          : _results.isEmpty && _query.isNotEmpty
              ? const Center(child: Text('No results found'))
              : _results.isEmpty
                  ? _buildRecentSearches()
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final track = _results[index];
                        return ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: OptimizedNetworkImage(
                              imageUrl: track.album.coverUrl,
                              width: 56,
                              height: 56,
                              fit: BoxFit.cover,
                              errorWidget: (context, url, error) => Container(
                                width: 56,
                                height: 56,
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                child: const Icon(Icons.music_note),
                              ),
                            ),
                          ),
                          title: Text(track.title),
                          subtitle: Text(track.artistNames),
                        );
                      },
                    ),
    );
  }

  Widget _buildRecentSearches() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search, size: 64, color: Colors.grey),
          SizedBox(height: 16),
          Text('Start searching for music'),
          SizedBox(height: 8),
          Text('Search across Spotify, YouTube Music, and Apple Music',
               style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}