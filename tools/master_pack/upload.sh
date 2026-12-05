#!/usr/bin/env bash
# मास्टर-पैक को Firebase Hosting पर डालने की तैयारी/अपलोड। **निदेशक की साफ़ "हाँ" के बिना --deploy न चलाएँ।**
#
# ढाँचा (ऐप यही पढ़ता है — lib/master/master_repo.dart, kMasterBaseUrl = https://oprep-packs.web.app/master):
#   https://oprep-packs.web.app/master/catalog.json          ← हमेशा नवीनतम (छोटा cache)
#   https://oprep-packs.web.app/master/<v>/<path>.json.gz    ← संस्करण-वार फ़ाइलें (लंबा cache, कभी नहीं बदलतीं)
# अलग Hosting site "oprep-packs" (प्रोजेक्ट oprep-c9bea) — oprep.in/दूसरी साइट को नहीं छूता। Firestore rules/Functions नहीं बदलते।
#
# उपयोग:
#   bash tools/master_pack/upload.sh            # सिर्फ़ /home/claude/out/master_hosting/ तैयार (कुछ अपलोड नहीं)
#   bash tools/master_pack/upload.sh --deploy   # (स्वीकृति के बाद) पहली बार site बनाकर deploy
# पुराने संस्करण भी रखने हों (पुराने ऐप चलते रहें): KEEP_OLD=/path/to/old/hosting/master bash … (उसके <v>/ फ़ोल्डर साथ जाते हैं)।
# ऐप पुराना संस्करण न मिलने पर ख़ुद नया catalog लेकर दोबारा माँगता है, इसलिए पुराने हटाना भी सुरक्षित है।
set -euo pipefail
ROOT=/home/claude/oprep
SRC=$ROOT/out_packs
OUT=${OUT:-/home/claude/out/master_hosting}
PROJECT=oprep-c9bea
SITE=oprep-packs

python3 -I "$ROOT/tools/master_pack/validate.py"   # कोई ग़लती = रुकें
V=$(python3 -c "import json;print(json.load(open('$SRC/catalog.json'))['v'])")

rm -rf "$OUT" && mkdir -p "$OUT/public/master/$V"
( cd "$SRC" && find . -name '*.json.gz' -print0 | xargs -0 -I{} cp --parents {} "$OUT/public/master/$V/" )
cp "$SRC/catalog.json" "$OUT/public/master/catalog.json"
if [ -n "${KEEP_OLD:-}" ]; then
  for d in "$KEEP_OLD"/*/; do [ "$(basename "$d")" != "$V" ] && cp -r "$d" "$OUT/public/master/"; done
fi
cat > "$OUT/firebase.json" <<JSON
{
  "hosting": {
    "site": "$SITE",
    "public": "public",
    "headers": [
      {"source": "/master/catalog.json", "headers": [{"key": "Cache-Control", "value": "public, max-age=300"}]},
      {"source": "/master/*/**", "headers": [
        {"key": "Cache-Control", "value": "public, max-age=31536000, immutable"},
        {"key": "Content-Type", "value": "application/octet-stream"}
      ]}
    ]
  }
}
JSON
echo "{\"projects\": {\"default\": \"$PROJECT\"}}" > "$OUT/.firebaserc"
N=$(find "$OUT/public" -type f | wc -l); S=$(du -sh "$OUT/public" | cut -f1)
echo "तैयार: $OUT  (संस्करण $V, $N फ़ाइलें, $S)"

if [ "${1:-}" = "--deploy" ]; then
  echo "Deploy: site $SITE, project $PROJECT"
  cd "$OUT"
  firebase hosting:sites:get "$SITE" --project "$PROJECT" >/dev/null 2>&1 || firebase hosting:sites:create "$SITE" --project "$PROJECT"
  firebase deploy --only hosting --project "$PROJECT"
  echo "जाँच: curl -sI https://$SITE.web.app/master/catalog.json"
else
  echo "अपलोड नहीं किया। निदेशक की स्वीकृति के बाद: bash tools/master_pack/upload.sh --deploy"
fi
