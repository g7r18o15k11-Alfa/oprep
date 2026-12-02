#!/usr/bin/env python3
"""OPrep प्रश्न-टैगर: हर प्रश्न को qtype (प्रश्न-प्रकार) और difficulty (स्तर 1/2/3) देता है।

    python3 -I tags/tagger.py            # सब परीक्षाएँ -> tags/<exam>.jsonl + tags/_stats.json

केवल पढ़ता है: content/<exam>/questions.jsonl ; लिखता है: content/tags/ ।
नियम पारदर्शी हैं; हर प्रश्न के `signals` में लिखा है कि कौन-से नियम लगे।
"""
import json, re, sys, os, difflib, collections

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # content/
OUT = os.path.join(ROOT, 'tags')
EXAMS = ['sipahi', 'daroga', 'ntpc', 'sscgd']
PREC = ['assertion', 'match', 'statement', 'sequence', 'negative', 'numeric', 'simple']
ACCEPT = 0.75          # इससे कम भरोसे पर qtype = simple (precision > coverage)

# ------------------------------------------------------------------ helpers
def lines_of(t):
    return [x.strip() for x in (t or '').split('\n') if x.strip()]

def norm_opt(o):
    return re.sub(r'\s+', ' ', (o or '').split('\n')[0]).strip()

ENUM_LINE = re.compile(r'^\s*(?:\(?\d{1,2}[\.\)]|\(?(?:i{1,3}|iv|v|vi)[\.\)]|\(?[a-dA-D][\.\)]|\((?:[a-d]|[A-D])\)|(?:I{1,3}|IV|V)[\.\):]|कथन\s*[-–]?\s*(?:\d|I{1,3}|IV|[१२३४])|statement\s*[-–]?\s*(?:\d|I{1,3}|IV)|[१२३४५][\.\)])\s*\S', re.I)
ENUM_INLINE = re.compile(r'(?:^|[\s:;?।.])(?:\(?(?:[1-6])\)|(?<![\d.])[1-6]\.(?!\d)|\((?:i{1,3}|iv|v)\)|(?:I{1,3}|IV)\.|\([a-d]\))\s+\S')

def enum_count(stem):
    ls = lines_of(stem)
    n_line = sum(1 for x in ls if ENUM_LINE.match(x))
    n_inline = len(ENUM_INLINE.findall(stem or ''))
    return max(n_line, n_inline)

# option kinds ------------------------------------------------------
FILLER = re.compile(r'असत्य|गलत|ग़लत|false|incorrect|केवल|सिर्फ़?|मात्र|only|कथन|statements?|सही|सत्य|correct|true|है|हैं|are|is|और|तथा|एवं|व\b|and|&|दोनों|both|न\s*तो|नतो|न\s*ही|neither|nor|सभी|all|of|the|above|उपर्युक्त|उपरोक्त|\(|\)|सब', re.I)
def code_opt(o):
    """'केवल 1 और 2' / 'Only 1' / 'a और c' / 'न तो 1, न ही 2' जैसा विकल्प?"""
    o = norm_opt(o)
    if not o or len(o) > 45:
        return False
    if re.search(r'[-–—→:=]', o):          # A-1 जैसे कूट मिलान के हैं
        return False
    rest = FILLER.sub(' ', o)
    rest = re.sub(r'[\s,.]+', ' ', rest).strip()
    toks = rest.split()
    if not toks or not all(re.fullmatch(r'[1-6]|[१-६]|i{1,3}|iv|v|I{1,3}|IV|V|[a-dA-D]', t) for t in toks):
        return False
    # अकेला '1' / 'B' / 'III' कूट नहीं (गिनती/योजना-चयन के उत्तर होते हैं): कोई योजक शब्द या 2+ लेबल चाहिए
    return len(toks) >= 2 or bool(FILLER.search(o))

MATCH_PAIR = re.compile(r'(?<![A-Za-z0-9])(?:[A-Da-dPQRSpqrs]|[1-4]|i{1,3}|iv)\s*[-–—→:=>]\s*(?:[1-5]|[a-eA-E]|i{1,3}|iv|v)(?![A-Za-z0-9])')
def match_code_opt(o, k=3):
    return len(MATCH_PAIR.findall(norm_opt(o))) >= k

def perm_tokens(o):
    o = norm_opt(o)
    if len(o) > 160:
        return None
    toks = [t.strip().lower() for t in re.split(r'\s*(?:,|→|->|>|–|—|\s-\s|-|\s)\s*', o) if t.strip()]
    toks = [t for t in toks if t not in ('और', 'and', 'तथा')]
    return toks if len(toks) >= 3 else None

def is_perm_options(opts):
    """विकल्प एक ही समूह के अलग-अलग क्रम हैं (2,1,3,4 / B,A,C,D / नाम)?"""
    ts = [perm_tokens(o) for o in opts]
    ts = [t for t in ts if t]
    if len(ts) < 3:
        return False
    base = sorted(ts[0])
    same = sum(1 for t in ts if sorted(t) == base)
    distinct = len(set(tuple(t) for t in ts))
    return same >= 3 and distinct >= 3

