"""OPrep का पृष्ठभूमि-संगीत: धुनें हमारी अपनी रचना, वाद्य MIT-लाइसेंस साउंडफ़ॉन्ट से, ताल/तानपूरा/सिंथ गणित से।

इस्तेमाल: python3 compose.py <फ़ोल्डर> [नाम …]   → <नाम>.wav (एक पूरा लूप, 44.1 kHz stereo)
ज़रूरत: fluidsynth, musescore-general-soundfont (MIT), numpy, scipy, mido।

लूप बिना जोड़ के: हर धुन दो बार लगातार बनती है और दूसरी बार वाला हिस्सा काटा जाता है, इसलिए पहली बार की गूँज
उसकी शुरुआत में पहले से मौजूद रहती है।
"""
import subprocess
import sys
import tempfile
from pathlib import Path

import mido
import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt, sosfiltfilt

SR = 44100
SF = '/usr/share/sounds/sf3/MuseScore_General_Full.sf3'


# ------------------------------------------------------------------ औज़ार

class Part:
    """एक वाद्य: नोट (सेकंड में) + मींड (pitch bend) + expression"""

    def __init__(self, program, seed=1, gain=1.0, pan=64):
        self.program, self.gain, self.pan = program, gain, pan
        self.ev = []
        self.r = np.random.default_rng(seed)

    def note(self, t, d, p, v=80, human=0.012, vh=6):
        t = max(0.0, t + self.r.normal(0, human) if human else t)
        v = int(np.clip(v + self.r.normal(0, vh), 8, 127))
        self.ev.append((t, 1, ('on', p, v)))
        self.ev.append((t + d, 0, ('off', p)))

    def bend(self, t, semis):
        self.ev.append((t, 0.5, ('bend', semis)))

    def cc(self, t, c, v):
        self.ev.append((t, 0.5, ('cc', c, int(np.clip(v, 0, 127)))))

    def render(self, length):
        mid = mido.MidiFile(ticks_per_beat=480)
        tr = mido.MidiTrack()
        mid.tracks.append(tr)
        tr.append(mido.MetaMessage('set_tempo', tempo=500000))
        for c, v in ((101, 0), (100, 0), (6, 12), (7, 110), (10, self.pan), (91, 0), (93, 0)):
            tr.append(mido.Message('control_change', control=c, value=v))
        tr.append(mido.Message('program_change', program=self.program))
        last = 0
        for t, _, e in sorted(self.ev, key=lambda x: (x[0], x[1])):
            tick = int(max(0, t) * 960)
            dt, last = tick - last, tick
            if e[0] == 'on':
                tr.append(mido.Message('note_on', note=e[1], velocity=e[2], time=dt))
            elif e[0] == 'off':
                tr.append(mido.Message('note_off', note=e[1], time=dt))
            elif e[0] == 'bend':
                tr.append(mido.Message('pitchwheel', pitch=int(np.clip(e[1] / 12 * 8191, -8192, 8191)), time=dt))
            else:
                tr.append(mido.Message('control_change', control=e[1], value=e[2], time=dt))
        with tempfile.TemporaryDirectory() as d:
            mid.save(f'{d}/a.mid')
            subprocess.run(['fluidsynth', '-ni', '-q', '-R', '0', '-C', '0', '-g', '0.7', '-r', str(SR), '-O', 'float', '-T', 'raw', '-F', f'{d}/a.raw', SF, f'{d}/a.mid'],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            x = np.fromfile(f'{d}/a.raw', dtype='<f4').reshape(-1, 2).astype(np.float64)
        return fit(x, length) * self.gain


def fit(x, length):
    n = int(length * SR)
    if len(x) < n:
        x = np.vstack([x, np.zeros((n - len(x), 2))])
    return x[:n]


def filt(x, kind, f, order=2):
    return sosfilt(butter(order, f, kind, fs=SR, output='sos'), x, axis=0)


def reverb(x, secs=2.2, wet=0.3, seed=9, tone=4500, pre=0.018):
    r = np.random.default_rng(seed)
    n = int(secs * SR)
    ir = r.normal(size=(n, 2)) * np.exp(-6.9 * np.arange(n) / n)[:, None]
    ir = filt(filt(ir, 'low', tone), 'high', 180)
    ir[: int(0.004 * SR)] = 0
    ir /= np.sqrt((ir ** 2).sum(axis=0))
    src = np.vstack([np.zeros((int(pre * SR), 2)), x])[: len(x)]
    w = np.stack([fftconvolve(src[:, c], ir[:, c])[: len(x)] for c in (0, 1)], 1)
    return x * (1 - wet * 0.35) + w * wet


def place(buf, t, s, gain=1.0, pan=0.0):
    i = int(max(0, t) * SR)
    if i >= len(buf):
        return
    s = s[: len(buf) - i]
    buf[i:i + len(s), 0] += s * gain * np.sqrt((1 - pan) / 2) * 1.414
    buf[i:i + len(s), 1] += s * gain * np.sqrt((1 + pan) / 2) * 1.414


def tt(d):
    return np.arange(int(d * SR)) / SR


# ------------------------------------------------------------------ ताल-वाद्य (गणित से)

def kick(soft=True):
    t = tt(0.34)
    f = 46 + (70 if soft else 120) * np.exp(-t * (38 if soft else 55))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (13 if soft else 11))
    return x * np.minimum(1, t / 0.002)


def snare(rng, soft=True):
    t = tt(0.24)
    n = filt(filt(rng.normal(size=len(t)), 'high', 900), 'low', 5200 if soft else 9000)
    return (n * np.exp(-t * (24 if soft else 19)) * 0.45 + np.sin(2 * np.pi * 185 * t) * np.exp(-t * 32) * 0.45) * np.minimum(1, t / 0.001)


def hat(rng, open_=False):
    t = tt(0.2 if open_ else 0.06)
    return filt(filt(rng.normal(size=len(t)), 'high', 6500), 'low', 11500) * np.exp(-t * (22 if open_ else 75)) * 0.5


def shaker(rng):
    t = tt(0.1)
    e = np.minimum(1, t / 0.03) * np.exp(-np.maximum(0, t - 0.03) * 55)
    return filt(filt(rng.normal(size=len(t)), 'high', 4200), 'low', 9500) * e * 0.4


