"""English Essential Kit. Verb forms come from Wiktionary data (cross-checked with WordNet exception lists);
vocabulary cards are kept only if WordNet 3.0 confirms them (see verify_english in this file)."""
import re, json, warnings
warnings.filterwarnings('ignore')
from nltk.corpus import wordnet as wn
from build_common import Deck

EX = ['sipahi', 'sscgd']
WIKT = 'https://en.wiktionary.org/wiki/Appendix:English_irregular_verbs'
WN = 'WordNet 3.0, Princeton University — https://wordnet.princeton.edu/'
CAMB_ART = 'https://dictionary.cambridge.org/grammar/british-grammar/a-an-and-the'
CAMB_REP = 'https://dictionary.cambridge.org/grammar/british-grammar/reported-speech-indirect-speech'
CAMB_PAS = 'https://dictionary.cambridge.org/grammar/british-grammar/passive-forms'

VERBS = [  # (verb, Hindi meaning) — forms are filled from Wiktionary data
    ('arise', 'उठना'), ('bear', 'सहना / जन्म देना'), ('beat', 'पीटना'), ('become', 'बनना'), ('begin', 'शुरू करना'), ('bend', 'झुकना'), ('bet', 'शर्त लगाना'),
    ('bind', 'बाँधना'), ('bite', 'काटना (दाँत से)'), ('bleed', 'ख़ून बहना'), ('blow', 'फूँकना / बहना'), ('break', 'तोड़ना'), ('breed', 'पालना / पैदा करना'),
    ('bring', 'लाना'), ('build', 'बनाना (निर्माण)'), ('burn', 'जलना'), ('burst', 'फटना'), ('buy', 'ख़रीदना'), ('catch', 'पकड़ना'), ('choose', 'चुनना'),
    ('cling', 'चिपकना'), ('come', 'आना'), ('cost', 'मूल्य होना'), ('creep', 'रेंगना'), ('cut', 'काटना'), ('deal', 'व्यवहार करना'), ('dig', 'खोदना'),
    ('do', 'करना'), ('draw', 'खींचना / चित्र बनाना'), ('dream', 'सपना देखना'), ('drink', 'पीना'), ('drive', 'चलाना (वाहन)'), ('eat', 'खाना'), ('fall', 'गिरना'),
    ('feed', 'खिलाना'), ('feel', 'महसूस करना'), ('fight', 'लड़ना'), ('find', 'पाना / ढूँढना'), ('flee', 'भागना'), ('fly', 'उड़ना'), ('forbid', 'मना करना'),
    ('forget', 'भूलना'), ('forgive', 'क्षमा करना'), ('freeze', 'जमना'), ('get', 'पाना'), ('give', 'देना'), ('go', 'जाना'), ('grind', 'पीसना'), ('grow', 'उगना / बढ़ना'),
    ('hang', 'लटकाना'), ('have', 'रखना / होना'), ('hear', 'सुनना'), ('hide', 'छिपाना'), ('hit', 'मारना'), ('hold', 'पकड़े रखना'), ('hurt', 'चोट पहुँचाना'),
    ('keep', 'रखना'), ('kneel', 'घुटने टेकना'), ('know', 'जानना'), ('lay', 'रखना / बिछाना'), ('lead', 'नेतृत्व करना'), ('leap', 'छलाँग लगाना'), ('learn', 'सीखना'),
    ('leave', 'छोड़ना'), ('lend', 'उधार देना'), ('light', 'जलाना (रोशनी)'), ('lose', 'खोना'), ('make', 'बनाना'), ('mean', 'अर्थ होना'), ('meet', 'मिलना'),
    ('pay', 'भुगतान करना'), ('put', 'रखना'), ('quit', 'छोड़ देना'), ('read', 'पढ़ना'), ('ride', 'सवारी करना'), ('ring', 'बजना / बजाना'), ('rise', 'उठना / उगना'),
    ('run', 'दौड़ना'), ('say', 'कहना'), ('see', 'देखना'), ('seek', 'खोजना'), ('sell', 'बेचना'), ('send', 'भेजना'), ('set', 'रखना / जमाना'), ('shake', 'हिलाना'),
    ('shine', 'चमकना'), ('shoot', 'गोली चलाना'), ('show', 'दिखाना'), ('shrink', 'सिकुड़ना'), ('shut', 'बंद करना'), ('sing', 'गाना'), ('sink', 'डूबना'), ('sit', 'बैठना'),
    ('sleep', 'सोना'), ('slide', 'फिसलना'), ('smell', 'सूँघना'), ('speak', 'बोलना'), ('spend', 'ख़र्च करना / बिताना'), ('spin', 'घूमना / कातना'), ('split', 'फाड़ना / बाँटना'),
    ('spread', 'फैलाना'), ('spring', 'उछलना'), ('stand', 'खड़ा होना'), ('steal', 'चुराना'), ('stick', 'चिपकाना'), ('sting', 'डंक मारना'), ('strike', 'प्रहार करना'),
    ('swear', 'शपथ लेना'), ('sweep', 'झाड़ू लगाना'), ('swim', 'तैरना'), ('swing', 'झूलना'), ('take', 'लेना'), ('teach', 'पढ़ाना'), ('tear', 'फाड़ना'), ('tell', 'बताना'),
    ('think', 'सोचना'), ('throw', 'फेंकना'), ('understand', 'समझना'), ('wake', 'जागना'), ('wear', 'पहनना'), ('weep', 'रोना'), ('win', 'जीतना'), ('wind', 'लपेटना / चाबी भरना'),
    ('withdraw', 'वापस लेना'), ('write', 'लिखना'),
]