NUM_OPT = re.compile(r'^[\s\d\.,/:√π\-+−×÷²³⁴^()%°₹]+$')
UNIT = re.compile(r'(₹|रु\.?|रुपये|rs\.?|सेमी|सेंटीमीटर|मीटर|किमी|किलोमीटर|cm|km|kg|किग्रा|ग्राम|लीटर|ली\.|घंटे|घंटा|मिनट|सेकंड|दिन|वर्ष|साल|माह|महीने|hours?|hrs?|minutes?|mins?|seconds?|secs?|days?|years?|months?|m|g|l|litres?|liters?|metres?|meters?|sq|square|cubic|वर्ग|घन|प्रतिशत|percent|units?|इकाई|km/h|km/hr|m/s|किमी/घंटा|मी/से|पैसे|paise|students?|छात्र|लोग|persons?|men|पुरुष|वाँ|th|st|nd|rd|cm²|cm³|m²|m³|\^2|\^3)', re.I)
def num_opt(o):
    o = norm_opt(o)
    if not o or not re.search(r'\d', o):
        return False
    s = UNIT.sub(' ', o)
    s = re.sub(r'\b(?:x|y|a|b)\b', ' ', s)
    if NUM_OPT.match(s):
        return True
    return bool(re.fullmatch(r'[\d\s\.,/:√π\-+−×÷²³()%°₹a-zA-Z]{1,14}', s.strip())) and len(re.findall(r'[a-zA-Z]', s)) <= 2

def opt_numbers(opts):
    vals = []
    for o in opts:
        m = re.search(r'-?\d+(?:\.\d+)?', norm_opt(o).replace(',', ''))
        if m:
            vals.append(float(m.group()))
    return vals

def stem_numbers(stem):
    ns = re.findall(r'(?<![A-Za-z])\d+(?:\.\d+)?', (stem or '').replace(',', ''))
    return [n for n in ns if not (len(n) == 4 and 1000 <= float(n) <= 2099)]

# ------------------------------------------------------------------ regexes
R_ASSERT = re.compile(r'अभिकथन|assertion|\bA\s*\)?\s*(?:और|and)\s*\(?R\b|कथन\s*\(\s*A\s*\)|कारण\s*\(\s*R\s*\)|तर्क\s*\(\s*R\s*\)|reason\s*\(\s*R\s*\)', re.I)
R_ASSERT_OPT = re.compile(r'R\s*,?\s*A\s*(?:का|की)|R\s+is\s+(?:the\s+|not\s+the\s+)?(?:correct|right|proper)?\s*(?:explanation|reason)|A\s+(?:is\s+)?(?:true|false|सत्य|असत्य|गलत|ग़लत)|A\s+सत्य|A\s+असत्य|R\s+सत्य|R\s+असत्य|R\s+गलत', re.I)
R_ST12_EXPL = re.compile(r'(?:कथन|statement)[\s-]*(?:I|1)\b.*(?:कथन|statement)[\s-]*(?:II|2)\b', re.I | re.S)
R_EXPL_OPT = re.compile(r'व्याख्या|स्पष्टीकरण|explanation|explains|सही कारण', re.I)

R_MATCH_KW = re.compile(r'सूची[\s\-–]*(?:I\b|1\b|।|प्रथम|एक)|सूची[\s\-–]*II|list[\s\-–]*(?:I\b|1\b)|list[\s\-–]*II|सुमेलित\s*(?:कीजिए|कीजिये|करें|करे|करो|कर)|सुमेल\s*(?:कीजिए|करें)|मिलान\s*(?:कीजिए|कीजिये|करें|करे|करो)|मिलाइए|मिलाएँ|(?:सही|उचित)\s*मिलान|मिलान\s*(?:सही|है)|मिलाएं|match\s+the|match\s+(?:list|column)|correctly\s+matched\s+(?:using|by)|correct\s+match|column[\s\-–]*(?:I\b|A\b|1\b)|स्तंभ[\s\-–]*(?:I|A|1|क)|कॉलम|सुमेलन', re.I)
R_STMT_KW = re.compile(r'कथन|statement|निम्नलिखित\s*(?:पर|में से किस पर)\s*विचार|consider\s+the\s+following|युग्मों|pairs?\b|जोड़ों|जोड़ियों|उपर्युक्त|above', re.I)
R_SYLLO = re.compile(r'निष्कर्ष|conclusions?\b|पूर्वधारणा|assumptions?\b|मान्यता(?:एँ|एं|ओं)?\s*[:\-]?\s*(?:I\b|1\b|\()|course\s+of\s+action|कार्यवाही\s*[:\-]?\s*(?:I\b|1\b)|कार्रवाई\s*[:\-]?\s*(?:I\b|1\b)|तर्क\s*[:\-]?\s*(?:I|1)\b|arguments?\s*[:\-]?\s*(?:I\b|1\b)|inferences?\b|अनुमान\s*[:\-]?\s*(?:I|1)\b|logically\s+follow|follow\s*\(?s?\)?\s+from', re.I)

R_SEQ = re.compile(r'सही\s*क्रम|क्रम\s*(?:से|में)\s*(?:लिखिए|लिखें|लगाइए|लगाएँ|रखिए|रखें|सजाइए)|(?:घटत[ाेी]|बढ़त[ाेी]|अवरोही|आरोही)\s*क्रम|क्रम\s*(?:क्या|होगा|है\s*\?)|उचित\s*क्रम|तार्किक\s*क्रम|सार्थक\s*क्रम|कालानुक्रम|कालक्रम|काल\s*-\s*क्रम|क्रमबद्ध|आरोही|अवरोही|बढ़ते\s*क्रम|घटते\s*क्रम|क्रम\s*में\s*(?:व्यवस्थित|लगा|रख|सजा)|क्रमानुसार|(?:व्यवस्थित|क्रमित)\s*(?:कीजिए|कीजिये|करें|करे)|पहले\s*से\s*बाद|उत्तर\s*से\s*दक्षिण|दक्षिण\s*से\s*उत्तर|पूर्व\s*से\s*पश्चिम|पश्चिम\s*से\s*पूर्व|chronolog|correct\s+(?:order|sequence)|right\s+order|proper\s+(?:order|sequence)|logical\s+(?:order|sequence)|meaningful\s+(?:order|sequence)|ascending|descending|increasing\s+order|decreasing\s+order|(?:north|south|east|west)\s+to\s+(?:north|south|east|west)|dictionary|शब्दकोश|\barrange', re.I)
R_SEQ_BAD = re.compile(r'बैठे|बैठा|बैठी|seated|sitting|facing|मुख|row\b|पंक्ति\s*में\s*(?:खड़े|बैठे)|floor|मंजिल|मंज़िल|बॉक्स|box', re.I)

