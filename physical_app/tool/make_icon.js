// लॉन्चर का चिह्न (घड़ी के छल्ले में दौड़ता खिलाड़ी) → android/app/src/main/res/mipmap-*/*.png
// चलाना: node tool/make_icon.js [झलक का PNG]   (Playwright चाहिए)
const { chromium } = require('playwright');
const path = require('path');
const res = path.join(__dirname, '../android/app/src/main/res');

const navy = '<radialGradient id="n" cx=".5" cy=".42" r=".75"><stop offset="0" stop-color="#1B2A5C"/><stop offset="1" stop-color="#080D1E"/></radialGradient>';

// 108×108 का खाका (adaptive icon); ज़रूरी हिस्सा बीच के 66 के गोले में
const mark = (ring, man) => `
  <g fill="none" stroke-linecap="butt">
    <path d="M36.2 41.2 A23.5 23.5 0 1 1 31.6 64.6" stroke="${ring}" stroke-width="4.6"/>
    <path d="M54 27.6 V32" stroke="${ring}" stroke-width="5"/>
    <path d="M48.6 26.4 H59.4" stroke="${ring}" stroke-width="4.2"/>
    <path d="M72.4 33.9 L76 37.5" stroke="${ring}" stroke-width="4.6"/>
    <path d="M24.5 48.6 H34.5 M22 55 H31 M25.5 61.4 H31.5" stroke="${ring}" stroke-width="2.7"/>
  </g>
  <g fill="none" stroke="${man}" stroke-linecap="round" stroke-linejoin="round">
    <circle cx="60.6" cy="44.6" r="3.9" fill="${man}" stroke="none"/>
    <path d="M56.4 51.6 L51.8 60" stroke-width="6.4"/>
    <path d="M56.6 51.4 L61.6 56.4 L66.6 53.6" stroke-width="3.2"/>
    <path d="M55 50.6 L47.4 50.8 L44.2 56" stroke-width="3.2"/>
    <path d="M52.2 60.6 L59.6 63.6 L58 71.4" stroke-width="4"/>
    <path d="M51.4 60.8 L48 67.4 L40.4 67.6" stroke-width="4"/>
  </g>`;
const svg = (px, body, bg = '') => `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="0 0 108 108"><defs>${navy}</defs>${bg}${body}</svg>`;
const full = mark('#F5B301', '#FFFFFF');
// पुराने फ़ोन (API < 26): 108 में से बीच का 72, गोल कोने / गोला
const legacy = (px, round) => `<svg xmlns="http://www.w3.org/2000/svg" width="${px}" height="${px}" viewBox="16 16 76 76"><defs>${navy}</defs>${round ? '<circle cx="54" cy="54" r="36" fill="url(#n)"/>' : '<rect x="18" y="18" width="72" height="72" rx="15" fill="url(#n)"/>'}${full}</svg>`;

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  const shot = async (html, w, h, file) => {
    await p.setViewportSize({ width: w, height: h });
    await p.setContent(`<body style="margin:0;background:transparent">${html}</body>`);
    await p.screenshot({ path: file, omitBackground: true });
  };
  for (const [d, k] of Object.entries({ mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 })) {
    const dir = path.join(res, `mipmap-${d}`), a = 108 * k, l = 48 * k;
    await shot(svg(a, full), a, a, `${dir}/ic_launcher_foreground.png`);
    await shot(svg(a, '', '<rect width="108" height="108" fill="url(#n)"/>'), a, a, `${dir}/ic_launcher_background.png`);
    await shot(svg(a, mark('#FFFFFF', '#FFFFFF')), a, a, `${dir}/ic_launcher_monochrome.png`);
    await shot(legacy(l, false), l, l, `${dir}/ic_launcher.png`);
    await shot(legacy(l, true), l, l, `${dir}/ic_launcher_round.png`);
  }
  if (process.argv[2]) {
    const box = (bg) => `<div style="width:640px;height:640px;background:${bg};display:flex;align-items:center;justify-content:center">${legacy(512, false)}</div>`;
    const tiny = (bg) => `<div style="width:640px;height:150px;background:${bg};display:flex;align-items:center;justify-content:center;gap:34px">${legacy(96, true)}${legacy(96, false)}${legacy(48, true)}${legacy(48, false)}</div>`;
    await shot(`<div style="display:flex">${box('#07090F')}${box('#FFFFFF')}</div><div style="display:flex">${tiny('#07090F')}${tiny('#FFFFFF')}</div>`, 1280, 790, process.argv[2]);
  }
  await b.close();
})();