def taiko(rng, big=True):
    t = tt(1.5 if big else 0.7)
    f0 = 52 if big else 84
    f = f0 * (1 + 0.45 * np.exp(-t * 26))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * (4.2 if big else 7.5))
    x += 0.35 * np.sin(2 * np.pi * np.cumsum(f * 1.59) / SR) * np.exp(-t * 11)
    x += filt(rng.normal(size=len(t)), 'low', 1500) * np.exp(-t * 60) * 0.7
    return x * np.minimum(1, t / 0.0015)


def tabla_na(rng, f=294.0):
    """दायाँ, खुला 'ना/ता': लगभग हारमोनिक आंशिक स्वर (स्याही के कारण)"""
    t = tt(0.55)
    x = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1.0, .25, 14), (2.0, .7, 9), (3.01, .5, 12), (4.02, .22, 18), (5.04, .12, 26)))
    return (x + filt(rng.normal(size=len(t)), 'high', 2500) * np.exp(-t * 180) * .5) * np.minimum(1, t / 0.0008) * 0.7


def tabla_te(rng):
    t = tt(0.09)
    return filt(filt(rng.normal(size=len(t)), 'low', 2600), 'high', 350) * np.exp(-t * 70) * 1.1


def tabla_ge(rng, up=1.0):
    """बायाँ 'गे': हथेली की मींड से उठता स्वर"""
    t = tt(0.7)
    f = 78 + 30 * up * (1 - np.exp(-t * 9))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 5.2) + .25 * np.sin(4 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 11)
    return (x + filt(rng.normal(size=len(t)), 'low', 900) * np.exp(-t * 90) * .4) * np.minimum(1, t / 0.0015)


def tanpura(length, sa, cycle, seed=4, gain=1.0):
    """तानपूरा: प स' स' स, जवारी वाली झनझनाहट (हर हारमोनिक देर से खिलता है)"""
    out = np.zeros((int(length * SR), 2))
    t = tt(5.5)

    def pluck(f, bright):
        x = np.zeros_like(t)
        for k in range(1, 26):
            if f * k > 7000:
                break
            bloom = 0.05 + 0.045 * k
            env = (t / bloom) * np.exp(1 - t / bloom) * 0.55 + np.exp(-t * (1.0 + .05 * k)) * .5
            x += env * np.exp(-t * .55) * np.sin(2 * np.pi * f * k * (1 + 1e-5 * k * k) * t + k * 1.7) * (bright ** (k - 1)) / (k ** .55)
        return x * np.minimum(1, t / .02) * np.minimum(1, (t[-1] - t) / .8)

    strings = [(sa * 1.5 / 2, .80, -.35), (sa, .84, .15), (sa * 1.0006, .84, .3), (sa / 2, .86, -.1)]
    voices = [pluck(f, b) for f, b, _ in strings]
    k, at = 0, 0.0
    step = cycle / 4
    while at < length:
        i = k % 4
        place(out, at, voices[i], .16 * gain, strings[i][2])
        k, at = k + 1, at + step
    return filt(out, 'low', 5200)


def pad(length, chords, dur, cut=900, detune=.12, seed=3, attack=2.2, voices=5, lfo=None):
    """नरम सिंथ-चादर: कई हल्के बेसुरे saw, low-pass, एक तार से दूसरे में घुलते"""
    r = np.random.default_rng(seed)
    out = np.zeros((int(length * SR), 2))
    k = 0
    while k * dur < length:
        ch = chords[k % len(chords)]
        d = dur + attack
        t = tt(d)
        x = np.zeros((len(t), 2))
        for m in ch:
            for v in range(voices):
                rr = np.random.default_rng(seed * 1000 + (k % len(chords)) * 50 + m * 7 + v)
                f = 440 * 2 ** ((m - 69 + rr.uniform(-detune, detune)) / 12)
                ph = rr.uniform(0, 1)
                s = np.zeros_like(t)
                for h in range(1, max(2, int(min(24, 3500 / f)))):
                    s += np.sin(2 * np.pi * (f * h * t + ph * h)) / h
                p = rr.uniform(.15, .85)
                x[:, 0] += s * (1 - p)
                x[:, 1] += s * p
        env = np.minimum(1, t / attack) * np.minimum(1, np.maximum(0, d - t) / attack)
        env = np.sin(env * np.pi / 2) ** 2
        i = int(k * dur * SR)
        seg = (x * env[:, None])[: len(out) - i]
        out[i:i + len(seg)] += seg / (voices * len(ch))
        k += 1
    y = filt(out, 'low', cut)
    if lfo:
        t = np.arange(len(y)) / SR
        y *= (1 + .18 * np.sin(2 * np.pi * t / lfo))[:, None]
    del r
    return y


def synth_note(f, d, cut0, cut1, decay, wave='saw'):
    """एक सिंथ-स्वर जिसका filter खुलकर बंद होता है (हारमोनिक जोड़कर)"""
    t = tt(d)
    c = cut1 + (cut0 - cut1) * np.exp(-t * decay)
    x = np.zeros_like(t)
    for h in range(1, int(min(40, 9000 / f)) + 1):
        if wave == 'square' and h % 2 == 0:
            continue
        x += np.sin(2 * np.pi * f * h * t) / h / np.sqrt(1 + (f * h / c) ** 6)
    return x * np.minimum(1, t / .004) * np.minimum(1, (d - t) / .03)


def duck(x, times, depth=.5, rel=.22):
    g = np.ones(len(x))
    n = int(rel * SR)
    curve = 1 - depth * (1 - np.arange(n) / n) ** 2
    for t in times:
        i = int(t * SR)
        g[i:i + n] = np.minimum(g[i:i + n], curve[: max(0, len(g) - i)])
    return x * g[:, None]


def hz(m):
    return 440 * 2 ** ((m - 69) / 12)


def twice(length):
    """दोनों फेरों का समय-अंतर"""
    return (0.0, length)


# ------------------------------------------------------------------ धुनें

