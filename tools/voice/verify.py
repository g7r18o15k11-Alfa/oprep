#!/usr/bin/env python3
"""Speech-to-text check of every voice clip -> tools/voice/VERIFY.md

  pip install --break-system-packages faster-whisper
  python3 -I tools/voice/verify.py [--model medium] [--only hi/today ...]

Transcribes app/assets/voice/<lang>/<id>.mp3 (CPU, int8; hi with language="hi", en with "en") and compares it
with the script text (tools/voice/scripts.json) by normalized word error rate. Normalization: lower case,
punctuation removed, nukta removed, chandrabindu = anusvara, hyphenated letter-names joined (ओ-प्रेप = ओप्रेप),
a few spelling variants and Latin acronyms mapped (see EQUIV). Fails (exit 1) if any clip has WER > 15 % or is
longer than 25 s. Two numbers: `strict` (exact normalized words) and `WER` = the pass criterion, where a word also
counts as right if it differs only by Hindi STT spelling noise (ी/ि, ू/ु, ण/न, missing anusvara …; character
similarity ≥ 0.67). Clips that pass still get a human look at the transcript for brand words and meaning.
"""
import argparse, difflib, json, os, re, subprocess, sys, unicodedata
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.join(ROOT, 'tools', 'voice')
ASSETS = os.path.join(ROOT, 'app', 'assets', 'voice')

# both sides are mapped to the right-hand form (same word, different spelling / script)
EQUIV = {
    'ये': 'यह', 'वो': 'वह', 'mcq': 'एमसीक्यू', 'mcqs': 'एमसीक्यू', 'gps': 'जीपीएस', 'oprep': 'ओप्रेप', 'op': 'ओपी',
    'alfa': 'अल्फा', 'alpha': 'अल्फा', 'google': 'गूगल', 'six': '6', 'ten': '10', 'twenty': '20', 'sixty': '60', 'two': '2',
    'practise': 'practice', 'percent': '%',
}
# हिंदी पाठ में STT कभी अंग्रेज़ी शब्द/अंक रोमन में लिखता है — उसी शब्द का देवनागरी रूप
HI_LATIN = {
    'study': 'स्टडी', 'notes': 'नोट्स', 'test': 'टेस्ट', 'academy': 'एकेडमी', 'prep': 'प्रेप', 'o': 'ओ', 'one': 'वन', 'liner': 'लाइनर',
    'self': 'सेल्फ', 'room': 'रूम', 'app': 'ऐप', '60': 'साठ', '10': 'दस', '6': 'छह', '2': 'दो', '20': 'बीस',
}
# पूरे पाठ में पहले से (दोनों ओर)
PRE = {'A-': 'एमाइनस', 'A+': 'एप्लस', 'ए-माइनस': 'एमाइनस', 'ए-प्लस': 'एप्लस', 'p.m.': 'pm', 'P.M.': 'pm'}


def norm(text, lang):
    for a_, b_ in PRE.items():
        text = text.replace(a_, f' {b_} ')
    t = text.lower().replace('\u093c', '').replace('\u0901', '\u0902')  # nukta, chandrabindu
    t = t.replace("’", "'").replace('%', ' percent ')
    t = re.sub(r"(?<=\S)-(?=\S)", '', t)  # join hyphenated: ओ-प्रेप, जी-पी-एस, o-prep, one-liners
    # विराम/चिह्न हटाएँ (देवनागरी मात्राएँ Mn/Mc हैं — \w उन्हें नहीं पकड़ता, इसलिए unicodedata से)
    t = ''.join(ch if ch == "'" or not unicodedata.category(ch)[0] in 'PS' else ' ' for ch in t)
    t = t.replace("'s", 's').replace("'", '')
    words = [EQUIV.get(w, w) for w in t.split()]
    if lang == 'hi':
        words = [HI_LATIN.get(w, w) for w in words]
    return [EQUIV.get(w, w) for w in words]


