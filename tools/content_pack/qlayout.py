"""सुमेलन (match-the-following) प्रश्न-पाठ से दो सूचियाँ निकालना — build.py के लिए।

यही algorithm ऐप में भी है (app/lib/content/qlayout.dart, runtime fallback)। दोनों में बदलाव साथ करें;
app/test/qlayout_test.dart pack के हर `ml`/`mle` को Dart parser से फिर बनाकर मिलाता है।

नियम: अनुमान नहीं। जो पाठ साफ़ न टूटे (लेबल अधूरे/दोहराए, विकल्प-कूट सूची से मेल न खाएँ, दो तरह से टूट सके)
उसका `ml` नहीं बनता — ऐप मूल पाठ (पंक्ति-विराम सहित) दिखाता है।

लौटाता है: ('ok', layout) | ('ambiguous', reason) | ('failed', reason)
layout = {s: stem, h1, h2, l1: [[label, text]...], l2: [[label, text]...], t: tail}   (h1/h2/t ख़ाली हों तो नहीं)
"""
import re

FAMILIES = {
    'UL': ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'],
    'LL': ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h'],
    'PQ': ['P', 'Q', 'R', 'S', 'T', 'U'],
    'WX': ['W', 'X', 'Y', 'Z'],
    'NUM': ['1', '2', '3', '4', '5', '6', '7', '8', '9'],
    'ROM': ['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii'],
    'ROMU': ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII'],
    'HI': ['क', 'ख', 'ग', 'घ', 'ङ', 'च'],
}
FAMILY_ORDER = ['UL', 'LL', 'PQ', 'NUM', 'ROM', 'ROMU', 'HI', 'WX']
_LABEL_ANY = r'(?:[A-Za-z]|[1-9]|[ivxIVX]{1,4}|[कखगघङच])'
# विकल्प-कूट की एक जोड़ी: "A-2", "(a) - (iii)", "1→C", "i: Q"
_PAIR = re.compile(r'(?<![A-Za-z0-9])\(?(' + _LABEL_ANY + r')\)?\s*[-–—→:]\s*\(?(' + _LABEL_ANY + r')\)?(?![A-Za-z0-9])')
_BARE_TOKEN = re.compile(r'(?<![A-Za-z0-9])\(?(' + _LABEL_ANY + r')\)?(?![A-Za-z0-9])')
_BARE = re.compile(r'^[\s,;()0-9ivxIVXA-Za-d\-]+$')

_PRE = r'(?:^|(?<=[\s;:,—–|]))'
_HDR_WORD = r'(?:सूची|स्तंभ|स्तम्भ|कॉलम|कालम|समूह|list|column|group)'
_HDR1_TAIL = r'\s*[-–]?\s*(?:I|1|A|अ|१|एक)(?![A-Za-z0-9])(?:\s*\([^()\n]{1,60}\))?\s*[:：\-–]?\s*'
_HDR2_TAIL = r'\s*[-–]?\s*(?:II|2|B|ब|२|दो)(?![A-Za-z0-9])(?:\s*\([^()\n]{1,60}\))?\s*[:：\-–]?\s*'
_HDR1_LINE = re.compile(r'^' + _HDR_WORD + _HDR1_TAIL + r'$', re.I)
_HDR2_LINE = re.compile(r'^' + _HDR_WORD + _HDR2_TAIL + r'$', re.I)
_HDR1_END = re.compile(_HDR_WORD + _HDR1_TAIL + r'$', re.I)
_HDR2_END = re.compile(_HDR_WORD + _HDR2_TAIL + r'$', re.I)
_HDR_PAIR_END = re.compile(r'(' + _HDR_WORD + _HDR1_TAIL + r')\s+(' + _HDR_WORD + _HDR2_TAIL + r')$', re.I)
# किसी सूची-आइटम में सूची-शीर्षक दिखे = ग़लत टूटा
_HDR_ANY = re.compile(r'(?:सूची|स्तंभ|स्तम्भ|कॉलम|list|column)\s*[-–]?\s*(?:I{1,2}|1|2)(?![A-Za-z0-9])', re.I)
# सूची के बाद की पंक्ति (एक ही पंक्ति में हो तो इन्हीं शब्दों से पहचानें)
_TAIL_INLINE = re.compile(
    r'(?:कूट\s*[:：ः\-–]|कूट\s+A\s+B|नीचे\s+दि|निम्नलिखित\s+में\s+से|इनमें\s+से|उपर्युक्त|उपरोक्त|which\s+of\s+the|दिए\s+गए\s+कूट|सही\s+(?:उत्तर|कूट|मिलान|विकल्प|सुमेलन)|codes?\s*:|select\s+the\s+correct|choose\s+the\s+correct|use\s+the\s+code)',
    re.I)
