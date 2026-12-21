// Generates the icon, header, featured banner and preview screenshots for
// every tool in tools/tools.json.  Run locally (not in CI):
//   SRC=/path/to/extracted/images node tools/render-images.js
// SRC holds images pulled out of the debs (centra/, mirage/, rassam.png).
// Your own real screenshots go in assets/<slug>/screenshots/ and are kept:
// this script only (re)writes the files whose names start with "zz-".
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const SRC = process.env.SRC;
const data = JSON.parse(fs.readFileSync(path.join(ROOT, 'tools/tools.json'), 'utf8'));
const TMP = fs.mkdtempSync(path.join(require('os').tmpdir(), 'render-'));
const fileUrl = (p) => 'file://' + p.split('/').map(encodeURIComponent).join('/');

const FONTS = `<link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;600;700;800&family=Space+Grotesk:wght@500;700&display=swap" rel="stylesheet">`;
const BASE_CSS = `*{box-sizing:border-box;margin:0;padding:0}html,body{width:100%;height:100%}
body{background:#08090d;color:#f7f7fb;font-family:Cairo,sans-serif;overflow:hidden;position:relative}
.orb{position:absolute;border-radius:50%;filter:blur(70px);pointer-events:none}
.grid{position:absolute;inset:0;background-image:linear-gradient(rgba(255,255,255,.05) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.05) 1px,transparent 1px);background-size:44px 44px;mask-image:radial-gradient(circle at 50% 40%,#000 0,transparent 75%)}
.en{font-family:'Space Grotesk',Cairo,sans-serif}`;

const GLYPHS = {
  play: '<path d="M38 28 L76 50 L38 72 Z" fill="#fff"/>',
  download: '<path d="M50 22 V62 M32 46 L50 64 L68 46" stroke="#fff" stroke-width="9" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="M28 76 H72" stroke="#fff" stroke-width="9" stroke-linecap="round"/>',
  note: '<path d="M56 20 C58 32 68 38 78 38 V50 C68 50 61 46 56 42 V64 A14 14 0 1 1 44 50 V62 A6 6 0 1 0 50 66 V20 Z" fill="#fff"/>',
  ain: '<text x="50" y="70" text-anchor="middle" font-family="Cairo" font-weight="800" font-size="62" fill="#fff">ع</text>',
  shield: '<path d="M50 18 L76 28 V50 C76 66 64 78 50 84 C36 78 24 66 24 50 V28 Z" fill="#fff"/><path d="M38 50 L47 59 L63 41" stroke="currentColor" stroke-width="8" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
  calendar: '<rect x="20" y="26" width="60" height="54" rx="9" fill="#fff"/><rect x="20" y="26" width="60" height="16" rx="8" fill="currentColor" opacity=".35"/><path d="M36 18 V32 M64 18 V32" stroke="#fff" stroke-width="7" stroke-linecap="round"/><text x="50" y="72" text-anchor="middle" font-family="Space Grotesk" font-weight="700" font-size="28" fill="currentColor">21</text>',
  keypad: [0, 1, 2].map(r => [0, 1, 2].map(c => `<circle cx="${30 + c * 20}" cy="${26 + r * 20}" r="7" fill="${r === 1 && c === 1 ? '#ffd166' : '#fff'}"/>`).join('')).join('') + '<circle cx="50" cy="86" r="7" fill="#fff"/>',
};

function shade(hex, amt) {
  const n = parseInt(hex.slice(1), 16);
  const f = (v) => Math.max(0, Math.min(255, Math.round(v + amt)));
  return '#' + [f(n >> 16), f((n >> 8) & 255), f(n & 255)].map(v => v.toString(16).padStart(2, '0')).join('');
}

