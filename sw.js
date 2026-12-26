/* 데이리듬 서비스 워커: 스코프 격리 오프라인 캐시 + 안전 업데이트 + 알림 라우팅 */
const CACHE_PREFIX = "dayrhythm:" + self.registration.scope + ":";
const CACHE = CACHE_PREFIX + "v9";
const APP_PATH = new URL(self.registration.scope).pathname;
const FILES = [
  "./",
  "./index.html",
  "./app.html",
  "./privacy.html",
  "./manifest.webmanifest",
  "./icon-192.png",
  "./icon-512.png",
  "./icon-maskable-512.png",
  "./apple-touch-icon.png",
  "./assets/mascot/mascot-portrait-128.png",
  "./assets/mascot/mascot-portrait-480.png",
  "./assets/mascot/mascot-welcome.png",
  "./assets/mascot/mascot-empty-calendar.png",
  "./assets/mascot/mascot-rhythm-wave.png",
  "./assets/mascot/mascot-calendar-date.png",
  "./assets/mascot/mascot-alert-bell.png",
  "./assets/mascot/mascot-private-lock.png",
  "./assets/mascot/mascot-lively.png",
  "./assets/mascot/mascot-good.png",
  "./assets/mascot/mascot-caution.png",
];

self.addEventListener("install", e => {
  e.waitUntil(caches.open(CACHE).then(cache => cache.addAll(FILES)));
});

self.addEventListener("message", e => {
  if (e.data && e.data.type === "SKIP_WAITING") {
    e.waitUntil(self.skipWaiting());
  }
});

self.addEventListener("activate", e => {
  e.waitUntil(
    caches.keys()
      .then(keys => Promise.all(
        keys
          .filter(key => key.startsWith(CACHE_PREFIX) && key !== CACHE)
          .map(key => caches.delete(key))
      ))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || !e.request.url.startsWith(self.registration.scope)) return;
  const path = new URL(e.request.url).pathname;
  if (e.request.mode === "navigate") {
    let cacheKey = null;
    if (path === APP_PATH || path === APP_PATH + "index.html") {
      cacheKey = "./index.html";
    } else if (path === APP_PATH + "app.html") {
      cacheKey = "./app.html";
    } else if (path === APP_PATH + "privacy.html") {
      cacheKey = "./privacy.html";
    }
    if (cacheKey) {
      e.respondWith(
        fetch(e.request.url, { cache: "no-cache" })
          .then(async res => {
            if (res.ok && res.type === "basic") {
              const copy = res.clone();
              await caches.open(CACHE).then(cache => cache.put(cacheKey, copy)).catch(() => {});
            }
            return res;
          })
          .catch(() => caches.open(CACHE).then(cache => cache.match(cacheKey)))
      );
      return;
    }
  }
  e.respondWith(
    caches.open(CACHE)
      .then(cache => cache.match(e.request))
      .then(hit => hit || fetch(e.request))
  );
});

self.addEventListener("notificationclick", e => {
  e.notification.close();
  const tab = (e.notification.data && e.notification.data.tab) || "risk";
  e.waitUntil(
    self.clients.matchAll({ type: "window", includeUncontrolled: true }).then(clients => {
      const target = clients.find(c => c.url.startsWith(self.registration.scope) && c.url.includes("app.html"));
      if (target) {
        target.postMessage({ type: "open-tab", tab });
        return target.focus();
      }
      return self.clients.openWindow("./app.html#" + tab);
    })
  );
});
