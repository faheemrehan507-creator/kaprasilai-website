/* Safha hamesha naya rahe: khulte waqt aur wapas aane par dekhta hai ke website par naya version to nahi aaya.
   Aaya ho to safha khud taaza ho jata hai. Koi likh raha ho ya parda khula ho to us waqt nahi chherta.
   Safha window.KS_BUSY = () => true de kar bhi rok sakta hai. */
(function () {
  'use strict';
  if (!/^https?:$/.test(location.protocol)) return;
  const KEY = 'ks_fresh', mine = Date.parse(document.lastModified);
  let typed = null, last = 0;
  addEventListener('input', e => { typed = e.target; }, true);
  const busy = () => (typed && typed.isConnected) || document.querySelector('.sheet-bg') || (window.KS_BUSY && window.KS_BUSY());
  async function check() {
    if (document.hidden || busy() || Date.now() - last < 60000) return;
    last = Date.now();
    try {
      const r = await fetch(location.pathname, { method: 'HEAD', cache: 'no-store' }), lm = r.headers.get('last-modified');
      if (!r.ok || !lm || !(Date.parse(lm) > mine) || busy()) return;
      if (sessionStorage.getItem(KEY) === lm) return;   // aik version ke liye sirf aik dafa
      sessionStorage.setItem(KEY, lm);
      // Browser ki rakhi hui copy ko bhi naya karein, phir safha dobara kholein
      await fetch(location.href, { cache: 'reload' });
      if (!busy()) location.reload();
    } catch (e) {}
  }
  check();
  document.addEventListener('visibilitychange', check);
  addEventListener('pageshow', e => { if (e.persisted) check(); });
  setInterval(check, 15 * 60000);
})();
