import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/platform/platform_adapter_factory.dart';
import '../../shared/models/unified.dart';
import '../../shared/utils/result.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');

final selectedPlatformsProvider = StateProvider<Set<Platform>>((ref) => {
  Platform.spotify,
  Platform.youtubeMusic,
  Platform.appleMusic,
});

final isSearchingProvider = StateProvider<bool>((ref) => false);

final recentSearchesProvider = StateProvider<List<String>>((ref) => []);

final searchResultsProvider = FutureProvider.family<List<UnifiedTrack>, String>((ref, query) async {
  if (query.trim().isEmpty) return [];
  
  final selectedPlatforms = ref.read(selectedPlatformsProvider);
  final adapters = PlatformAdapterFactory.getAllAdapters()
      .where((a) => selectedPlatforms.contains(a.platform))
      .toList();
  
  if (adapters.isEmpty) return [];
  
  final results = <UnifiedTrack>[];
  for (final adapter in adapters) {
    try {
      final tracks = await adapter.search(query, limit: 20);
      results.addAll(tracks);
    } catch (e) {
      // Log error but continue with other platforms
    }
  }
  
  return results;
});

final searchSuggestionsProvider = FutureProvider.family<List<String>, String>((ref, query) async {
  if (query.trim().isEmpty) return [];
  
  final selectedPlatforms = ref.read(selectedPlatformsProvider);
  final adapters = PlatformAdapterFactory.getAllAdapters()
      .where((a) => selectedPlatforms.contains(a.platform))
      .toList();
  
  if (adapters.isEmpty) return [];
  
  final suggestions = <String>{};
  for (final adapter in adapters) {
    try {
      final tracks = await adapter.searchSuggestions(query, limit: 3);
      suggestions.addAll(tracks);
    } catch (e) {
      // Log error but continue
    }
  }
  
  return suggestions.take(10).toList();
});

final searchSuggestionsHistoryProvider = FutureProvider.family<List<String>, String>((ref, query) async {
  if (query.trim().isEmpty) return [];
  
  final recentSearches = ref.read(recentSearchesProvider);
  return recentSearches
      .where((s) => s.toLowerCase().contains(query.toLowerCase()))
      .take(5)
      .toList();
});

void addRecentSearch(WidgetRef ref, String query) {
  final recent = ref.read(recentSearchesProvider);
  if (recent.contains(query)) return;
  
  final updated = [query, ...recent.where((s) => s != query)].take(20).toList();
  ref.read(recentSearchesProvider.notifier).state = updated;
}