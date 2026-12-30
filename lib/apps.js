/* KapraSilai ki teen apps: install (Android / iPhone) aur aapas ke links.
   Page <script> se pehle window.KS_APP = 'order' | 'darzi' | 'rider' set karta hai.
   Zaroorat: lib/theme.css, darzi/style.css, lib/art.js. */
(function () {
  'use strict';
  const APPS = {
    order: { name: 'Kapra Silai Order', who: 'Gahak', icon: '/order/icon.svg', apk: '/apk/KapraSilaiOrder.apk', url: '/order/', line: 'silai ka order dein aur dekhte rahein' },
    darzi: { name: 'Kapra Silai Darzi', who: 'Darzi', icon: '/darzi/icon.svg', apk: '/apk/KapraSilaiDarzi.apk', url: '/darzi/', line: 'orders, naap aur baqaya' },
    rider: { name: 'Kapra Silai Rider', who: 'Rider', icon: '/rider/icon.svg', apk: '/apk/KapraSilaiRider.apk', url: '/rider/', line: 'pick-up, delivery aur naqsha' }
  };
  const key = window.KS_APP, me = APPS[key];
  const native = /KapraSilaiApp\//.test(navigator.userAgent);           // Android app ke andar
  const installed = () => native || matchMedia('(display-mode: standalone)').matches || navigator.standalone === true;
  const isIOS = () => /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  let evt = null;
  window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); evt = e; });
  window.addEventListener('appinstalled', () => { evt = null; close(); });

  function close() { const s = document.getElementById('ksInstall'); if (s) s.remove(); }
  function install() {
    close();
    const bg = document.createElement('div'); bg.className = 'sheet-bg'; bg.id = 'ksInstall';
    const ios = isIOS();
    bg.innerHTML = `<div class="sheet" role="dialog" aria-modal="true" aria-label="App download">
      <div class="row"><img src="${me.icon}" alt="" width="48" height="48" ><h2 class="grow">${me.name} app</h2></div>
      ${ios ? `<div class="card" style="margin-top:12px"><b>iPhone / iPad (Safari mein):</b><ol style="margin:8px 0 0;padding-left:20px;line-height:1.8">
          <li>Neeche <b>Share</b> ka nishaan dabayein ${KSArt.icon('share-2')}</li>
          <li><b>"Add to Home Screen"</b> chunein</li>
          <li>Upar <b>Add</b> dabayein</li></ol>
          <div class="muted small" style="margin-top:6px">Chrome mein ho to pehle yeh link Safari mein kholein: kaprasilai.pk${me.url}</div></div>`
      : `${evt ? '<button class="btn block" style="margin-top:14px" data-x="pwa">Foran install karein (aasaan)</button>' : ''}
        <a class="btn block ${evt ? 'ghost' : ''}" style="display:block;text-align:center;text-decoration:none;margin-top:10px" href="${me.apk}" download>Android app (APK) download</a>
        <div class="card small" style="margin-top:12px">APK download hone ke baad file kholein. Phone "unknown apps" ki ijazat maange to <b>Settings</b> mein <b>Allow</b> karein, phir <b>Install</b>.</div>`}
      <button class="btn ghost block" data-x="close">Band karein</button></div>`;
    bg.onclick = async e => {
      const x = e.target.dataset && e.target.dataset.x;
      if (e.target === bg || x === 'close') return close();
      if (x === 'pwa' && evt) { const p = evt; evt = null; p.prompt(); await p.userChoice; close(); }
    };
    document.body.appendChild(bg);
  }

  // Sawal poochne ka parda (confirm / prompt ki jagah). Jawab: true/false, ya input ho to likha hua / null.
  function ask(o) {
    return new Promise(done => {
      const bg = document.createElement('div'); bg.className = 'sheet-bg'; bg.id = 'ksAsk';
      const no = o.input !== undefined ? null : false;
      bg.innerHTML = '<form class="sheet" role="alertdialog" aria-modal="true"><h2></h2><p class="muted" style="margin:6px 0 0;font-size:16px;white-space:pre-line"></p><div data-in></div><div class="actions" style="margin-top:20px"><button type="button" class="btn ghost grow" data-no></button><button class="btn grow" data-yes></button></div></form>';
      const q = s => bg.querySelector(s);
      q('h2').textContent = o.title; q('p').textContent = o.text || '';
      q('[data-no]').textContent = o.no || 'Nahi'; q('[data-yes]').textContent = o.yes || 'Haan';
      if (o.danger) q('[data-yes]').style.background = 'var(--red)';
      let inp;
      if (o.input !== undefined) { inp = document.createElement('input'); inp.inputMode = 'numeric'; inp.value = o.input; inp.setAttribute('aria-label', o.title); inp.style.cssText = 'margin-top:14px;font-size:26px;font-weight:650;text-align:center'; q('[data-in]').appendChild(inp); }
      const end = v => { document.removeEventListener('keydown', key); bg.remove(); done(v); };
      const key = e => { if (e.key === 'Escape') end(no); };
      document.addEventListener('keydown', key);
      bg.onclick = e => { if (e.target === bg) end(no); };
      q('[data-no]').onclick = () => end(no);
      q('form').onsubmit = e => { e.preventDefault(); end(inp ? inp.value : true); };
      document.body.appendChild(bg); (inp || q('[data-yes]')).focus();
    });
  }

  // Naye kaam ki ghanti. Browser pehli dafa chhoone ke baad hi awaaz ki ijazat deta hai.
  let ac = null;
  document.addEventListener('pointerdown', () => { try { ac = ac || new (window.AudioContext || window.webkitAudioContext)(); if (ac.state === 'suspended') ac.resume(); } catch (e) {} });
  function chime() {
    try { if (navigator.vibrate) navigator.vibrate([180, 90, 180]); } catch (e) {}
    if (!ac || ac.state !== 'running') return;
    [523.25, 622.25, 783.99, 1046.5].forEach((f, i) => {
      const t = ac.currentTime + i * .16, o = ac.createOscillator(), g = ac.createGain();
      o.type = 'triangle'; o.frequency.value = f; g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(.28, t + .015); g.gain.exponentialRampToValueAtTime(.001, t + .7);
      o.connect(g).connect(ac.destination); o.start(t); o.stop(t + .75);
    });
  }

  // Khud taaza: jab tak app saamne khuli hai, har ms par fn chalta hai; wapas aane par foran.
  function live(fn, ms) {
    let busy = false, last = Date.now();
    const go = async () => {
      if (busy || document.hidden) return;
      busy = true; last = Date.now(); let ok = true;
      try { ok = (await fn()) !== false; } catch (e) { ok = false; }
      busy = false;
      document.querySelectorAll('.live').forEach(x => x.classList.toggle('off', !ok));
    };
    setInterval(go, ms || 30000);
    document.addEventListener('visibilitychange', () => { if (!document.hidden && Date.now() - last > 5000) go(); });
  }

  window.KSApps = {
    native, installed, install, ask, chime, live,
    // "App download" button; app ke andar khaali
    button(style) { return installed() ? '' : `<button type="button" class="btn block wa" style="margin-top:10px;${style || ''}" onclick="KSApps.install()">${KSArt.icon('download')}App download karein</button>`; },
    // Baqi do apps ke links
    links() {
      return `<div style="margin-top:22px"><h3 class="sec">KapraSilai ki doosri apps</h3>${Object.keys(APPS).filter(k => k !== key).map(k => {
        const a = APPS[k];
        return `<a class="card row" href="${a.url}" style="text-decoration:none;color:inherit"><img src="${a.icon}" alt="" width="46" height="46" ><span class="grow"><b>${a.name}</b><br><span class="muted small">${a.who}: ${a.line}</span></span>${KSArt.icon('chevron-right')}</a>`;
      }).join('')}</div>`;
    }
  };
  if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
  if (/[?&]install=1/.test(location.search) && !installed()) setTimeout(install, 900);
})();