# One-word substitution: (word, phrase_en, hindi meaning, WordNet keywords that must appear in one definition of the word)
OWS = [
    ('telescope', 'An instrument for viewing distant objects', 'दूरबीन', ['distant']),
    ('parable', 'A short story that teaches a moral lesson', 'नीति-कथा', ['moral']),
    ('century', 'A period of one hundred years', 'शताब्दी', ['100 years']),
    ('widower', 'A man whose wife is dead', 'विधुर', ['wife is dead']),
    ('widow', 'A woman whose husband is dead', 'विधवा', ['husband is dead']),
    ('somnambulist', 'One who walks in sleep', 'नींद में चलने वाला', ['sleep']),
    ('volunteer', 'A person who offers to work without pay', 'स्वयंसेवक', ['voluntar']),
    ('congregation', 'A group of people of a common faith who attend worship together', 'धर्मसभा / उपासक-समूह', ['common faith']),
    ('taciturn', 'Habitually reserved and speaking little', 'मितभाषी / कम बोलने वाला', ['uncommunicative']),
    ('edible', 'Fit to be eaten (suitable as food)', 'खाने योग्य', ['suitable for use as food']),
    ('autobiography', 'Life story of a person written by himself', 'आत्मकथा', ['biography of yourself']),
    ('biography', 'Life story of a person written by someone else', 'जीवनी', ['account of', 'life']),
    ('philanthropist', 'One who donates to help others', 'परोपकारी / दानी', ['charitable']),
    ('optimist', 'One who takes a hopeful (favourable) view of things', 'आशावादी', ['favorable view']),
    ('pessimist', 'One who expects the worst', 'निराशावादी', ['expects the worst']),
    ('atheist', 'One who denies the existence of God', 'नास्तिक', ['denies the existence of god']),
    ('polyglot', 'One who knows many languages', 'बहुभाषी', ['languages']),
    ('omnipotent', 'Having unlimited power', 'सर्वशक्तिमान', ['unlimited power']),
    ('omniscient', 'Knowing everything (infinitely wise)', 'सर्वज्ञ', ['infinitely wise']),
    ('omnipresent', 'Present everywhere', 'सर्वव्यापी', ['everywhere']),
    ('illiterate', 'Not able to read or write', 'निरक्षर', ['not able to read or write']),
    ('infallible', 'Incapable of making a mistake', 'अचूक', ['incapable of', 'error']),
    ('invincible', 'That cannot be defeated', 'अजेय', ['overcome']),
    ('illegible', 'That cannot be read (of handwriting / print)', 'अपठनीय', ['not legible']),
    ('amphibian', 'An animal that lives on land and in water', 'उभयचर', ['water', 'land']),
    ('carnivore', 'A flesh-eating animal', 'मांसाहारी', ['flesh']),
    ('herbivore', 'A plant-eating animal', 'शाकाहारी (जीव)', ['plants']),
    ('omnivore', 'An animal that eats both plants and animals', 'सर्वाहारी', ['animal and vegetable']),
    ('pedestrian', 'One who travels on foot', 'पैदल यात्री', ['foot']),
    ('anonymous', 'Having no known name / author', 'गुमनाम / अज्ञात', ['name']),
    ('posthumous', 'Occurring after death', 'मरणोपरांत', ['after', 'death']),
    ('unanimous', 'With everyone in agreement', 'सर्वसम्मत', ['agreement']),
    ('epidemic', 'A disease spreading widely in a community at the same time', 'महामारी', ['widespread']),
    ('contemporary', 'Belonging to the same period of time', 'समकालीन', ['same period of time']),
    ('hypocrite', 'One who professes beliefs he does not really hold', 'पाखंडी', ['professes beliefs']),
    ('cosmopolitan', 'At home in all parts of the world', 'सर्वदेशीय', ['world']),
    ('novice', 'Someone new to a field or activity; a beginner', 'नौसिखिया', ['new to a field']),
    ('monarchy', 'Rule by a king or queen', 'राजतंत्र', ['monarch']),
    ('anarchy', 'Absence of government', 'अराजकता', ['government']),
    ('plagiarism', 'Copying another person\'s work as one\'s own', 'साहित्यिक चोरी', ['own']),
    ('immortal', 'Not subject to death', 'अमर', ['death']),
    ('insomnia', 'Inability to sleep', 'अनिद्रा', ['sleep']),
    ('philatelist', 'One who collects postage stamps', 'डाक-टिकट संग्रहकर्ता', ['stamps']),
    ('numismatist', 'One who collects coins', 'सिक्का-संग्रहकर्ता', ['coins']),
    ('ornithologist', 'One who studies birds', 'पक्षी-विज्ञानी', ['birds']),
    ('entomologist', 'One who studies insects', 'कीट-विज्ञानी', ['insects']),
    ('orphan', 'A child whose parents are dead', 'अनाथ', ['parents']),
    ('vegetarian', 'One who eats no meat', 'शाकाहारी', ['meat']),
    ('emigrant', 'One who leaves his country to settle elsewhere', 'उत्प्रवासी', ['leaves']),
    ('immigrant', 'One who comes into a country to live there', 'आप्रवासी', ['comes to a country']),
    ('verbatim', 'In exactly the same words; word for word', 'शब्दशः', ['same words']),
    ('panacea', 'A remedy for all ills', 'रामबाण / सर्वरोगहर', ['all']),
    ('homicide', 'Killing of a human being', 'मानव-हत्या', ['killing']),
    ('suicide', 'Killing oneself', 'आत्महत्या', ['killing yourself']),
    ('regicide', 'Killing of a king', 'राजहत्या', ['king']),
    ('genocide', 'Killing of a whole racial or national group', 'जनसंहार', ['racial']),
    ('aquatic', 'Living in water', 'जलीय', ['water']),
    ('inflammable', 'Easily set on fire', 'ज्वलनशील', ['easily ignited']),
    ('bilingual', 'Using two languages', 'द्विभाषी', ['two languages']),
    ('extempore', 'Spoken without preparation', 'बिना तैयारी के (आशु)', ['without']),
]

