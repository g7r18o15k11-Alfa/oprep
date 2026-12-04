#!/usr/bin/env python3
"""OPrep voice guide: AI Awaaz MP3 (192 kbps originals) -> app/assets/voice/<lang>/<id>.mp3

  python3 -I tools/voice/process.py --urls URLS.json --raw /home/claude/out/voice/raw
      URLS.json = {"hi/today": "<generate_speech link>", ...}  (links work 24 h; keep the file out of git)
  python3 -I tools/voice/process.py --raw /home/claude/out/voice/raw      # only re-process existing originals

Steps per clip: trim leading/trailing silence to ~0.15 s, EBU R128 loudness I = -16 LUFS (measured gain + true-peak
limiter at -2 dBFS, re-measured until within 0.2 LU), TP <= -1.5 dBTP, mono 44.1 kHz MP3 64 kbps CBR. The 192 kbps originals stay in --raw
(never commit them).
"""
import argparse, json, os, re, subprocess, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, 'app', 'assets', 'voice')
TRIM = ('silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.15:detection=peak,'
        'areverse,silenceremove=start_periods=1:start_threshold=-50dB:start_silence=0.15:detection=peak,areverse')


def ff(args):
    return subprocess.run(['ffmpeg', '-nostdin', '-hide_banner', '-y', *args], capture_output=True, text=True, check=True)


def loudness(src, af):
    """EBU R128: (integrated LUFS, true peak dBTP) of src after filter chain af"""
    r = ff(['-i', src, '-af', af + ',ebur128=peak=true', '-f', 'null', '-'])
    i = float(re.findall(r'I:\s+(-?[\d.]+) LUFS', r.stderr)[-1])
    tp = float(re.findall(r'Peak:\s+(-?[\d.]+) dBFS', r.stderr)[-1])
    return i, tp


def process(src, dst):
    # बोली में peak ऊँचे (peak−loudness ≈ 18 dB), इसलिए सीधा linear loudnorm −16 तक नहीं पहुँचता: gain + true-peak limiter;
    # बनी हुई MP3 (64 kbps का lowpass loudness थोड़ा घटाता है) को मापकर gain ठीक → I = −16 ± 0.2 LUFS, TP ≤ −1.5 dBTP
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    i0, _ = loudness(src, TRIM)
    gain, prev, ceil = -16.0 - i0, None, 0.79
    for _ in range(12):
        af = f'{TRIM},volume={gain:.2f}dB,alimiter=limit={ceil:.3f}:attack=2:release=60:level=false:asc=1'
        ff(['-i', src, '-af', af, '-ac', '1', '-ar', '44100', '-c:a', 'libmp3lame', '-b:a', '64k', '-map_metadata', '-1', '-id3v2_version', '0', dst])
        i, tp = loudness(dst, 'anull')
        if tp > -1.5:  # MP3 ने peak बढ़ा दिया — limiter की छत नीचे, gain वही
            ceil *= 10 ** ((-1.5 - tp - 0.2) / 20)
            prev = None
            continue
        if abs(i + 16) <= 0.2:
            break
        # secant: limiter के कारण gain का असर घटता है (~0.5–0.6 LU प्रति dB)
        slope = 0.6 if prev is None or prev[0] == gain else max(0.2, min(1.0, (i - prev[1]) / (gain - prev[0])))
        prev = (gain, i)
        gain += (-16.0 - i) / slope
    return i, tp


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--urls')
    ap.add_argument('--raw', required=True)
    ap.add_argument('--only', nargs='*', help='keys like hi/today')
    a = ap.parse_args()
    keys = []
    if a.urls:
        urls = json.load(open(a.urls, encoding='utf8'))
        for k, u in urls.items():
            if a.only and k not in a.only:
                continue
            p = os.path.join(a.raw, k + '.mp3')
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with urllib.request.urlopen(u, timeout=60) as resp, open(p, 'wb') as f:
                f.write(resp.read())
            keys.append(k)
    else:
        for lang in ('hi', 'en'):
            d = os.path.join(a.raw, lang)
            for fn in sorted(os.listdir(d)) if os.path.isdir(d) else []:
                if fn.endswith('.mp3') and (not a.only or f'{lang}/{fn[:-4]}' in a.only):
                    keys.append(f'{lang}/{fn[:-4]}')
    for k in keys:
        i, tp = process(os.path.join(a.raw, k + '.mp3'), os.path.join(OUT, k + '.mp3'))
        print(f'ok {k}  {i:.1f} LUFS  {tp:.1f} dBTP')
    total = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fs in os.walk(OUT) for f in fs)
    print(f'assets/voice total: {total / 1024:.0f} KB')


if __name__ == '__main__':
    sys.exit(main())
