#!/bin/bash
# खोल (GitHub की draft release dl-shell-<run>) + पन्ना + निजी सेटिंग → साइन की हुई APK
# उपयोग: make_apk.sh <shell-unsigned.apk> <config.js> <signing-dir> <out.apk>
set -e; D="$(cd "$(dirname "$0")" && pwd)"; bash "$D/web/build.sh"
python3 "$D/inject_sign.py" "$1" "$D/web/dist" "$2" "$3" "$4"