# Synonyms / antonyms: kept only if WordNet links them (same synset, similar-to, or antonym relations)
SYN = [('frugality', 'economy', 'मितव्ययिता'), ('malice', 'ill will', 'द्वेष'), ('evoke', 'call forth', 'जगाना / उत्पन्न करना'), ('shy', 'coy', 'शर्मीला'),
       ('bellicose', 'aggressive', 'झगड़ालू'), ('waive', 'give up', 'छोड़ देना'), ('coincidence', 'chance', 'संयोग'), ('instigate', 'provoke', 'उकसाना'),
       ('exterminate', 'destroy', 'नष्ट करना'), ('antagonist', 'opponent', 'विरोधी'), ('erect', 'raise', 'खड़ा करना'), ('abandon', 'desert', 'त्याग देना'),
       ('brave', 'courageous', 'साहसी'), ('candid', 'frank', 'स्पष्टवादी'), ('enormous', 'huge', 'विशाल'), ('feeble', 'weak', 'कमज़ोर'), ('hostile', 'unfriendly', 'शत्रुतापूर्ण'),
       ('obstinate', 'stubborn', 'हठी'), ('peril', 'danger', 'संकट'), ('prudent', 'wise', 'विवेकी'), ('abundant', 'plentiful', 'प्रचुर'), ('ancient', 'old', 'प्राचीन'),
       ('vacant', 'empty', 'ख़ाली'), ('famous', 'renowned', 'प्रसिद्ध'), ('diligent', 'industrious', 'परिश्रमी'), ('vanish', 'disappear', 'ग़ायब होना'), ('rigid', 'stiff', 'कठोर'),
       ('genuine', 'authentic', 'असली'), ('timid', 'fearful', 'डरपोक'), ('wicked', 'evil', 'दुष्ट')]
