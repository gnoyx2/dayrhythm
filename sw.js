/* 데이리듬 서비스 워커: 오프라인 실행 + 알림 클릭 처리 */
const CACHE_PREFIX = "dayrhythm:" + self.registration.scope + ":";
const CACHE = CACHE_PREFIX + "v1";
const APP_PATH = new URL(self.registration.scope).pathname;
const FILES = ["./", "./index.html", "./manifest.webmanifest", "./icon-192.png", "./icon-512.png", "./icon-maskable-512.png", "./apple-touch-icon.png"];
self.addEventListener("install", e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES))); self.skipWaiting(); });
self.addEventListener("activate", e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(
    ks.filter(k => k.includes(self.registration.scope) && k !== CACHE).map(k => caches.delete(k))
  )).then(() => self.clients.claim()));
});
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || !e.request.url.startsWith(self.registration.scope)) return;
  const path = new URL(e.request.url).pathname;
  if (e.request.mode === "navigate" && (path === APP_PATH || path === APP_PATH + "index.html")) {
    e.respondWith(fetch(e.request).then(async res => {
      if (res.ok) {
        const copy = res.clone();
        await caches.open(CACHE).then(cache => cache.put("./index.html", copy)).catch(() => {});
      }
      return res;
    }).catch(() => caches.open(CACHE).then(cache => cache.match("./index.html"))));
    return;
  }
  e.respondWith(caches.open(CACHE).then(cache => cache.match(e.request)).then(hit => hit || fetch(e.request)));
});
self.addEventListener("notificationclick", e => {
  e.notification.close();
  e.waitUntil(self.clients.matchAll({ type: "window" }).then(cs => cs.length ? cs[0].focus() : self.clients.openWindow("./")));
});
