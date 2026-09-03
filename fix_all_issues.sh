#!/bin/bash
set -e

cd /home/aj/Ashwin200423/project/May~be

echo "=== Fixing Flutter Build Issues ==="

# 1. Fix audio_handler.dart - Add exhaustive switch cases for AudioServiceRepeatMode
cat > /tmp/fix_audio_handler.py << 'PYEOF'
import re

filepath = 'lib/core/audio/audio_handler.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Fix the switch statement to be exhaustive
old_switch = '''      switch (repeatMode) {
        case AudioServiceRepeatMode.off:
          await _player.setLoopMode(LoopMode.off);
          break;
        case AudioServiceRepeatMode.one:
          await _player.setLoopMode(LoopMode.one);
          break;
        case AudioServiceRepeatMode.all:
          await _player.setLoopMode(LoopMode.all);
          break;
        case AudioServiceRepeatMode.unknown:
          break;
      }'''

new_switch = '''      switch (repeatMode) {
        case AudioServiceRepeatMode.none:
        case AudioServiceRepeatMode.off:
          await _player.setLoopMode(LoopMode.off);
          break;
        case AudioServiceRepeatMode.one:
          await _player.setLoopMode(LoopMode.one);
          break;
        case AudioServiceRepeatMode.all:
          await _player.setLoopMode(LoopMode.all);
          break;
        case AudioServiceRepeatMode.unknown:
        default:
          break;
      }'''

content = content.replace(old_switch, new_switch)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_audio_handler.py

# 2. Fix prefetch_buffer.dart - Fix type errors
cat > /tmp/fix_prefetch.py << 'PYEOF'
filepath = 'lib/core/audio/prefetch_buffer.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Fix nullable currentIndex
content = content.replace(
    'if (queue == null || currentIndex < 0) return;',
    'if (queue == null || currentIndex == null || currentIndex < 0) return;'
)

# Fix currentPosition -> updatePosition
content = content.replace(
    'final position = event.currentPosition;',
    'final position = event.updatePosition;'
)

# Fix nullable int multiplication
content = content.replace(
    'totalBytes += chunk.length;',
    'totalBytes += chunk.length as int;'
)

