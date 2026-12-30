/* Design studio: gala, bazu, daman... chunein, kameez saamne badalti hai.
   KSStudio.mount(el, {cta, onUse}) ; chuna hua design order form ke note mein jata hai. */
(function(){
'use strict';
const KEY = 'ks_design', NKEY = 'ks_naap';
const OPT = [
  ['gala',   'Gala',   [['ban','Ban'],['collar','Collar'],['gol','Gol gala'],['v','V gala']]],
  ['bazu',   'Bazu',   [['cuff','Cuff wali'],['khuli','Khuli']]],
  ['daman',  'Daman',  [['chauras','Chauras'],['gol','Gol']]],
  ['jaib',   'Front jaib', [['nahi','Nahi'],['haan','Haan']]],
  ['silai',  'Silai',  [['single','Single'],['double','Double']]],
  ['karhai', 'Karhai', [['nahi','Saada'],['haan','Gale aur daman par']]]
];
const get = (k, d) => { try { return JSON.parse(localStorage.getItem(k)) || d; } catch(e){ return d; } };
const put = (k, v) => { try { localStorage.setItem(k, JSON.stringify(v)); } catch(e){} };
const base = { gala:'ban', bazu:'cuff', daman:'chauras', jaib:'nahi', silai:'double', karhai:'nahi', rang:0 };
function text(s){
  const l = k => OPT.find(o => o[0] === k)[2].find(x => x[0] === s[k])[1].toLowerCase();
  return `Design: ${l('gala')}${/gala/.test(l('gala')) ? '' : ' gala'}, bazu ${l('bazu')}, daman ${l('daman')}, ${s.jaib === 'haan' ? 'front jaib' : 'front jaib nahi'}, ${s.silai} silai${s.karhai === 'haan' ? ', gale aur daman par karhai' : ''}`;
}
function mount(el, cfg){
  const s = Object.assign({}, base, get(KEY + '_state', {}));
  el.innerHTML = `<div class="st"><div class="st-stage"><div data-pic></div><div class="st-rang" role="group" aria-label="Rang">${KSArt.RANG.map((r,i) => `<button type="button" data-r="${i}" style="background:${r.c}" aria-label="${r.n}" title="${r.n}"></button>`).join('')}</div></div>
    <div>${OPT.map(([k,t,v]) => `<fieldset class="st-g"><legend>${t}</legend><div class="st-o">${v.map(([a,b]) => `<button type="button" data-k="${k}" data-v="${a}">${b}</button>`).join('')}</div></fieldset>`).join('')}
    <button type="button" class="btn block" data-use>${cfg.cta}</button><p class="muted small" style="margin:10px 0 0">Rang sirf dekhne ke liye hai. Kapra aap ka apna hoga.</p></div></div>`;
  const draw = () => {
    el.querySelector('[data-pic]').innerHTML = KSArt.kameez(s);
    el.querySelectorAll('[data-k]').forEach(b => b.setAttribute('aria-pressed', s[b.dataset.k] === b.dataset.v));
    el.querySelectorAll('[data-r]').forEach(b => b.setAttribute('aria-pressed', s.rang === +b.dataset.r));
  };
  el.querySelectorAll('[data-k]').forEach(b => b.onclick = () => { s[b.dataset.k] = b.dataset.v; put(KEY + '_state', s); draw(); });
  el.querySelectorAll('[data-r]').forEach(b => b.onclick = () => { s.rang = +b.dataset.r; put(KEY + '_state', s); draw(); });
  el.querySelector('[data-use]').onclick = () => { const t = text(s); put(KEY, t); cfg.onUse(t); };
  draw();
}
window.KSStudio = { mount, design: () => get(KEY, ''), clear: () => { try { localStorage.removeItem(KEY); } catch(e){} }, naap: () => get(NKEY, {}), saveNaap: n => put(NKEY, n) };
})();