R_NEG_STRONG_HI = re.compile(r'असत्य|(?:बाकी|अन्य|शेष|बाक़ी)\s*(?:सभी\s*)?से\s*भिन्न|ग़?लत\s*(?:है|हैं|था|युग्म|जोड़ी|जोड़ा|कथन|विकल्प|सुमेलित|मेल|शब्द|वाक्य|वर्तनी|रूप|उत्तर|चुन|\?|$|[-–:।])|सही\s*नहीं|सत्य\s*नहीं|बेमेल|अपवाद\s*(?:है|को|चुन)|सुमेलित\s*नहीं|मेल\s*नहीं\s*खा|अशुद्ध\s*(?:है|हैं|वर्तनी|वाक्य|शब्द|रूप|विकल्प|युग्म|प्रयोग|\?|$)|विषम\s*(?:शब्द|पद|अक्षर|आकृति|युग्म|संख्या[-\s]?युग्म)?\s*(?:को\s*)?(?:चुन|ज्ञात|छाँट|छांट|पहचान)')
R_NEG_STRONG_EN = re.compile(r'\bNOT\b|\bEXCEPT\b|\bINCORRECT\b|\bFALSE\b|\bincorrect(?:ly)?\b|\bnot\s+(?:correct|true|correctly|properly)\b|\bfalse\b(?!\s+(?:balance|weight|scale|ceiling|note|weighing|claim|report|ribs?|fruit|teeth|vocal|pregnancy|alarm))|\bwrong(?:ly)?\b(?!\s+(?:entered|copied|taken|read|written|noted|recorded|calculated|added|included))|odd\s+one|\bmis-?match|\buntrue\b')
R_NEG_SOFT_HI = re.compile(r'नहीं|ग़?लत')
R_NEG_SOFT_EN = re.compile(r"\bnot\b(?!\s+(?:only|necessarily))|n't\b|\bcannot\b|\bexcept\b|\bnever\b", re.I)
R_INTERROG_HI = re.compile(r'कौन|(?<!ले)(?<!सा)किस(?!ी|ान)|(?<!ले)किन(?!्ही|ारे|ार)|निम्न|इनमें|चुनिए|चुनें|चुनिये|चयन|विकल्प|पहचानिए|पहचानें|छाँटिए')
R_INTERROG_EN = re.compile(r'\bwhich\b|\bwho\b|\bidentify\b|\bselect\b|\bchoose\b|\bpick\b|\bwhat\b', re.I)
R_AFTER_DEF = re.compile(r'कौन|किस|क्या|कहलात|कहते|कहा\s*जाता|called|known\s+as|termed|which|what|who', re.I)
R_NEG_GUARD = re.compile(r'के\s*लिए\s*(?:एक|उपयुक्त)\s*शब्द|एक\s*शब्द|one[\s-]word|substitut|मुहावर|लोकोक्ति|idiom|वाक्यांश\s*के\s*लिए', re.I)

def neg_in_line(line, strong_rx, soft_rx, interrog_rx):
    """प्रश्न-वाक्य negative है? (strong शब्द कहीं भी; 'नहीं/not' तभी जब प्रश्नवाचक शब्द उससे पहले हो
    और उसके बाद नया प्रश्नवाचक/परिभाषा ('क्या कहलाता', 'किस मामले में') न हो)।"""
    m = strong_rx.search(line)
    if m and not re.search(r'(?:\bbut|\band|परंतु|लेकिन)\s*$', line[:m.start()].strip(), re.I):
        return m.group(0), True
    for m in soft_rx.finditer(line):
        before, after = line[:m.start()], line[m.end():]
        ib = list(interrog_rx.finditer(before))
        if not ib:
            continue
        mid = before[ib[-1].end():]
        if re.search(r'क्यों|\bwhy\b|कितन|how\s+many|how\s+much', before, re.I):
            continue
        if re.search(r'(?:अधिक|ज़्यादा|ज्यादा|कम|more|less|fewer|later|earlier)\s*$', before.strip(), re.I):
            continue
        if R_AFTER_DEF.search(after):
            continue
        if re.search(r'[,،]', mid) and len(mid) > 40:
            continue
        if re.search(r'(?:^|\s)कि\s|\bthat\b|\bif\b|यदि|अगर', mid, re.I):
            continue
        if re.search(r'(?:^|\s)(?:और|तथा)\s', mid) and len(mid) > 15:   # 'त्वचा नम होती है और शल्क नहीं होते' = विवरण
            continue
        if re.search(r'केवल|\bonly\b', before, re.I) and re.search(r'[,،]', before):   # 'केवल नागरिकों को, विदेशियों को नहीं'
            continue
        if re.search(r'(?:but|and|तथा|परंतु|लेकिन)\s*$', before.strip(), re.I):   # 'teachers but not lawyers' = समुच्चय-अंतर
            continue
        if re.search(r'(?:^|\s)कि\s|\bthat\b', mid, re.I):   # 'किस अनुच्छेद में कहा गया है कि … नहीं' = उपवाक्य
            continue
        return m.group(0), False
    # 'X का पर्यायवाची नहीं है?' / 'उद्देश्य क्या नहीं है?' — नहीं वाक्य के अंत में, पहले कोई संबंधवाचक (जो/जिस…) नहीं
    m = re.search(r'नहीं\s*(?:है|हैं|था|थी|थे|होता|होती|होते)?\s*[?:\-–—।]*\s*[-–:]*\s*$', line)
    if m and not re.search(r'(?:^|\s)(?:और|तथा)\s', line[:m.start()]) and not re.search(r'\b(?:जो|जिस|जिसका|जिसकी|जिसके|जिन|जिनका|जिनकी|जिसे|जिन्हें|यदि|अगर)\b|जो |जिस|क्यों|कब|कहाँ|कितन', line[:m.start()]) and not re.search(r'["“”\']', line[:m.start()][-40:]):
        return 'नहीं(अंत)', False
    return None, False

