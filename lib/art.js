/* KapraSilai ki tasveerein: icons (Tabler, MIT), libaas ke khaake, kameez ka naqsha, mehrab. */
(function(){
'use strict';
const I = {"scissors":"<path d='M3 7a3 3 0 1 0 6 0a3 3 0 1 0 -6 0'/><path d='M3 17a3 3 0 1 0 6 0a3 3 0 1 0 -6 0'/><path d='M8.6 8.6l10.4 10.4'/><path d='M8.6 15.4l10.4 -10.4'/>","needle-thread":"<path d='M3 21c-.667 -.667 3.262 -6.236 11.785 -16.709a3.5 3.5 0 1 1 5.078 4.791c-10.575 8.612 -16.196 12.585 -16.863 11.918'/><path d='M17.5 6.5l-1 1'/><path d='M17 7c-2.333 -2.667 -3.5 -4 -5 -4s-2 1 -2 2c0 4 8.161 8.406 6 11c-1.056 1.268 -3.363 1.285 -5.75 .808'/><path d='M5.739 15.425c-1.393 -.565 -3.739 -1.925 -3.739 -3.425'/><path d='M19.5 9.5l1.5 1.5'/>","motorbike":"<path d='M2 16a3 3 0 1 0 6 0a3 3 0 1 0 -6 0'/><path d='M16 16a3 3 0 1 0 6 0a3 3 0 1 0 -6 0'/><path d='M7.5 14h5l4 -4h-10.5m1.5 4l4 -4'/><path d='M13 6h2l1.5 3l2 4'/>","home":"<path d='M5 12l-2 0l9 -9l9 9l-2 0'/><path d='M5 12v7a2 2 0 0 0 2 2h10a2 2 0 0 0 2 -2v-7'/><path d='M9 21v-6a2 2 0 0 1 2 -2h2a2 2 0 0 1 2 2v6'/>","package":"<path d='M12 3l8 4.5l0 9l-8 4.5l-8 -4.5l0 -9l8 -4.5'/><path d='M12 12l8 -4.5'/><path d='M12 12l0 9'/><path d='M12 12l-8 -4.5'/><path d='M16 5.25l-8 4.5'/>","map-pin":"<path d='M9 11a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'/><path d='M17.657 16.657l-4.243 4.243a2 2 0 0 1 -2.827 0l-4.244 -4.243a8 8 0 1 1 11.314 0'/>","brand-whatsapp":"<path d='M3 21l1.65 -3.8a9 9 0 1 1 3.4 2.9l-5.05 .9'/><path d='M9 10a.5 .5 0 0 0 1 0v-1a.5 .5 0 0 0 -1 0v1a5 5 0 0 0 5 5h1a.5 .5 0 0 0 0 -1h-1a.5 .5 0 0 0 0 1'/>","users":"<path d='M5 7a4 4 0 1 0 8 0a4 4 0 1 0 -8 0'/><path d='M3 21v-2a4 4 0 0 1 4 -4h4a4 4 0 0 1 4 4v2'/><path d='M16 3.13a4 4 0 0 1 0 7.75'/><path d='M21 21v-2a4 4 0 0 0 -3 -3.85'/>","settings":"<path d='M10.325 4.317c.426 -1.756 2.924 -1.756 3.35 0a1.724 1.724 0 0 0 2.573 1.066c1.543 -.94 3.31 .826 2.37 2.37a1.724 1.724 0 0 0 1.065 2.572c1.756 .426 1.756 2.924 0 3.35a1.724 1.724 0 0 0 -1.066 2.573c.94 1.543 -.826 3.31 -2.37 2.37a1.724 1.724 0 0 0 -2.572 1.065c-.426 1.756 -2.924 1.756 -3.35 0a1.724 1.724 0 0 0 -2.573 -1.066c-1.543 .94 -3.31 -.826 -2.37 -2.37a1.724 1.724 0 0 0 -1.065 -2.572c-1.756 -.426 -1.756 -2.924 0 -3.35a1.724 1.724 0 0 0 1.066 -2.573c-.94 -1.543 .826 -3.31 2.37 -2.37c1 .608 2.296 .07 2.572 -1.065'/><path d='M9 12a3 3 0 1 0 6 0a3 3 0 0 0 -6 0'/>","receipt":"<path d='M5 21v-16a2 2 0 0 1 2 -2h10a2 2 0 0 1 2 2v16l-3 -2l-2 2l-2 -2l-2 2l-2 -2l-3 2m4 -14h6m-6 4h6m-2 4h2'/>","plus":"<path d='M12 5l0 14'/><path d='M5 12l14 0'/>","truck":"<path d='M5 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'/><path d='M15 17a2 2 0 1 0 4 0a2 2 0 1 0 -4 0'/><path d='M5 17h-2v-11a1 1 0 0 1 1 -1h9v12m-4 0h6m4 0h2v-6h-8m0 -5h5l3 5'/>","ruler-measure":"<path d='M19.875 12c.621 0 1.125 .512 1.125 1.143v5.714c0 .631 -.504 1.143 -1.125 1.143h-15.875a1 1 0 0 1 -1 -1v-5.857c0 -.631 .504 -1.143 1.125 -1.143h15.75'/><path d='M9 12v2'/><path d='M6 12v3'/><path d='M12 12v3'/><path d='M18 12v3'/><path d='M15 12v2'/><path d='M3 3v4'/><path d='M3 5h18'/><path d='M21 3v4'/>","download":"<path d='M4 17v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2 -2v-2'/><path d='M7 11l5 5l5 -5'/><path d='M12 4l0 12'/>","brand-android":"<path d='M4 10l0 6'/><path d='M20 10l0 6'/><path d='M7 9h10v8a1 1 0 0 1 -1 1h-8a1 1 0 0 1 -1 -1v-8a5 5 0 0 1 10 0'/><path d='M8 3l1 2'/><path d='M16 3l-1 2'/><path d='M9 18l0 3'/><path d='M15 18l0 3'/>","brand-apple":"<path d='M8.286 7.008c-3.216 0 -4.286 3.23 -4.286 5.92c0 3.229 2.143 8.072 4.286 8.072c1.165 -.05 1.799 -.538 3.214 -.538c1.406 0 1.607 .538 3.214 .538s4.286 -3.229 4.286 -5.381c-.03 -.011 -2.649 -.434 -2.679 -3.23c-.02 -2.335 2.589 -3.179 2.679 -3.228c-1.096 -1.606 -3.162 -2.113 -3.75 -2.153c-1.535 -.12 -3.032 1.077 -3.75 1.077c-.729 0 -2.036 -1.077 -3.214 -1.077'/><path d='M12 4a2 2 0 0 0 2 -2a2 2 0 0 0 -2 2'/>","phone":"<path d='M5 4h4l2 5l-2.5 1.5a11 11 0 0 0 5 5l1.5 -2.5l5 2v4a2 2 0 0 1 -2 2a16 16 0 0 1 -15 -15a2 2 0 0 1 2 -2'/>","check":"<path d='M5 12l5 5l10 -10'/>","menu-2":"<path d='M4 6l16 0'/><path d='M4 12l16 0'/><path d='M4 18l16 0'/>","x":"<path d='M18 6l-12 12'/><path d='M6 6l12 12'/>","search":"<path d='M3 10a7 7 0 1 0 14 0a7 7 0 1 0 -14 0'/><path d='M21 21l-6 -6'/>","user":"<path d='M8 7a4 4 0 1 0 8 0a4 4 0 0 0 -8 0'/><path d='M6 21v-2a4 4 0 0 1 4 -4h4a4 4 0 0 1 4 4v2'/>","chevron-right":"<path d='M9 6l6 6l-6 6'/>","arrow-right":"<path d='M5 12l14 0'/><path d='M13 18l6 -6'/><path d='M13 6l6 6'/>","refresh":"<path d='M20 11a8.1 8.1 0 0 0 -15.5 -2m-.5 -4v4h4'/><path d='M4 13a8.1 8.1 0 0 0 15.5 2m.5 4v-4h-4'/>","mail":"<path d='M3 7a2 2 0 0 1 2 -2h14a2 2 0 0 1 2 2v10a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-10'/><path d='M3 7l9 6l9 -6'/>","clock":"<path d='M3 12a9 9 0 1 0 18 0a9 9 0 0 0 -18 0'/><path d='M12 7v5l3 3'/>","hanger":"<path d='M14 6a2 2 0 1 0 -4 0c0 1.667 .67 3 2 4h-.008l7.971 4.428a2 2 0 0 1 1.029 1.749v.823a2 2 0 0 1 -2 2h-14a2 2 0 0 1 -2 -2v-.823a2 2 0 0 1 1.029 -1.749l7.971 -4.428'/>","share-2":"<path d='M8 9h-1a2 2 0 0 0 -2 2v8a2 2 0 0 0 2 2h10a2 2 0 0 0 2 -2v-8a2 2 0 0 0 -2 -2h-1'/><path d='M12 14v-11'/><path d='M9 6l3 -3l3 3'/>","cash":"<path d='M7 15h-3a1 1 0 0 1 -1 -1v-8a1 1 0 0 1 1 -1h12a1 1 0 0 1 1 1v3'/><path d='M7 10a1 1 0 0 1 1 -1h12a1 1 0 0 1 1 1v8a1 1 0 0 1 -1 1h-12a1 1 0 0 1 -1 -1l0 -8'/><path d='M12 14a2 2 0 1 0 4 0a2 2 0 0 0 -4 0'/>"};
const icon = (n, cls) => `<svg class="ico ${cls||''}" viewBox="0 0 24 24" aria-hidden="true">${I[n]||''}</svg>`;

/* ---- Libaas ke chhote khaake (64x64): .g = kapra, .z = zari ka taanka ---- */
const G = {
  'Shalwar Kameez': `<path class="s" d="M22 44l-2 16h9l3-12 3 12h9l-2-16z"/><path class="g" d="M25 6l-9 5-7 24 6 2 5-14-1 25h26l-1-25 5 14 6-2-7-24-9-5c-3 4-11 4-14 0z"/><path class="z" d="M32 10v18M20 45h24"/>`,
  'Kurta': `<path class="g" d="M25 6l-9 5-8 25 6 2 6-14-1 34h26l-1-34 6 14 6-2-8-25-9-5c-3 4-11 4-14 0z"/><path class="z" d="M29 9v15h6V9M20 54h24"/>`,
  'Waistcoat': `<path class="g" d="M24 7l-8 4c3 8 1 14-1 18v24l14 4 3-4 3 4 14-4V29c-2-4-4-10-1-18l-8-4-8 5z"/><path class="z" d="M32 14v38M19 41l7 1M45 41l-7 1"/><path class="d" d="M35 22h.1M35 30h.1M35 38h.1"/>`,
  'Pant Shirt': `<path class="s" d="M22 34h20l3 26h-10l-3-18-3 18H19z"/><path class="g" d="M25 5l-10 5-6 20 7 2 4-9v15h24V23l4 9 7-2-6-20-10-5-7 6z"/><path class="z" d="M32 12v25M36 20h5"/>`,
  'Ladies Suit': `<path class="s" d="M23 48l-1 12h7l3-9 3 9h7l-1-12z"/><path class="g" d="M25 6l-9 6-5 21 6 1 5-11-1 8-5 21c8 3 24 3 32 0l-5-21-1-8 5 11 6-1-5-21-9-6c-2 7-12 7-14 0z"/><path class="z" d="M25 14c3 6 11 6 14 0M18 48c9 3 19 3 28 0"/><path class="p" d="M18 10c6 14 24 20 34 44"/>`,
  'Bachon ka Suit': `<path class="s" d="M24 42l-1 13h7l2-8 2 8h7l-1-13z"/><path class="g" d="M26 14l-8 4-6 15 6 2 4-7v17h20V28l4 7 6-2-6-15-8-4c-2 3-10 3-12 0z"/><path class="z" d="M32 18v11M23 41h18"/><path class="d" d="M27 35h.1M37 35h.1"/>`,
  'Shirwani': `<path class="g" d="M25 5l-10 5-6 27 6 2 5-15-2 35 14 2 14-2-2-35 5 15 6-2-6-27-10-5-2 5H27z"/><path class="z" d="M27 10h10M32 10v48M15 34l-5-1M49 34l5-1"/><path class="d" d="M35 17h.1M35 24h.1M35 31h.1M35 38h.1"/>`,
  'Coat': `<path class="g" d="M24 6l-10 5-6 26 7 2 4-13v29l12 2 1-3 1 3 12-2V26l4 13 7-2-6-26-10-5-8 18z"/><path class="z" d="M24 6l-3 9 4 2-2 3 9 11 9-11-2-3 4-2-3-9M22 42h7M35 42h7"/><path class="d" d="M35 36h.1"/>`,
  'Alteration': `<path class="g" d="M10 34h44v20H10z"/><path class="z" d="M10 44h44"/><path class="p" d="M50 6L22 40"/><path class="p" d="M50 6c8 8-14 8-8 18"/><circle class="s" cx="47.500" cy="9" r="2.500"/>`
};
const item = n => `<svg class="gar" viewBox="0 0 64 64" aria-hidden="true">${G[String(n).replace(/^Special /,'')]||G['Kurta']}</svg>`;

/* ---- Bara kameez: design studio aur naap ke liye ---- */
const RANG = [
  {n:'Zamurrud', c:'#0f6a4b', d:'#07402d'}, {n:'Neelam', c:'#23439c', d:'#13265e'}, {n:'Anaari', c:'#97263a', d:'#5a1020'},
  {n:'Boski', c:'#efe3c6', d:'#c4ad7c'}, {n:'Firozi', c:'#1b9a98', d:'#0b5c5e'}, {n:'Siyah', c:'#262a35', d:'#0c0e14'}
];
let uid = 0;
function kameez(o){
  o = Object.assign({gala:'ban', bazu:'cuff', daman:'chauras', jaib:'nahi', silai:'single', karhai:'nahi', rang:0, mark:''}, o);
  const R = RANG[o.rang] || RANG[0], id = 'k' + (++uid);
  const pale = o.rang === 3, Z = pale ? '#a87a22' : '#ecc472', fold = pale ? '#8d7645' : '#000';
  const mir = s => s + `<g transform="matrix(-1 0 0 1 400 0)">${s}</g>`;
  const openNeck = o.gala === 'gol' || o.gala === 'v';
  const nk = o.gala === 'gol' ? 'M156 62C160 122 240 122 244 62' : o.gala === 'v' ? 'M160 62L200 138L240 62' : 'M166 60C176 82 224 82 234 60';
  const nkIn = nk.slice(1).replace(/^[\d. ]+/, '');
  const nx = o.gala === 'gol' ? 156 : o.gala === 'v' ? 160 : 166;
  const hem = o.daman === 'gol'
    ? 'L298 446C300 512 262 530 200 530C138 530 100 512 102 446' : 'L306 522Q200 534 94 522';
  const hemIn = (d) => o.daman === 'gol'
    ? `M${297-d} ${450-d*.2}C${297-d} ${508-d} ${260-d*.4} ${530-d} 200 ${530-d}C${140+d*.4} ${530-d} ${103+d} ${508-d} ${103+d} ${450-d*.2}` : `M${303-d*.2} ${522-d}Q200 ${534-d} ${97+d*.2} ${522-d}`;
  const body = `M${nx} 60${nkIn ? nkIn.replace(/^/, '') : ''}`;
  const bodyD = `M${nx} 60 ${nk.replace(/^M[\d.]+ [\d.]+/, '')}L292 88C292 130 286 160 282 188C274 252 284 330 296 400 ${hem} L104 400C116 330 126 252 118 188C114 160 108 130 108 88Z`;
  const sleeveEnd = o.bazu === 'khuli' ? {d:'M292 88C322 142 346 232 366 330L306 344C304 280 294 226 282 188Z', y:0} : {d:'M292 88C320 142 338 230 350 322L312 330C306 272 296 224 282 188Z', y:1};
  const st = (d, w) => `<path d="${d}" fill="none" stroke="${Z}" stroke-width="${w||1.6}" stroke-dasharray="6 4" stroke-linecap="round"/>`;
  const dbl = o.silai === 'double';
  let s = `<svg viewBox="30 28 340 652" role="img" aria-label="Kameez ka naqsha"><defs>
    <linearGradient id="${id}a" x1="0" x2="1"><stop offset="0" stop-color="${R.d}"/><stop offset=".28" stop-color="${R.c}"/><stop offset=".62" stop-color="${R.c}"/><stop offset="1" stop-color="${R.d}"/></linearGradient>
    <linearGradient id="${id}b" x1="0" x2="1"><stop offset="0" stop-color="${R.c}"/><stop offset="1" stop-color="${R.d}"/></linearGradient>
    <linearGradient id="${id}s" x1="0" x2="1"><stop offset="0" stop-color="#fbf6e8"/><stop offset="1" stop-color="#d9ceb2"/></linearGradient>
    <clipPath id="${id}c"><path d="${bodyD}"/></clipPath></defs>
    <ellipse cx="200" cy="668" rx="104" ry="8" fill="#0d1a45" opacity=".16"/>`;
  // shalwar
  s += mir(`<path d="M200 470L300 470C312 540 300 600 286 662L222 662C214 620 206 590 200 560Z" fill="url(#${id}s)"/><path d="M222 652L288 652" stroke="#b9a877" stroke-width="1.4" stroke-dasharray="5 3"/><path d="M276 530C282 580 270 620 266 650M250 530C252 580 246 620 244 650M226 560C230 600 230 630 230 650" stroke="#a7976a" stroke-width="1.6" fill="none" opacity=".45"/>`);
  // pichla palla (chaak se jhankta hua)
  s += mir(`<path d="M290 396L318 512L296 520Z" fill="${R.d}"/>`);
  // bazu
  const cuff = sleeveEnd.y ? `<path d="M312 330L350 322L355 352L317 361Z" fill="url(#${id}b)" stroke="${R.d}" stroke-width="1"/>${st('M314 336L351 328')}${st('M317 355L353 347')}<circle cx="323" cy="345" r="2.600" fill="${Z}"/>`
    : `${st('M307 336L364 322')}${dbl ? st('M306 328L362 314') : ''}`;
  s += mir(`<path d="${sleeveEnd.d}" fill="url(#${id}b)" stroke="${R.d}" stroke-width="1"/><path d="M300 150C316 200 324 260 330 312M294 176C304 220 312 270 318 318" stroke="${fold}" stroke-width="2.200" fill="none" opacity=".13"/>${cuff}`);
  // dhar
  if (openNeck) s += `<path d="M${nx} 60C176 48 224 48 ${400-nx} 60L${400-nx} 64C224 74 176 74 ${nx} 64Z" fill="${R.d}"/>`;
  else s += `<path d="M166 60C176 50 224 50 234 60C224 80 176 80 166 60Z" fill="${R.d}"/>`;
  s += `<path d="${bodyD}" fill="url(#${id}a)" stroke="${R.d}" stroke-width="1.200"/>`;
  s += `<g clip-path="url(#${id}c)" fill="none" stroke="${fold}" opacity=".12" stroke-width="3">${mir('<path d="M286 190C262 240 266 330 270 540M240 250C246 340 242 440 246 540M226 420C228 460 226 500 228 540"/><path d="M284 192C268 200 256 214 250 232"/>')}</g>`;
  s += mir(st('M291 92C290 132 285 160 281 186'));
  if (dbl) s += mir(st('M285 91C284 130 279 158 275 184'));
  s += st(hemIn(9)); if (dbl) s += st(hemIn(16));
  s += mir(`<path d="M293 404L297 430" stroke="${Z}" stroke-width="2.400"/>`);
  // karhai
  if (o.karhai === 'haan'){
    const fl = (x, y, r) => `<g transform="translate(${x} ${y}) scale(${r})"><path d="M0-9C3-5 3-2 0 0C-3-2-3-5 0-9ZM9 0C5 3 2 3 0 0C2-3 5-3 9 0ZM0 9C-3 5-3 2 0 0C3 2 3 5 0 9ZM-9 0C-5-3-2-3 0 0C-2 3-5 3-9 0Z" fill="${Z}"/><circle r="1.800" fill="#fff" opacity=".85"/></g>`;
    const top = o.gala === 'v' ? 154 : o.gala === 'gol' ? 126 : 92;
    s += [0,1,2,3].map(i => fl(200, top + (openNeck ? 14 : 24) + i*27, 1.05 - i*.12)).join('') + mir([0,1,2].map(i => fl(222 + (openNeck ? 12 : 0) - i*3, (openNeck ? top - 6 : top + 12) + i*27, .8 - i*.1)).join(''));
    const yb = o.daman === 'gol' ? 488 : 494;
    s += [-3,-2,-1,0,1,2,3].map(i => fl(200 + i*25, yb + (o.daman === 'gol' ? -Math.abs(i)*3.5 : 2), .95)).join('') + st(hemIn(48), 1.2);
  }
  // patti aur button
  if (!openNeck){
    s += `<path d="M189 76L211 76L211 222L200 232L189 222Z" fill="${R.c}" stroke="${R.d}" stroke-width="1"/>${st('M192 80L192 219L200 227L208 219L208 80', 1.3)}`;
    s += [100,132,164,196].map(y => `<circle cx="200" cy="${y}" r="3.700" fill="${Z}"/><circle cx="200" cy="${y}" r="1.300" fill="${R.d}"/>`).join('');
  }
  if (o.gala === 'ban') s += `<path d="M163 62C160 50 162 42 166 38C178 52 222 52 234 38C238 42 240 50 237 62C224 84 206 86 200 90C194 86 176 84 163 62Z" fill="${R.c}" stroke="${R.d}" stroke-width="1.200"/>${st('M167 60C178 76 192 78 200 83C208 78 222 76 233 60', 1.3)}`;
  if (o.gala === 'collar') s += mir(`<path d="M200 82C214 76 228 64 234 44C240 48 246 58 248 70L228 106Z" fill="${R.c}" stroke="${R.d}" stroke-width="1.200"/>${st('M206 82L227 99L243 70', 1.3)}`);
  if (o.gala === 'gol') s += st('M150 66C154 131 246 131 250 66') + (dbl ? st('M144 68C148 139 252 139 256 68') : '');
  if (o.gala === 'v') s += st('M153 66L200 149L247 66') + (dbl ? st('M146 67L200 160L254 67') : '');
  if (o.jaib === 'haan') s += `<path d="M228 176L264 173L263 210L246 219L230 212Z" fill="${R.c}" stroke="${R.d}" stroke-width="1.200"/>${st('M232 182L260 179.500', 1.3)}${st('M233 208L246 214L260 207', 1.2)}`;
  // naap ki lakeer
  const M = { lambai:[70,58,70,526], chaati:[122,196,278,196], kamar:[122,280,278,280], daman:[100,508,300,508], bazu:[306,84,372,346], teera:[110,84,290,84], gala:[162,56,238,56], shalwar:[330,440,330,662], paincha:[222,660,288,660] }[o.mark];
  if (M) s += `<g stroke="#e0322b" stroke-width="3.500" fill="#e0322b" stroke-linecap="round"><path d="M${M[0]} ${M[1]}L${M[2]} ${M[3]}"/><circle cx="${M[0]}" cy="${M[1]}" r="5"/><circle cx="${M[2]}" cy="${M[3]}" r="5"/></g>`;
  return s + '</svg>';
}

/* ---- Mehrab (phool-patti wali kamaan). x,y = upar baen; w,h = chaurai, oonchai ---- */
function arch(x, y, w, h, lobes){
  const n = lobes || 4, rise = w * .62, cx = x + w/2, sy = y + rise, k = (rise*rise - w*w/4) / w, r = w/2 + k;
  const pts = [];
  const a1 = Math.acos(k / r);
  for (let i = 0; i <= n; i++){ const a = a1 * i / n * .86; pts.push([cx + k - r*Math.cos(a), sy - r*Math.sin(a)]); }
  let d = `M${x} ${y+h}L${x} ${sy.toFixed(1)}`;
  const f = v => v.toFixed(1);
  for (let i = 1; i < pts.length; i++){ const q = Math.hypot(pts[i][0]-pts[i-1][0], pts[i][1]-pts[i-1][1]) * .56; d += `A${f(q)} ${f(q)} 0 0 1 ${f(pts[i][0])} ${f(pts[i][1])}`; }
  const L = pts[n];
  d += `C${f(L[0]+w*.02)} ${f(L[1]-w*.075)} ${f(cx-w*.02)} ${f(y+w*.03)} ${f(cx)} ${f(y-w*.015)}C${f(cx+w*.02)} ${f(y+w*.03)} ${f(2*cx-L[0]-w*.02)} ${f(L[1]-w*.075)} ${f(2*cx-L[0])} ${f(L[1])}`;
  for (let i = n-1; i >= 0; i--){ const p = pts[i], o = pts[i+1], q = Math.hypot(p[0]-o[0], p[1]-o[1]) * .56; d += `A${f(q)} ${f(q)} 0 0 1 ${f(2*cx-p[0])} ${f(p[1])}`; }
  return d + `L${x+w} ${y+h}Z`;
}
function star(cx, cy, R, k){ let p = ''; for (let i = 0; i < 16; i++){ const r = i % 2 ? R*(k||.7654) : R, a = i*Math.PI/8 - Math.PI/2; p += (cx+r*Math.cos(a)).toFixed(2) + ',' + (cy+r*Math.sin(a)).toFixed(2) + ' '; } return p; }
/* Nishaan: aath-kona sitara aur sui dhaga */
const mark = () => `<svg class="mark" viewBox="0 0 64 64" aria-hidden="true"><polygon points="${star(32,32,31)}" fill="var(--zari)"/><polygon points="${star(32,32,27)}" fill="var(--brand)"/><path d="M43 17L23 43" stroke="#fff" stroke-width="3.200" stroke-linecap="round"/><path d="M43 17c9 9-17 9-11 19s15-1 17 6" fill="none" stroke="var(--zari-lt)" stroke-width="2.200" stroke-linecap="round" stroke-dasharray="4 3"/></svg>`;
/* Tasveer mehrab ke andar (apps ke liye) */
function frame(src, size, vb, alt){
  const id = 'f' + (++uid), d = arch(14, 14, 172, 246);
  return `<svg class="mehrab" viewBox="-4 -2 208 262" role="img" aria-label="${alt||''}"><defs><clipPath id="${id}"><path d="${d}"/></clipPath></defs><g clip-path="url(#${id})"><svg x="14" y="14" width="172" height="246" viewBox="${vb}" preserveAspectRatio="xMidYMin slice"><image href="${src}" width="${size[0]}" height="${size[1]}"/></svg></g><path d="${d}" fill="none" stroke="var(--zari)" stroke-width="3.500"/><path d="${arch(6,3,188,257)}" fill="none" stroke="var(--zari-lt)" stroke-width="1.200" opacity=".7"/></svg>`;
}
window.KSArt = { icon, item, kameez, RANG, arch, star, mark, frame };
})();
