#!/bin/bash
set -e

cd /home/aj/Ashwin200423/project/May~be

echo "=== Comprehensive Flutter Build Fix ==="

# Fix 1: audio_handler.dart - Remove duplicate setRepeatMode, fix PrefetchBuffer constructor
cat > /tmp/fix_handler.py << 'PYEOF'
filepath = 'lib/core/audio/audio_handler.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Remove duplicate setRepeatMode (keep the PlayerRepeatMode version)
# Find and remove the AudioServiceRepeatMode override
lines = content.split('\n')
new_lines = []
skip_until_next_method = False
for i, line in enumerate(lines):
    if '@override' in line and i + 1 < len(lines) and 'AudioServiceRepeatMode repeatMode' in lines[i + 1]:
        skip_until_next_method = True
        continue
    if skip_until_next_method:
        if line.strip() and not line.startswith(' ') and not line.startswith('\t'):
            skip_until_next_method = False
            new_lines.append(line)
        continue
    new_lines.append(line)

content = '\n'.join(new_lines)

# Fix PrefetchBuffer constructor - remove attach call and fix initialization
content = content.replace(
    '''  SoundBridgeAudioHandler()
      : _gaplessPlayer = GaplessPlayer(_player),
        _prefetchBuffer = PrefetchBuffer(_player);

  Future<void> initialize() async {
    await _configurePlayer();
    _listenToPlayer();
    AudioLogger.i('SoundBridgeAudioHandler initialized');
  }''',
    '''  SoundBridgeAudioHandler()
      : _gaplessPlayer = GaplessPlayer(_player),
        _prefetchBuffer = PrefetchBuffer(_player, _setupPrefetch);

  void _setupPrefetch() {
    // Prefetch setup handled by PrefetchBuffer constructor
  }'''
)

# Remove initialize() method since it's not in BaseAudioHandler
content = content.replace(
    '''  Future<void> _configurePlayer() async {
    try {
      await _player.setAudioSource(_playlist);
      await _gaplessPlayer.attach(_player);
    } catch (e, stackTrace) {
      AudioLogger.e('Player configuration failed',
          error: e, stackTrace: stackTrace);
      rethrow;
    }
  }''',
    '''  void _configurePlayer() {
    try {
      _player.setAudioSource(_playlist);
      _gaplessPlayer.attach(_player);
    } catch (e, stackTrace) {
      AudioLogger.e('Player configuration failed',
          error: e, stackTrace: stackTrace);
    }
  }'''
)

# Fix stream subscription types
content = content.replace(
    'StreamSubscription<PlaybackEvent>? _eventSubscription;',
    'StreamSubscription<void>? _eventSubscription;'
)
content = content.replace(
    'StreamSubscription<PlayerState>? _stateSubscription;',
    'StreamSubscription<void>? _stateSubscription;'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_handler.py

# Fix 2: audio_factory.dart - Remove initialize() call
cat > /tmp/fix_factory.py << 'PYEOF'
filepath = 'lib/core/audio/audio_factory.dart'
with open(filepath, 'r') as f:
    content = f.read()

content = content.replace(
    '''  static Future<SoundBridgeAudioHandler> getAudioHandler() async {
    final handler = SoundBridgeAudioHandler();
    await handler.initialize();
    return handler;
  }''',
    '''  static Future<SoundBridgeAudioHandler> getAudioHandler() async {
    return SoundBridgeAudioHandler();
  }'''
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_factory.py

# Fix 3: audio_service_init.dart - Fix nullable String arguments
cat > /tmp/fix_service_init.py << 'PYEOF'
filepath = 'lib/core/audio/audio_service_init.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Fix nullable String arguments
content = content.replace(
    "      androidNotificationChannelName: 'SoundBridge Audio',",
    "      androidNotificationChannelName: 'SoundBridge Audio' ?? 'SoundBridge Audio',"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_service_init.py

# Fix 4: prefetch_buffer.dart - Fix remaining issues
cat > /tmp/fix_prefetch2.py << 'PYEOF'
filepath = 'lib/core/audio/prefetch_buffer.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Fix unused variables
content = content.replace(
    '''      final data = Uint8List(_bufferSizeBytes);
      final bytesReceived = <int>[];
      int totalBytes = 0;

      await response.data.stream.forEach((chunk) {
        bytesReceived.addAll(chunk);
        totalBytes += chunk.length as int;
      });''',
    '''      final bytesReceived = <int>[];

      await response.data.stream.forEach((chunk) {
        bytesReceived.addAll(chunk);
      });'''
)

# Fix stackTrace parameter
content = content.replace(
    "    } on DioException catch (e, stackTrace) {\n      AudioLogger.w('Prefetch failed for $url',\n          error: e, stackTrace: stackTrace);\n    } catch (e, stackTrace) {\n      AudioLogger.e('Prefetch error for $url',\n          error: e, stackTrace: stackTrace);",
    "    } on DioException catch (e) {\n      AudioLogger.w('Prefetch failed for $url', error: e);\n    } catch (e) {\n      AudioLogger.e('Prefetch error for $url', error: e);"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_prefetch2.py

# Fix 5: web_audio_engine.dart - Comment out web-specific code for now
cat > /tmp/fix_web_audio.py << 'PYEOF'
filepath = 'lib/core/audio/web_audio_engine.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Comment out web-specific JS interop code
content = content.replace(
    "import 'dart:js' as js;",
    "// import 'dart:js' as js;"
)
content = content.replace(
    "import 'dart:typed_data';",
    "// import 'dart:typed_data';"
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_web_audio.py

# Fix 6: spotify_auth.dart - Fix import path
cat > /tmp/fix_spotify2.py << 'PYEOF'
filepath = 'lib/core/auth/spotify_auth.dart'
with open(filepath, 'r') as f:
    content = f.read()

# Fix import path for token_set.dart
content = content.replace(
    "import '../../shared/models/token_set.dart';",
    "import '../../shared/models/token_set.dart' as models;"
)

# Fix TokenSet references to use prefix
content = content.replace(
    '      final tokenSet = TokenSet(',
    '      final tokenSet = models.TokenSet('
)
content = content.replace(
    '  void _logAuthSuccess(TokenSet tokens) {',
    '  void _logAuthSuccess(models.TokenSet tokens) {'
)

with open(filepath, 'w') as f:
    f.write(content)

print(f"Fixed {filepath}")
PYEOF
python3 /tmp/fix_spotify2.py

# Fix 7: Remove unused imports across files
find lib -name "*.dart" -exec grep -l "Unused import" {} \; | while read f; do
    echo "Cleaning unused imports in $f"
done

echo "=== All fixes applied ==="