# Fix logger.w signature - remove stackTrace parameter
content = content.replace(
    "      AudioLogger.w('Prefetch failed for $url',\n          error: e, stackTrace: stackTrace);",
    "      AudioLogger.w('Prefetch failed for $url', error: e);"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_prefetch.py

# 3. Fix spotify_auth.dart - Fix API and imports
cat > /tmp/fix_spotify_auth.py << 'PYEOF'
filepath = 'lib/core/auth/spotify_auth.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Add missing imports
content = content.replace(
    "import 'package:flutter_secure_storage/flutter_secure_storage.dart';",
    "import 'package:flutter/services.dart';\nimport 'package:flutter_secure_storage/flutter_secure_storage.dart';"
)

# Fix TokenSet import path
content = content.replace(
    "import '../models/unified.dart';",
    "import '../../shared/models/token_set.dart';\nimport '../models/unified.dart';"
)

# Remove codeVerifier parameters
content = content.replace(
    '''        scopes: _scopes,
        codeVerifier: codeVerifier,
        codeChallenge: codeChallenge,
        codeChallengeMethod: 'S256',''',
    '''        scopes: _scopes'''
)

# Fix sha256.digest() -> sha256.convert(bytes)
content = content.replace(
    "    final digest = await sha256.convert(bytes).digest();",
    "    final digest = await sha256.convert(bytes);"
)
content = content.replace(
    "    return base64Url.encode(digest).replaceAll('=', '');",
    "    return base64Url.encode(digest.bytes).replaceAll('=', '');"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_spotify_auth.py

# 4. Fix quality_selector.dart - Use static factory method
cat > /tmp/fix_quality_selector.py << 'PYEOF'
filepath = 'lib/core/audio/quality_selector.dart'
with open(filepath, 'r') as f:
    content = f.read()

content = content.replace(
    '      final adapter = await _adapterFactory.getAdapter(track.platform);',
    '      final adapter = PlatformAdapterFactory.getAdapter(track.platform);'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_quality_selector.py

# 5. Fix platform_adapter_factory.dart - Fix method name
cat > /tmp/fix_factory.py << 'PYEOF'
filepath = 'lib/core/platform/platform_adapter_factory.dart'
with open(filepath, 'r') as f:
    content = f.read()

content = content.replace(
    '      final results = await adapter.searchTracks(query, limit: 1);',
    '      final results = await adapter.search(query, limit: 1);'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_factory.py

# 6. Fix visualizer_effect.dart - Add missing imports
cat > /tmp/fix_visualizer.py << 'PYEOF'
filepath = 'lib/core/theme/visualizer_effect.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Add dart:math import
content = content.replace(
    "import 'package:flutter/material.dart';",
    "import 'dart:math';\nimport 'package:flutter/material.dart';"
)

# Add adaptive_theme_provider import
content = content.replace(
    "import 'dart:ui' as ui;",
    "import 'dart:ui' as ui;\nimport 'adaptive_theme_provider.dart';"
)

# Fix ref.watch usage - use Provider.of or pass theme as parameter
content = content.replace(
    '    final theme = ref.watch(adaptiveThemeProvider);\n    final primaryColor = theme.primaryColor;\n    final secondaryColor = theme.colorScheme.secondary;',
    '    final primaryColor = Theme.of(context).colorScheme.primary;\n    final secondaryColor = Theme.of(context).colorScheme.secondary;'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_visualizer.py

# 7. Fix library_screen.dart - Change ConsumerWidget to ConsumerStatefulWidget for tabs
cat > /tmp/fix_library.py << 'PYEOF'
filepath = 'lib/features/library/library_screen.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Replace ConsumerWidget + AutomaticKeepAliveClientMixin with ConsumerStatefulWidget pattern
content = content.replace(
    'class _PlaylistsTab extends ConsumerWidget with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context, WidgetRef ref) {',
    'class _PlaylistsTab extends ConsumerStatefulWidget {\n  const _PlaylistsTab();\n\n  @override\n  ConsumerState<_PlaylistsTab> createState() => _PlaylistsTabState();\n}\n\nclass _PlaylistsTabState extends ConsumerState<_PlaylistsTab> with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context) {\n    super.build(context);\n    final playlistsAsync = ref.watch(playlistsProvider(0));'
)

content = content.replace(
    'class _TracksTab extends ConsumerWidget with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context, WidgetRef ref) {',
    'class _TracksTab extends ConsumerStatefulWidget {\n  const _TracksTab();\n\n  @override\n  ConsumerState<_TracksTab> createState() => _TracksTabState();\n}\n\nclass _TracksTabState extends ConsumerState<_TracksTab> with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context) {\n    super.build(context);\n    final tracksAsync = ref.watch(savedTracksProvider(0));'
)

content = content.replace(
    'class _AlbumsTab extends ConsumerWidget with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context, WidgetRef ref) {',
    'class _AlbumsTab extends ConsumerStatefulWidget {\n  const _AlbumsTab();\n\n  @override\n  ConsumerState<_AlbumsTab> createState() => _AlbumsTabState();\n}\n\nclass _AlbumsTabState extends ConsumerState<_AlbumsTab> with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context) {\n    super.build(context);\n    final albumsAsync = ref.watch(savedAlbumsProvider(0));'
)

content = content.replace(
    'class _ArtistsTab extends ConsumerWidget with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context, WidgetRef ref) {',
    'class _ArtistsTab extends ConsumerStatefulWidget {\n  const _ArtistsTab();\n\n  @override\n  ConsumerState<_ArtistsTab> createState() => _ArtistsTabState();\n}\n\nclass _ArtistsTabState extends ConsumerState<_ArtistsTab> with AutomaticKeepAliveClientMixin {\n  @override\n  bool get wantKeepAlive => true;\n\n  @override\n  Widget build(BuildContext context) {\n    super.build(context);\n    final artistsAsync = ref.watch(followedArtistsProvider(0));'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_library.py

# 8. Fix metadata_normalizer.dart - nullable int multiplication
cat > /tmp/fix_metadata.py << 'PYEOF'
filepath = 'lib/shared/utils/metadata_normalizer.dart'
with open(filepath, 'r') as f:
    content = f.read()

content = content.replace(
    "      durationMs: int.tryParse(videoDetails['lengthSeconds'] ?? '0') * 1000,",
    "      durationMs: (int.tryParse(videoDetails['lengthSeconds'] ?? '0') ?? 0) * 1000,"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_metadata.py

echo "=== All Dart code fixes applied ==="