R_CALC = re.compile(r'ज्ञात\s*(?:कीजिए|कीजिये|करें|करो)|कितन[ाीे]|मान\s*(?:क्या|ज्ञात|होगा)|होगा|होगी|होंगे|calculate|find|how\s+(?:many|much|long|far)|what\s+(?:is|will|was)\s+the\s+(?:value|sum|number|area|volume|average|ratio|speed|age|amount|percentage|profit|loss|rate|time|distance|cost|price|interest|perimeter|length|difference|total|LCM|HCF|remainder|mean|median)|evaluate|simplify|सरल\s*कीजिए|हल\s*कीजिए|value\s+of', re.I)
R_STEP = re.compile(r'फिर|इसके\s*बाद|शेष|बाकी|मिलकर|एक\s*साथ|क्रमशः|यदि.*तो.*यदि|then|remaining|rest\s+of|together|respectively|after|while|whereas|वहीं|जबकि|के\s*बाद|बढ़ा|घटा|increased|decreased|successive|क्रमिक', re.I)
R_HARD_MATH = re.compile(r'चक्रवृद्धि|compound|नल|pipe|tap|ट्रेन|train|नाव|boat|stream|धारा|त्रिकोणमिति|trigonometr|sin|cos|tan|θ|बीजगणित|algebra|x\s*[\^²³]|log|प्रायिकता|probability|क्षेत्रमिति|आयतन|volume|surface|पृष्ठ|बेलन|cylinder|शंकु|cone|गोला|sphere|साझेदारी|partnership|मिश्रण|mixture|alligation|बट्टा|discount|data\s+interpretation|table|तालिका|pie|histogram', re.I)

R_EASY = [
    (re.compile(r'बिहार.{0,40}(?:राजधानी|राजकीय|राज्य\s*(?:पशु|पक्षी|वृक्ष|पेड़|पुष्प|फूल|गीत|प्रार्थना|चिह्न)|स्थापना\s*दिवस|बिहार\s*दिवस)|(?:state\s+(?:animal|bird|tree|flower)|capital)\s+of\s+bihar|bihar\'?s?\s+(?:state\s+)?(?:animal|bird|tree|flower|capital)', re.I), -1.25, 'bihar_basic'),
    (re.compile(r'राजधानी|capital\s+(?:city\s+)?of', re.I), -0.75, 'easy_capital'),
    (re.compile(r'राष्ट्रीय\s*(?:पशु|पक्षी|खेल|फूल|पुष्प|गीत|गान|ध्वज|चिह्न|प्रतीक|फल|वृक्ष|जलीय)|national\s+(?:animal|bird|flower|song|anthem|game|sport|emblem|fruit|tree|flag)', re.I), -0.75, 'easy_national_symbol'),
    (re.compile(r'(?:का|की|के)\s*जनक|father\s+of', re.I), -0.5, 'easy_father_of'),
    (re.compile(r'(?:SI|एसआई|S\.I\.)\s*(?:मात्रक|इकाई|unit)|(?:मात्रक|इकाई)\s*(?:क्या|है)|unit\s+of', re.I), -0.5, 'easy_unit'),
    (re.compile(r'पूरा\s*(?:नाम|रूप)|पूर्ण\s*रूप|full\s+form|stands\s+for|विस्तारित\s*रूप', re.I), -0.5, 'easy_fullform'),
    (re.compile(r'पर्यायवाची|विलोम|लिंग|वचन|synonym|antonym|spelt|spelling|वर्तनी|स्त्रीलिंग|पुल्लिंग|बहुवचन|plural', re.I), -0.5, 'easy_vocab'),
]
R_FIRST = re.compile(r'प्रथम|पहला|पहली|पहले|first', re.I)
R_RARE = [
    (re.compile(r'अनुच्छेद|article\s*\d|अनुसूची|schedule|संशोधन|amendment|धारा\s*\d|section\s*\d', re.I), 0.5, 'rare_article'),
    (re.compile(r'सूचकांक|index|रैंकिंग|ranking|रैंक|\branked?\b|प्रतिवेदन|report\s+(?:released|published)', re.I), 0.5, 'rare_index'),
    (re.compile(r'अधिवेशन|सम्मेलन|session|summit|आयोग|commission|समिति|committee|संधि|treaty|अधिनियम|\bact\b|शिलालेख|inscription|अभिलेख|ग्रंथ|text\b|लेखक|author|रचना|wrote', re.I), 0.25, 'rare_specific'),
    (re.compile(r'वैज्ञानिक\s*नाम|scientific\s+name|रासायनिक\s*सूत्र|formula\s+of|अणुसूत्र|IUPAC', re.I), 0.25, 'rare_sci'),
]

