"""व्याख्या किस तरह की है: ख़ाली, केवल उत्तर दोहराया ('rep') या ठीक ('ok')। 27 दिसं की गिनती के वही नियम।"""
import re,unicodedata
STOP='''का के की को में से है हैं था थे थी होता होती होते हो होने होना किया किए गया गई गए हुआ हुई हुए और या तथा एवं व भी ही तो पर ने तक लिए द्वारा साथ बाद यह वह ये वे इस इसे इसी इसके इसका इसकी उस उसे उसके उनके इन इनके जो जिस जिसे जिसके जिसमें कि जब तब कौन क्या किस किसे कब कहाँ कितना कितनी कितने एक अपने अपनी अपना उत्तर सही विकल्प अतः अत इसलिए क्योंकि अर्थात यानी अर्थ मतलब कहा कहते कहलाता कहलाती कहलाते कहलाया जाता जाती जाते माना मानी माने रूप नाम नामक प्रसिद्ध संबंधित सम्बन्धित संबंध सम्बन्ध स्थित होगा होगी होंगे था। गलत ग़लत कथन दोनों सभी तीनों सत्य असत्य कोई नहीं इनमें उपर्युक्त निम्न निम्नलिखित करता करती करते करना किया। दिया दिए दी गयी रहा रही रहे सकता सकती सकते मूलतः मुख्य प्रमुख प्रकार वाला वाली वाले उदाहरण शब्द
the is are was were be been of in to a an and or by for on as it its this that these those which who what when where called known as with from at has have had answer correct option ans hence therefore so thus means meaning मिलता मिलती मिलते अनुसार उपस्थित मदद सहायक सहायता प्रक्रिया प्रयुक्त प्रयोग सदैव हमेशा जुड़ा जुड़ी जुड़े बनता बनती शामिल लागू बनाया बनाई शुरू आरंभ मुख्यतः दौरान डॉ'''.split()
def norm(s):
    s=unicodedata.normalize('NFKC',s or '')
    s=unicodedata.normalize('NFD',s).replace('\u093c','').replace('\u0901','\u0902')
    s=re.sub('[\u0919\u091e\u0923\u0928\u092e]\u094d(?=[\u0915-\u0939])','\u0902',s)
    return s.lower().replace('−','-').replace('–','-')
def words(s):
    s=norm(s)
    nums=[n.replace(',','') for n in re.findall(r'\d[\d,]*(?:\.\d+)?',s)]
    ws=re.findall(r'[\u0900-\u0963\u0971-\u097f]+|[a-z]+',s)
    return ws,nums
def stem(w):
    b=re.sub('[\u093e-\u094d\u0902\u0903]+$','',w)
    if len(b)<2: b=w
    return b[:4]
STOPN={norm(w) for w in STOP}
LET=re.compile(r'[\(\[]\s*(?:[a-eA-E]|[अबसदकखगघ])\s*[\)\]]|(?:विकल्प|option)\s*[a-eA-E]\b',re.I)
def calc(x):
    t=norm(x)
    # गणना दिखाई गई: दो संख्याओं/राशियों के बीच संक्रिया
    return bool(re.search(r'[\d\)a-z²]\s*[+×÷*/]\s*[\d\(a-z]|\d\s+-\s+\d|=\s*-?\s*\d+\s*[+×÷*/-]|[⇒→]',t)) or t.count('=')>=2 or bool(re.search(r'[a-z\)]\s*=\s*.+[a-z]',t) and re.search(r'\d',t))
def solved(x,a):
    """उत्तर केवल कूट/क्रम हो (A-3, B-4 · 4, 2, 1) और व्याख्या हर मद खोलकर लिखे, या पूरी श्रेणी गिनकर दिखाए: यही हल है"""
    a=(a or '').strip()
    code=re.fullmatch(r'[\sA-Da-div IVX\d,;:\-–→()।.=+]+',a) and (re.search(r'[A-Da-d]\)?\s*[-–→.]?\s*\(?[\divx]|[IVX]+\s*[-–]\s*[a-d]',a) or re.fullmatch(r'\d{1,2}(\s*[,\-–]\s*\d{1,2}){2,}',a))
    if code and len(re.findall(r'[,;।:\n]',x))>=3: return True
    return bool(re.search(r'(?:[^,\n]{1,6},\s*){5,}',x))
def classify(x,q,a,raw=''):
    """-> (वर्ग, नए शब्द)"""
    x2=LET.sub(' ',x)
    if solved(x2,raw): return 'ok',['=list']
    if calc(x2) or len(re.findall(r'[<>]',x2))>=2: return 'ok',['=calc']
    xw,xn=words(x2); bw,bn=words((q or '')+' '+(a or ''))
    bs={stem(w) for w in bw}; bset=set(bw); bnum=set(bn)
    new=[]
    for w in xw:
        if w in STOPN or len(w)<2 or w in bset or stem(w) in bs: continue
        if w not in new: new.append(w)
    new+= [n for n in dict.fromkeys(xn) if n not in bnum]
    if not new: return 'rep',new
    if len(new)==1: return 'rep',new
    return 'ok',new
def fields(r):
    """जिस भाषा की व्याख्या है उसी के प्रश्न और सही विकल्प से तुलना"""
    a=r['a']
    x=(r.get('x') or '').strip()
    if x:
        q=r.get('q') or r.get('qe'); o=r.get('o') or r.get('oe')
    else:
        x=(r.get('xe') or '').strip(); q=r.get('qe') or r.get('q'); o=r.get('oe') or r.get('o')
    ans=o[a] if o and 0<=a<len(o) else ''
    # द्विभाषी पाठ (अंग्रेज़ी शब्द हिंदी व्याख्या में) के लिए दोनों भाषाओं का प्रश्न+उत्तर आधार
    for qk,ok in (('q','o'),('qe','oe')):
        ans+=' '+(r[ok][a] if r.get(ok) and 0<=a<len(r[ok]) else '')
        q=(q or '')+' '+(r.get(qk) or '')
    return x,q,ans


def kind(r, x=None):
    """पंक्ति r पर व्याख्या x (न दें तो उसकी अपनी) का वर्ग: ('none'|'rep'|'ok', नए शब्द)"""
    own = fields(r)
    text = own[0] if x is None else x.strip()
    if not text:
        return 'none', []
    o = r.get('o') or r.get('oe') or []
    a = r['a']
    c, new = classify(text, own[1], own[2], o[a] if 0 <= a < len(o) else '')
    if (c == 'rep' and r.get('_s') in ('reasoning', 'maths') and 'सही उत्तर' not in text[:20]
            and sum(len(p.strip()) > 5 for p in re.split(r'[।;\n]|\.\s', re.sub(r'अतः\s+उत्तर.*', '', text))) >= 2):
        return 'ok', ['=steps']
    return c, new
