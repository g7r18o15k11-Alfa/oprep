#!/bin/bash
# पन्ना बनाना: web/ → web/dist (सेटिंग वाली config.js यहाँ नहीं, inject के समय जुड़ती है)
set -e; cd "$(dirname "$0")"; M=${NODE_MODULES:-/root/v/node_modules}
rm -rf dist; mkdir -p dist/fonts; cp index.html app.css fonts.css sync.js xlsx_in.js dist/; cp fonts/* dist/fonts/
NODE_PATH=$M $M/.bin/esbuild src/ui.js --bundle --minify --charset=utf8 --target=chrome90 --outfile=dist/app.js --log-level=warning
echo 'window.ALFA_CFG = window.ALFA_CFG || {};' > dist/config.js
