// Safety net for browsers that still have an old Flutter PWA SW registered.
// With --pwa-strategy=none the app no longer registers a SW; this file
// unregisters itself and clears caches so returning users exit the reload loop.
self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    try {
      const keys = await caches.keys();
      await Promise.all(keys.map((key) => caches.delete(key)));
    } catch (_) {}
    try {
      await self.registration.unregister();
    } catch (_) {}
    try {
      const clientsList = await self.clients.matchAll({
        type: 'window',
        includeUncontrolled: true,
      });
      for (const client of clientsList) {
        if (client && typeof client.navigate === 'function') {
          client.navigate(client.url);
        }
      }
    } catch (_) {}
  })());
});
