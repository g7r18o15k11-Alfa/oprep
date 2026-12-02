"""जुड़े तथ्य (connected facts) — हर प्रश्न के साथ 0–5 तथ्य, सिर्फ़ ALFA की अपनी सामग्री से।

स्रोत: उसी टॉपिक के वन-लाइनर और नोट्स (बिंदु + तालिका-पंक्तियाँ)। टॉपिक न हो तो उसी अध्याय के —
पर तब मज़बूत keyword-मेल ज़रूरी। कोई नया तथ्य नहीं लिखा जाता; सिर्फ़ markdown/★-वर्ष हटते हैं और
160 अक्षर से लंबा हो तो वाक्य-सीमा पर काटा जाता है।

रैंकिंग: प्रश्न + सही विकल्प + व्याख्या के tokens से साझा tokens का IDF-भार (नाम/संख्या/उत्तर-शब्द ज़्यादा)।
threshold से नीचे कुछ नहीं — 0–1 तथ्य बेहतर है, असंबंधित तथ्य नहीं।
"""
from __future__ import annotations

import math
import re
import unicodedata
from collections import Counter, defaultdict

MAX_FACTS = 5
MAX_LEN = 160

HI_STOP = set('''
का के की को में से पर है हैं था थे थी थीं हो होता होती होते हुआ हुई हुए और या एक यह वह ये वे इस उस इन उन किस किसे किसको किसने
कौन कौनसा कौन-सा कौन-सी कौनसी क्या कहाँ कहां कब कितने कितना कितनी कैसे निम्नलिखित निम्न इनमें उनमें सही गलत ग़लत असत्य सत्य
द्वारा लिए लिये तथा भी नहीं न जाता जाती जाते गया गई गए गये किया की कहा कहते कहलाता कहलाती जाने वाला वाली वाले रूप अपने अपनी
अपना सबसे अधिक कम बहुत सभी कुछ किसी जिस जिसे जिसका जिसकी जो सके सकता सकती सकते रहा रही रहे अन्य जैसे तक भारत भारतीय
प्रथम पहला पहली पहले होने वाले उत्तर प्रश्न विकल्प इनमें से कोई नही दोनों उपर्युक्त उपरोक्त बताइए बताएँ लिखिए ____ नाम मुख्य
प्रमुख संबंधित संबंध स्थित गयी हेतु ने ही तो बाद पूर्व वर्ष साल दिया देता देती दिये
'''.split())
EN_STOP = set('''
a an the of in on at to for from by with and or is are was were be been which what who whom whose where when how why
following correct incorrect true false not none all both above this that these those as it its into than then there their
also only most more less one first name called known
'''.split())

_dev_nukta = str.maketrans({'़': None})  # नुक़्ता हटाकर ज़/ज एक
NUM = re.compile(r'^\d+(\.\d+)?$')
TOKEN = re.compile(r'[0-9A-Za-zऀ-ॣ०-ॿ]+')


def norm_text(s: str) -> str:
    s = unicodedata.normalize('NFC', s or '')
    s = s.translate(_dev_nukta).replace('ँ', 'ं')
    return s.lower()


def tokens(s: str) -> list[str]:
    out = []
    for t in TOKEN.findall(norm_text(s)):
        if t in HI_STOP or t in EN_STOP:
            continue
        if len(t) < 2 and not t.isdigit():
            continue
        # हिंदी बहुवचन/विभक्ति के छोटे अंत (ओं, एँ, ों) — हल्का stemming
        if re.search(r'[ऀ-ॿ]', t) and len(t) > 4:
            t = re.sub(r'(ाओं|ियों|ों|ें|ाएँ|ाएं|एँ|एं)$', '', t)
        out.append(t)
    return out


YEAR_NOISE = re.compile(r'\s*★[^→—]*$|\s*★\s*[^\s,;]*(\s+\d{4})?|\((?:PYQ|पीवाईक्यू)[^)]*\)|\bPYQ\s*\d{4}\b')


_NOISE_PAREN = re.compile(r'\s*\(([^()]*)\)')
_NOISE_WORDS = re.compile(r'(प्रश्न|कुंजी|विकल्प|पूछा|PYQ|आयोग|छपा)')
_YEAR = re.compile(r'\b(19|20)\d{2}\b')
_NOISE_SENT = re.compile(r'(अगला संभावित|आयोग ने पूछा|विवादित|प्रश्न की कुंजी)')