def lofi_keys():
    """शांत लो-फ़ाई: इलेक्ट्रिक पियानो, गोल बास, नरम ढोल (74 BPM, हल्की swing)"""
    b = 60 / 74
    bars = 24
    L = bars * 4 * b
    prog = [([53, 57, 60, 64, 67], 41), ([52, 55, 59, 62, 67], 40), ([50, 57, 60, 64, 65], 38), ([48, 55, 59, 62, 64], 36),
            ([58, 62, 65, 69, 72], 46), ([57, 60, 64, 67, 72], 45), ([55, 58, 62, 65, 69], 43), ([48, 58, 62, 64, 69], 36)]
    ep, bs, gt = Part(4, 1, .9), Part(33, 2, .9), Part(26, 3, .55, 80)
    rng = np.random.default_rng(5)
    drums = np.zeros((int(2 * L * SR), 2))
    K, S, H = kick(), snare(rng), [hat(rng) for _ in range(6)]
    kicks = []
    sw = .09 * b
    mel = {2: [(0, 76, 1.4), (1.5, 74, .5), (2, 72, 1.8)], 3: [(1, 67, .5), (1.5, 69, .5), (2, 72, 1.9)], 6: [(0.5, 77, .5), (1, 76, .9), (2, 74, 1.8)], 7: [(1, 72, .5), (1.5, 74, .5), (2, 69, 2)],
           10: [(0, 79, 1.4), (1.5, 76, .5), (2, 74, 1.8)], 11: [(1, 72, .5), (1.5, 74, .5), (2, 76, 1.9)], 14: [(0, 74, .9), (1, 72, .5), (1.5, 69, .5), (2, 70, 1.8)], 15: [(1, 67, .5), (1.5, 69, 2.2)],
           20: [(0, 81, 1.8), (2, 79, .9), (3, 76, .9)], 21: [(0, 76, 1.4), (1.5, 74, .5), (2, 72, 1.9)], 22: [(.5, 74, .5), (1, 77, .9), (2, 74, 1.9)], 23: [(1, 72, .5), (1.5, 70, .5), (2, 69, 2)]}
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            ch, root = prog[i % 8]
            for beat, dur, v in ((0, 1.7, 66), (2.5, 1.2, 52)) if i % 2 == 0 else ((0, 2.2, 64), (3, .8, 48)):
                for j, p in enumerate(ch):
                    ep.note(t0 + beat * b + j * .011, dur * b, p, v - (0 if j else 6), .006)
            bs.note(t0, 1.4 * b, root, 84)
            bs.note(t0 + 1.5 * b + sw, .5 * b, root + 7 if i % 2 else root, 62)
            bs.note(t0 + 2.5 * b + sw, 1.2 * b, root + (12 if i % 4 == 3 else 7), 72)
            for beat, p, d in mel.get(i, []):
                gt.note(t0 + beat * b + (sw if beat % 1 else 0), d * b, p, 66, .015)
            if i % 12 >= 1:
                for k in ((0, 2.5) if i % 2 == 0 else (0, 1.5, 2.5)):
                    at = t0 + k * b + (sw if k % 1 else 0)
                    place(drums, at, K, .8)
                    kicks.append(at)
                for k in (1, 3):
                    place(drums, t0 + k * b + .012, S, .42)
                for k in range(8):
                    place(drums, t0 + k * .5 * b + (sw if k % 2 else 0), H[k % 6], .16 if k % 2 == 0 else .1, .25)
    keys = filt(ep.render(2 * L), 'low', 4500) * 1.0
    t = np.arange(len(keys)) / SR
    keys *= np.stack([1 + .16 * np.sin(2 * np.pi * t * round(L * 1.1) / L), 1 - .16 * np.sin(2 * np.pi * t * round(L * 1.1) / L)], 1)
    x = duck(reverb(keys, 1.8, .28) + reverb(filt(gt.render(2 * L), 'low', 4500), 2.4, .5) * 1.2, kicks, .28)
    n = np.random.default_rng(8).normal(size=(int(L * SR), 2))
    n = fit(np.vstack([n, n, n[:9]]), len(x) / SR + 1e-6)
    x += filt(filt(n, 'low', 3500), 'high', 600) * .0016
    return x + filt(bs.render(2 * L), 'low', 900) * 1.25 + reverb(filt(drums, 'low', 7500), .7, .12) * .30, L


def lofi_guitar():
    """नायलॉन गिटार वाली शाम: गिटार आरपेजियो, वाइब्राफ़ोन, ब्रश (80 BPM)"""
    b = 60 / 80
    bars = 24
    L = bars * 4 * b
    prog = [([50, 57, 61, 66], 38), ([47, 57, 62, 66], 35), ([43, 59, 62, 66], 43), ([45, 59, 64, 67], 33),
            ([50, 57, 61, 66], 38), ([54, 57, 61, 64], 42), ([52, 59, 62, 67], 40), ([45, 57, 62, 64], 33)]
    g, bs, vb = Part(24, 11, 1.0, 54), Part(32, 12, .9), Part(11, 13, .42, 84)
    rng = np.random.default_rng(15)
    drums = np.zeros((int(2 * L * SR), 2))
    K, SH = kick(), [shaker(rng) for _ in range(6)]
    SN = snare(rng)
    pat = [0, 1, 2, 3, 2, 1, 2, 3]
    mel = {4: [(0, 78, 1.5), (1.5, 76, .5), (2, 73, 2)], 5: [(0, 73, 1), (1, 76, 1), (2, 74, 2)], 6: [(.5, 74, .5), (1, 71, 1), (2, 74, 2)], 7: [(0, 73, 1), (1, 71, 1), (2, 69, 2)],
           12: [(0, 81, 1.5), (1.5, 78, .5), (2, 76, 2)], 13: [(0, 76, 1), (1, 73, 1), (2, 74, 2)], 14: [(0, 79, 1), (1, 78, 1), (2, 74, 2)], 15: [(0, 76, 1.5), (1.5, 73, .5), (2, 74, 2)]}
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            ch, root = prog[i % 8]
            for k, p in enumerate(pat):
                g.note(t0 + k * .5 * b + (.04 * b if k % 2 else 0), 1.6 * b, ch[p] + (12 if p == 3 and k == 7 and i % 4 == 1 else 0), 70 if k in (0, 4) else 54, .01)
            bs.note(t0, 1.8 * b, root, 80)
            bs.note(t0 + 2.5 * b, 1.3 * b, root + (7 if root < 40 else 0), 62)
            for beat, p, d in mel.get(i, []):
                vb.note(t0 + beat * b, d * b, p, 58)
            if i >= 2 and i < 22:
                place(drums, t0, K, .7)
                place(drums, t0 + 2.5 * b, K, .5)
                for k in (1, 3):
                    place(drums, t0 + k * b, SN, .22)
                for k in range(8):
                    place(drums, t0 + (k * .5 + (.05 if k % 2 else 0)) * b, SH[k % 6], .22 if k % 2 else .13, -.3)
    p = pad(2 * L, [[62, 66, 69], [62, 66, 71], [59, 62, 67], [61, 64, 69]], 4 * b * 2, 700, seed=6)
    return (reverb(filt(g.render(2 * L), 'low', 5000), 1.6, .25) * 1.15 + reverb(vb.render(2 * L), 3, .55) + filt(bs.render(2 * L), 'low', 1100) * 1.1
            + p * .18 + reverb(drums, .6, .12) * .30), L


