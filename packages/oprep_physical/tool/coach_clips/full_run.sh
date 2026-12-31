#!/bin/sh
# full_run.sh <file.mp3>: a condensed run on a track (test/full_run_sample_test.dart), joined by the app's own code from the
# recorded clips; beside it the list of its lines as <file.md>. FULL_RUN_KEEP=0,2,4 keeps only these lines.
set -e
out=$(cd "$(dirname "$1")" && pwd)/$(basename "$1" .mp3)
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
FULL_RUN=$tmp "${FLUTTER:-flutter}" test test/full_run_sample_test.dart
ffmpeg -v error -y -i "$tmp/full_run.wav" -c:a libmp3lame -b:a 96k "$out.mp3"
{
  printf '# %s\n\nनक़ली सिपाही दौड़ (1 मील, 400 मीटर का ट्रैक, लक्ष्य 5:00 से कम), बीच का समय काटकर। हर पंक्ति असली कोच की है और ऐप के ही कोड से रिकॉर्ड की हुई क्लिप जोड़कर बनी है।\n\n' "$(basename "$out").mp3"
  printf '| MP3 में (सेकंड) | दौड़ का समय | मीटर | पंक्ति |\n|---|---|---|---|\n'
  awk -F'\t' '{printf "| %s | %s | %s | %s |\n", $1, $2, $3, $4}' "$tmp/full_run.tsv"
} > "$out.md"
rm -r "$tmp"
