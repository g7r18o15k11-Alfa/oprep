// HTML → PDF, समानांतर। node render.js todo.json <कितने एक साथ>
const { chromium } = require('playwright'), fs = require('fs');
const todo = JSON.parse(fs.readFileSync(process.argv[2])), N = +process.argv[3] || 4;
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
(async () => {
  let i = 0, done = 0, bad = 0;
  await Promise.all([...Array(N)].map(async () => {
    const b = await chromium.launch(); let p = await b.newPage({ viewport: { width: 401, height: 720 } });
    while (i < todo.length) {
      const t = todo[i++];
      try {
        await p.goto('file://' + t.html, { waitUntil: 'load' });
        await p.emulateMedia({ media: 'print' });
        const info = await p.evaluate(async () => {
          await document.fonts.ready;
          await Promise.all([...document.images].map(x => x.decode()));
          let cards = 0;
          for (const w of document.querySelectorAll('.tw')) if (w.querySelector('table').offsetWidth > w.offsetWidth + 1) { w.replaceWith(w.querySelector('template').content.cloneNode(true)); cards++; }
          // बड़ा डिब्बा/तालिका/कार्ड पन्ने पर टूट सके, नहीं तो पिछला पन्ना आधा ख़ाली रह जाता है
          for (const e of document.querySelectorAll('.box,table.short,.card,.end')) if (e.offsetHeight > 210) e.style.breakInside = 'auto';
          const wide = [...document.querySelectorAll('main *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1).length;
          return { cards, wide };
        });
        const st = 'font-family:Mukta;font-size:7.5pt;width:100%;margin:0 7mm;display:flex;justify-content:space-between;color:#0d3c9e';
        await p.pdf({ path: t.pdf, preferCSSPageSize: true, printBackground: true, displayHeaderFooter: true, tagged: false,
          headerTemplate: `<div style="${st};border-bottom:1px solid #c62828;padding-bottom:1mm"><b style="color:#c62828">ALFA ACADEMY</b><span>${esc(t.head)}</span></div>`,
          footerTemplate: `<div style="${st};font-size:7pt"><span>Insan School Campus, Kishanganj • 9955150786</span><span>${t.foot} <span class="pageNumber"></span>/<span class="totalPages"></span></span></div>` });
        fs.writeFileSync(t.pdf + '.json', JSON.stringify(info));
        if (++done % 50 == 0) console.log(done + '/' + todo.length);
      } catch (e) { bad++; console.log('गड़बड़', t.key, String(e).slice(0, 200)); await p.close().catch(() => {}); p = await b.newPage({ viewport: { width: 401, height: 720 } }); }
    }
    await b.close();
  }));
  console.log('बनीं', done, 'गड़बड़', bad); process.exit(bad ? 1 : 0);
})();
