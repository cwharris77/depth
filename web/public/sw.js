// Removes the service worker the retired web app installed: browsers that still have it fetch
// this file on their next visit, which drops every cache and unregisters. Keep it served at
// /sw.js while old installs may return.
self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(keys.map((key) => caches.delete(key)));
      await self.registration.unregister();
    })()
  );
});