function iconHtml(slug, t, size) {
  if (t.icon_from === 'centra') return `<img src="${fileUrl(path.join(SRC, 'centra/icon_large.png'))}" style="width:${size}px;height:${size}px;border-radius:${size * .225}px;display:block">`;
  if (t.icon_from === 'rassam') return `<img src="${fileUrl(path.join(SRC, 'rassam.png'))}" style="width:${size}px;height:${size}px;border-radius:${size * .225}px;display:block">`;
  return `<div style="width:${size}px;height:${size}px;border-radius:${size * .225}px;background:linear-gradient(145deg,${shade(t.tint, 40)},${shade(t.tint, -60)});display:grid;place-items:center;box-shadow:inset 0 2px 0 rgba(255,255,255,.25);color:${shade(t.tint, -60)}"><svg viewBox="0 0 100 100" width="${size * .72}" height="${size * .72}">${GLYPHS[t.glyph]}</svg></div>`;
}

function page(body, extraCss = '') {
  return `<!doctype html><html><head><meta charset="utf-8">${FONTS}<style>${BASE_CSS}${extraCss}</style></head><body>${body}</body></html>`;
}

function orbs(tint) {
  return `<div class="orb" style="width:60%;height:90%;top:-35%;right:-15%;background:${tint};opacity:.45"></div>
<div class="orb" style="width:45%;height:70%;bottom:-35%;left:-12%;background:#76f7e1;opacity:.18"></div><div class="grid"></div>`;
}

function header(slug, t, w, h) {
  const s = h / 750;
  return page(`${orbs(t.tint)}
<div style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;gap:${60 * s}px;padding:0 ${90 * s}px">
  <div style="filter:drop-shadow(0 ${20 * s}px ${50 * s}px ${t.tint}88)">${iconHtml(slug, t, 230 * s)}</div>
  <div style="max-width:${900 * s}px">
    <div class="en" style="font-size:${120 * s}px;font-weight:700;letter-spacing:-.04em;line-height:1">${t.name.split(' ')[0]}</div>
    <div dir="rtl" style="font-size:${50 * s}px;font-weight:800;margin-top:${18 * s}px;line-height:1.35;text-align:left">${t.tagline.ar}</div>
    <div class="en" style="font-size:${34 * s}px;color:#b8bacb;margin-top:${6 * s}px">${t.tagline.en}</div>
    <div class="en" style="display:inline-block;margin-top:${26 * s}px;padding:${8 * s}px ${20 * s}px;border:1px solid rgba(255,255,255,.18);border-radius:99px;font-size:${24 * s}px;color:#76f7e1;background:rgba(255,255,255,.05)">xif66x.xyz</div>
  </div>
</div>`);
}

function featureShot(slug, t, lang) {
  const rtl = lang === 'ar';
  const items = t.features[lang].map(f => `<li><span class="ck">✓</span><span>${f}</span></li>`).join('');
  return page(`${orbs(t.tint)}
<div dir="${rtl ? 'rtl' : 'ltr'}" style="position:absolute;inset:0;padding:54px 28px 30px;display:flex;flex-direction:column">
  <div style="display:flex;align-items:center;gap:16px">${iconHtml(slug, t, 72)}
    <div><div class="en" style="font-size:30px;font-weight:700;line-height:1.1">${t.name}</div>
    <div style="color:#b8bacb;font-size:15px;margin-top:4px">${t.target[lang]}</div></div></div>
  <div style="font-size:${rtl ? 23 : 21}px;font-weight:800;line-height:1.45;margin:22px 0 16px">${t.tagline[lang]}</div>
  <ul>${items}</ul>
  <div class="en" style="margin-top:auto;text-align:center;color:#76f7e1;font-size:14px;letter-spacing:.08em">${rtl ? 'المميزات' : 'FEATURES'} · xif66x.xyz</div>
</div>`, `ul{list-style:none;display:flex;flex-direction:column;gap:${t.features[lang].length > 6 ? 8 : 10}px}
li{display:flex;gap:12px;align-items:flex-start;background:rgba(17,19,28,.72);border:1px solid rgba(255,255,255,.1);border-radius:16px;padding:${t.features[lang].length > 6 ? '9px 12px' : '12px 14px'};font-size:${t.features[lang].length > 6 ? 13.5 : 16}px;line-height:1.5;font-weight:600}
.ck{flex:none;width:24px;height:24px;border-radius:50%;display:grid;place-items:center;background:${t.tint};color:#fff;font-size:13px;font-weight:800;margin-top:1px}`);
}