_SEP_STRIP = ' \t\n;,—–-:|→/'
_MAX_ITEM = 160
# "… आयरन। रोग: " / "… कावेरी; सहायक नदी: " — विराम के बाद छोटा शीर्षक और ":"
_INLINE_HDR = re.compile(r'^(.*[।.;,?])\s*([^।.;,:：?\n]{1,30}?)\s*[:：]\s*$', re.S)
_INLINE_HDR1 = re.compile(r'^(.*[।.;,?:：])\s*([^।.;,:：?\n]{1,25}?)\s*[:：]\s*$', re.S)
_NOT_HDR = re.compile(r'(?:कीजिए|कीजिये|करें|करे|मिलाइए|match|following|निम्न)', re.I)
# टूटा पाठ (PDF के कॉलम आपस में मिले): English आइटम "… of the" जैसे अधूरे शब्द पर ख़त्म
_BROKEN = re.compile(r'(?:\s|^)(?:the|of|an|to|in|for|and|with|by|or)$')
# प्रश्न-वाक्य परसर्ग पर ख़त्म ("… पश्च दृश्य के") = सूची का पाठ बीच में घुसा
_BROKEN_STEM = re.compile(r'(?:\s|^)(?:के|की|का|में|से|को|पर|लिए|the|of|an|to|in|for|with|by)$')


def _marker(label: str) -> re.Pattern:
    e = re.escape(label)
    return re.compile(_PRE + r'(?:\(' + e + r'\)\s*|' + e + r'[.)]\s+)')


_MARKERS = {lab: _marker(lab) for fam in FAMILIES.values() for lab in fam}


def _seq(text: str, fam: str, start: int, end: int):
    """[(start, end, label)] — लेबल क्रम से (1, 2, 3 …), हर एक पिछले के बाद पहली बार"""
    out, cur = [], start
    for lab in FAMILIES[fam]:
        m = _MARKERS[lab].search(text, cur, end)
        if not m:
            break
        out.append((m.start(), m.end(), lab))
        cur = m.end()
    return out


def _count(text: str, lab: str, start: int, end: int) -> int:
    return sum(1 for _ in _MARKERS[lab].finditer(text, start, end))


def _clean(s: str) -> str:
    return re.sub(r'\s+', ' ', s.strip(_SEP_STRIP)).strip()


def _fam_of(labels: set):
    for f in FAMILY_ORDER:
        if labels and labels <= set(FAMILIES[f]):
            return f
    return None


def option_codes(options):
    """विकल्प-कूट: ('pair', [[(l, r)...] प्रति विकल्प]) | ('bare', [[tok...]]) | None"""
    if not options:
        return None
    pairs = [_PAIR.findall(o) for o in options]
    if all(len(p) >= 2 for p in pairs) and all(len(_PAIR.sub('', o).strip(' ,;.और and')) == 0 for o in options):
        return 'pair', pairs
    if all(_BARE.match(o) for o in options):
        toks = []
        for o in options:
            t = _BARE_TOKEN.findall(o)
            if re.fullmatch(r'\s*[1-9]{2,9}\s*', o):  # "2143"
                t = list(o.strip())
            toks.append(t)
        if all(len(t) >= 2 for t in toks):
            return 'bare', toks
    return None


def _candidates(codes):
    """(f1, f2) जोड़ियाँ — विकल्प-कूट से पता हो तो वही, वरना सब"""
    all_pairs = [(a, b) for a in FAMILY_ORDER for b in FAMILY_ORDER if a != b]
    if not codes:
        return all_pairs
    kind, data = codes
    if kind == 'pair':
        f1 = _fam_of({l for p in data for l, _ in p})
        f2 = _fam_of({r for p in data for _, r in p})
        if f1 and f2 and f1 != f2:
            return [(f1, f2)]
        if f1 and f2:
            return []
        return all_pairs
    f2 = _fam_of({t for ts in data for t in ts})
    return [(a, f2) for a in FAMILY_ORDER if a != f2] if f2 else all_pairs


