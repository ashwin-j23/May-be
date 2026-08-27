# SoundBridge ProGuard Rules

# Aggressive tree shaking
-optimizations !code/simplification/arithmetic,!code/simplification/cast,!field/*,!class/merging/*
-optimizationpasses 5
-allowaccessmodification
-repackageclasses ''

# Keep SoundBridge classes
-keep class com.soundbridge.** { *; }
-dontwarn com.soundbridge.**

# Keep Kotlin coroutines
-keep class kotlinx.coroutines.** { *; }
-dontwarn kotlinx.coroutines.**

# Keep Media3/ExoPlayer
-keep class androidx.media3.** { *; }
-dontwarn androidx.media3.**

# Keep Just Audio
-keep class com.ryanheise.just_audio.** { *; }
-dontwarn com.ryanheise.just_audio.**

# Keep Audio Service
-keep class com.ryanheise.audio_service.** { *; }
-dontwarn com.ryanheise.audio_service.**

# Keep Flutter Secure Storage
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-dontwarn com.it_nomads.fluttersecurestorage.**

# Keep Isar
-keep class com.isar.** { *; }
-dontwarn com.isar.**

# Keep Dio
-keep class com.dio.** { *; }
-dontwarn com.dio.**

# Keep Riverpod
-keep class com.riverpod.** { *; }
-dontwarn com.riverpod.**

# Keep Go Router
-keep class com.go_router.** { *; }
-dontwarn com.go_router.**

# Keep Crypto
-keep class com.crypto.** { *; }
-dontwarn com.crypto.**

# Keep UUID
-keep class io.flutter.plugins.uuid.** { *; }
-dontwarn io.flutter.plugins.uuid.**

# Keep WorkManager
-keep class androidx.work.** { *; }
-dontwarn androidx.work.**

# Keep Permission Handler
-keep class com.permission_handler.** { *; }
-dontwarn com.permission_handler.**

# Keep URL Launcher
-keep class com.url_launcher.** { *; }
-dontwarn com.url_launcher.**

# Keep Material Color Utilities
-keep class com.google.material.color.** { *; }
-dontwarn com.google.material.color.**

# Keep Cached Network Image
-keep class com.cached_network_image.** { *; }
-dontwarn com.cached_network_image.**

# Keep Flutter AppAuth
-keep class com.flutter_appauth.** { *; }
-dontwarn com.flutter_appauth.**

# Keep Flutter Background Service
-keep class com.flutter_background_service.** { *; }
-dontwarn com.flutter_background_service.**

# Keep RxDart
-keep class rxdart.** { *; }
-dontwarn rxdart.**

# Keep OkHttp/Okio (used by Dio)
-keep class okhttp3.** { *; }
-dontwarn okhttp3.**
-keep class okio.** { *; }
-dontwarn okio.**

# Keep Gson (used by Dio)
-keep class com.google.gson.** { *; }
-dontwarn com.google.gson.**

# Keep Flutter Platform Channel
-keep class io.flutter.embedding.engine.** { *; }
-dontwarn io.flutter.embedding.engine.**

# Keep Platform Channel Standard Codec
-keep class io.flutter.plugin.common.** { *; }
-dontwarn io.flutter.plugin.common.**

# Remove logging in release
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
    public static *** i(...);
    public static *** w(...);
}
