// Teeno apps (order / darzi / rider) ka mushtarka service worker.
// App ka dhancha offline bhi khul jaye; data hamesha internet se (Supabase).
// Har app ka sw.js pehle KS_CACHE aur KS_SHELL set karta hai, phir yeh file load karta hai.
const PREFIX = self.KS_CACHE.replace(/-v\d+$/, '-');
self.addEventListener('install', e => {
  e.waitUntil(caches.open(self.KS_CACHE).then(c => c.addAll(self.KS_SHELL.map(u => new Request(u, { cache: 'reload' })))));
  self.skipWaiting();
});
self.addEventListener('activate', e => {
  // Sirf apni purani cache hatayein: doosri do apps isi domain par hain.
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith(PREFIX) && k !== self.KS_CACHE).map(k => caches.delete(k)))));
  self.clients.claim();
});
self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin || u.pathname.startsWith('/apk/')) return;
  const nav = e.request.mode === 'navigate';
  // no-cache: browser ki 10 minute purani copy na chale, har dafa website se poochein (tabdeeli na ho to download nahi hota)
  e.respondWith(fetch(e.request, { cache: 'no-cache' }).then(r => {
    if (r.ok) { const cp = r.clone(); caches.open(self.KS_CACHE).then(c => c.put(e.request, cp)); }
    return r;
  }).catch(async () => (await caches.match(e.request, { ignoreSearch: nav })) || (nav && await caches.match('./index.html')) || Response.error()));
});