function mirageShot() {
  const themes = ['Ember', 'Graphite', 'Midnight Gold', 'Ocean Glass'];
  const pad = (th, size) => {
    const k = (d) => `<img src="${fileUrl(path.join(SRC, 'mirage', th, d + '.png'))}" style="width:${size}px;height:${size}px;border-radius:50%;display:block">`;
    return `<div style="display:grid;grid-template-columns:repeat(3,${size}px);gap:${size * .3}px ${size * .32}px;justify-content:center">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map(k).join('')}<div></div>${k(0)}<div></div></div>`;
  };
  return page(`<div class="orb" style="width:90%;height:50%;top:-10%;left:5%;background:#14b8a6;opacity:.25"></div>
<div style="position:absolute;inset:0;padding:60px 0 24px;display:flex;flex-direction:column;align-items:center">
  <div style="font-size:18px;font-weight:600;color:#e5e7eb">أدخل رمز الدخول</div>
  <div class="en" style="font-size:13px;color:#9c9eaf;margin-bottom:16px">Enter Passcode</div>
  <div style="display:flex;gap:16px;margin-bottom:24px">${'<span style="width:13px;height:13px;border-radius:50%;border:1.5px solid #fff"></span>'.repeat(6)}</div>
  ${pad('Ember', 66)}
  <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin-top:auto;width:100%;padding:0 22px">
    ${themes.slice(1).map(th => `<div style="background:rgba(17,19,28,.8);border:1px solid rgba(255,255,255,.1);border-radius:14px;padding:10px 6px 8px;text-align:center">${pad(th, 22)}<div class="en" style="font-size:11px;margin-top:6px;color:#cfd1dd">${th}</div></div>`).join('')}
  </div>
  <div class="en" style="font-size:12px;color:#76f7e1;margin-top:12px">Ember · Graphite · Midnight Gold · Ocean Glass</div>
</div>`);
}

function subdateShot() {
  const bar = (time, date, rtl) => `<div dir="${rtl ? 'rtl' : 'ltr'}" style="position:relative;height:84px;background:rgba(17,19,28,.85);border:1px solid rgba(255,255,255,.1);border-radius:26px;overflow:hidden">
    <div style="position:absolute;top:10px;left:50%;transform:translateX(-50%);width:150px;height:34px;border-radius:20px;background:#000"></div>
    <div style="position:absolute;top:12px;${rtl ? 'right' : 'left'}:34px;text-align:center"><div class="en" style="font-size:21px;font-weight:700">${time}</div><div style="font-size:12.5px;font-weight:700;margin-top:-2px;color:#dfe3f0">${date}</div></div>
    <div style="position:absolute;top:20px;${rtl ? 'left' : 'right'}:30px;display:flex;gap:7px;align-items:center"><span style="width:18px;height:11px;border-radius:3px;background:#fff"></span><span style="width:26px;height:12px;border-radius:4px;border:1.5px solid #fff"></span></div>
  </div>`;
  return page(`<div class="orb" style="width:80%;height:40%;top:-15%;right:-10%;background:#3b82f6;opacity:.35"></div>
<div style="position:absolute;inset:0;padding:54px 20px 20px;display:flex;flex-direction:column;gap:16px">
  <div style="text-align:center;font-size:22px;font-weight:800">التاريخ تحت الساعة</div>
  ${bar('11:17', '٢١ ديسمبر', false)}
  ${bar('١١:١٧', '٣٠ جمادى الآخرة', true)}
  ${bar('11:17', 'Mon 21/12', false)}
  <div style="color:#9c9eaf;font-size:13px;text-align:center;margin-top:auto">ميلادي أو هجري · يسار أو يمين حسب لغة الجهاز<br><span class="en">Gregorian or Hijri · follows your device language</span></div>
</div>`);
}

