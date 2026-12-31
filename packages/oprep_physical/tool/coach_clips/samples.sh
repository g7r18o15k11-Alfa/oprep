#!/bin/sh
# samples.sh <folder>: three lines and the steady 70-second-lap run as MP3, joined by the app's own code.
# A line with a clip that is not recorded yet is not written (it is named in the output).
set -e
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
L1='200 मीटर। पिछले 200 मीटर 42 सेकंड में। इसी रफ़्तार से पूरी दौड़ 5 मिनट 38 सेकंड, 30 अंक।'
L2='1000 मीटर। 200 मीटर 44 सेकंड। पूरी दौड़ 5 मिनट 54 सेकंड, 20 अंक। हर 200 में 5 सेकंड कम, तो 30 अंक।'
L3='दौड़ पूरी। समय 5 मिनट 38 सेकंड। 30 अंक। अचानक न रुकें, धीरे-धीरे चलते रहें।'
COACH_SAMPLES=$tmp COACH_LINES="$L1|$L2|$L3" "${FLUTTER:-flutter}" test test/coach_clips_test.dart --plain-name samples
for f in "$tmp"/*.wav; do
  ffmpeg -v error -y -i "$f" -c:a libmp3lame -b:a 96k "${1%/}/$(basename "$f" .wav).mp3"
done
rm -r "$tmp"
