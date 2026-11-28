// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:js' as js;

/// Removes the HTML splash injected in `web/index.html`.
void removeWebSplash() {
  try {
    if (js.context.hasProperty('removeSplashFromWeb')) {
      js.context.callMethod('removeSplashFromWeb');
      return;
    }
  } catch (_) {}
  try {
    html.document.getElementById('splash')?.remove();
    html.document.getElementById('splash-branding')?.remove();
    html.document.body?.style.background = 'transparent';
  } catch (_) {}
}