def deep_focus():
    """गहरा ध्यान: बिना ताल, धीरे घुलती चादर, दूर की घंटियाँ"""
    L = 80.0
    ch = [[38, 50, 57, 62, 64], [35, 47, 54, 62, 66], [43, 50, 59, 62, 69], [45, 52, 57, 62, 64], [38, 50, 57, 61, 66], [42, 49, 57, 61, 64], [40, 52, 59, 62, 67], [45, 52, 57, 59, 64]]
    x = pad(2 * L, ch, 10.0, 620, .1, 21, 4.5, 5, 20.0)
    air = pad(2 * L, [[c[2] + 12, c[4] + 12] for c in ch], 10.0, 1800, .16, 22, 4.8, 5)
    bell = Part(88, 31, .5)
    pn = Part(0, 32, .55)
    sel = [(2, 81), (6.5, 78), (13, 76), (17.5, 74), (23, 78), (28, 81), (33, 76), (38.5, 73), (42, 81), (47, 78), (53, 76), (57, 69), (62.5, 74), (67.5, 78), (73, 71), (77, 76)]
    for off in twice(L):
        for t, p in sel:
            bell.note(off + t, 4, p, 46, 0)
            pn.note(off + t + .02, 3.5, p - 12, 34, 0)
            pn.note(off + t + 1.25, 3, p - 5 if p % 2 == 0 else p - 8, 24, 0)
    return reverb(x, 3.5, .35) * 1.0 + reverb(air, 4, .6) * .3 + reverb(filt(bell.render(2 * L), 'low', 3500), 5, .75) * .55 + reverb(filt(pn.render(2 * L), 'low', 2600), 4.5, .7) * 1.3, L


def soft_piano():
    """शांत पियानो: नरम पियानो और तार-वाद्य, बिना ताल (64 BPM)"""
    b = 60 / 64
    bars = 20
    L = bars * 4 * b
    A = [([45, 52, 60, 64], [(0, 76, 2), (2, 74, 1), (3, 72, 1)]), ([41, 53, 57, 64], [(0, 69, 3), (3, 72, 1)]), ([48, 55, 60, 64], [(0, 74, 1.5), (1.5, 72, .5), (2, 67, 2)]), ([43, 55, 59, 62], [(0, 71, 2), (2, 74, 2)])]
    B = [([41, 53, 57, 60], [(0, 81, 1.5), (1.5, 79, .5), (2, 76, 2)]), ([43, 55, 59, 62], [(0, 79, 1), (1, 76, 1), (2, 74, 2)]), ([40, 52, 59, 67], [(0, 76, 1.5), (1.5, 74, .5), (2, 71, 2)]), ([45, 52, 60, 64], [(0, 72, 3), (3, 74, 1)])]
    C = [([38, 53, 57, 60], [(0, 77, 2), (2, 76, 1), (3, 74, 1)]), ([43, 53, 59, 62], [(0, 74, 1), (1, 71, 1), (2, 67, 2)]), ([48, 55, 59, 64], [(0, 76, 3), (3, 74, 1)]), ([40, 52, 56, 62], [(0, 71, 2), (2, 68, 2)])]
    seq = A + A + B + C + A
    pn, st = Part(0, 41, 1.1), Part(48, 42, .5)
    for off in twice(L):
        for i, (ch, mel) in enumerate(seq):
            t0 = off + i * 4 * b
            for k, p in enumerate([0, 1, 2, 3, 2, 1, 2, 1]):
                pn.note(t0 + k * .5 * b, 2.4 * b if k == 0 else 1.4 * b, ch[p], 50 if k == 0 else 36, .014, 4)
            for beat, p, d in mel:
                pn.note(t0 + beat * b, d * b * 1.05, p, 60, .014, 5)
            if 4 <= i < 18:
                for p in ch[1:]:
                    st.note(t0, 4 * b * 1.02, p + (12 if p < 55 else 0), 44, 0, 2)
    s = st.render(2 * L)
    return reverb(filt(pn.render(2 * L), 'low', 5000), 3, .38) * 1.2 + reverb(filt(s, 'low', 2200), 3.5, .5) * .8, L


def glide(p, t, a, b_, d=.13):
    """मींड: a से b_ तक (आधे-सुरों में)"""
    for k in range(9):
        q = k / 8
        p.bend(t + d * q, a + (b_ - a) * (3 * q * q - 2 * q ** 3))


def raga_line(part, off, b, line, v=72, vib=True):
    """(ताल, अवधि, स्वर, कहाँ से मींड) की पंक्ति"""
    for beat, d, m, frm in line:
        t = off + beat * b
        part.bend(t - .004, (frm - m) if frm else 0)
        part.note(t, d * b * .97, m, v, 0, 5)
        if frm:
            glide(part, t + .05, frm - m, 0)
        if vib and d >= 1.5:
            n = int(d * b * 5.2)
            for k in range(n * 8):
                q = k / (n * 8)
                part.bend(t + .28 * d * b + q * d * b * .66, .16 * np.sin(2 * np.pi * n * .62 * q) * min(1, q * 3))
            part.bend(t + d * b * .955, 0)


