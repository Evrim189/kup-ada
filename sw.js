// Offline cache for Küp Ada: the page is fetched fresh when there is a connection and
// served from the cache when there is none; the 3D library is cached once.
var CACHE = 'kupada-v1';
var LIB = 'https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js';
self.addEventListener('install', function (e) {
  e.waitUntil(caches.open(CACHE).then(function (c) {
    return Promise.all([c.add('./'), c.add(new Request(LIB, { mode: 'cors' }))].map(function (p) { return p.catch(function () {}); }));
  }));
  self.skipWaiting();
});
self.addEventListener('activate', function (e) { e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function (e) {
  var req = e.request;
  if (req.method !== 'GET') return;
  if (req.url === LIB) {
    e.respondWith(caches.match(req).then(function (hit) {
      return hit || fetch(req).then(function (res) { var copy = res.clone(); caches.open(CACHE).then(function (c) { c.put(req, copy); }); return res; });
    }));
    return;
  }
  if (new URL(req.url).origin !== self.location.origin) return;
  e.respondWith(fetch(req).then(function (res) {
    var copy = res.clone(); caches.open(CACHE).then(function (c) { c.put(req, copy); });
    return res;
  }, function () { return caches.match(req).then(function (hit) { return hit || caches.match('./'); }); }));
});