def loose(w):
    # STT की वर्तनी-भिन्नता (उच्चारण नहीं): ी/ि, ू/ु, ऊ/उ, ई/इ, ण/न, ष/श, ै/े, ौ/ो, ॉ/ो, बिंदु/विसर्ग/हलंत हटाकर
    for x, y in (('ी', 'ि'), ('ू', 'ु'), ('ऊ', 'उ'), ('ई', 'इ'), ('ऐ', 'ए'), ('औ', 'ओ'), ('ऑ', 'ओ'), ('ण', 'न'), ('ष', 'श'), ('ै', 'े'),
                 ('ौ', 'ो'), ('ॉ', 'ो'), ('ृ', 'रि'), ('ं', ''), ('ः', ''), ('्', '')):
        w = w.replace(x, y)
    return w


def same(r, h, fuzzy):
    if r == h:
        return True
    if not fuzzy:
        return False
    a, b = loose(r), loose(h)
    return a == b or difflib.SequenceMatcher(None, a, b).ratio() >= 0.67


def wer(ref, hyp, fuzzy=False):
    """शब्द-स्तर edit distance ÷ ref शब्द। fuzzy में एक शब्द का दो में टूटना (सब से = सबसे, लीडर बोर्ड) भी सही।"""
    n, m = len(ref), len(hyp)
    D = [[0] * (m + 1) for _ in range(n + 1)]
    for i in range(n + 1):
        D[i][0] = i
    for j in range(m + 1):
        D[0][j] = j
    for i in range(1, n + 1):
        for j in range(1, m + 1):
            v = min(D[i - 1][j] + 1, D[i][j - 1] + 1, D[i - 1][j - 1] + (not same(ref[i - 1], hyp[j - 1], fuzzy)))
            if fuzzy and j > 1 and same(ref[i - 1], hyp[j - 2] + hyp[j - 1], True):
                v = min(v, D[i - 1][j - 2])
            if fuzzy and i > 1 and same(ref[i - 2] + ref[i - 1], hyp[j - 1], True):
                v = min(v, D[i - 2][j - 1])
            D[i][j] = v
    return D[n][m] / max(1, n)


# स्क्रिप्ट/क्लिप बदलें तो यह भी देखकर बदलें (शब्द-स्तर के अंतर हाथ से जाँचे गए)
REVIEW = """Checked word by word (4 Dec 2026, Ananya v3). Brand words and button names come through right: ओ-प्रेप ("O Prep"/"ओ प्रैप"),
अल्फ़ा एकेडमी ("Alpha Academy"/"अल्फा अकाडमी"), किशनगंज, एम-सी-क्यू ("MCQ"), जी-पी-एस ("GPS"), कॉइन लूट, ओ-पी एसेंशियल किट
("ओपी असेंशियल किट"); English: "O-Prep", "Kishanganj" (STT splits it as "Kish and Ganj"), "6 pm".
Fixed during review: "हर नई स्क्रीन" and "नए छात्र" were heard as "हर नहीं स्क्रीन" / "नहीं छात्र" in both decodings — rephrased
("हर स्क्रीन पहली बार खुलने पर…", "शुरुआती छात्र सबसे पहले इसे करें") and regenerated (welcome_oprep, welcome_constable, menu).
Left as is (natural speech, not wrong): "अब तक" sounds close to "अप तक" (leaderboard; the label on screen is "अब तक"),
"छह" is said "छै" (standard), छ/ढ़ are softly aspirated ("चात्र", "पड़ें"), "अंत" once heard as "अंथ".
"बिहार" (welcome_constable) is written "भिहार" by whisper medium but "बिहार" by whisper small on the same test audio — a breathy
b, not a wrong word; writing it in Latin ("Bihar") gave the same audio, so the Devanagari text stays.
"""

# दो decoding (दोनों beam 5): सादा, और VAD से वाक्यों में बाँटकर
MODES = {
    'plain': dict(beam_size=5, condition_on_previous_text=False),
    'vad': dict(beam_size=5, condition_on_previous_text=False, vad_filter=True, vad_parameters={'min_silence_duration_ms': 250},
                repetition_penalty=1.05, no_repeat_ngram_size=4),
}


