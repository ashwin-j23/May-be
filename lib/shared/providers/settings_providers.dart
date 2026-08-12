import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/models/unified.dart';

final searchQueryProvider = StateProvider<String>((ref) => '');

final searchResultsProvider = StateProvider<List<UnifiedTrack>>((ref) => []);

final isSearchingProvider = StateProvider<bool>((ref) => false);

final selectedTabProvider = StateProvider<int>((ref) => 0);

final downloadQualityProvider = StateProvider<String>((ref) => 'high');

final isAdaptiveThemeEnabledProvider = StateProvider<bool>((ref) => true);

final isVisualizerEnabledProvider = StateProvider<bool>((ref) => true);

final isAnimationsEnabledProvider = StateProvider<bool>((ref) => true);
