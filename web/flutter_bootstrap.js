{{flutter_js}}
{{flutter_build_config}}

// Admin hosting: never register the Flutter PWA service worker.
// Update/reload loops on Firebase Hosting are a common cause of a stuck
// splash ("tourne en boucle") after deploys.
_flutter.loader.load({
  onEntrypointLoaded: async function(engineInitializer) {
    const appRunner = await engineInitializer.initializeEngine();
    await appRunner.runApp();
  }
});