def clean_fact(s: str) -> str:
    s = s.replace('**', '').replace('__', '')
    s = re.sub(r'`', '', s)
    s = YEAR_NOISE.sub('', s)

    # "(वन 2020)", "(मद्य 2022)", "(2021)", "(27 जुलाई 2025 के प्रश्न की कुंजी)" — परीक्षा-वर्ष शोर
    def paren(m):
        c = m.group(1).strip()
        if re.fullmatch(r'((वन|मद्य|PYQ|सिपाही|दरोगा|अग्नि)?\s*(19|20)\d{2}\s*[,;]?\s*)+', c):
            return ''
        if _YEAR.search(c) and _NOISE_WORDS.search(c):
            return ''
        return m.group(0)

    s = _NOISE_PAREN.sub(paren, s)
    # "2021 में विकल्प … थे।" जैसे वाक्य
    parts = re.split(r'(?<=[।])\s+|(?<=\.)\s+(?=[A-Z\u0900-\u097F])', s)
    parts = [p for p in parts if not ((_YEAR.search(p) and _NOISE_WORDS.search(p)) or _NOISE_SENT.search(p))]
    s = ' '.join(parts)
    s = re.sub(r'\s+([,;।.])', r'\1', s)
    s = re.sub(r'\s+', ' ', s).strip(' -•·;,')
    return s


# v0.3.6: "डॉ. ", "श्री. ", "ई.पू. ", "ए. पी. जे." जैसे संक्षेप वाक्य का अंत नहीं — पहले यहीं कटकर
# "…जैसे डॉ." वाले अधूरे तथ्य बनते थे (सिपाही में 44)।
ABBREV = {'डॉ', 'श्री', 'श्रीमती', 'सुश्री', 'सं', 'ई', 'पू', 'प्रो', 'वि', 'क्र', 'जन', 'स्व', 'मो', 'मु', 'ले', 'कं', 'लि',
          'Dr', 'Mr', 'Mrs', 'Ms', 'St', 'No', 'Prof', 'Jr', 'Sr', 'vs', 'etc', 'Govt', 'Ltd', 'Co', 'Inc', 'Rs', 'e', 'i', 'g'}


# एक-अक्षर वाले पर असली वाक्य-अंत वाले शब्द ("…होता है.")
SENT_END_WORDS = {'है', 'हैं', 'था', 'थी', 'थे', 'हो', 'गा', 'गी', 'गे', 'ना', 'ता', 'ती', 'ते', 'या', 'ये', 'यी', 'की', 'का', 'के', 'में', 'से'}


def is_abbrev_dot(s: str, i: int) -> bool:
    """s[i] == '.' — क्या यह संक्षेप/नाम-अक्षर का बिंदु है (वाक्य-अंत नहीं)?"""
    j = i
    while j > 0 and not s[j - 1].isspace() and s[j - 1] not in '.(':
        j -= 1
    tok = s[j:i]
    if tok in ABBREV:
        return True
    if tok in SENT_END_WORDS:
        return False
    letters = [c for c in tok if not unicodedata.category(c).startswith('M')]  # मात्रा/नुक़्ता छोड़कर
    return len(letters) == 1  # अकेला अक्षर = नाम का आद्याक्षर (ए. पी. जे., J. L.)


def last_sentence_dot(s: str) -> int:
    i = s.rfind('. ')
    while i > 0 and is_abbrev_dot(s, i):
        i = s.rfind('. ', 0, i)
    return i


def cap(s: str, n: int = MAX_LEN) -> str:
    if len(s) <= n:
        return s
    # पहले वाक्य-सीमा (।) पर, फिर शब्द-सीमा पर
    cut = s[:n]
    i = max(cut.rfind('।'), last_sentence_dot(cut))
    if i > n * 0.5:
        return cut[:i + 1].strip()
    j = cut.rfind(' ')
    return (cut[:j] if j > n * 0.5 else cut).rstrip(' ,;:—-') + '…'