ANT = [('inhale', 'exhale', 'साँस लेना ↔ छोड़ना'), ('reject', 'accept', 'अस्वीकार ↔ स्वीकार'), ('sane', 'insane', 'स्वस्थचित्त ↔ विक्षिप्त'), ('justice', 'injustice', 'न्याय ↔ अन्याय'),
       ('humility', 'pride', 'विनम्रता ↔ घमंड'), ('ugly', 'beautiful', 'कुरूप ↔ सुंदर'), ('urban', 'rural', 'शहरी ↔ ग्रामीण'), ('ancient', 'modern', 'प्राचीन ↔ आधुनिक'),
       ('artificial', 'natural', 'कृत्रिम ↔ प्राकृतिक'), ('ascend', 'descend', 'चढ़ना ↔ उतरना'), ('expand', 'contract', 'फैलना ↔ सिकुड़ना'), ('victory', 'defeat', 'जीत ↔ हार'),
       ('increase', 'decrease', 'बढ़ना ↔ घटना'), ('import', 'export', 'आयात ↔ निर्यात'), ('maximum', 'minimum', 'अधिकतम ↔ न्यूनतम'), ('optimist', 'pessimist', 'आशावादी ↔ निराशावादी'),
       ('superior', 'inferior', 'श्रेष्ठ ↔ हीन'), ('visible', 'invisible', 'दृश्य ↔ अदृश्य'), ('literate', 'illiterate', 'साक्षर ↔ निरक्षर'), ('generous', 'stingy', 'उदार ↔ कंजूस'),
       ('permanent', 'temporary', 'स्थायी ↔ अस्थायी'), ('praise', 'criticism', 'प्रशंसा ↔ आलोचना'), ('wisdom', 'folly', 'बुद्धिमानी ↔ मूर्खता'), ('external', 'internal', 'बाहरी ↔ भीतरी'),
       ('profit', 'loss', 'लाभ ↔ हानि'), ('guilty', 'innocent', 'दोषी ↔ निर्दोष'), ('rigid', 'flexible', 'कठोर ↔ लचीला'), ('hazy', 'clear', 'धुँधला ↔ साफ़'),
       ('implicate', 'exonerate', 'फँसाना ↔ दोषमुक्त करना'), ('arrival', 'departure', 'आगमन ↔ प्रस्थान')]