def _split_tail(raw: str):
    """आख़िरी आइटम का पाठ → (आइटम, tail)"""
    lines = raw.split('\n')
    first = lines[0]
    rest = '\n'.join(lines[1:]).strip()
    m = _TAIL_INLINE.search(first)
    if m and m.start() > 0:
        rest = (first[m.start():] + ('\n' + rest if rest else '')).strip()
        first = first[:m.start()]
    return first, rest


def _header_before(pre: str):
    """सूची-I से पहले का पाठ → (stem, h1)"""
    body = pre.rstrip()
    if not body:
        return '', None
    lines = body.split('\n')
    last = lines[-1].strip()
    stem_lines = lines[:-1]
    if _HDR1_LINE.match(last):
        return '\n'.join(stem_lines).strip(), last
    if len(stem_lines) >= 1 and last.endswith((':', '：')) and len(last) <= 60 and not _TAIL_INLINE.search(last):
        return '\n'.join(stem_lines).strip(), last
    m = _HDR1_END.search(last)
    if m and m.start() > 0 and last[:m.start()].strip():
        return '\n'.join(stem_lines + [last[:m.start()]]).strip(), last[m.start():]
    m = _INLINE_HDR1.match(last)
    if m and m.group(1).strip() and not _NOT_HDR.search(m.group(2)):
        return '\n'.join(stem_lines + [m.group(1)]).strip(), m.group(2)
    return body.strip(), None


def _header_pair_before(pre: str):
    """पंक्ति-जोड़ी रूप: "सूची-I   सूची-II" एक पंक्ति में → (stem, h1, h2)"""
    body = pre.rstrip()
    lines = body.split('\n') if body else ['']
    last = lines[-1].strip()
    m = _HDR_PAIR_END.search(last)
    if m:
        return '\n'.join(lines[:-1] + [last[:m.start()]]).strip(), m.group(1), m.group(2)
    stem, h1 = _header_before(pre)
    return stem, h1, None


def _split_header2(raw: str):
    """सूची-I के आख़िरी आइटम के पाठ से सूची-II का शीर्षक अलग: (आइटम, h2 | None) — None = साफ़ नहीं"""
    lines = [x for x in raw.split('\n')]
    first = lines[0]
    rest = [x.strip() for x in lines[1:] if x.strip()]
    if rest:
        h = ' '.join(rest)
        if len(h) > 60:
            return None
        return first, h
    m = _HDR2_END.search(first)
    if m and m.start() > 0:
        return first[:m.start()], first[m.start():]
    m = _INLINE_HDR.match(first)
    if m and m.group(1).strip(_SEP_STRIP):
        return m.group(1), m.group(2)
    return first, ''


def _hdr(h):
    if h is None:
        return None
    h = re.sub(r'\s+', ' ', h).strip().rstrip(':：-–').strip()
    return h or None


def _enrich(h, stem: str, second: bool):
    """शीर्षक सिर्फ़ "सूची-I" हो और प्रश्न में "सूची-I (योजना)" लिखा हो → "सूची-I (योजना)" """
    if not h or '(' in h:
        return h
    m0 = re.match(r'^' + _HDR_WORD + (_HDR2_TAIL if second else _HDR1_TAIL) + r'$', h, re.I)
    if not m0:
        return h
    m = re.search(re.escape(h) + r'\s*\(([^()\n]{1,40})\)', stem)
    return f'{h} ({m.group(1).strip()})' if m else h