class Fact:
    __slots__ = ('text', 'text_en', 'kind', 'topic', 'chapter', 'toks', 'tokset', 'qpart')

    def __init__(self, text, text_en, kind, topic, chapter):
        self.text, self.text_en, self.kind, self.topic, self.chapter = text, text_en, kind, topic, chapter
        self.toks = tokens(text)
        self.tokset = set(self.toks)
        # वन-लाइनर "प्रश्न? → उत्तर": प्रश्न-भाग अलग (प्रश्न दोहराने वाला तथ्य पहचानने को)
        m = re.split(r'\s[→—]\s', text, maxsplit=1)
        self.qpart = set(tokens(m[0])) if len(m) == 2 else set()


def note_facts(md: str, topic: str, chapter: str | None) -> list[Fact]:
    out = []
    header = None
    for line in md.splitlines():
        t = line.strip()
        if t.startswith('|'):
            cells = [c.strip() for c in t.strip('|').split('|')]
            if all(re.fullmatch(r':?-{2,}:?', c) or not c for c in cells):
                continue
            if header is None:
                header = cells
                continue
            pairs = [(h, c) for h, c in zip(header, cells) if c and h]
            if len(pairs) >= 2 and not any('प्रश्न के समय' in h or '?' in h or '?' in c for h, c in pairs):
                out.append(Fact(cap(clean_fact(' · '.join(f'{h}: {c}' for h, c in pairs))), None, 'note_table', topic, chapter))
            continue
        header = None
        m = re.match(r'^[-*•]\s+(.*)$', t)
        if not m:
            continue
        if 'प्रश्न के समय' in m.group(1):
            continue
        txt = clean_fact(m.group(1))
        if len(txt) < 25 or '?' in txt:
            continue
        out.append(Fact(cap(txt), None, 'note', topic, chapter))
    return out


def oneliner_fact(o: dict) -> Fact | None:
    raw = o.get('text_hi') or ''
    if 'प्रश्न के समय' in raw:  # पदधारी-तालिका: परीक्षा-वर्ष वाले बदलते तथ्य
        return None
    txt = clean_fact(raw)
    if len(txt) < 15:
        return None
    # सवाल-रूप वन-लाइनर तभी जब उसका उत्तर साथ हो ("? → उत्तर" / "? — उत्तर"); बिना उत्तर का सवाल नहीं
    if '?' in txt and not re.search(r'\?\s*[→—]\s*\S', txt):
        return None
    en = o.get('text_en')
    return Fact(cap(txt), cap(clean_fact(en)) if en else None, 'oneliner', o.get('topic'), o.get('chapter'))


# विषय जहाँ "जुड़े तथ्य" अर्थ नहीं रखते: गणना/तर्क (दूसरे सवाल-जवाब), भाषा-व्याकरण (दूसरे शब्दों के पर्याय)
NO_FACT_SUBJECTS = {'maths', 'math', 'reasoning', 'hindi', 'english', 'computer_maths'}
MATCH_CODE = re.compile(r'^\s*[A-Da-d]\s*[-–]\s*\(?[0-9ivx]+')


def wants_facts(subject: str, answer_text: str) -> bool:
    if subject in NO_FACT_SUBJECTS:
        return False
    if MATCH_CODE.match(answer_text or ''):  # सुमेलन — व्याख्या पहले से हर जोड़ी देती है
        return False
    return True


