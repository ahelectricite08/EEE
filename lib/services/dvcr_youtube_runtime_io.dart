import 'dart:io';

/// Vrai dans l’app. Faux sous `flutter test` : pas de WebView dans les tests.
bool get dvcrUseYoutubeIframe => Platform.environment['FLUTTER_TEST'] != 'true';
