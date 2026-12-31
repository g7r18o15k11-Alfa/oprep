"""Own start and finish sounds, computed from sine waves and noise (no recording, nobody's rights). Run: python3 tool/sounds/make.py"""
import wave, pathlib, numpy as np
R = 22050; out = pathlib.Path(__file__).parents[2] / 'assets/sounds'; rnd = np.random.default_rng(7)
t = lambda s: np.arange(int(R * s)) / R
def low(x, hz):
    f = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 4), len(x))
def save(name, x, peak):
    n = int(R * .02); x = x.copy(); x[-n:] *= np.linspace(1, 0, n)
    x = x / np.abs(x).max() * peak
    with wave.open(str(out / name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype('<i2').tobytes())
# beep: an electronic starter's tone
x = t(.18); e = np.minimum(1, x / .004) * np.exp(-x * 9)
save('beep.wav', (np.sin(2*np.pi*880*x) + .3*np.sin(2*np.pi*1760*x)) * e, .6)
# gun: sharp crack, body, low thump and the echo of an open ground
x = t(1.3); n = rnd.standard_normal(len(x))
dry = n*np.exp(-x*190)*1.6 + low(n, 2400)*np.exp(-x*32)*1.5 + np.sin(2*np.pi*(62*x + 5*(1-np.exp(-x*28))))*np.exp(-x*20)*1.3
wet = dry.copy()
for d, g, f in ((.11, .30, 1500), (.21, .20, 1000), (.34, .13, 700), (.52, .08, 500)):
    k = int(d*R); wet[k:] += low(dry, f)[:-k]*g
save('gun.wav', np.tanh(wet*1.5), .97)
# finish: three rising bells
x = t(1.2); y = np.zeros_like(x)
for at, f in ((0, 784), (.13, 988), (.26, 1319)):
    k = int(at*R); u = x[:len(x)-k]
    y[k:] += (np.sin(2*np.pi*f*u) + .45*np.sin(2*np.pi*2*f*u)*np.exp(-u*6) + .2*np.sin(2*np.pi*3.01*f*u)*np.exp(-u*12)) * np.minimum(1, u/.003)*np.exp(-u*5)
save('finish.wav', y, .7)