class FactIndex:
    def __init__(self, facts: list[Fact], corpus_docs: list[list[str]]):
        self.by_topic = defaultdict(list)
        self.by_chapter = defaultdict(list)
        seen = set()
        for f in facts:
            key = norm_text(re.sub(r'\W+', '', f.text))
            if key in seen or not f.tokset:
                continue
            seen.add(key)
            if f.topic:
                self.by_topic[f.topic].append(f)
            if f.chapter:
                self.by_chapter[f.chapter].append(f)
        df = Counter()
        n = 0
        for d in corpus_docs + [f.toks for f in facts]:
            n += 1
            df.update(set(d))
        self.n = max(n, 1)
        self.df = df

    def idf(self, t: str) -> float:
        w = math.log((self.n + 1) / (self.df.get(t, 0) + 1)) + 0.5
        if NUM.match(t):
            w *= 1.5  # संख्या/वर्ष — पक्का जुड़ाव
        elif re.match(r'^[a-z]', t):
            w *= 1.2  # अंग्रेज़ी शब्द अक्सर तकनीकी नाम
        return w

    def pick(self, q_text: str, answer_text: str, exp: str, topic: str | None, chapter: str | None,
             require_ans: bool = False) -> list[Fact]:
        """[require_ans] (वन-लाइनर के जुड़े तथ्य, v0.3.1): तथ्य में उत्तर का कोई दुर्लभ शब्द/संख्या ज़रूर हो —
        प्रश्न-शब्दों के मेल भर से तथ्य नहीं जुड़ता (ढीले जुड़ाव कम)।"""
        qt = set(tokens(q_text))
        at = set(tokens(answer_text))
        et = {t for t in tokens(exp) if not NUM.match(t)}  # व्याख्या के वर्ष/संख्या से जुड़ाव नहीं
        query = qt | at | et
        if not query:
            return []
        if topic and self.by_topic.get(topic):
            pool, strict = self.by_topic[topic], False
        elif chapter and self.by_chapter.get(chapter):
            pool, strict = self.by_chapter[chapter], True
        else:
            return []
        # उत्तर के दुर्लभ शब्द (संख्या अकेले जुड़ाव नहीं), और प्रश्न के 3 सबसे दुर्लभ शब्द (विषय-बिंदु)
        ans_rare = {t for t in at if self.idf(t) >= 4.0 and not NUM.match(t)}
        ans_num = {t for t in at if NUM.match(t)}
        if require_ans:
            # उत्तर का "मुख्य" भाग — पहले "(" या ";" से पहले (कोष्ठक की बाकी जानकारी से जुड़ाव नहीं गिना जाता)
            head = re.split(r'[(;]', answer_text, maxsplit=1)[0]
            ans_head = {t for t in tokens(head) if NUM.match(t) or self.idf(t) >= 2.5}
            if not ans_head:
                return []
        q_rank = sorted(qt - at, key=lambda t: (-self.idf(t), t))  # बराबरी पर स्थिर क्रम (hash-seed से न बदले)
        q_rare = {t for t in q_rank[:3] if self.idf(t) >= 3.0 and not NUM.match(t)}
        seen_q = qt | at | et
        scored = []
        for f in pool:
            shared = f.tokset & query
            if len(shared) < 2:
                continue
            hit_ans = f.tokset & (ans_rare | ans_num)
            hit_q = f.tokset & q_rare
            # जुड़ाव: प्रश्न का कम-से-कम एक विषय-शब्द हमेशा, और साथ में उत्तर का शब्द
            # या प्रश्न के दो विषय-शब्द। सिर्फ़ उत्तर-शब्द साझा होना (जैसे "गुजरात") काफ़ी नहीं।
            if not hit_q:
                continue
            if not (hit_ans or len(hit_q) >= 2):
                continue
            if require_ans:
                if not (hit_ans and len(f.tokset & ans_head) >= math.ceil(len(ans_head) * 0.6)):
                    continue
                # प्रश्न का विषय भी वही हो: दो सबसे दुर्लभ प्रश्न-शब्दों में से एक तथ्य में हो
                # (जैसे "नियाग्रा … महाद्वीप?" के साथ प्रेयरी-घास वाला तथ्य न जुड़े)
                if q_rank and not (f.tokset & set(q_rank[:2])):
                    continue
            if strict and not (hit_ans and len(hit_q) >= 2):
                continue
            # सिर्फ़ प्रश्न/उत्तर/व्याख्या दोहराना — नया कुछ नहीं
            new = f.tokset - seen_q
            if len(new) < 2 or len(f.tokset & seen_q) / max(len(f.tokset), 1) >= 0.6:
                continue
            # वही सवाल (वन-लाइनर का प्रश्न-भाग प्रश्न जैसा)
            if f.qpart and len(f.qpart & qt) / max(len(f.qpart), 1) >= 0.6:
                continue
            sc = 0.0
            for t in shared:
                w = self.idf(t)
                if t in at:
                    w *= 1.6
                elif t in qt:
                    w *= 1.2
                sc += w
            if sc < (12.0 if strict else 8.0):
                continue
            scored.append((sc / (1 + 0.04 * len(f.tokset)), f))
        scored.sort(key=lambda x: -x[0])
        out: list[Fact] = []
        for _, f in scored:
            if any(len(f.tokset & g.tokset) / max(min(len(f.tokset), len(g.tokset)), 1) >= 0.6 for g in out):
                continue
            out.append(f)
            if len(out) >= (3 if require_ans else MAX_FACTS):
                break
        return out
