#!/bin/bash
# पन्ना बनाना: web/ → web/dist (सेटिंग वाली config.js यहाँ नहीं, inject के समय जुड़ती है)
set -e; cd "$(dirname "$0")"; M=${NODE_MODULES:-/root/v/node_modules}
rm -rf dist; mkdir -p dist/fonts; cp index.html app.css fonts.css sync.js xlsx_in.js dist/; cp fonts/* dist/fonts/
NODE_PATH=$M $M/.bin/esbuild src/ui.js --bundle --minify --charset=utf8 --target=chrome90 --outfile=dist/app.js --log-level=warning
# लीड्स शीट का जोड़: अकादमी ऐप की leads.js का पहला हिस्सा हूबहू (leads_core.js), केवल लिखने वाले ऐप का नाम अलग
{ echo 'window.ALFALeads = (N, CFG, S, L, Y, FEE, T, D, J, uid, wash, nowT, p2, ALFASync, syncSoon) => {'; sed "s/APPN = 'ALFA अकादमी ऐप'/APPN = 'ALFA फ़ोन'/" leads_core.js; echo 'return LD; };'; } > dist/leads.js
grep -q "APPN = 'ALFA फ़ोन'" dist/leads.js
echo 'window.ALFA_CFG = window.ALFA_CFG || {};' > dist/config.js
