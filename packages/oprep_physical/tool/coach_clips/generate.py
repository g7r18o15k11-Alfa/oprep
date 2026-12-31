#!/usr/bin/env python3
"""Records the clips of clips.json with Google Gemini TTS and writes packages/oprep_coach_voice/assets/coach/hi/<key>.wav + manifest.json.

  python3 plan.py                  # clips.json
  python3 generate.py              # records only what is missing (resumable)
  python3 generate.py --only sec_35,late --force     # some again
  python3 generate.py --out /tmp/other --voice Kore --style "a cheerful coach"    # another tone

Many clips go in one request, one per line; the answer is cut at the silences. A batch whose piece count differs from
its line count is tried again in two halves. Needs GEMINI_API_KEY (behind the project's proxy any dummy), ffmpeg, numpy.
Only the sentences of clips.json are sent: never a name.
"""
import argparse, base64, json, os, pathlib, random, subprocess, sys, time, urllib.error, urllib.request, wave
import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
RATE = 16000
ap = argparse.ArgumentParser()
ap.add_argument("--out", default=str(HERE.parent.parent.parent / "oprep_coach_voice/assets/coach/hi"))
ap.add_argument("--model", default="gemini-3.8-flash-tts")
ap.add_argument("--voice", default="Charon")
ap.add_argument("--style", default="an energetic but calm sports coach, clear Hindi")
ap.add_argument("--batch", type=int, default=24)
ap.add_argument("--gap", type=float, default=8, help="seconds between two requests")
ap.add_argument("--max-requests", type=int, default=60)
ap.add_argument("--only", default="")
ap.add_argument("--force", action="store_true")
ap.add_argument("--recut", action="store_true", help="no request: cut the saved answers (.raw) again")
a = ap.parse_args()
OUT = pathlib.Path(a.out)
OUT.mkdir(parents=True, exist_ok=True)
RAW = HERE / ".raw"
RAW.mkdir(exist_ok=True)
CLIPS = json.loads((HERE / "clips.json").read_text())
stats = {"requests": 0, "429": 0, "other_errors": 0, "mismatch": 0}


def prompt(keys):
    return (f"# DIRECTOR'S NOTES (never read these aloud)\nStyle: {a.style}. Same energy, speed and pitch on every line. "
            "Full silence of one and a half seconds after every line.\n\n# TRANSCRIPT\n" + "\n\n".join(CLIPS[k]["say"] for k in keys))


def record(keys):
    """16 kHz samples of one answer, or None."""
    body = {"contents": [{"parts": [{"text": prompt(keys)}]}],
            "generationConfig": {"responseModalities": ["AUDIO"],
                                 "speechConfig": {"voiceConfig": {"prebuiltVoiceConfig": {"voiceName": a.voice}}}}}
    for attempt in range(5):
        if stats["requests"] >= a.max_requests:
            sys.exit(f"--max-requests reached; run again to go on. {stats}")
        if stats["requests"]:
            time.sleep(a.gap)
        stats["requests"] += 1
        req = urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{a.model}:generateContent",
                                     json.dumps(body).encode(),
                                     {"x-goog-api-key": os.environ.get("GEMINI_API_KEY", "dummy"), "Content-Type": "application/json"})
        try:
            d = json.load(urllib.request.urlopen(req, timeout=400))
            parts = d["candidates"][0]["content"]["parts"]
            data = b"".join(base64.b64decode(p["inlineData"]["data"]) for p in parts if "inlineData" in p)
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")
            print("HTTP", e.code, msg[:600], flush=True)
            if e.code == 429:
                stats["429"] += 1
                if "PerDay" in msg:
                    sys.exit(f"daily quota; run again tomorrow. {stats}")
                time.sleep(45 * (attempt + 1))
            else:
                stats["other_errors"] += 1
                time.sleep(10)
            continue
        except Exception as e:  # no audio in the answer, connection lost
            print("failed:", repr(e)[:300], flush=True)
            stats["other_errors"] += 1
            continue
        raw = RAW / f"{int(time.time())}_{keys[0]}_{len(keys)}"
        raw.with_suffix(".json").write_text(json.dumps(keys))
        # a WAV file, or bare 24 kHz PCM
        head = [] if data[:4] == b"RIFF" else ["-f", "s16le", "-ar", "24000", "-ac", "1"]
        pcm = subprocess.run(["ffmpeg", "-v", "error", *head, "-i", "-", "-ar", str(RATE), "-ac", "1", "-f", "s16le", "-"],
                             input=data, stdout=subprocess.PIPE, check=True).stdout
        raw.with_suffix(".pcm").write_bytes(pcm)
        return np.frombuffer(pcm, "<i2").astype(np.float32) / 32768
    return None


HOP = RATE // 100  # 10 ms