# Confusing pairs: (w1, hint1_hi, w2, hint2_hi, kw1, kw2) — kw must appear in a WordNet definition of the word
CONF = [('stationary', 'स्थिर / अचल', 'stationery', 'लेखन-सामग्री', 'standing still', 'paper'),
        ('principal', 'प्रधानाचार्य / मुख्य', 'principle', 'सिद्धांत', 'school', 'basic truth'),
        ('advice', 'सलाह (संज्ञा)', 'advise', 'सलाह देना (क्रिया)', 'proposal', 'give advice'),
        ('affect', 'प्रभावित करना (क्रिया)', 'effect', 'परिणाम / प्रभाव (संज्ञा)', 'have an effect upon', 'phenomenon that follows'),
        ('accept', 'स्वीकार करना', 'except', 'के सिवाय', 'consider or hold as true', 'take exception'),
        ('complement', 'पूरक', 'compliment', 'प्रशंसा', 'complete', 'praise'),
        ('desert', 'रेगिस्तान / छोड़ जाना', 'dessert', 'भोजन के अंत का मीठा व्यंजन', 'arid', 'last course'),
        ('lose', 'खोना', 'loose', 'ढीला', 'fail to keep', 'not tight'),
        ('quite', 'काफ़ी / पूरी तरह', 'quiet', 'शांत', 'to a degree', 'absence of sound'),
        ('council', 'परिषद', 'counsel', 'परामर्श / वकील', 'body', 'advice'),
        ('personal', 'व्यक्तिगत', 'personnel', 'कर्मचारी-वर्ग', 'particular person', 'employees'),
        ('eminent', 'प्रसिद्ध', 'imminent', 'आसन्न (जल्द होने वाला)', 'standing above others', 'close in time'),
        ('brake', 'गाड़ी रोकने का यंत्र', 'break', 'तोड़ना / अवकाश', 'restraint used to slow', 'destroy the integrity'),
        ('cite', 'उद्धृत करना', 'site', 'स्थान', 'quote', 'physical position'),
        ('dairy', 'दुग्धशाला (डेयरी)', 'diary', 'दैनिकी / डायरी', 'dairy products', 'daily written record'),
        ]

PREP = [  # fixed usages, each checked against Cambridge dictionary page text (see verify script)
    ('afraid', 'afraid of', 'से डरना'), ('fond', 'fond of', 'का शौक़ीन'), ('proud', 'proud of', 'पर गर्व'), ('jealous', 'jealous of', 'से ईर्ष्या'),
    ('good', 'good at', 'में अच्छा'), ('interested', 'interested in', 'में रुचि'), ('depend', 'depend on', 'पर निर्भर'), ('aware', 'aware of', 'से अवगत'),
    ('capable', 'capable of', 'में सक्षम'), ('different', 'different from', 'से अलग'), ('similar', 'similar to', 'के समान'), ('married', 'married to', 'से विवाहित'),
    ('superior', 'superior to', 'से श्रेष्ठ'), ('senior', 'senior to', 'से वरिष्ठ'), ('prefer', 'prefer', 'की तुलना में पसंद (prefer A to B)'), ('consist', 'consist of', 'से मिलकर बना'),
    ('responsible', 'responsible for', 'के लिए ज़िम्मेदार'), ('famous', 'famous for', 'के लिए प्रसिद्ध'), ('angry', 'angry with', 'पर नाराज़ (व्यक्ति)'), ('full', 'full of', 'से भरा'),
    ('tired', 'tired of', 'से ऊब गया'), ('ashamed', 'ashamed of', 'पर शर्मिंदा'), ('accustomed', 'accustomed to', 'का आदी'), ('according', 'according to', 'के अनुसार'),
    ('apologize', 'apologize to', 'से माफ़ी माँगना'), ('belong', 'belong to', 'से संबंधित होना'), ('comply', 'comply with', 'का पालन करना'), ('insist', 'insist on', 'पर ज़ोर देना'),
    ('refrain', 'refrain from', 'से बचना'), ('suffer', 'suffer from', 'से पीड़ित')]


def parse_wikt(path=__import__('os').path.join(__import__('os').path.dirname(__file__), 'sources', 'wiktionary_irregular_verbs.raw.txt')):
    rows = {}
    for line in open(path, encoding='utf-8').read().split('\n'):
        m = re.match(r"^[:|]+''\[\[([a-z]+)(?:\|[^\]]*)?\]\](?:<sup>[^<]*</sup>)?\s+(.+?)\s*''\s*$", line.strip())
        if m:
            rest = re.sub(r'<!--.*?-->', '', m.group(2)).strip()
            parts = rest.split()
            if len(parts) >= 2 and m.group(1) not in rows:
                rows[m.group(1)] = (parts[0].split('/'), parts[1].split('/'))
    return rows