function centraShot() {
  const rows = [['gesture', 'مكان الفتح', 'Gesture'], ['modules', 'الأزرار والأيقونات', 'Modules & Icons'], ['background', 'الخلفية', 'Background'], ['notifications', 'الإشعارات', 'Notifications'], ['themes', 'الثيمات', 'Themes'], ['developer', 'المطور', 'Developer']];
  return page(`<div class="orb" style="width:80%;height:40%;top:-15%;right:-10%;background:#8b5cf6;opacity:.35"></div>
<div style="position:absolute;inset:0;padding:54px 18px 20px">
  <div style="text-align:center;margin-bottom:22px"><img src="${fileUrl(path.join(SRC, 'centra/icon_large.png'))}" style="width:84px;border-radius:19px"><div class="en" style="font-size:28px;font-weight:700;margin-top:8px">Centra</div><div style="color:#9c9eaf;font-size:14px">مركز التحكم بالشكل اللي تبغاه</div></div>
  <div style="background:rgba(28,30,40,.9);border-radius:14px;padding:4px 0;margin-bottom:16px;display:flex;justify-content:space-between;align-items:center;padding:12px 16px"><span class="en" style="font-size:16px">Enable Centra</span><span style="width:50px;height:30px;border-radius:99px;background:#34c759;position:relative"><span style="position:absolute;right:2px;top:2px;width:26px;height:26px;border-radius:50%;background:#fff"></span></span></div>
  <div style="background:rgba(28,30,40,.9);border-radius:14px;overflow:hidden">
  ${rows.map(([ic, ar, en], i) => `<div style="display:flex;align-items:center;gap:12px;padding:11px 16px;${i ? 'border-top:1px solid rgba(255,255,255,.07)' : ''}"><img src="${fileUrl(path.join(SRC, 'centra', ic + '@3x.png'))}" style="width:30px;height:30px;border-radius:7px"><span class="en" style="font-size:15.5px;flex:1">${en}</span><span style="color:#9c9eaf;font-size:14px">${ar}</span><span style="color:#5b5d6b">›</span></div>`).join('')}
  </div>
  <div style="color:#9c9eaf;font-size:12.5px;text-align:center;margin-top:14px">التغييرات تتطبق فورًا بدون ريسبرنق<br><span class="en">Changes apply instantly, no respring needed</span></div>
</div>`);
}

(async () => {
  if (!SRC) throw new Error('Set SRC to the folder of images extracted from the debs');
  const browser = await chromium.launch();
  const shot = async (html, out, w, h, scale, transparent = false) => {
    const f = path.join(TMP, path.basename(out) + Math.random() + '.html');
    fs.writeFileSync(f, html);
    const p = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
    await p.goto(fileUrl(f), { waitUntil: 'networkidle' });
    await p.evaluate(() => document.fonts.ready);
    fs.mkdirSync(path.dirname(out), { recursive: true });
    await p.screenshot(transparent ? { path: out, omitBackground: true } : { path: out, type: 'jpeg', quality: 86 });
    await p.close();
    console.log('wrote', path.relative(ROOT, out));
  };
  const only = process.env.ONLY ? process.env.ONLY.split(',') : null;
  for (const [slug, t] of Object.entries(data.tools)) {
    if (only && !only.includes(slug)) continue;
    const dir = path.join(ROOT, 'assets', slug);
    await shot(page(`<div style="padding:0">${iconHtml(slug, t, 256)}</div>`, 'body{background:transparent}'), path.join(dir, 'icon.png'), 256, 256, 2, true);
    await shot(header(slug, t, 1500, 750), path.join(dir, 'header.jpg'), 1500, 750, 1);
    await shot(header(slug, t, 790, 444), path.join(dir, 'banner.jpg'), 790, 444, 1);
    const ss = path.join(dir, 'screenshots');
    if (slug === 'mirage') await shot(mirageShot(), path.join(ss, 'zz-1-keypad.jpg'), 390, 693, 2);
    if (slug === 'subdate') await shot(subdateShot(), path.join(ss, 'zz-1-statusbar.jpg'), 390, 693, 2);
    if (slug === 'centra') await shot(centraShot(), path.join(ss, 'zz-1-settings.jpg'), 390, 693, 2);
    await shot(featureShot(slug, t, 'ar'), path.join(ss, 'zz-2-features-ar.jpg'), 390, 693, 2);
    await shot(featureShot(slug, t, 'en'), path.join(ss, 'zz-3-features-en.jpg'), 390, 693, 2);
  }
  await browser.close();
})();