def load(p):
    raw = subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-i', p, '-f', 's16le', '-ac', '1', '-ar', '16000', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.int16).astype(np.float32) / 32768.0


def dur(p):
    return float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', p], capture_output=True, text=True).stdout)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--model', default='medium')
    ap.add_argument('--only', nargs='*')
    ap.add_argument('--cache', default='/home/claude/out/voice/stt_cache.json')
    a = ap.parse_args()
    from faster_whisper import WhisperModel
    clips = json.load(open(os.path.join(HERE, 'scripts.json'), encoding='utf8'))['clips']
    cache = json.load(open(a.cache, encoding='utf8')) if os.path.exists(a.cache) else {}
    model = None
    rows, bad = [], 0
    for c in clips:
        for lang in ('hi', 'en'):
            k = f"{lang}/{c['id']}"
            p = os.path.join(ASSETS, k + '.mp3')
            st = os.stat(p)
            sig = f"{st.st_size}:{int(st.st_mtime)}:{a.model}"
            e = cache.get(k) if cache.get(k, {}).get('sig') == sig else {'sig': sig}
            for mode in MODES:
                if mode not in e and (a.only is None or k in a.only):
                    model = model or WhisperModel(a.model, device='cpu', compute_type='int8', cpu_threads=2)
                    segs, _ = model.transcribe(load(p), language=lang, **MODES[mode])
                    e[mode] = ' '.join(s.text.strip() for s in segs)
                    cache[k] = e
                    json.dump(cache, open(a.cache, 'w', encoding='utf8'), ensure_ascii=False, indent=1)
                    print('stt', mode, k, e[mode], flush=True)
            ref_w = norm(c[lang], lang)
            # दो अलग decoding: कभी-कभी whisper ख़ुद कुछ हिस्सा छोड़ देता है (बिना VAD "।।।" दोहराव, VAD में आख़िरी वाक्य)।
            # उच्चारण की ग़लती दोनों में दिखेगी — इसलिए दोनों में से बेहतर।
            best = min(((wer(ref_w, norm(e.get(m, ''), lang), fuzzy=True), wer(ref_w, norm(e.get(m, ''), lang)), m) for m in MODES))
            w, strict, mode = best
            d = dur(p)
            ok = w <= 0.15 and d <= 25
            bad += not ok
            rows.append((k, d, strict, w, ok, f"[{mode}] {e.get(mode, '')}"))
    with open(os.path.join(HERE, 'VERIFY.md'), 'w', encoding='utf8') as f:
        f.write('# Voice guide — speech-to-text check\n\n')
        f.write(f'faster-whisper `{a.model}` (CPU, int8, beam 5; two decodings — plain and VAD-segmented — and the better one counts, because whisper itself sometimes drops a sentence in one of them), hi → language="hi", en → language="en". WER = normalized word error rate '
                'against `scripts.json` (see `verify.py` for the normalization: script/Latin variants, numbers, a word split in two, and '
                'Hindi STT spelling noise such as ी/ि, ण/न, missing anusvara count as the same word). `strict` = the same without that '
                'fuzzy matching (exact normalized words) — high for Hindi only because the STT spells Hindi loosely. '
                'Pass = WER ≤ 15 % and duration ≤ 25 s.\n\n')
        f.write(f"Clips: {len(rows)} · passed: {len(rows) - bad} · longest: {max(r[1] for r in rows):.1f} s · "
                f"total size: {sum(os.path.getsize(os.path.join(ASSETS, r[0] + '.mp3')) for r in rows) / 1024:.0f} KB\n\n")
        f.write('| clip | duration (s) | WER | strict | pass | transcript (STT) |\n|---|---:|---:|---:|:---:|---|\n')
        for k, d, strict, w, ok, hyp in rows:
            f.write(f"| {k} | {d:.1f} | {w * 100:.1f} % | {strict * 100:.1f} % | {'✓' if ok else '✗'} | {hyp.replace('|', '/')} |\n")
        f.write('\n## Manual review of the transcripts\n\n' + REVIEW)
    print(f'{len(rows) - bad}/{len(rows)} pass')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