# ------------------------------------------------------------------ exam level
def exam_level(ex, r):
    name = ((r.get('pyq') or {}).get('exam_name') or '')
    if ex == 'daroga':
        return (1.0 + (0.5 if 'मुख्य' in name else 0.0)), ('exam_daroga_mains' if 'मुख्य' in name else 'exam_daroga')
    if ex == 'ntpc':
        grad = ('Graduate' in name) or ('Level 5' in name) or ('Level 6' in name) or re.search(r'स्नातक\s*\(', name) or ('स्नातक (CEN' in name) or ('CBT-2 स्नातक' in name)
        if 'स्नातक-पूर्व' in name or 'UG' in name:
            grad = False
        v = 0.75 if grad else 0.25
        if 'CBT-2' in name:
            v += 0.25
        return v, ('exam_ntpc_grad' if grad else 'exam_ntpc_ug') + ('_cbt2' if 'CBT-2' in name else '')
    if ex == 'sscgd':
        return -0.25, 'exam_sscgd'
    return 0.0, 'exam_sipahi'

# ------------------------------------------------------------------ classify
def classify(r):
    q_hi, q_en = r.get('q_hi') or '', r.get('q_en') or ''
    stem = (q_hi + '\n' + q_en).strip()
    oh = [o for o in (r.get('options_hi') or []) if o]
    oe = [o for o in (r.get('options_en') or []) if o]
    opts = oh or oe
    allopts = oh + oe
    subj = r.get('subject')
    sig, cands = [], {}

    if not stem:
        return 'simple', 0.4, ['no_text'], dict(stem=stem, opts=opts, enum=0)

    ls = lines_of(q_hi) or lines_of(q_en)
    # प्रश्न-वाक्य: पहली और आख़िरी पंक्ति (कथन वाले प्रश्नों में बीच की पंक्तियाँ कथन होती हैं)
    def sents_of(t):
        t = re.sub(r'\((?:\s*)(?:note|नोट|ध्यान\s*दें|टिप्पणी)\b.*?\)', ' ', t, flags=re.I | re.S)
        return [x for x in re.split(r'(?<=[.?!।])\s+', t.strip()) if x.strip()] or ['']
    def first_last(lines):
        """प्रश्न-वाक्य: पहली पंक्ति का पहला वाक्य + आख़िरी पंक्ति का आख़िरी वाक्य
        (आख़िरी वाक्य बहुत छोटा हो — 'सही उत्तर चुनिए' — तो उससे पहले वाला भी)।
        इससे पहेली के बीच के संकेत ('A is NOT …') प्रश्न-वाक्य नहीं माने जाते।"""
        if not lines:
            return ''
        fs = sents_of(lines[0])
        ls_ = sents_of(lines[-1])
        last = ls_[-1]
        if len(last) < 28 and len(ls_) >= 2:
            last = ls_[-2] + ' ' + last
        if len(lines) == 1 and len(fs) <= 2:
            return ' '.join(fs)
        return (fs[0] + ' ' + last) if fs[0] != last else last
    qline_hi = first_last(ls)
    lse = lines_of(q_en)
    qline_en = first_last(lse)
    qline = (qline_hi + ' ' + qline_en).strip()
    n_enum = max(enum_count(q_hi), enum_count(q_en))
    n_code = max(sum(code_opt(o) for o in oh), sum(code_opt(o) for o in oe))
    n_mcode = max(sum(match_code_opt(o) for o in oh), sum(match_code_opt(o) for o in oe))
    perm = is_perm_options(oh) or is_perm_options(oe)
    _pt = [perm_tokens(o) for o in opts]
    perm_labels = (_pt[0] if perm and _pt and _pt[0] and all(re.fullmatch(r'\d|[ivx]{1,4}|[a-eA-E]|[क-घ]', t) for t in _pt[0]) else None)
    perm_numeric = perm and sum(1 for o in opts if re.search(r'\d|[×÷+=]', norm_opt(o))) >= 3
    syllo = bool(R_SYLLO.search(stem)) or (subj == 'reasoning' and bool(re.search(r'कथन|statement', stem, re.I))
             and bool(re.search(r'(?:^|[\s:.])(?:सभी|कुछ|कोई|all|some|no)\s', stem, re.I)))

    # ---- assertion
    a_kw = bool(R_ASSERT.search(stem))
    a_opt = sum(1 for o in allopts if R_ASSERT_OPT.search(o)) >= 2
    st12 = bool(R_ST12_EXPL.search(stem)) and sum(1 for o in allopts if R_EXPL_OPT.search(o)) >= 2
    if a_kw and a_opt:
        cands['assertion'] = 0.98; sig.append('assert_kw+opts')
    elif a_opt and re.search(r'\(A\)|\(R\)|\bA\b.*\bR\b', stem):
        cands['assertion'] = 0.93; sig.append('assert_opts')
    elif st12:
        cands['assertion'] = 0.9; sig.append('stmt1_explains_stmt2')
    elif a_kw and re.search(r'\(R\)|कारण|reason', stem, re.I):
        cands['assertion'] = 0.8; sig.append('assert_kw_only')

    # ---- match
    m_kw = bool(R_MATCH_KW.search(stem))
    m_neg_pair = bool(re.search(r'सुमेलित\s*नहीं|सही\s*(?:सुमेलित|मेल)\s*नहीं|not\s+(?:correctly\s+)?matched|incorrectly\s+matched|गलत\s*(?:सुमेलित|युग्म|जोड़ी|मेल)|mismatch', stem, re.I))
    n_mcode2 = max(sum(match_code_opt(o, 2) for o in oh), sum(match_code_opt(o, 2) for o in oe))
    if n_mcode < 2 and m_kw and n_mcode2 >= 3:
        cands['match'] = 0.9; sig.append('match_kw+2pair_codes')
    elif n_mcode >= 2:
        cands['match'] = 0.97 if (m_kw or n_enum >= 3) else 0.88; sig.append('match_codes' + ('+kw' if m_kw else ''))
    elif m_kw and perm and not m_neg_pair:
        cands['match'] = 0.9; sig.append('match_kw+perm_codes')
    elif m_kw and n_enum >= 6 and not m_neg_pair and n_code < 2 and not any(len(norm_opt(o)) > 40 for o in opts):
        cands['match'] = 0.8; sig.append('match_kw+lists')

    # ---- statement
    seq_kw_any = bool(R_SEQ.search(stem)) and not R_SEQ_BAD.search(stem)
    if syllo:
        sig.append('syllogism(not_statement)')
    elif perm or (seq_kw_any and n_enum >= 3):
        sig.append('perm_or_seq(not_statement)')
    else:
        s_kw = bool(R_STMT_KW.search(stem))
        if subj in ('maths', 'reasoning') and not re.search(r'कथन|statement', stem, re.I):
            n_code = 0   # गणित/तर्क में 'I and II' जैसे विकल्प योजना/संख्या-चयन होते हैं, कथन-प्रश्न नहीं
        if n_code >= 3 and (n_enum >= 2 or s_kw):
            cands['statement'] = 0.96 if (n_enum >= 2 and s_kw) else 0.88; sig.append(f'stmt_code_opts({n_code})+enum({n_enum})' + ('+kw' if s_kw else ''))
        elif n_code >= 2 and n_enum >= 2 and s_kw:
            cands['statement'] = 0.85; sig.append('stmt_partial_codes')
        elif re.search(r'कथनों\s*पर\s*विचार|consider\s+the\s+following\s+statements', stem, re.I) and n_enum >= 2:
            cands['statement'] = 0.85; sig.append('stmt_consider+enum')
        elif re.search(r'कथन|statement', stem, re.I):
            sig.append('stmt_word_only')

    # ---- sequence
    s_kw = bool(R_SEQ.search(stem)) and not R_SEQ_BAD.search(stem)
    if s_kw and perm:
        cands['sequence'] = 0.95 if not R_SEQ_BAD.search(stem) else 0.7; sig.append('seq_kw+perm')
    elif perm and n_enum >= 3 and not m_kw and perm_labels and len(perm_labels) <= n_enum:
        cands['sequence'] = 0.85; sig.append('seq_perm+enum')
    elif s_kw and R_SEQ.search(qline) and n_enum >= 3 and n_code < 2 and not re.search(r'sufficient|पर्याप्त', stem, re.I):
        cands['sequence'] = 0.8; sig.append('seq_kw+enum')
    elif perm and not m_kw and not perm_numeric and re.search(r'rearrang|jumbled|PQRS|P\s*,?\s*Q\s*,?\s*R\s*,?\s*(?:and\s*)?S\b|वाक्यांश|वाक्य\s*के\s*(?:भाग|अंश)|parts?\s+of\s+(?:the\s+)?sentence|meaningful|logical|सार्थक|तार्किक', stem, re.I):
        cands['sequence'] = 0.8; sig.append('seq_perm_jumble')
    elif s_kw:
        sig.append('seq_kw_only')

    # ---- negative (केवल प्रश्न-वाक्य में)
    strip_note = lambda t: re.sub(r'\((?:\s*)(?:note|नोट|ध्यान\s*दें|टिप्पणी)\b.*?\)', ' ', t, flags=re.I | re.S)
    nh, sh = neg_in_line(strip_note(qline_hi), R_NEG_STRONG_HI, R_NEG_SOFT_HI, R_INTERROG_HI)
    ne, se = neg_in_line(strip_note(qline_en or qline_hi), R_NEG_STRONG_EN, R_NEG_SOFT_EN, R_INTERROG_EN)
    if syllo:
        if not sh: nh = None
        if not se: ne = None
    if subj == 'maths' and not (sh or se):
        nh = ne = None   # गणित: 'कोई हल नहीं' जैसे वाक्य गणना हैं; केवल 'सही नहीं/NOT/असत्य' वाले negative
    if subj == 'maths' and re.search(r'incorrectly|wrongly|गलती\s*से|ग़लती\s*से|भूलवश|गलत\s*(?:लिख|पढ़|ले|जोड़)', stem, re.I) and not re.search(r'\bNOT\b|सही\s*नहीं', qline):
        nh = ne = None   # 'गलती से 69 लिया गया' वाले औसत-प्रश्न: गणना, negative नहीं
    hit = nh or ne
    strong = sh or se
    if hit and not (R_NEG_GUARD.search(stem) and not strong):
        cands['negative'] = 0.93 if strong else 0.86; sig.append('neg:' + hit.strip()[:20])
    elif m_neg_pair:
        cands['negative'] = 0.88; sig.append('neg_pair')
    elif re.search(r'नहीं|\bnot\b', qline, re.I):
        sig.append('neg_word_unused')

    # ---- numeric
    n_num_opt = max(sum(num_opt(o) for o in oh), sum(num_opt(o) for o in oe))
    snums = stem_numbers(stem)
    calc = bool(R_CALC.search(stem))
    if r.get('type') == 'numeric' and not opts:
        cands['numeric'] = 0.95; sig.append('worked_example_no_opts')
    elif subj == 'maths':
        if n_num_opt >= 3 and snums:
            cands['numeric'] = 0.95; sig.append('maths+num_opts')
        elif snums or re.search(r'[=+×÷√²³^]|\bx\b', stem) or n_num_opt >= 3:
            cands['numeric'] = 0.85; sig.append('maths+expr')
        else:
            sig.append('maths_conceptual')
    elif subj == 'reasoning':
        if n_num_opt >= 3 and len(snums) >= 2:
            cands['numeric'] = 0.88; sig.append('reasoning+num_opts')
    else:
        calc_strict = bool(re.search(r'ज्ञात\s*(?:कीजिए|कीजिये|करें|करो)|calculate|\bfind\b|what\s+will\s+be|होगा|होगी|होंगे|value\s+of|मान\s*(?:क्या|ज्ञात)', stem, re.I))
        if n_num_opt >= 3 and len(snums) >= 2 and calc_strict:
            cands['numeric'] = 0.85 if subj in ('physics', 'chemistry', 'general_science', 'general_awareness', 'economy') else 0.78
            sig.append('sci_calc+num_opts')

    # ---- सूची-I/II के आइटम प्रश्न में हैं? (कई क्विज़-DOCX में तालिका निकली ही नहीं)
    if 'match' in cands and not re.search(r'(?:^|\s)(?:\(?[A-Da-d][\.\)]|\(?[1-4][\.\)]|\(?(?:i|ii|iii|iv)[\.\)])\s*\S.*(?:\s\(?[A-Da-d][\.\)]|\s\(?[1-4][\.\)])', stem, re.S):
        sig.append('match_list_missing')

    # ---- decide by precedence among accepted candidates
    acc = [(t, c) for t, c in cands.items() if c >= ACCEPT]
    if acc:
        acc.sort(key=lambda x: PREC.index(x[0]))
        qt, conf = acc[0]
    else:
        qt = 'simple'
        weak = [c for c in cands.values()]
        conf = 0.6 if (weak or 'stmt_word_only' in sig or 'seq_kw_only' in sig) else 0.9
        if re.search(r'युग्म|pair|सुमेलित|matched', stem, re.I):
            sig.append('pair_choice'); conf = min(conf, 0.8)
    return qt, conf, sig, dict(stem=stem, opts=opts, enum=n_enum, snums=snums, cands=cands, syllo=syllo)

