/* KapraSilai ki teen apps: install (Android / iPhone) aur aapas ke links.
   Page <script> se pehle window.KS_APP = 'order' | 'darzi' | 'rider' set karta hai.
   Zaroorat: darzi/style.css (sheet, btn, card). */
(function () {
  'use strict';
  const APPS = {
    order: { name: 'Kapra Silai',      who: 'Gahak',  icon: '/order/icon.svg', apk: '/apk/KapraSilai.apk',       url: '/order/', line: 'Silai ka order dein aur track karein' },
    darzi: { name: 'Darzi Khata',      who: 'Darzi',  icon: '/darzi/icon.svg', apk: '/apk/DarziKhata.apk',       url: '/darzi/', line: 'Orders, naap aur baqaya' },
    rider: { name: 'KapraSilai Rider', who: 'Rider',  icon: '/rider/icon.svg', apk: '/apk/KapraSilaiRider.apk',  url: '/rider/', line: 'Kapra uthayein aur pohanchayein' }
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
      <div class="row"><img src="${me.icon}" alt="" width="48" height="48" style="border-radius:12px"><h2 class="grow">${me.name} app</h2></div>
      ${ios ? `<div class="card" style="margin-top:12px"><b>iPhone / iPad (Safari mein):</b><ol style="margin:8px 0 0;padding-left:20px;line-height:1.8">
          <li>Neeche <b>Share</b> ka nishaan dabayein (⬆️ dabba)</li>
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

  window.KSApps = {
    native, installed, install,
    // "App download" button; app ke andar khaali
    button(style) { return installed() ? '' : `<button type="button" class="btn block wa" style="margin-top:10px;${style || ''}" onclick="KSApps.install()">📲 App download karein</button>`; },
    // Baqi do apps ke links
    links() {
      return `<div style="margin-top:22px"><h3 class="sec">KapraSilai ki doosri apps</h3>${Object.keys(APPS).filter(k => k !== key).map(k => {
        const a = APPS[k];
        return `<a class="card row" href="${a.url}" style="text-decoration:none;color:inherit"><img src="${a.icon}" alt="" width="40" height="40" style="border-radius:10px"><span class="grow"><b>${a.name}</b><br><span class="muted small">${a.who}: ${a.line}</span></span><span aria-hidden="true">›</span></a>`;
      }).join('')}</div>`;
    }
  };
  if ('serviceWorker' in navigator && location.protocol === 'https:') navigator.serviceWorker.register('sw.js').catch(() => {});
  if (/[?&]install=1/.test(location.search) && !installed()) setTimeout(install, 900);
})();
