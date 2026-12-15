import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Suite-wide: mirror production (`main.dart`) — never hit the network for fonts.
/// CI also pins Flutter (see `.github/workflows/pr_checks.yml`); floating stable
/// ≥ 3.50 left RelayoutWhenSystemFontsChangeMixin callbacks after dispose.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  await testMain();
}