# ------------------------------------------------------------------ difficulty
QT_W = {'simple': 0.0, 'negative': 0.5, 'numeric': 0.3, 'statement': 0.75, 'match': 0.75, 'assertion': 1.25, 'sequence': 0.75}

def closeness(opts):
    os_ = [norm_opt(o).lower() for o in opts if o]
    if len(os_) < 3:
        return 0.0, None
    vals = opt_numbers(os_)
    if len(vals) == len(os_) and all(num_opt(o) for o in os_):
        m = sum(abs(v) for v in vals) / len(vals)
        if m == 0:
            return 0.0, None
        spread = (max(vals) - min(vals)) / m
        return spread, 'num'
    sims = [difflib.SequenceMatcher(None, a, b).ratio() for i, a in enumerate(os_) for b in os_[i + 1:]]
    return sum(sims) / len(sims), 'text'

def difficulty_score(ex, r, qt, info):
    sig = []
    s = QT_W[qt]
    if qt != 'simple':
        sig.append(f'w_{qt}')
    stem, opts = info['stem'], info['opts']
    lvl, lsig = exam_level(ex, r)
    s += lvl; sig.append(lsig)
    n_enum = info['enum']
    L = max(len(r.get('q_hi') or ''), len(r.get('q_en') or ''))
    if qt in ('statement', 'sequence') and n_enum >= 3:
        s += 0.4 * min(n_enum - 2, 2); sig.append(f'facts{min(n_enum, 6)}')
    if qt == 'statement':
        # कथनों की औसत लंबाई: छोटे-सरल कथन (जैसे 'वायु मिश्रण है') आसान
        body = [x for x in lines_of(r.get('q_hi') or r.get('q_en') or '') if ENUM_LINE.match(x)]
        avg = (sum(len(x) for x in body) / len(body)) if body else (L / max(n_enum, 1))
        if avg > 75:
            s += 0.4; sig.append('long_statements')
        elif avg < 35:
            s -= 0.4; sig.append('short_statements')
    if qt == 'match' and n_enum >= 8:
        s += 0.25; sig.append('match4+')
    # प्रश्न-लंबाई — केवल simple/negative/numeric में (बाकी प्रकार ढाँचे के कारण लंबे होते हैं)
    if qt in ('simple', 'negative', 'numeric') and L:
        # लगातार (continuous) लंबाई-अंक: 80 अक्षर पर 0, 380+ पर +0.8, बहुत छोटे पर −0.3
        ls_ = max(-0.3, min(0.8, (L - 80) / 375))
        s += ls_
        if abs(ls_) >= 0.2:
            sig.append('len%+.1f' % ls_)
        ol = [len(norm_opt(o)) for o in opts if o]
        if ol and sum(ol) / len(ol) > 28:
            s += 0.25; sig.append('long_options')
    # numeric बहु-चरण
    if qt == 'numeric':
        nn = len(info.get('snums') or [])
        if nn >= 6:
            s += 0.6; sig.append('num>=6')
        elif nn >= 4:
            s += 0.3; sig.append('num>=4')
        steps = len(R_STEP.findall(stem))
        if steps:
            s += 0.3 * min(steps, 2); sig.append(f'steps{min(steps,2)}')
        if R_HARD_MATH.search(stem):
            s += 0.4; sig.append('hard_math_topic')
        if nn <= 2 and L < 90:
            s -= 0.5; sig.append('one_step')
    # विकल्प-निकटता
    if qt in ('simple', 'negative', 'numeric'):
        c, kind = closeness(opts)
        if kind == 'num':
            k = 0.5 if qt == 'numeric' else 1.0   # गणित में पास-पास विकल्प आम हैं: आधा भार
            if c < 0.15:
                s += 0.75 * k; sig.append('opts_num_close')
            elif c < 0.35:
                s += 0.35 * k; sig.append('opts_num_near')
        elif kind == 'text':
            v = max(0.0, min(0.75, (c - 0.3) * 2.0))
            s += v
            if v >= 0.3:
                sig.append('opts_similar' if v >= 0.6 else 'opts_semi_similar')
    # सामान्य बनाम दुर्लभ तथ्य
    text = stem
    easy_hit = False
    for rx, w, name in R_EASY:
        if rx.search(text):
            s += w; sig.append(name); easy_hit = True
            break
    if not easy_hit and R_FIRST.search(text) and L < 100 and qt == 'simple':
        s -= 0.4; sig.append('easy_first')
    for rx, w, name in R_RARE:
        if rx.search(text):
            s += w; sig.append(name)
    years = set(re.findall(r'(?<!\d)(1[0-9]{3}|20[0-9]{2})(?!\d)', text))
    if len(years) >= 2 and qt != 'numeric':
        s += 0.4; sig.append('multi_year')
    if 'pair_choice' in info.get('qsig', []):
        s += 0.5; sig.append('pair_choice')
    if any(x.startswith('neg') for x in info.get('qsig', [])) and qt != 'negative':
        s += 0.25; sig.append('also_negative')
    # स्रोत की अपनी कठिनाई (E/M/H) — कमज़ोर पर उपयोगी संकेत
    d = r.get('difficulty')
    if d == 'E':
        s -= 0.75; sig.append('src_E')
    elif d == 'M':
        s += 0.25; sig.append('src_M')
    elif d == 'H':
        s += 1.25; sig.append('src_H')
    if r.get('also_in') or r.get('pyq_repeats'):
        s -= 0.25; sig.append('repeated_pyq')
    return round(s, 3), sig

