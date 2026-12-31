/* Views counter: safha khulne par sirf itna bhejta hai: kaun sa safha, kahan se aaya, aur aik random number (naam, phone, IP nahi).
   Malik ka phone/computer nahi gina jata: admin login karte hi, ya kaprasilai.pk/?mera=1 kholne se (wapas ginne ke liye ?mera=0). */
(function () {
  'use strict';
  const CFG = window.KS_CONFIG || {}, q = new URLSearchParams(location.search), ua = navigator.userAgent;
  try {
    if (q.get('mera') === '1') localStorage.setItem('ks_mine', '1');
    if (q.get('mera') === '0') localStorage.removeItem('ks_mine');
  } catch (e) {}
  if (!/^(www\.)?kaprasilai\.pk$/.test(location.hostname) || !CFG.SUPABASE_URL || window.top !== window.self) return;
  if (navigator.webdriver || /bot|crawl|spider|slurp|externalhit|preview|headless|lighthouse|curl/i.test(ua)) return;
  let v;
  try {
    if (localStorage.getItem('ks_mine')) return;
    v = localStorage.getItem('ks_vid');
    if (!v) { v = Array.from(crypto.getRandomValues(new Uint8Array(8)), b => b.toString(16).padStart(2, '0')).join(''); localStorage.setItem('ks_vid', v); }
  } catch (e) { return; }   // storage band ho to na ginein, warna aik banda kai dafa gina jaye
  let src = q.get('utm_source') || (q.has('gclid') ? 'google-ad' : q.has('fbclid') ? 'facebook' : '');
  if (!src && document.referrer) try { src = new URL(document.referrer).hostname; } catch (e) {}
  const send = () => fetch(CFG.SUPABASE_URL + '/rest/v1/rpc/ks_view', { method: 'POST', keepalive: true,
    headers: { apikey: CFG.SUPABASE_ANON_KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify({ p_page: location.pathname.split('/')[1] || 'home', p_visitor: v, p_src: src.slice(0, 80), p_app: /KapraSilaiApp/.test(ua) }) }).catch(() => {});
  if (!document.hidden) return send();
  document.addEventListener('visibilitychange', function f() { if (!document.hidden) { document.removeEventListener('visibilitychange', f); send(); } });
})();