def _try(text: str, f1: str, f2: str):
    n = len(text)
    s1 = _seq(text, f1, 0, n)
    if len(s1) < 2:
        return None
    first1 = s1[0][0]
    s2 = _seq(text, f2, first1, n)
    if len(s2) < 2:
        return None
    rows = len(s2) >= len(s1) and all(
        s1[i][0] < s2[i][0] < (s1[i + 1][0] if i + 1 < len(s1) else n) for i in range(len(s1)))
    if not rows:
        # सूची-II के आइटम में सूची-I जैसा अक्षर ("Robert E. Hall") — सूची-I वहीं तक
        s1 = [x for x in s1 if x[0] < s2[0][0]]
        if len(s1) < 2:
            return None
    if not rows:
        # खंड-रूप: पूरी सूची-I, फिर पूरी सूची-II
        for i, (_, _, lab) in enumerate(s1):
            if _count(text, lab, first1, s2[0][0]) != 1:
                return 'dup'
        for _, _, lab in s2:
            if _count(text, lab, s2[0][0], n) != 1:
                return 'dup'
        stem, h1 = _header_before(text[:first1])
        l1 = []
        for i, (a, b, lab) in enumerate(s1):
            if i + 1 < len(s1):
                raw = text[b:s1[i + 1][0]]
                h2 = None
            else:
                sp = _split_header2(text[b:s2[0][0]])
                if sp is None:
                    return 'garbled'
                raw, h2 = sp
            if '\n' in raw.strip():
                return 'garbled'
            l1.append([lab, _clean(raw)])
        l2 = []
        tail = ''
        for j, (a, b, lab) in enumerate(s2):
            if j + 1 < len(s2):
                raw = text[b:s2[j + 1][0]]
                if '\n' in raw.strip():
                    return 'garbled'
            else:
                raw, tail = _split_tail(text[b:])
            l2.append([lab, _clean(raw)])
    else:
        # पंक्ति-रूप: "a. x 1. y" हर पंक्ति में
        for _, _, lab in s1 + s2:
            if _count(text, lab, first1, n) != 1:
                return 'dup'
        stem, h1, h2 = _header_pair_before(text[:first1])
        l1, l2, tail = [], [], ''
        for i, (a, b, lab) in enumerate(s1):
            raw = text[b:s2[i][0]]
            if '\n' in raw.strip():
                return 'garbled'
            l1.append([lab, _clean(raw)])
        for j, (a, b, lab) in enumerate(s2):
            if j + 1 < len(s2):
                end = s2[j + 1][0]
                if j + 1 < len(s1):
                    end = s1[j + 1][0]
                raw = text[b:end]
                if '\n' in raw.strip():
                    return 'garbled'
            else:
                raw, tail = _split_tail(text[b:])
            l2.append([lab, _clean(raw)])
    return dict(s=stem.strip(), h1=_hdr(h1), h2=_hdr(h2), l1=l1, l2=l2, t=tail.strip())


def _valid(lay, codes) -> str | None:
    l1, l2 = lay['l1'], lay['l2']
    if len(l1) < 2 or len(l2) < len(l1) or len(l2) > len(l1) + 3:
        return 'counts'
    for _, t in l1 + l2:
        if not t or len(t) > _MAX_ITEM:
            return 'item_text'
        if _HDR_ANY.search(t):
            return 'header_in_item'
        if _BROKEN.search(t):
            return 'broken_text'
    if _BROKEN_STEM.search(lay['s']):
        return 'broken_text'
    if codes:
        k1 = {a.lower() for a, _ in l1}
        k2 = {a.lower() for a, _ in l2}
        kind, data = codes
        for opt in data:
            if kind == 'pair':
                if {a.lower() for a, _ in opt} != k1 or not {b.lower() for _, b in opt} <= k2:
                    return 'codes_mismatch'
            else:
                if len(opt) != len(l1) or not {b.lower() for b in opt} <= k2:
                    return 'codes_mismatch'
    return None


def parse_match(text: str | None, options=None):
    if not text or not text.strip():
        return 'failed', 'empty'
    text = text.replace('\r\n', '\n').replace('\r', '\n')
    codes = option_codes(options)
    cands = _candidates(codes)
    if not cands:
        return 'failed', 'codes_family'
    good, reasons = [], []
    for f1, f2 in cands:
        r = _try(text, f1, f2)
        if r is None:
            continue
        if isinstance(r, str):
            reasons.append(r)
            continue
        bad = _valid(r, codes)
        if bad:
            reasons.append(bad)
            continue
        if r not in good:
            good.append(r)
    if len(good) > 1:
        return 'ambiguous', 'two_readings'
    if not good:
        return ('ambiguous' if 'dup' in reasons else 'failed'), (reasons[0] if reasons else 'no_lists')
    lay = good[0]
    lay['h1'] = _enrich(lay['h1'], lay['s'], False)
    lay['h2'] = _enrich(lay['h2'], lay['s'], True)
    return 'ok', {k: v for k, v in lay.items() if v not in (None, '', [])}