# ------------------------------------------------------------------ main
TARGET = (0.35, 0.75)   # संचयी: 35% स्तर 1, 40% स्तर 2, 25% स्तर 3
W_POOL = 0.3

def quantile(xs, q):
    xs = sorted(xs)
    if not xs:
        return 0
    i = min(len(xs) - 1, max(0, int(q * len(xs))))
    return xs[i]

def main():
    rows_by = {}
    for ex in EXAMS:
        rows = []
        for l in open(os.path.join(ROOT, ex, 'questions.jsonl'), encoding='utf-8'):
            r = json.loads(l)
            qt, conf, qsig, info = classify(r)
            info['qsig'] = qsig
            sc, dsig = difficulty_score(ex, r, qt, info)
            rows.append(dict(r=r, qt=qt, conf=conf, qsig=qsig, sc=sc, dsig=dsig))
        rows_by[ex] = rows
    pooled = [x['sc'] for ex in EXAMS for x in rows_by[ex]]
    P1, P2 = quantile(pooled, TARGET[0]), quantile(pooled, TARGET[1])
    stats = dict(pooled_thresholds=[P1, P2], exams={})
    for ex in EXAMS:
        scs = [x['sc'] for x in rows_by[ex]]
        e1, e2 = quantile(scs, TARGET[0]), quantile(scs, TARGET[1])
        # सीमा = 30% पूल (सब परीक्षाएँ) + 70% उसी परीक्षा का quantile: परीक्षा का असली स्तर दिखे, पर 35/40/25 के आसपास रहे
        t1, t2 = round(W_POOL * P1 + (1 - W_POOL) * e1, 3), round(W_POOL * P2 + (1 - W_POOL) * e2, 3)
        out = open(os.path.join(OUT, f'{ex}.jsonl'), 'w', encoding='utf-8')
        cnt = collections.Counter()
        for x in rows_by[ex]:
            sc = x['sc']
            df = 1 if sc < t1 else (2 if sc < t2 else 3)
            x['df'] = df
            signals = x['qsig'] + x['dsig'] + [f'score={sc}']
            out.write(json.dumps(dict(id=x['r']['id'], qtype=x['qt'], difficulty=df, signals=signals,
                                      confidence=round(x['conf'], 2)), ensure_ascii=False) + '\n')
            cnt[(x['qt'], df)] += 1
        out.close()
        stats['exams'][ex] = dict(thresholds=[t1, t2], exam_quantiles=[e1, e2], n=len(scs),
                                  counts={f'{k[0]}|{k[1]}': v for k, v in sorted(cnt.items())})
    json.dump(stats, open(os.path.join(OUT, '_stats.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    return rows_by, stats

if __name__ == '__main__':
    main()
