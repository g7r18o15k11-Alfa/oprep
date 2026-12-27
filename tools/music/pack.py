"""धुन को ऐप की छोटी फ़ाइल में: python3 pack.py <धुन.wav> <out.oma>

ऐप का संगीत-चालक (LayerMixer) 22,050 Hz mono PCM माँगता है, इसलिए यहाँ वही बनाकर 4-bit ADPCM में दबाते हैं
(16-bit से चौथाई जगह; खोलने का काम Dart में, किसी decoder पर निर्भर नहीं)।
प्रारूप: "OMA1" · uint32 नमूने · हर 1024 नमूनों का खंड = int16 पहला मान, uint8 सूचकांक, uint8 0, 512 बाइट।
"""
import struct
import sys

import numpy as np
from scipy.io import wavfile
from scipy.signal import resample_poly

STEP = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
IDX = [-1, -1, -1, -1, 2, 4, 6, 8]
BLOCK = 1024


def encode(pcm):
    out = bytearray(b'OMA1' + struct.pack('<I', len(pcm)))
    rec = np.zeros(len(pcm), dtype=np.int32)
    idx = 0
    for b in range(0, len(pcm), BLOCK):
        x = [int(v) for v in pcm[b:b + BLOCK]]
        x += [x[-1]] * (BLOCK - len(x))
        p = x[0]
        out += struct.pack('<hBB', p, idx, 0)
        nib = []
        for i, v in enumerate(x):
            st = STEP[idx]
            d = v - p
            c = 8 if d < 0 else 0
            d = abs(d)
            q = st >> 3
            if d >= st:
                c |= 4; d -= st; q += st
            if d >= st >> 1:
                c |= 2; d -= st >> 1; q += st >> 1
            if d >= st >> 2:
                c |= 1; q += st >> 2
            p = max(-32768, min(32767, p - q if c & 8 else p + q))
            idx = max(0, min(88, idx + IDX[c & 7]))
            nib.append(c)
            if b + i < len(rec):
                rec[b + i] = p
        out += bytes(nib[k] | nib[k + 1] << 4 for k in range(0, BLOCK, 2))
    return bytes(out), rec


def main():
    sr, x = wavfile.read(sys.argv[1])
    x = x.mean(axis=1).astype(np.float64)
    n = len(x)
    # लूप के जोड़ पर filter का किनारा न सुनाई दे: दोनों ओर उसी लूप का टुकड़ा जोड़कर बदलें
    pad = 4410
    y = resample_poly(np.concatenate([x[-pad:], x, x[:pad]]), 1, 2)[pad // 2: pad // 2 + n // 2]
    pcm = np.clip(np.round(y), -32768, 32767).astype(np.int32)
    data, rec = encode(pcm)
    open(sys.argv[2], 'wb').write(data)
    err = rec - pcm
    snr = 10 * np.log10((pcm.astype(float) ** 2).mean() / (err.astype(float) ** 2).mean())
    print(f'{len(pcm)} samples, {len(data) / 1024:.0f} KB, SNR {snr:.1f} dB')


if __name__ == '__main__':
    main()
