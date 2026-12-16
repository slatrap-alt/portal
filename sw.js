/* ACANLAR Atölye Merkezi — service worker
   - Sayfalar: önce internet (güncel sürüm), internet yoksa son kaydedilen sürüm.
   - Diğer dosyalar (ikonlar vb.): önce kayıttan, arkada güncelle.
   - Yazı tipleri: kayıttan.
   - Firebase ve diğer sitelere hiç dokunmaz; bulut verisi her zaman canlı gelir.
   Yeni sürüm yayınlarken VERSION'u artırmak yeterli. */
var VERSION = 'v5';
var CACHE = 'acanlar-portal-' + VERSION;
var FONT_CACHE = 'acanlar-fonts-v1';

var SHELL = [
  './',
  './manifest.webmanifest',
  './icons/icon-192.png',
  './icons/portal-32.png',
  './icons/portal-48.png',
  './icons/portal-192.png',
  './icons/portal-512.png',
  './icons/portal-apple-180.png',
  './icons/apple-touch-icon.png'
];
/* Portal içindeki uygulamalar: ilk kurulumda arka planda kaydedilir, böylece hiç açılmamış olsalar da internetsiz açılırlar. */
var APPS = ['./plaka-stok/', './yonetim/', './kesim-listesi/', './kapak-kesim/', './atolye-notlari/'];

self.addEventListener('install', function (e) {
  e.waitUntil(
    caches.open(CACHE).then(function (c) {
      return c.addAll(SHELL).then(function () {
        /* Uygulamalardan biri alınamazsa kurulum yine de tamamlansın */
        return Promise.all(APPS.map(function (u) { return c.add(u).catch(function () {}); }));
      });
    }).then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener('activate', function (e) {
  e.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.filter(function (k) {
        return k.indexOf('acanlar-portal-') === 0 && k !== CACHE;
      }).map(function (k) { return caches.delete(k); }));
    }).then(function () { return self.clients.claim(); })
  );
});

function timeout(ms) { return new Promise(function (_, no) { setTimeout(no, ms); }); }

function networkFirst(req) {
  return caches.open(CACHE).then(function (c) {
    var net = fetch(req).then(function (res) {
      if (res && res.ok) c.put(req, res.clone());
      return res;
    });
    /* Zayıf bağlantıda 4 sn bekle, sonra kayıttakini göster (indirme arkada sürer) */
    return Promise.race([net, timeout(4000)]).catch(function () {
      return c.match(req, { ignoreSearch: true }).then(function (hit) {
        return hit || net.catch(function () {
          return c.match('./').then(function (home) {
            return home || new Response('<h1>Çevrimdışı</h1><p>Bu sayfa henüz kaydedilmedi.</p>', {
              status: 503, headers: { 'Content-Type': 'text/html; charset=utf-8' }
            });
          });
        });
      });
    });
  });
}

function staleWhileRevalidate(req, cacheName) {
  return caches.open(cacheName).then(function (c) {
    return c.match(req).then(function (hit) {
      var net = fetch(req).then(function (res) {
        if (res && (res.ok || res.type === 'opaque')) c.put(req, res.clone());
        return res;
      }).catch(function () { return hit; });
      return hit || net;
    });
  });
}

self.addEventListener('fetch', function (e) {
  var req = e.request;
  if (req.method !== 'GET') return;
  var url = new URL(req.url);

  if (url.origin === location.origin) {
    var scope = new URL(self.registration.scope);
    if (url.pathname.indexOf(scope.pathname) !== 0) return; /* portal dışındaki uygulamalar */
    if (req.mode === 'navigate' || (req.headers.get('accept') || '').indexOf('text/html') >= 0) {
      e.respondWith(networkFirst(req));
    } else {
      e.respondWith(staleWhileRevalidate(req, CACHE));
    }
    return;
  }

  if (url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com') {
    e.respondWith(staleWhileRevalidate(req, FONT_CACHE));
  }
  /* Geri kalan her şey (Firebase vb.) doğrudan internete gider */
});

self.addEventListener('message', function (e) {
  if (e.data === 'skipWaiting') self.skipWaiting();
});