def loud(x):
    n = len(x) // HOP
    return np.sqrt((x[: n * HOP].reshape(n, HOP) ** 2).mean(1) + 1e-12)


def pieces(x, min_gap):
    """(from, to) in hops of the stretches of speech with at least min_gap seconds of silence between them."""
    e = loud(x)
    on = np.flatnonzero(e > np.percentile(e, 98) * .025)  # -32 dB under the loud parts
    out = []
    for i in on:
        if out and i - out[-1][1] <= min_gap * 100:
            out[-1][1] = i
        else:
            out.append([i, i])
    return [(s, t) for s, t in out if t - s >= 12]  # a click is no word


def split(x, n):
    for g in (1.0, .9, .8, .7, .6, .5):
        p = pieces(x, g)
        # now and then the model reads the notes aloud first; no line is that long
        if len(p) == n + 1 and p[0][1] - p[0][0] > 600:
            p = p[1:]
        if len(p) == n:
            return p
    return None


def save(key, x, s, t):
    e = loud(x)
    lo = max(0, s * HOP - int(.03 * RATE))
    y = x[lo: min(len(x), (t + 1) * HOP + int(.04 * RATE))].copy()
    act = loud(y)
    act = act[act > act.max() * .1]
    # the same loudness of the voiced part for every clip, peaks under -1 dB
    y *= min(10 ** (-16 / 20) / np.sqrt((act ** 2).mean()), 10 ** (-1 / 20) / np.abs(y).max())
    f = int(.008 * RATE)
    y[:f] *= np.linspace(0, 1, f)
    y[-f:] *= np.linspace(1, 0, f)
    with wave.open(str(OUT / f"{key}.wav"), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes((y * 32767).round().astype("<i2").tobytes())


def do(keys, depth=0):
    x = record(keys)
    p = None if x is None else split(x, len(keys))
    if p is None:
        stats["mismatch"] += 1
        print("mismatch", len(keys), None if x is None else [len(pieces(x, g)) for g in (1, .8, .6)], flush=True)
        if depth < 4:
            h = (len(keys) + 1) // 2
            for part in ([keys[:h], keys[h:]] if len(keys) > 1 else [keys]):
                do(part, depth + 1)
        return
    for k, (s, t) in zip(keys, p):
        save(k, x, s, t)
    write_manifest()
    print("ok", len(keys), keys[0], "…", stats, flush=True)


def recut():
    for f in sorted(RAW.glob("*.json")):
        keys = json.loads(f.read_text())
        x = np.frombuffer(f.with_suffix(".pcm").read_bytes(), "<i2").astype(np.float32) / 32768
        p = split(x, len(keys))
        print(f.stem, "ok" if p else "does not fit", flush=True)
        for k, (s, t) in zip(keys, p or []):
            if k in CLIPS:
                save(k, x, s, t)


def write_manifest():
    m = {}
    for k, c in CLIPS.items():
        f = OUT / f"{k}.wav"
        if f.exists():
            with wave.open(str(f)) as w:
                n = w.getnframes()
                e = loud(np.frombuffer(w.readframes(n), "<i2").astype(np.float32) / 32768)
            on = np.flatnonzero(e > e.max() * .025)  # the silence of its own before and after the voice: the joiner counts it in
            m[k] = {"text": c["text"], "ms": round(n * 1000 / RATE), "pre": int(on[0]) * 10, "post": int(len(e) - 1 - on[-1]) * 10}
    head = {"lang": "hi", "missing": sum(k not in m and not c.get("extra") for k, c in CLIPS.items()), "model": a.model, "voice": a.voice, "style": a.style, "rate": RATE}
    (OUT / "manifest.json").write_text(json.dumps(head, ensure_ascii=False)[:-1] + ',\n"clips": {\n'
                                       + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in m.items()) + "\n}}\n")
    return m


for f in OUT.glob("*.wav"):
    if f.stem not in CLIPS:
        f.unlink()
if a.recut:
    recut()
only = [k for k in a.only.split(",") if k]
todo = [] if a.recut else [k for k in (only or CLIPS) if a.force and only or not (OUT / f"{k}.wav").exists()]
# numbers in mixed order, so that they are not counted up like a list; phrases with phrases
random.Random(7).shuffle(todo)
todo.sort(key=lambda k: k.rsplit("_", 1)[-1].isdigit())
for i in range(0, len(todo), a.batch):
    do(todo[i:i + a.batch])
m = write_manifest()
print(f"{len(m)} of {len(CLIPS)} clips, {sum(c['ms'] for c in m.values()) / 1000:.0f} s, "
      f"{sum(f.stat().st_size for f in OUT.glob('*.wav')) / 1e6:.2f} MB, {stats}, missing: {[k for k in CLIPS if k not in m]}")