def clean_forms(verb, forms, exc):
    out = []
    for i, f in enumerate(forms):
        if f.startswith('*') or '(' in f:
            continue
        if f == verb or verb in exc.get(f, []):
            out.append(f)
        elif f in (verb + 'ed', verb + 'd') and i == 0:
            out.append(f)  # regular form kept only when Wiktionary lists it first (preferred)
    return out


def build():
    wn.ensure_loaded()
    exc = wn._exception_map['v']
    rows = parse_wikt()
    decks = []
    d = Deck('english-irregular-verbs', 'english', 'अनियमित क्रियाएँ (V1 – V2 – V3)', 'Irregular verbs (V1 – V2 – V3)', 'beginner', EX,
             'काल (tense), वाच्य (voice) और कथन (narration) के हर प्रश्न में V2/V3 चाहिए; सिपाही में Fill-in-the-blanks सबसे बड़ा अंग्रेज़ी टॉपिक (68 PYQ)।', 5, 'table', WIKT,
             note_hi='रूप Wiktionary की सूची से लिए गए और WordNet की अपवाद-सूची से मिलाए गए; जहाँ दो रूप चलते हैं, दोनों दिए हैं।')
    skipped = []
    for v, hi in VERBS:
        if v not in rows:
            skipped.append(v); continue
        v2 = clean_forms(v, rows[v][0], exc); v3 = clean_forms(v, rows[v][1], exc)
        if not v2 or not v3:
            skipped.append(v); continue
        s = f'{" / ".join(v2)} – {" / ".join(v3)}'
        d.card(f'{v} ({hi})', s, v, s, tags=['verb-forms'], calc={'fn': 'verb_forms', 'args': [v], 'v2': v2, 'v3': v3})
    d.d['skipped_verbs'] = skipped
    decks.append(d)

    # OWS
    d = Deck('english-one-word', 'english', 'One Word Substitution (एक शब्द)', 'One-word substitutions', 'intermediate', EX,
             'सिपाही और SSC GD में सीधे पूछे जाते हैं (जैसे Telescope, Widower, Edible — सब हमारे PYQ में)।', 4, 'flash', WN)
    rej = []
    for w, ph, hi, kws in OWS:
        defs = [s.definition() for s in wn.synsets(w)]
        ok = any(all(k.lower() in df.lower() for k in kws) for df in defs)
        if not ok:
            rej.append(w); continue
        d.card(ph, f'{w.capitalize()} — {hi}', ph, w.capitalize(), tags=['ows'], wordnet_check={'word': w, 'keywords': kws})
    d.d['rejected_by_wordnet'] = rej
    decks.append(d)

    # synonyms / antonyms
    def related(a, b, kind):
        a_, b_ = a.replace(' ', '_'), b.replace(' ', '_')
        for s in wn.synsets(a_):
            lem = {l.name().lower() for l in s.lemmas()}
            if kind == 'syn':
                if b_ in lem: return True
                for s2 in s.similar_tos() + s.also_sees() + s.verb_groups():
                    if b_ in {l.name().lower() for l in s2.lemmas()}: return True
            else:
                for l in s.lemmas():
                    if b_ in {x.name().lower() for x in l.antonyms()}: return True
                for s2 in s.similar_tos():
                    for l in s2.lemmas():
                        if b_ in {x.name().lower() for x in l.antonyms()}: return True
        return False
    for kind, data, did, th, te, why in [('syn', SYN, 'english-synonyms', 'Synonyms (पर्यायवाची)', 'Synonyms', 'सिपाही PYQ में 19 पर्यायवाची प्रश्न; यहाँ वही शब्द और उसी स्तर के आम शब्द।'),
                                        ('ant', ANT, 'english-antonyms', 'Antonyms (विलोम)', 'Antonyms', 'सिपाही PYQ में 15 विलोम प्रश्न; यहाँ वही शब्द और उसी स्तर के आम शब्द।')]:
        d = Deck(did, 'english', th, te, 'intermediate', EX, why, 3, 'flash', WN, note_hi='हर जोड़ा WordNet में पर्याय/विलोम संबंध से जाँचा गया; जो नहीं मिला, हटा दिया गया।')
        rej = []
        for a, b, hi in data:
            if related(a, b, kind) or related(b, a, kind):
                arrow = '=' if kind == 'syn' else '↔'
                d.card(f'{a.capitalize()} {"का पर्यायवाची" if kind == "syn" else "का विलोम"}?', f'{b.capitalize()}  ({hi})', f'{"Synonym" if kind == "syn" else "Antonym"} of {a}?', b.capitalize(),
                       tags=[kind], wordnet_check={'pair': [a, b], 'kind': kind})
            else:
                rej.append(f'{a}-{b}')
        d.d['rejected_by_wordnet'] = rej
        decks.append(d)

    # confusing words
    d = Deck('english-confusing-words', 'english', 'मिलते-जुलते शब्द (Confusing words)', 'Commonly confused words', 'intermediate', EX,
             'Spelling और Fill-in-the-blank में इन जोड़ों से भ्रम सबसे ज़्यादा होता है।', 3, 'flash', WN)
    rej = []
    for w1, h1, w2, h2, k1, k2 in CONF:
        def has(w, k):
            if k is None: return True
            return any(k.lower() in s.definition().lower() for s in wn.synsets(w))
        if has(w1, k1) and has(w2, k2):
            d.card(f'{w1} बनाम {w2}', f'{w1} = {h1};  {w2} = {h2}', f'{w1} vs {w2}', f'{w1}: {h1} | {w2}: {h2}', tags=['confusing'], wordnet_check={'pair': [w1, w2], 'keywords': [k1, k2]})
        else:
            rej.append(f'{w1}/{w2}')
    d.d['rejected_by_wordnet'] = rej
    decks.append(d)

    # prepositions (verified in verify script against Cambridge pages)
    d = Deck('english-fixed-prepositions', 'english', 'निश्चित Preposition वाले शब्द', 'Words with fixed prepositions', 'intermediate', EX,
             'सिपाही Fill-in-the-blanks (68 PYQ) में Preposition सबसे आम; 18 PYQ के विकल्प सीधे Preposition थे।', 4, 'table',
             'Cambridge Dictionary — https://dictionary.cambridge.org/dictionary/english/')
    for w, phrase, hi in PREP:
        if w == 'prefer':
            d.card('prefer ___ (तुलना में)', 'prefer A to B  (A को B से ज़्यादा पसंद करना)', 'prefer A ___ B', 'prefer A to B', tags=['preposition'], source='https://dictionary.cambridge.org/dictionary/english/prefer', cambridge_check={'word': 'prefer', 'phrase': 'to'})
            continue
        d.card(f'{w} ___', f'{phrase}  ({hi})', f'{w} ___', phrase, tags=['preposition'], source=f'https://dictionary.cambridge.org/dictionary/english/{w}', cambridge_check={'word': w, 'phrase': phrase})
    decks.append(d)

    # articles
    d = Deck('english-articles', 'english', 'Articles (a, an, the) के नियम', 'Rules for articles', 'beginner', EX,
             'a/an/the के प्रश्न सीधे और Error-spotting दोनों में आते हैं; नियम ध्वनि (sound) पर चलता है, अक्षर पर नहीं।', 4, 'flash', CAMB_ART)
    for fh, bh, fe, be, ev in [
        ('a कब लगता है?', 'व्यंजन ध्वनि (consonant sound) से पहले: a car, a house', 'When do we use a?', 'Before a consonant sound: a car, a house', 'we use a /ə/ before a consonant sound'),
        ('an कब लगता है?', 'स्वर ध्वनि (vowel sound) से पहले: an apple, an umbrella', 'When do we use an?', 'Before a vowel sound: an apple, an umbrella', 'We use an /ən/ before a vowel sound'),
        ('___ university (a या an?)', 'a university — "यू" की ध्वनि व्यंजन (y) जैसी है', '___ university', 'a university', 'a university'),
        ('___ one-year-old child (a या an?)', 'a one-year-old child — "वन" की ध्वनि w से शुरू', '___ one-year-old child', 'a one-year-old child', 'a one-year-old child'),
        ('___ hour (a या an?)', 'an hour — h मौन (silent) है, ध्वनि स्वर की', '___ hour', 'an hour', 'an hour'),
        ('___ MP3 player (a या an?)', 'an MP3 player — "एम" स्वर ध्वनि से शुरू', '___ MP3 player', 'an MP3 player', 'an MP3 player'),
    ]:
        d.card(fh, bh, fe, be, tags=['article'], evidence=ev)
    decks.append(d)

    # narration
    d = Deck('english-narration', 'english', 'Direct → Indirect: काल और शब्दों के बदलाव', 'Direct → Indirect speech changes', 'intermediate', EX,
             'सिपाही PYQ में कथन (Narration) के 15+ प्रश्न; ये बदलाव याद हों तो उत्तर सीधा।', 5, 'table', CAMB_REP)
    for a, b, ev in [('present simple', 'past simple', 'present simple → past simple'), ('present continuous', 'past continuous', 'present continuous → past continuous'),
                     ('present perfect', 'past perfect', 'present perfect simple → past perfect simple'), ('present perfect continuous', 'past perfect continuous', 'present perfect continuous → past perfect continuous'),
                     ('past simple', 'past perfect', 'past simple → past perfect simple'), ('past continuous', 'past perfect continuous', 'past continuous → past perfect continuous'),
                     ('will', 'would', 'future (will) → future-in-the-past (would)'), ('past perfect', 'past perfect (कोई बदलाव नहीं)', 'past perfect ↔ past perfect (no change)'),
                     ('can', 'could', 'can becomes could'), ('may (संभावना)', 'might', 'may (possibility) becomes might'), ('shall (प्रश्न में)', 'should', 'in reported questions, shall becomes should'),
                     ('this', 'that', 'this → that'), ('these', 'those', 'these → those'), ('now', 'then', 'now → then'), ('yesterday', 'the day before', 'yesterday → the day before'),
                     ('tomorrow', 'the next / following day', 'tomorrow → the next/following day'), ('two weeks ago', 'two weeks before', 'two weeks ago → two weeks before'), ('here', 'there', 'here → there')]:
        d.card(f'Indirect में "{a}" → ?', b, f'In indirect speech "{a}" → ?', b, tags=['narration'], evidence=ev)
    d.card('Reporting verb present में हो (He says) तो?', 'काल नहीं बदलता (no backshift) — जो बात अब भी सच है उसमें भी काल बदलना ज़रूरी नहीं', 'Reporting verb in present / statement still true?', 'No backshift needed', tags=['narration'], evidence="We don’t need to change the tense in indirect speech if what a person said is still true")
    decks.append(d)

    # passive
    d = Deck('english-passive', 'english', 'Passive Voice: हर काल का ढाँचा', 'Passive voice forms by tense', 'intermediate', EX,
             'सिपाही PYQ में वाच्य (Active-Passive) के 21 प्रश्न; ढाँचा = be का रूप + V3।', 5, 'table', CAMB_PAS)
    for t, f, ex, ev in [('Present simple', 'am / is / are + V3', 'The show is watched by millions.', 'present simple am are is + - ed form'),
                         ('Present continuous', 'am / is / are + being + V3', 'Am I being recorded?', 'present continuous am are is being'),
                         ('Past simple', 'was / were + V3', 'The story was reported in the paper.', 'past simple was were'),
                         ('Past continuous', 'was / were + being + V3', 'They were being watched carefully.', 'past continuous was were being'),
                         ('Present perfect', 'has / have + been + V3', 'He has been hurt.', 'present perfect simple have has been'),
                         ('Past perfect', 'had + been + V3', 'An important discovery had been made.', 'past perfect simple had been'),
                         ('Modal (can / will / might …)', 'modal + be + V3', 'Reservations can be accepted.', 'modal simple can will might be')]:
        d.card(f'{t} का Passive ढाँचा', f'{f}\nउदाहरण: {ex}', f'Passive form: {t}', f'{f}\nExample: {ex}', tags=['passive'], evidence=ev)
    decks.append(d)
    return [x.out() for x in decks]
