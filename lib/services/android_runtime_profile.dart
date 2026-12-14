import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

/// Profil RAM — cache images / Firestore / volume de sync.
///
/// Android : ANR `WaitForGcToComplete`. iOS : Jetsam sur SE / 8 / XR (≤ 3 Go).
class AndroidRuntimeProfile {
  AndroidRuntimeProfile._();

  static const _channel = MethodChannel('dvcr/device');

  static bool lowRam = false;
  static int memoryClassMb = 256;
  static int totalMemMb = 0;
  static bool probed = false;

  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIos => !kIsWeb && Platform.isIOS;

  /// iPhone SE / 8 / X / XR / 11 (3 Go) = petit téléphone.
  static bool iosLowRamFromTotalBytes(int totalMemBytes) {
    if (totalMemBytes <= 0) return false;
    return (totalMemBytes / (1024 * 1024)) <= 3072;
  }

  static int iosMemoryClassFromTotalBytes(int totalMemBytes) {
    final mb = totalMemBytes <= 0 ? 0 : totalMemBytes / (1024 * 1024);
    if (mb <= 3072) return 192;
    if (mb <= 4096) return 256;
    return 384;
  }

  static int imageCacheCountFor({
    required bool lowRam,
    required int memoryClassMb,
  }) {
    if (lowRam) return 24;
    if (memoryClassMb <= 256) return 40;
    return 56;
  }

  static int imageCacheBytesFor({
    required bool lowRam,
    required int memoryClassMb,
  }) {
    if (lowRam) return 12 << 20;
    if (memoryClassMb <= 256) return 20 << 20;
    return 32 << 20;
  }

  static int firestoreCacheBytesFor({
    required bool lowRam,
    required int memoryClassMb,
  }) {
    if (lowRam) return 16 << 20;
    if (memoryClassMb <= 256) return 24 << 20;
    return 40 << 20;
  }

  static int resultsListenLimitFor({required bool lowRam}) =>
      lowRam ? 20 : 36;

  static int upcomingEnrichLimitFor({required bool lowRam}) =>
      lowRam ? 4 : 8;

  static int get imageCacheCount =>
      imageCacheCountFor(lowRam: lowRam, memoryClassMb: memoryClassMb);

  static int get imageCacheBytes =>
      imageCacheBytesFor(lowRam: lowRam, memoryClassMb: memoryClassMb);

  static int get firestoreCacheBytes =>
      firestoreCacheBytesFor(lowRam: lowRam, memoryClassMb: memoryClassMb);

  static int get resultsListenLimit => resultsListenLimitFor(lowRam: lowRam);

  static int get upcomingEnrichLimit =>
      upcomingEnrichLimitFor(lowRam: lowRam);

  static Duration get postFrameHeavyDelay {
    if (lowRam) return const Duration(seconds: 5);
    if (isAndroid) return const Duration(seconds: 3);
    return const Duration(seconds: 2);
  }

  static void applyImageCache() {
    if (kIsWeb) return;
    final cache = PaintingBinding.instance.imageCache;
    cache.maximumSize = imageCacheCount;
    cache.maximumSizeBytes = imageCacheBytes;
  }

  /// Avant le MethodChannel : on suppose un milieu/petit mobile.
  static void applyConservativeMobileDefaults() {
    if (kIsWeb || (!isAndroid && !isIos)) return;
    // Jusqu’au probe : on traite le téléphone comme petit (cache, pas de
    // JPEG splash). Le probe relève le plafond si l’appareil est large.
    lowRam = true;
    memoryClassMb = 192;
    applyImageCache();
  }

  static void applyConservativeAndroidDefaults() =>
      applyConservativeMobileDefaults();

  static Future<void> probe() async {
    if (kIsWeb || probed) return;
    if (!isAndroid && !isIos) return;
    probed = true;
    try {
      final raw = await _channel.invokeMethod<dynamic>('runtimeProfile');
      if (raw is Map) {
        final map = Map<Object?, Object?>.from(raw);
        final mem = (map['memoryClass'] as num?)?.toInt() ?? memoryClassMb;
        final total = (map['totalMem'] as num?)?.toInt() ?? 0;
        memoryClassMb = mem;
        totalMemMb = total > 0 ? (total / (1024 * 1024)).round() : 0;
        if (isIos) {
          lowRam = map['lowRam'] == true ||
              iosLowRamFromTotalBytes(total);
        } else {
          lowRam = map['lowRam'] == true || mem <= 192;
        }
      }
    } catch (e) {
      debugPrint('[AndroidRuntimeProfile] probe: $e');
    }
    applyImageCache();
  }
}
