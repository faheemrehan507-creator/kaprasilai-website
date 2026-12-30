// Purani website (Dec 2026 se pehle) ne yahan aik service worker lagaya tha jo purane safhe mehfooz rakhta tha.
// Yeh file us ki jagah leti hai: purani cache mitati hai, khud ko hatati hai, aur khule safhe taaza karti hai.
// Is file ko delete na karein: purane visitors ke phone isi address se update lete hain.
// Order / Darzi / Rider apps ke apne sw.js hain, un ki cache ko yeh haath nahi lagati.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('kapra-silai-')) await caches.delete(k);
  await self.clients.claim();
  const open = await self.clients.matchAll({ type: 'window' });
  await self.registration.unregister();
  for (const c of open) c.navigate(c.url).catch(() => {});
})()));
