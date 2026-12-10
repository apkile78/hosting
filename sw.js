/* CDDA offline PWA + cross-origin isolation service worker. */
const CACHE_NAME = "cdda-cache-launcher-20261210";
const PRECACHE_URLS = [
  "./index.html",
  "./game.html",
  "./cataclysm-tiles.js",
  "./cataclysm-tiles.wasm",
  "./cataclysm-tiles.data",
  "./cataclysm-tiles.data.js",
  "./error-overlay.js",
  "./manifest.webmanifest",
  "./icon.png",
  "./icon-192.png"
];

function addIsolationHeaders(response) {
  if (!response || response.type === "opaque" || response.type === "opaqueredirect") return response;
  const headers = new Headers(response.headers);
  headers.set("Cross-Origin-Opener-Policy", "same-origin");
  headers.set("Cross-Origin-Embedder-Policy", "require-corp");
  return new Response(response.body, { status: response.status, statusText: response.statusText, headers });
}

self.addEventListener("install", (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(CACHE_NAME);
    // Atomic precache: an incomplete app must not activate as the offline worker.
    await cache.addAll(PRECACHE_URLS);
    await self.skipWaiting();
  })());
});

self.addEventListener("activate", (event) => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter((key) => key.startsWith("cdda-cache-") && key !== CACHE_NAME).map((key) => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") return;
  event.respondWith((async () => {
    const cache = await caches.open(CACHE_NAME);
    const navigation = request.mode === "navigate";
    const key = navigation ? new URL("./index.html", self.registration.scope).href : request;
    const cached = await cache.match(key);
    if (cached) return addIsolationHeaders(cached);
    try {
      return addIsolationHeaders(await fetch(request));
    } catch (error) {
      if (navigation) {
        const fallback = await cache.match("./index.html");
        if (fallback) return addIsolationHeaders(fallback);
      }
      throw error;
    }
  })());
});