def bansuri():
    """बाँसुरी, राग भूपाली की छाया: तानपूरा, संतूर, बहुत हल्का तबला (72 BPM)"""
    b = 60 / 72
    bars = 24
    L = bars * 4 * b
    S = 62  # सा = D
    r, g, p, d = S + 2, S + 4, S + 7, S + 9
    U = 12
    fl, sn, wp = Part(73, 51, .95), Part(15, 52, .5, 84), Part(24, 53, .6, 44)
    ph = [[(0, 2, g + U, r + U), (2, 1, r + U, None), (3, 1, S + U, None), (4, 3, d, S + U), (7, 1, p, None)],
          [(0, 1, g, None), (1, 1, p, None), (2, 2, d, p), (4, 1, S + U, None), (5, 3, r + U, S + U)],
          [(0, 1.5, g + U, r + U), (1.5, .5, p + U, None), (2, 2, g + U, None), (4, 1, r + U, None), (5, 1, S + U, None), (6, 2, d, S + U)],
          [(0, 1, p, None), (1, 1, d, None), (2, 1, S + U, None), (3, 1, r + U, None), (4, 4, S + U, r + U)],
          [(0, 3, p + U, g + U), (3, 1, g + U, None), (4, 1, r + U, None), (5, 1, g + U, None), (6, 2, S + U, r + U)],
          [(0, 2, d, S + U), (2, 1, p, None), (3, 1, g, None), (4, 4, p, g)]]
    order = {2: 0, 4: 1, 6: 2, 8: 3, 12: 4, 14: 5, 16: 0, 18: 2, 20: 3}
    arp = [[0, 7, 12, 16], [0, 7, 9, 16], [-5, 4, 9, 14], [-3, 4, 9, 12]]
    rng = np.random.default_rng(55)
    tb = np.zeros((int(2 * L * SR), 2))
    na, te, ge = tabla_na(rng, hz(S)), tabla_te(rng), tabla_ge(rng)
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            if i in order:
                raga_line(fl, t0, b, ph[order[i]])
            c = arp[(i // 2) % 4]
            for k, j in enumerate([0, 1, 2, 3, 2, 3, 1, 2]):
                wp.note(t0 + k * .5 * b, 1.5 * b, 50 + c[j], 52 if k == 0 else 38, .01, 4)
            if i % 4 in (2, 3) or i in order and i % 2 == 1:
                for k, q in enumerate((S + 12, S + 16, S + 19, S + 21, S + 24, S + 21)):
                    sn.note(t0 + (2 + k / 3) * b, .8 * b, q, 40 + 3 * k, .004, 3)
            if 4 <= i < 22:
                for beat, s, a in ((0, ge, .5), (0, na, .30), (1, te, .16), (1.5, na, .2), (2, te, .16), (2.5, ge, .32), (3, na, .28), (3.5, te, .12)):
                    place(tb, t0 + beat * b, s, a, .15 if s is not ge else -.15)
    flw = fl.render(2 * L)
    return (tanpura(2 * L, hz(50), L / 20, gain=1.0) * .55 + reverb(filt(flw, 'low', 5200), 3.2, .5) * 1.25 + reverb(sn.render(2 * L), 3, .55) * .9
            + reverb(filt(wp.render(2 * L), 'low', 4000), 2, .3) * 1.0 + pad(2 * L, [[50, 57, 62], [50, 57, 62], [52, 57, 61 + 3], [50, 57, 59]], L / 12, 600, seed=57) * .2 + reverb(tb, 1.2, .18) * .34), L


def sitar():
    """सितार और तबला, राग यमन की छाया (88 BPM, कहरवा)"""
    b = 60 / 88
    bars = 28
    L = bars * 4 * b
    S = 61  # सा = C#
    r, g, m, p, d, n = S + 2, S + 4, S + 6, S + 7, S + 9, S + 11
    U = 12
    st, bs = Part(104, 61, 1.0), Part(35, 62, .8)
    ph = [[(0, 1, n, None), (1, 1, r + U, None), (2, 2, g + U, r + U), (4, 1, r + U, None), (5, 1, n, None), (6, 2, S + U, None)],
          [(0, .5, g, None), (.5, .5, m, None), (1, 1, p, m), (2, .5, m, None), (2.5, .5, d, None), (3, 1, n, None), (4, 2, d, n), (6, 2, p, d)],
          [(0, 1, g + U, None), (1, .5, m + U, None), (1.5, .5, g + U, None), (2, 2, r + U, g + U), (4, .5, n, None), (4.5, .5, r + U, None), (5, 1, S + U, None), (6, 2, n, S + U)],
          [(0, .5, d, None), (.5, .5, n, None), (1, 1, r + U, None), (2, .5, g + U, None), (2.5, .5, r + U, None), (3, 1, n, None), (4, 4, S + U, r + U)],
          [(0, .5, p, None), (.5, .5, m, None), (1, .5, g, None), (1.5, .5, m, None), (2, 1, d, p), (3, 1, p, None), (4, 1, g, None), (5, 1, r, None), (6, 2, S, r)],
          [(0, .5, S + U, None), (.5, .5, n, None), (1, .5, d, None), (1.5, .5, n, None), (2, 1, r + U, None), (3, 1, S + U, None), (4, .5, n, None), (4.5, .5, d, None), (5, 1, p, None), (6, 2, m, p)]]
    order = {2: 0, 4: 1, 6: 2, 8: 3, 12: 4, 14: 5, 16: 1, 18: 3, 22: 2, 24: 3}
    rng = np.random.default_rng(65)
    tb = np.zeros((int(2 * L * SR), 2))
    na, te, ge, ka = tabla_na(rng, hz(S)), tabla_te(rng), tabla_ge(rng), tabla_te(rng) * .7
    dha = lambda a: ((na, .34 * a), (ge, .6 * a))
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            if i in order:
                raga_line(st, t0, b, ph[order[i]], 82, vib=False)
            for k in range(4):
                if (i + k) % 3 == 0:
                    st.note(t0 + (k + .5) * b, .5 * b, S - 12, 34, 0, 3)
            bs.note(t0, 1.8 * b, S - 24, 74)
            bs.note(t0 + 2 * b, 1.6 * b, (S - 17) if i % 4 != 3 else S - 15, 60)
            if i >= 2 and i < 27:
                hits = [(0, 'D', 1), (.5, 't', .8), (1, 'n', .8), (1.5, 't', .7), (2, 'n', .9), (2.5, 'k', .8), (3, 'D', .8), (3.5, 'n', .7)]
                if i % 4 == 3:
                    hits += [(2.75, 't', .6), (3.25, 't', .7), (3.75, 't', .7)]
                for beat, s, a in hits:
                    for w, gg in dha(a) if s == 'D' else (({'t': te, 'n': na, 'k': ka}[s], a * (.3 if s == 'n' else .2)),):
                        place(tb, t0 + beat * b, w, gg, .15 if w is not ge else -.12)
    return (tanpura(2 * L, hz(49), L / 21, gain=1.0) * .5 + reverb(filt(st.render(2 * L), 'low', 5200), 2.2, .32) * 1.3 + filt(bs.render(2 * L), 'low', 700) * 1.0
            + reverb(tb, 1.0, .16) * .36 + pad(2 * L, [[49, 56, 61], [49, 56, 61], [47, 54, 63], [49, 56, 64]], L / 14, 600, seed=67) * .2), L


def cinematic():
    """सिनेमाई जोश: तार-वाद्य की दौड़, नगाड़े, पीतल (104 BPM)"""
    b = 60 / 104
    bars = 32
    L = bars * 4 * b
    pr = [([50, 57, 62, 65], 38), ([46, 53, 62, 65], 34), ([41, 57, 60, 65], 41), ([48, 55, 60, 64], 36)]
    sp, sp2, lo, hn, ch, st = Part(48, 71, .8, 46), Part(45, 72, .7, 84), Part(43, 73, .9), Part(60, 74, .85, 72), Part(52, 75, .5), Part(49, 76, .5)
    rng = np.random.default_rng(77)
    dr = np.zeros((int(2 * L * SR), 2))
    T, t2, SH = taiko(rng), taiko(rng, False), [shaker(rng) for _ in range(6)]
    tune = [[(0, 3, 69), (3, 1, 67)], [(0, 3, 65), (3, 1, 67)], [(0, 2, 69), (2, 2, 72)], [(0, 4, 67)], [(0, 3, 69), (3, 1, 72)], [(0, 3, 74), (3, 1, 72)], [(0, 2, 69), (2, 2, 65)], [(0, 4, 67)]]
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            c, root = pr[i % 4]
            lvl = [0, 1, 2, 1][i // 8]
            for k in range(8):
                q = c[[1, 2, 3, 2, 1, 2, 3, 2][k]]
                sp.note(t0 + k * .5 * b, .26 * b, q, 88 if k % 4 == 0 else 66, .006)
                sp2.note(t0 + k * .5 * b, .3 * b, q + 12 if k % 2 else q, 70 if k % 4 == 0 else 52, .006)
                if lvl:
                    sp2.note(t0 + (k * .5 + .25) * b, .2 * b, q, 44, .005)
            lo.note(t0, 1.6 * b, root, 92)
            lo.note(t0 + 2 * b, .9 * b, root, 78)
            lo.note(t0 + 3 * b, .9 * b, root + (7 if i % 2 else 0), 76)
            if lvl:
                for beat, d, m in tune[i % 8]:
                    hn.note(t0 + beat * b, d * b * .98, m - 12, 84, .008)
                    if lvl == 2:
                        st.note(t0 + beat * b, d * b, m, 74, .008)
                        st.note(t0 + beat * b, d * b, m + 12, 62, .008)
                for m in c[1:]:
                    ch.note(t0, 4 * b, m, 58, 0)
            place(dr, t0, T, .9)
            if lvl or i % 2:
                for beat, a in ((1.5, .5), (2, .7), (3, .45), (3.5, .55)):
                    place(dr, t0 + beat * b, t2, a, -.2 if beat % 1 else .2)
            if lvl == 2:
                for k in range(16):
                    place(dr, t0 + k * .25 * b, SH[k % 6], .3 if k % 4 == 2 else .16, .3)
            if i % 8 == 7:
                for k in range(6):
                    place(dr, t0 + (2.5 + k * .25) * b, t2, .4 + .09 * k, (-1) ** k * .25)
    return (reverb(sp.render(2 * L), 1.8, .28) * 1.25 + reverb(sp2.render(2 * L), 1.6, .3) * 1.0 + reverb(lo.render(2 * L), 1.5, .2) * 1.1 + reverb(hn.render(2 * L), 2.4, .35) * 1.1
            + reverb(ch.render(2 * L), 3, .4) * .8 + reverb(st.render(2 * L), 2.4, .35) * .9 + reverb(dr, 1.8, .25) * .36), L


def pulse():
    """नया ज़माना, जोश की ताल: गहरा सिंथ-बास, प्लक, चादर (108 BPM)"""
    b = 60 / 108
    bars = 32
    L = bars * 4 * b
    pr = [([52, 59, 64, 67], 40), ([48, 55, 64, 67], 36), ([43, 55, 62, 67], 43), ([50, 57, 62, 66], 38)]
    n = int(2 * L * SR)
    bass, plk, dr = np.zeros((n, 2)), np.zeros((n, 2)), np.zeros((n, 2))
    rng = np.random.default_rng(85)
    K, C, H, HO = kick(False), snare(rng, False), [hat(rng) for _ in range(6)], hat(rng, True)
    cache = {}

    def nt(m, d, c0, c1, dec, w='saw'):
        k = (m, d, c0, c1, dec, w)
        if k not in cache:
            cache[k] = synth_note(hz(m), d, c0, c1, dec, w)
        return cache[k]

    kicks = []
    arp = [0, 2, 3, 1, 2, 3, 0, 2, 3, 1, 2, 0, 3, 2, 1, 2]
    lead = Part(81, 86, .32)
    tune = {0: [(0, 1.5, 71), (1.5, 1.5, 74), (3, 1, 76)], 1: [(0, 3, 72), (3, 1, 71)], 2: [(0, 1.5, 71), (1.5, 1.5, 67), (3, 1, 69)], 3: [(0, 4, 66)]}
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            c, root = pr[(i // 2) % 4] if i // 16 == 0 else pr[i % 4]
            sec = i // 8
            for k in range(8):
                place(bass, t0 + k * .5 * b, nt(root, .42 * b, 700, 140, 12), .5 if k % 2 else .38)
            opened = [900, 1600, 2600, 1500][sec]
            for k in range(16):
                m = c[arp[k]] + 12
                s = nt(m, .3 * b, opened, 260, 16)
                a = .22 if k % 4 == 0 else .15
                place(plk, t0 + k * .25 * b, s, a, .5 * (-1) ** k)
                place(plk, t0 + (k * .25 + .75) * b, s, a * .33, -.6 * (-1) ** k)
            if sec == 2:
                for beat, d, m in tune[i % 4]:
                    lead.note(t0 + beat * b, d * b * .95, m, 70, .004)
            if i % 16 != 0:
                for k in range(4):
                    place(dr, t0 + k * b, K, .95)
                    kicks.append(t0 + k * b)
                if sec:
                    for k in (1, 3):
                        place(dr, t0 + k * b, C, .42)
                for k in range(8):
                    place(dr, t0 + k * .5 * b, HO if k % 2 and sec == 2 else H[k % 6], .22 if k % 2 else .1, .2)
    pads = pad(2 * L, [pr[0][0], pr[0][0], pr[1][0], pr[1][0], pr[2][0], pr[2][0], pr[3][0], pr[3][0]] * 2 + [q[0] for q in pr] * 4, 4 * b, 1100, .14, 87, .5)
    x = duck(bass * .6 + reverb(plk, 1.8, .3) * 1.0 + reverb(pads, 2.2, .3) * .55 + reverb(filt(lead.render(2 * L), 'low', 3200), 2.2, .45) * 1.3, kicks, .55, .26)
    return x + reverb(dr, .8, .12) * .4, L


def tick(rng, hi=True):
    """घड़ी की टिक: छोटी लकड़ी जैसी ठक"""
    t = tt(0.05)
    f = 2350 if hi else 1750
    return (np.sin(2 * np.pi * f * t) * .6 + np.sin(2 * np.pi * f * 1.51 * t) * .25 + filt(rng.normal(size=len(t)), 'high', 3000) * .2) * np.exp(-t * 95) * np.minimum(1, t / .0006)


def _synths():
    cache = {}

    def nt(m, d, c0, c1, dec, w='saw'):
        k = (m, round(d, 4), c0, c1, dec, w)
        if k not in cache:
            cache[k] = synth_note(hz(m), d, c0, c1, dec, w)
        return cache[k]
    return nt


def ticktick():
    """टिक-टिक (116 BPM, Dm): घड़ी, दोहरी धड़कन वाली बास, छोटा सवाल पूछता सुर"""
    b = 60 / 116
    bars = 32
    L = bars * 4 * b
    n = int(2 * L * SR)
    bass, plk, dr, clk = (np.zeros((n, 2)) for _ in range(4))
    rng = np.random.default_rng(91)
    K, C, H = kick(False), snare(rng, False), [hat(rng) for _ in range(6)]
    T, U = tick(rng), tick(rng, False)
    nt = _synths()
    roots = [38, 38, 34, 33]
    cell = [[62, 65, 69, 65], [62, 65, 70, 65], [58, 62, 65, 62], [57, 61, 64, 67]]
    rhythm = [(0, 0), (.75, 1), (1.5, 2), (2, 0), (2.75, 1), (3.5, 3)]
    kicks = []
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            r, c, sec = roots[i % 4], cell[i % 4], i // 8
            for k in range(8):
                place(clk, t0 + k * .5 * b, T if k % 2 == 0 else U, .5 if k % 2 == 0 else .32, .35 * (-1) ** k)
            for k in range(4):                       # धक-धक
                for d, g in ((0, .62), (.25, .4)):
                    place(bass, t0 + (k + d) * b, nt(r, .3 * b, 800, 150, 14), g)
                place(dr, t0 + k * b, K, .95)
                kicks.append(t0 + k * b)
            for t, j in rhythm:
                s = nt(c[j] + (12 if sec == 2 else 0), .4 * b, [1300, 1900, 2300, 2700][sec], 300, 13)
                place(plk, t0 + t * b, s, .24, .4 if j % 2 else -.4)
                place(plk, t0 + (t + .75) * b, s, .07, -.6 if j % 2 else .6)
            if sec:
                for k in (1, 3):
                    place(dr, t0 + k * b, C, .4)
                for k in range(16):
                    if sec == 3 or k % 2:
                        place(dr, t0 + k * .25 * b, H[k % 6], .16 if k % 4 == 2 else .09, -.2)
    x = duck(bass * .62 + reverb(plk, 1.0, .2) * 1.15, kicks, .5, .2)
    return x + reverb(dr, .6, .1) * .42 + clk * .30, L


def duel():
    """मुक़ाबला (128 BPM, Em): कसी इलेक्ट्रॉनिक ताल और रुक-रुक कर दोहराता सुर"""
    b = 60 / 128
    bars = 40
    L = bars * 4 * b
    n = int(2 * L * SR)
    bass, plk, dr = (np.zeros((n, 2)) for _ in range(3))
    rng = np.random.default_rng(101)
    K, C, H, HO = kick(False), snare(rng, False), [hat(rng) for _ in range(6)], hat(rng, True)
    nt = _synths()
    roots = [40, 40, 36, 38, 40, 43, 36, 35]
    ost = [0, 12, 0, 7, 0, 10, 12, 0, 0, 12, 0, 7, 3, 0, 10, 7]
    fifth = {35: [0, 12, 0, 7, 0, 10, 12, 0, 0, 12, 0, 7, 4, 0, 10, 7], 36: [0, 12, 0, 7, 0, 11, 12, 0, 0, 12, 0, 7, 4, 0, 11, 7], 38: [0, 12, 0, 7, 0, 10, 12, 0, 0, 12, 0, 7, 4, 0, 10, 7], 43: [0, 12, 0, 7, 0, 11, 12, 0, 0, 12, 0, 7, 4, 0, 11, 7]}
    kicks = []
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            r, sec = roots[i % 8], i // 8
            seq = fifth.get(r, ost)
            for k in range(16):
                if k % 4:                            # बास हर ठोकर के बीच में
                    place(bass, t0 + k * .25 * b, nt(r, .22 * b, 1000, 160, 16), .5 if k % 4 == 2 else .34)
                op = [1500, 2100, 2700, 1800, 3200][sec]
                s = nt(r + 24 + seq[k], .22 * b, op, 320, 18, 'saw')
                g = .23 if k % 3 == 0 else .13
                place(plk, t0 + k * .25 * b, s, g, .45 * (-1) ** (k // 2))
                place(plk, t0 + (k * .25 + .5) * b, s, g * .28, -.7 * (-1) ** (k // 2))
            for k in range(4):
                place(dr, t0 + k * b, K, 1.0)
                kicks.append(t0 + k * b)
                place(dr, t0 + (k + .5) * b, HO, .22, .2)
            for k in (1, 3):
                place(dr, t0 + k * b, C, .46)
            for k in range(16):
                if sec % 2 or sec == 4 or k % 4 == 2:
                    place(dr, t0 + k * .25 * b, H[k % 6], .08, -.3)
            if i % 8 == 7:                           # मोड़ से पहले छोटी दौड़
                for k in range(8, 16):
                    place(dr, t0 + k * .25 * b, C, .12 + .025 * (k - 8))
    x = duck(bass * .6 + reverb(plk, .9, .18) * 1.2, kicks, .6, .19)
    return x + reverb(dr, .6, .1) * .42, L


def final_round():
    """आख़िरी राउंड (138 BPM, Cm): नगाड़े, तेज़ हाई-हैट, धीरे-धीरे बढ़ता तनाव"""
    b = 60 / 138
    bars = 40
    L = bars * 4 * b
    n = int(2 * L * SR)
    bass, plk, dr, tk = (np.zeros((n, 2)) for _ in range(4))
    rng = np.random.default_rng(111)
    K, C, H = kick(False), snare(rng, False), [hat(rng) for _ in range(6)]
    TB, TS = taiko(rng), taiko(rng, False)
    nt = _synths()
    st = Part(48, 112, .5)
    roots = [36, 36, 32, 31]
    tri = {36: [0, 3, 7], 32: [0, 4, 7], 31: [0, 4, 7]}
    kicks = []
    for off in twice(L):
        for i in range(bars):
            t0 = off + i * 4 * b
            r, sec = roots[i % 4], min(3, i // 10)
            lift = (i % 10) / 10
            for k in range(8):
                place(bass, t0 + k * .5 * b, nt(r, .4 * b, 850 + 500 * lift, 150, 13), .52 if k % 2 == 0 else .38)
            for k in range(8):                       # छोटे तार, ऊपर-नीचे
                m = r + 24 + tri[r][[0, 1, 2, 1, 0, 2, 1, 2][k]]
                st.note(t0 + k * .5 * b, .28 * b, m, 74 + int(14 * lift) + (10 if k % 4 == 0 else 0), .003, 3)
                if sec >= 2:
                    place(plk, t0 + (k * .5 + .25) * b, nt(m + 12, .2 * b, 2300, 320, 18), .15, .5 * (-1) ** k)
            for t, g in ((0, .9), (1.5, .55), (2.5, .7)):
                place(tk, t0 + t * b, TB if t == 0 else TS, g)
            if sec:
                for t in (3, 3.5):
                    place(tk, t0 + t * b, TS, .5)
                for k in range(4):
                    place(dr, t0 + k * b, K, .8)
                    kicks.append(t0 + k * b)
                for k in (1, 3):
                    place(dr, t0 + k * b, C, .38)
            for k in range(16):
                place(dr, t0 + k * .25 * b, H[k % 6], (.10 if k % 4 else .17) + .05 * lift, .25 * (-1) ** k)
    s = fit(st.render(2 * L), 2 * L + 1 / SR)[:n]
    x = duck(bass * .38 + reverb(s, 1.2, .25) * 2.3 + reverb(plk, .9, .2) * 1.3, kicks, .4, .18)
    return x + reverb(tk, 1.2, .2) * .3 + reverb(dr, .6, .1) * .42, L


TUNES = {'1_lofi_keys': lofi_keys, '2_lofi_guitar': lofi_guitar, '3_deep_focus': deep_focus, '4_soft_piano': soft_piano, '5_bansuri': bansuri, '6_sitar': sitar, '7_cinematic': cinematic, '8_pulse': pulse, '9_ticktick': ticktick, '10_duel': duel, '11_final_round': final_round}


def master(x, L):
    """दूसरा फेरा काटें, नीचे की गड़गड़ाहट हटाएँ, −18 LUFS के आसपास (K-भार का सरल रूप), चोटी −1.5 dB"""
    n = int(L * SR)
    x = fit(x, 2 * L + 2 / SR)
    x = sosfiltfilt(butter(2, 45, 'high', fs=SR, output='sos'), x, axis=0)
    # फ़ोन का छोटा स्पीकर: बहुत नीचे का बल घटाएँ, ऊपर की चमक थोड़ी बढ़ाएँ
    x = x - .45 * sosfiltfilt(butter(1, 130, 'low', fs=SR, output='sos'), x, axis=0) + 1.1 * sosfiltfilt(butter(1, 2200, 'high', fs=SR, output='sos'), x, axis=0)
    # जोड़: आख़िरी 0.25 s उसी आवाज़ में घुले जो दूसरे फेरे की शुरुआत से ठीक पहले थी
    m = int(.25 * SR)
    g = np.linspace(0, 1, m)[:, None]
    x[2 * n - m:2 * n] = x[2 * n - m:2 * n] * (1 - g) + x[n - m:n] * g
    x = x[n:2 * n]
    k = filt(filt(x, 'high', 60), 'high', 60) + .58 * filt(x, 'high', 1700)
    blocks = [(k[i:i + SR * 2 // 5] ** 2).mean(axis=0).sum() for i in range(0, len(k) - SR // 2, SR // 10)]
    blocks = np.array([v for v in blocks if v > 1e-9])
    blocks = blocks[blocks > blocks.mean() / 10]
    x = x * 10 ** ((-18 - (-0.691 + 10 * np.log10(blocks.mean()))) / 20)
    top = 10 ** (-1.5 / 20)
    knee = .6 * top
    a = np.abs(x)
    return np.where(a > knee, np.sign(x) * (knee + (top - knee) * np.tanh((a - knee) / (top - knee))), x)


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[2:] or TUNES:
        x, L = TUNES[name]()
        y = master(x, L)
        from scipy.io import wavfile
        wavfile.write(out / f'{name}.wav', SR, (y * 32767).astype(np.int16))
        seam = np.abs(y[0] - y[-1]).max()
        print(f'{name}: {L:.1f} s, peak {np.abs(y).max():.2f}, seam {seam:.4f}', flush=True)


if __name__ == '__main__':
    main()
