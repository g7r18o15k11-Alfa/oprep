#!/usr/bin/env python3
"""Checks the recorded clips without a request: loudness, silence and clicks at the edges, and (with a Whisper model of
sherpa-onnx on this computer) whether the clip says its text.

  python3 check.py [--only lap_1,go] [--whisper <folder of sherpa-onnx-whisper-turbo>]

Whisper hears single words badly (a clip of half a second): what it reports is to be listened to, not proven wrong.
"""
import argparse, difflib, json, pathlib, re, wave
import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
ap = argparse.ArgumentParser()
ap.add_argument("--dir", default=str(HERE.parent.parent.parent / "oprep_coach_voice/assets/coach/hi"))
ap.add_argument("--only", default="")
ap.add_argument("--whisper", default="")
a = ap.parse_args()
CLIPS = json.loads((HERE / "clips.json").read_text())
keys = [k for k in (a.only.split(",") if a.only else CLIPS) if (pathlib.Path(a.dir) / f"{k}.wav").exists()]


def read(k):
    with wave.open(f"{a.dir}/{k}.wav") as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(np.float32) / 32768, w.getframerate()


def db(x):
    return 20 * np.log10(max(x, 1e-6))


def measure(x, rate):
    hop = rate // 100
    e = np.sqrt((x[: len(x) // hop * hop].reshape(-1, hop) ** 2).mean(1) + 1e-12)
    loud = np.sqrt((e[e > e.max() * .1] ** 2).mean())
    on = np.flatnonzero(e > e.max() * .025)
    return db(loud), on[0] * 10, (len(e) - 1 - on[-1]) * 10, max(abs(x[0]), abs(x[-1])), db(np.abs(x).max())


rows = {k: measure(*read(k)) for k in keys}
mid = np.median([r[0] for r in rows.values()])
print(f"{len(rows)} clips; voiced loudness median {mid:.1f} dB, from {min(r[0] for r in rows.values()):.1f} to {max(r[0] for r in rows.values()):.1f}")
for i, name in ((1, "silence before (ms)"), (2, "silence after (ms)"), (3, "edge sample"), (4, "peak (dB)")):
    v = np.array([r[i] for r in rows.values()])
    print(f"  {name}: median {np.median(v):.4g}, 5-95 % {np.percentile(v, 5):.4g} .. {np.percentile(v, 95):.4g}, max {v.max():.4g}")
for k, r in rows.items():
    if abs(r[0] - mid) > 1 or r[3] > .002:
        print(f"  LOOK {k}: loudness {r[0] - mid:+.1f} dB, edge {r[3]:.4f}")

if a.whisper:
    import sherpa_onnx
    d = pathlib.Path(a.whisper)
    enc, dec, tok = (next(d.glob(p)) for p in ("*encoder.int8.onnx", "*decoder.int8.onnx", "*tokens.txt"))
    asr = sherpa_onnx.OfflineRecognizer.from_whisper(str(enc), str(dec), str(tok), language="hi", num_threads=4)
    plan = {}
    exec((HERE / "plan.py").read_text().split("clips = {}")[0], plan)

    def bare(t):
        t = re.sub(r"(\d)nd\b", r"\1 second", t.lower())
        t = re.sub(r"\d+", lambda m: " " + plan["words"](int(m[0])) + " " if int(m[0]) < 100000 else m[0], t)
        # spelling that sounds the same
        for x, y in (("़", ""), ("ँ", "ं"), ("ी", "ि"), ("ू", "ु"), ("छः", "छह"), ("पाच", "पांच"), ("second", "सेकंड"), ("सेकेंड", "सेकंड"), ("सेकंद", "सेकंड"), ("सेकिंड", "सेकंड")):
            t = t.replace(x, y)
        return re.sub(r"[^\u0900-\u0963]", "", t)

    bad = 0
    for k in keys:
        x, rate = read(k)
        st = asr.create_stream()
        st.set_option("max_tokens_per_second", "40")  # a Hindi letter is a token
        st.accept_waveform(rate, np.concatenate([np.zeros(rate // 2, np.float32), x, np.zeros(rate // 2, np.float32)]))
        asr.decode_stream(st)
        got, want = st.result.text.strip(), CLIPS[k]["say"]
        like = difflib.SequenceMatcher(None, bare(got), bare(want)).ratio()
        if like < .8:
            bad += 1
            print(f"  HEARD {k}: {want!r} -> {got!r} ({like:.2f})", flush=True)
    print(f"transcripts: {len(keys) - bad} of {len(keys)} match")
