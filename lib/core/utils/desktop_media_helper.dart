import 'dart:io' show Platform;
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';

/// Lazily initializes `libmpv` audio/video backends on Windows & Linux so
/// app startup doesn't block window creation while loading `libmpv-2.dll`.
class DesktopMediaHelper {
  static bool _initialized = false;

  static void ensureInitialized() {
    if (_initialized) return;
    _initialized = true;
    if (!Platform.isWindows && !Platform.isLinux) return;

    JustAudioMediaKit.ensureInitialized(linux: true, windows: true);
    VideoPlayerMediaKit.ensureInitialized(
      android: false,
      iOS: false,
      macOS: false,
      windows: true,
      linux: true,
    );
  }
}
