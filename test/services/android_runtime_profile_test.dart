import 'package:dvcr/services/android_runtime_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('petit téléphone : caches images et Firestore réduits', () {
    expect(
      AndroidRuntimeProfile.imageCacheBytesFor(
        lowRam: true,
        memoryClassMb: 128,
      ),
      12 << 20,
    );
    expect(
      AndroidRuntimeProfile.imageCacheCountFor(
        lowRam: true,
        memoryClassMb: 128,
      ),
      24,
    );
    expect(
      AndroidRuntimeProfile.firestoreCacheBytesFor(
        lowRam: true,
        memoryClassMb: 128,
      ),
      16 << 20,
    );
    expect(AndroidRuntimeProfile.resultsListenLimitFor(lowRam: true), 20);
    expect(AndroidRuntimeProfile.upcomingEnrichLimitFor(lowRam: true), 4);
  });

  test('milieu de gamme reste sous les anciens 64 / 80 Mo', () {
    expect(
      AndroidRuntimeProfile.firestoreCacheBytesFor(
        lowRam: false,
        memoryClassMb: 256,
      ),
      lessThanOrEqualTo(40 << 20),
    );
    expect(
      AndroidRuntimeProfile.imageCacheBytesFor(
        lowRam: false,
        memoryClassMb: 256,
      ),
      lessThanOrEqualTo(32 << 20),
    );
    expect(
      AndroidRuntimeProfile.resultsListenLimitFor(lowRam: false),
      lessThanOrEqualTo(36),
    );
  });

  test('iPhone SE / 8 / XR (3 Go) = petit téléphone', () {
    expect(
      AndroidRuntimeProfile.iosLowRamFromTotalBytes(3 * 1024 * 1024 * 1024),
      isTrue,
    );
    expect(
      AndroidRuntimeProfile.iosMemoryClassFromTotalBytes(3 * 1024 * 1024 * 1024),
      192,
    );
  });

  test('iPhone 13 et + (6 Go) n’est pas low-ram', () {
    expect(
      AndroidRuntimeProfile.iosLowRamFromTotalBytes(6 * 1024 * 1024 * 1024),
      isFalse,
    );
    expect(
      AndroidRuntimeProfile.iosMemoryClassFromTotalBytes(6 * 1024 * 1024 * 1024),
      384,
    );
  });
}
