#!/usr/bin/env python3
"""11 नई परीक्षाएँ (QA PASS, 30 दिसं 2026): NDA, CDS, UPSC प्रारंभिक, विधान परिषद, पटना हाई कोर्ट, फ़ायरमैन-होमगार्ड, BSSC की तीन, SSC मैट्रिक और स्टेनो।

इनके नोट, वन-लाइनर और MCQ पूरे और दोनों भाषाओं में बने-बनाए आते हैं (missing_topics_26dec/<परीक्षा>/), इसलिए बैंक से भराई नहीं; पाठ जस का तस।
कड़ी के शुरू में --clear, add_gap_topics.py के साथ लगाना; उसके बाद वाले साफ़-सफ़ाई के कदम इन पर भी चलते हैं। हर बार वही नतीजा।
info.json (पात्रता, अंक, समय, कटौती, स्रोत) content/<परीक्षा>/ में हाथ से, स्रोत से मिलाकर।
"""
import collections, json, math, os, re, shutil, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from add_exam import CHAPTER_EN, GK, MNT, QT, SUBJECTS, form  # noqa: E402
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from fill_mcq import bump  # noqa: E402

SRC = MNT + 'missing_topics_26dec/'
DATE = '2026-12-30'
CHAP = {  # मास्टर सूची में नहीं; छात्र को इसी क्रम में दिखें
    'MAT-NAL': ('बीजगणित और आव्यूह', 'Algebra and Matrices'), 'MAT-NTR': ('त्रिकोणमिति', 'Trigonometry'), 'MAT-NCO': ('निर्देशांक ज्यामिति', 'Coordinate Geometry'),
    'MAT-NDI': ('फलन और अवकलन', 'Functions and Differentiation'), 'MAT-NIN': ('समाकलन और अवकल समीकरण', 'Integration and Differential Equations'), 'MAT-NVE': ('सदिश', 'Vectors'),
    'MAT-NST': ('सांख्यिकी और प्रायिकता', 'Statistics and Probability'),
    'MAT-CNU': ('संख्या पद्धति', 'Number System'), 'MAT-CAR': ('अंकगणित', 'Arithmetic'), 'MAT-CAL': ('बीजगणित', 'Algebra'), 'MAT-CTR': ('त्रिकोणमिति', 'Trigonometry'), 'MAT-CGE': ('ज्यामिति', 'Geometry'),
    'MAT-CME': ('क्षेत्रमिति', 'Mensuration'), 'MAT-CST': ('सांख्यिकी और आँकड़े', 'Statistics and Data'),
    'CMP-PSG': ('गद्यांश', 'Passages'), 'CMP-COM': ('संचार और निर्णय', 'Communication and Decisions')}
TITLE_EN = {'mb-hin-grm-01': 'Alphabet and Pronunciation (Hindi)', 'mb-hin-lit-02': 'History of Hindi Literature', 'mb-hin-lit-03': 'Works and Authors', 'mb-hin-wrd-03': 'Prefix', 'mb-hin-wrd-04': 'Suffix'}  # बाकी परीक्षाओं वाले ही नाम
MONTH = {'जनवरी': 1, 'फ़रवरी': 2, 'मार्च': 3, 'अप्रैल': 4, 'मई': 5, 'जून': 6, 'जुलाई': 7, 'अगस्त': 8, 'सितंबर': 9, 'अक्टूबर': 10, 'नवंबर': 11, 'दिसंबर': 12}
SCI = ['PHY', 'CHE', 'BIO', 'ENV', 'STC']
SOC = [s for s in GK if s not in SCI]
KEY26 = 'UPSC का असली पर्चा; 2026 के उत्तर आयोग की अस्थायी कुंजी से, बाकी ALFA ने हल किए'
SOLVED = 'असली पर्चा; आधिकारिक कुंजी सार्वजनिक नहीं मिली, उत्तर ALFA ने हल किए'
BSSC = 'BSSC का असली पर्चा; उत्तर आयोग के आदर्श उत्तर से'
SHEET = 'असली प्रश्न-शीट; उत्तर SSC के सही दिखाए विकल्प से'


def rule(neg):
    return f'हर ग़लत उत्तर पर {round(neg, 2)} अंक कटेगा' if neg else 'ग़लत उत्तर पर कोई कटौती नहीं'


def P(slug, day, hi, en, n, minute, mark, neg, src, note=None, note_en=None):
    """एक असली पेपर: नाम, पूरे प्रश्न, मिनट, अंक, कटौती, स्रोत; note = छात्र को दिखने वाली सावधानी"""
    return {'slug': slug, 'day': day, 'hi': hi, 'en': en, 'n': n, 'min': minute, 'mark': mark, 'neg': neg, 'src': src, 'note': note, 'note_en': note_en}


def nda(r, s):
    m = re.fullmatch(r'NDA-(I+) (\d{4})', r['paper'])
    hi, en, w = f'NDA और NA ({m[1]}) {m[2]}', f'NDA & NA ({m[1]}) {m[2]}', len(m[1])
    return P(f'{m[2]}-{w}-maths', m[2], f'{hi}: गणित', f'{en}: Mathematics', 120, 150, 2.5, 2.5 / 3, KEY26) if s == 'MAT' else \
        P(f'{m[2]}-{w}-gat', m[2], f'{hi}: सामान्य योग्यता परीक्षण (GAT)', f'{en}: General Ability Test (GAT)', 150, 150, 4, 4 / 3, KEY26)


def cds(r, s):
    m = re.fullmatch(r'CDS-(I+) (\d{4})', r['paper'])
    k, hi, en, n = {'MAT': ('maths', 'प्रारंभिक गणित', 'Elementary Mathematics', 100), 'ENG': ('english', 'अंग्रेज़ी', 'English', 120)}.get(s, ('gk', 'सामान्य ज्ञान', 'General Knowledge', 120))
    return P(f'{m[2]}-{len(m[1])}-{k}', m[2], f'CDS ({m[1]}) {m[2]}: {hi}', f'CDS ({m[1]}) {m[2]}: {en}', n, 120, 100 / n, 100 / n / 3, KEY26)


def upsc(r, s):
    y = r['y']
    src = 'UPSC का असली पर्चा; ' + ('उत्तर आयोग की अंतिम कुंजी से' if 2020 <= y <= 2024 else 'उत्तर आयोग की अस्थायी कुंजी से' if y == 2026 else 'उत्तर ALFA ने हल किए')
    return P(f'{y}-csat', str(y), f'UPSC प्रारंभिक {y} पेपर 2: CSAT', f'UPSC Prelims {y} Paper 2: CSAT', 80, 120, 2.5, 2.5 / 3, src) if 'CSAT' in r['paper'] else \
        P(f'{y}-gs', str(y), f'UPSC प्रारंभिक {y} पेपर 1: सामान्य अध्ययन', f'UPSC Prelims {y} Paper 1: General Studies', 100, 120, 2, 2 / 3, src)


OUR = ('हमारी प्रति में इस पर्चे का निर्देश-पन्ना नहीं; समय और अंक ', 'Our copy of this paper has no instruction page; time and marks follow ')
VP_N = (OUR[0] + '2025 के विज्ञापन के नियम से', OUR[1] + 'the 2025 advertisement')
PHC_N = (OUR[0] + 'असिस्टेंट 2023 की योजना से', OUR[1] + 'the Assistant 2023 scheme')
FIRE_N = (OUR[0] + 'फ़ायरमैन 2021 के विज्ञापन से, जिसमें कटौती का ज़िक्र नहीं', OUR[1] + 'the 2021 Fireman advertisement, which mentions no deduction')
OA_N = (OUR[0] + 'मई 2025 के पर्चे के नियम से', OUR[1] + 'the May 2025 paper')
NAMED = {
    'vidhan_parishad': {'सहायक 2023': P('2023-10-01-asst', '2023-10-01', 'बिहार विधान परिषद सहायक, 01.10.2023', 'Bihar Vidhan Parishad Assistant, 01.10.2023', 100, 120, 4, 1, SOLVED, *VP_N),
                        'DEO 2023': P('2023-09-24-deo', '2023-09-24', 'बिहार विधान परिषद डेटा एंट्री ऑपरेटर, 24.09.2023', 'Bihar Vidhan Parishad Data Entry Operator, 24.09.2023', 100, 120, 4, 1, SOLVED, *VP_N),
                        'DEO 2026': P('2026-05-10-deo', '2026-05-10', 'बिहार विधान परिषद डेटा एंट्री ऑपरेटर, 10.05.2026', 'Bihar Vidhan Parishad Data Entry Operator, 10.05.2026', 100, 120, 4, 1, SOLVED)},
    'patna_high_court': {'असिस्टेंट 2016': P('2016-05-24-asst', '2016-05-24', 'पटना उच्च न्यायालय असिस्टेंट, 24.05.2016', 'Patna High Court Assistant, 24.05.2016', 100, 120, 1, 0, SOLVED, *PHC_N),
                         'असिस्टेंट 2023': P('2023-04-30-asst', '2023-04-30', 'पटना उच्च न्यायालय असिस्टेंट, 30.04.2023', 'Patna High Court Assistant, 30.04.2023', 100, 120, 1, 0, SOLVED),
                         'मज़दूर 2025': P('2025-06-22-mazdoor', '2025-06-22', 'पटना उच्च न्यायालय मज़दूर, 22.06.2025', 'Patna High Court Mazdoor, 22.06.2025', 100, 120, 1, 0, SOLVED,
                                        'विज्ञापन में ग़लत उत्तर पर कटौती का ज़िक्र नहीं, इसलिए यहाँ भी कटौती नहीं', 'The advertisement mentions no deduction for wrong answers, so none here')},
    'bihar_fireman_homeguard': {'फ़ायरमैन 2013': P('2013-12-15-fireman', '2013-12-15', 'बिहार फ़ायरमैन, 15.12.2013', 'Bihar Fireman, 15.12.2013', 100, 120, 1, 0, SOLVED, *FIRE_N),
                                'फ़ायरमैन 2022': P('2022-03-27-fireman', '2022-03-27', 'बिहार फ़ायरमैन, 27.03.2022', 'Bihar Fireman, 27.03.2022', 100, 120, 1, 0, SOLVED,
                                                 'विज्ञापन में ग़लत उत्तर पर कटौती का ज़िक्र नहीं, इसलिए यहाँ भी कटौती नहीं', 'The advertisement mentions no deduction for wrong answers, so none here'),
                                'होमगार्ड 2021': P('2021-homeguard', '2021', 'बिहार होमगार्ड 2021', 'Bihar Home Guard 2021', 100, 120, 1, 0, SOLVED, *FIRE_N)},
    'bssc_office_attendant': {'सितंबर 2024 (आठवीं स्तर)': P('2024-09-15', '2024-09-15', 'BSSC कार्यालय परिचारी, 15.09.2024 (आठवीं स्तर)', 'BSSC Office Attendant, 15.09.2024 (Class 8 level)', 100, 120, 1, 0, BSSC, *OA_N),
                              'सितंबर 2024 (दसवीं स्तर)': P('2024-09-19', '2024-09-19', 'BSSC कार्यालय परिचारी, 19.09.2024 (दसवीं स्तर)', 'BSSC Office Attendant, 19.09.2024 (Class 10 level)', 100, 120, 1, 0, BSSC, *OA_N),
                              'मई 2025': P('2025-05-11', '2025-05-11', 'BSSC कार्यालय परिचारी, 11.05.2025', 'BSSC Office Attendant, 11.05.2025', 100, 120, 1, 0, BSSC)},
    'bssc_field_assistant': {'अगस्त 2025': P('2025-08-10', '2025-08-10', 'BSSC क्षेत्र सहायक, 10.08.2025', 'BSSC Field Assistant, 10.08.2025', 150, 135, 4, 1, BSSC)},
    'bssc_ldc_welfare': {'2025 का पेपर': P('2025', '2025', 'BSSC कल्याण व्यवस्थापक और LDC, 2025', 'BSSC Welfare Organiser and LDC, 2025', 50, 60, 4, 0, BSSC)},
}
PART = ('असली पाली का केवल सामान्य जागरूकता खंड', 'Only the General Awareness section of the real shift')


def named(ex):
    return lambda r, s: NAMED[ex][r['paper']]


def shift(r, head, head_en, n, minute, mark, neg):
    m = re.search(r'(\d+) (\S+) (\d{4}) पाली (\d)', r['paper'])
    day = f'{m[3]}-{MONTH[m[2]]:02d}-{int(m[1]):02d}'
    dmy = f'{int(m[1]):02d}.{MONTH[m[2]]:02d}.{m[3]}'
    return P(f'{day}-s{m[4]}', day, f'{head} {dmy}, पाली {m[4]}: सामान्य जागरूकता', f'{head_en} {dmy}, Shift {m[4]}: General Awareness', n, minute, mark, neg, SHEET, *PART)


def matric(r, s):
    f = re.match(r'फेज़ (\d+)', r['paper'])[1]
    return shift(r, f'SSC मैट्रिक फेज़ {f}:', f'SSC Matric Phase {f}:', 25, 15, 2, .5)


def steno(r, s):
    return shift(r, 'SSC स्टेनो', 'SSC Steno', 50, 30, 1, .25)


# pl: प्रश्न पर दिखने वाला पेपर का नाम; recent: ताज़ा कहाँ से; pat: "+" वाले अभ्यास मॉक का ढाँचा (प्रश्न, मिनट, अंक, कटौती); sec: खंड
NEW = {
    'nda': dict(paper=nda, pl='{}', recent=2025, pat=(150, 150, 4, 4 / 3), sec=[(50, ['ENG']), (100, GK)], kit='sscgd',
                basis='सामान्य योग्यता परीक्षण (GAT), 150 प्रश्न: अंग्रेज़ी 50, सामान्य ज्ञान 100; सामान्य ज्ञान के भीतर 2021–2026 के 12 असली पेपरों का अनुपात'),
    'cds': dict(paper=cds, pl='{}', recent=2025, pat=(120, 120, 100 / 120, 100 / 360), sec=[(120, GK)], kit='sscgd', basis='सामान्य ज्ञान का पेपर, 120 प्रश्न; विषयों का अनुपात 2021–2026 के 12 असली पेपरों से'),
    'upsc_prelims': dict(paper=upsc, pl='{}', recent=2023, pat=(100, 120, 2, 2 / 3), sec=[(100, GK)], kit='sscgd', basis='सामान्य अध्ययन (पेपर 1), 100 प्रश्न; विषयों का अनुपात 2015–2026 के 12 असली पेपरों से'),
    'vidhan_parishad': dict(paper=named('vidhan_parishad'), pl='बिहार विधान परिषद {}', recent=2023, pat=(100, 120, 4, 1), sec=[(40, [*SOC, 'BHR']), (30, [*SCI, 'MAT']), (30, ['REA'])], kit='daroga',
                            basis='प्रारंभिक परीक्षा, 100 प्रश्न (विज्ञापन 02/2025): सामान्य अध्ययन 40, विज्ञान और गणित 30, मानसिक क्षमता 30; भीतर का अनुपात 3 असली पेपरों से'),
    'patna_high_court': dict(paper=named('patna_high_court'), pl='पटना उच्च न्यायालय {}', recent=2023, pat=(100, 120, 1, 0), sec=[(25, [x for x in (*GK, 'BHR') if x != 'STC']), (10, ['STC']), (25, ['MAT', 'REA']), (25, ['ENG']), (15, ['HIN'])], kit='daroga',
                             basis='असिस्टेंट प्रारंभिक 2023 की योजना, 100 प्रश्न: सामान्य ज्ञान 25, तर्क और गणित 25, अंग्रेज़ी 25, हिंदी 15, कंप्यूटर 10; भीतर का अनुपात 3 असली पेपरों से'),
    'bihar_fireman_homeguard': dict(paper=named('bihar_fireman_homeguard'), pl='बिहार {}', recent=2021, pat=(100, 120, 1, 0), sec=[(100, [*GK, 'BHR', 'MAT', 'REA', 'HIN', 'ENG'])], kit='daroga', basis='एक पेपर, 100 प्रश्न; विषयों का अनुपात 3 असली पेपरों से'),
    'bssc_office_attendant': dict(paper=named('bssc_office_attendant'), pl='BSSC कार्यालय परिचारी {}', recent=2024, pat=(100, 120, 4, 1), sec=[(30, ['MAT']), (40, [*GK, 'BHR']), (30, ['HIN'])], kit='daroga',
                                  basis='विज्ञापन 06/25: गणित 30, सामान्य ज्ञान 40, हिंदी 30; सामान्य ज्ञान के भीतर 3 असली पेपरों का अनुपात'),
    'bssc_field_assistant': dict(paper=named('bssc_field_assistant'), pl='BSSC क्षेत्र सहायक {}', recent=2025, pat=(150, 135, 4, 1), sec=[(150, [*GK, 'BHR', 'MAT', 'REA'])], kit='daroga', basis='लिखित परीक्षा, 150 प्रश्न; विषयों का अनुपात अगस्त 2025 के असली पेपर से'),
    'bssc_ldc_welfare': dict(paper=named('bssc_ldc_welfare'), pl='BSSC LDC और कल्याण व्यवस्थापक, {}', recent=2025, pat=(50, 60, 4, 0), sec=[(25, [*GK, 'BHR', 'MAT']), (25, ['ENG'])], kit='daroga',
                             basis='विज्ञापन 02/25: भाग 1 में 25 (सामान्य ज्ञान, विज्ञान, गणित, कंप्यूटर), भाग 2 में अंग्रेज़ी 25; भीतर का अनुपात 2025 के असली पेपर से'),
    'ssc_matric': dict(paper=matric, pl='SSC सेलेक्शन पोस्ट (मैट्रिक) {}', recent=2023, pat=(100, 60, 2, .5), sec=[(25, ['REA']), (25, GK), (25, ['MAT']), (25, ['ENG'])], kit='sscgd',
                       basis='कंप्यूटर परीक्षा, 100 प्रश्न: तर्क 25, सामान्य जागरूकता 25, गणित 25, अंग्रेज़ी 25; सामान्य जागरूकता के भीतर 23 असली पालियों का अनुपात'),
    'ssc_steno': dict(paper=steno, pl='SSC स्टेनोग्राफ़र, {}', recent=2024, pat=(200, 120, 1, .25), sec=[(50, ['REA']), (50, GK), (100, ['ENG'])], kit='sscgd',
                      basis='कंप्यूटर परीक्षा, 200 प्रश्न: तर्क 50, सामान्य जागरूकता 50, अंग्रेज़ी 100; सामान्य जागरूकता के भीतर 18 असली पालियों का अनुपात'),
}


def title_en(t, n):
    """अंग्रेज़ी नाम: ख़ाली हो तो TITLE_EN से; "Synonyms (पर्यायवाची शब्द)" में से हिंदी कोष्ठक हटाकर"""
    return re.sub(r'\s*\([^)]*[ऀ-ॿ][^)]*\)', '', n.get('title_en') or TITLE_EN[t])


def tidy(s):
    """स्रोत में टूटे सूत्र-चिह्न (\\text, \\times, _{17} के अवशेष): "50 ext cm" → "50 cm", "¹⁰ extB" → "¹⁰B" """
    s = re.sub(r'(?<=[⁰¹²³⁴-⁹]) ext(?=[A-Z])', '', s)
    s = re.sub(r'(?<![A-Za-z])ext ?(?=[A-Z]|cm|kg|N/m)', '', s).replace(' imes ', ' × ')
    s = re.sub(r'^(?:खंड \(क\) सामान्य अध्ययन / )?Section \(A\) General Studies; ', '', s)  # पर्चे का खंड-शीर्षक पहले प्रश्न में चिपका
    return re.sub(r'_\{(\d+)\}', lambda m: m[1].translate(str.maketrans('0123456789', '₀₁₂₃₄₅₆₇₈₉')), s)


REWORD = {  # 2017 के पुराने प्रश्न की प्रतियाँ: आज "वर्तमान" पढ़कर छात्र ग़लत पद-धारी याद करता (असली NTPC पेपर में पाठ जस का तस रहता है)
    'निम्नलिखित में से कौन नीति (NITI) आयोग के वर्तमान CEO हैं?': ('2017 में नीति आयोग के CEO कौन थे?', 'Who was the CEO of NITI Aayog in 2017?'),
    'निम्नलिखित में से कौन दिल्ली के वर्तमान लोकायुक्त हैं?': ('2017 में दिल्ली के लोकायुक्त कौन थे?', 'Who was the Lokayukta of Delhi in 2017?')}
DROP = {'sst-q-c677-291'}  # स्तंभ A/B की सूची स्रोत में नहीं आई: बिना उसके प्रश्न हल नहीं हो सकता
TREE = {t['code'] for s in read(f'{ROOT}/app/assets/master/tree.json.gz')['subjects'] for c in s['chapters'] for t in c['topics']}  # मास्टर बैंक के टॉपिक: कड़ी (mt) केवल इन्हीं की
QKEYS = ('q', 'o', 'a', 'qe', 'x', 'xe')


def clear():
    ix = [e for e in read(f'{PACK}/index.json.gz') if e['exam'] not in NEW]
    write(f'{PACK}/index.json.gz', ix)
    for e in NEW:
        shutil.rmtree(f'{PACK}/{e}', ignore_errors=True)


def make(ex, chap, names_en):
    k, base = NEW[ex], f'{PACK}/{ex}'
    mcq, ols, notes = (json.load(open(f'{SRC}{ex}/{f}.json', encoding='utf-8')) for f in ('mcq', 'ol', 'notes'))
    assert '⟦' not in json.dumps([mcq, ols, notes], ensure_ascii=False), ex
    mcq = [r for r in mcq if r['id'] not in DROP]
    code = lambda r: r['t'][3:].upper()  # noqa: E731
    rank = {c: n for n, c in enumerate(CHAP)}
    sub_of = {c: s for s, _, _, cs in SUBJECTS for c in cs}
    info = json.load(open(f'{ROOT}/content/{ex}/info.json', encoding='utf-8'))
    for t, n in notes.items():
        n['title_en'] = title_en(t, n)
    for r in mcq:
        for f in ('q', 'qe', 'x', 'xe', 'o', 'oe'):
            if r.get(f):
                r[f] = tidy(r[f]) if isinstance(r[f], str) else [tidy(v) for v in r[f]]
    for r in mcq:
        for f in ('q', 'qe'):  # CDS अंग्रेज़ी का सुमेलन: सूचियों के नाम पंक्ति में नहीं थे, इसलिए तालिका नहीं बनती
            if r.get(f):
                r[f] = re.sub(r'(?s)^(List I को List II से मिलाइए:|Match List I with List II:)\n(A\. .*?)\n(1\. )', r'\1\nList I\n\2\nList II\n\3', r[f])
                if '\nList I\nA. ' in r[f]:  # "clump of", "ownership with": अधूरा नहीं, पर तालिका वाला कोड कटी पंक्ति समझता है
                    r[f] = re.sub(r'(?m)^([A-D1-4]\. .* (?:of|with|to|for|by|in))$', r'\1 …', r[f])
        if not r['pyq'] and r['q'] in REWORD:
            r['q'], r['qe'] = REWORD[r['q']]
    rows, papers, meta, seen = collections.defaultdict(list), collections.defaultdict(list), {}, set()
    for r in mcq:
        s, i = code(r).split('-')[0], f"{ex}-{r['id'].split('-', 1)[1]}"
        assert i not in seen and len(r['o']) == 4 == len(r['oe'] or r['o']) and 0 <= r['a'] < 4 and r['x'] and (s == 'HIN' or r['qe'] and r['oe'] and r['xe']), i  # हिंदी भाषा के प्रश्न का अनुवाद नहीं होता
        seen.add(i)
        q = {'id': i, 's': sub_of[s], **{f: r[f] for f in QKEYS if r.get(f)}, 'a': r['a'], **({'oe': r['oe']} if r['oe'] and r['oe'] != r['o'] else {}), 'df': 2}
        f = QT.get(form({'T': r['q'], 'O': r['o'], 's': s})) or ('numeric' if s == 'MAT' else None)
        if f == 'match' and all(re.match('केवल|I, ', o) for o in r['o']):
            f = 'statement'  # "सातवीं अनुसूची की सूची I" वाला कथन-प्रश्न
        if f == 'match' and s == 'ENG' and not re.search('List|सूची|मिला|सुमेल|जोड़|युग्म', r['q']):
            f = 'statement' if r['o'][0].endswith(' only') else None  # 'pair' शब्द वाला व्याकरण-प्रश्न
        if f:
            q['qt'] = f
        q['or'] = 'pyq' if r['pyq'] else 'bank'
        if r['pyq']:
            q.update(y=r['y'], pl=k['pl'].format(r['paper']))
            p = k['paper'](r, s)
            meta[p['slug']] = p
            papers[p['slug']].append((int(re.sub(r'\D', '', r['id'].rsplit('-', 1)[1])), q))
        q.update(c=r['c'], t=r['t'])
        rows[r['t']].append(q)
    assert set(rows) == set(notes) == {o['t'] for o in ols}, ex  # हर टॉपिक में नोट, वन-लाइनर और MCQ तीनों

    man = {'exam': ex, 'available': True, 'updated': DATE, 'stars': {'1': 'notes', '2': 'oneliners', '3': 'quiz80'}, 'free_chapters': 2,
           'counts': {'q': 0, 'ol': 0, 'notes': 0, 'mocks': 0, 'master_notes': 0}, 'qtc': {}, 'pyq_recent_from': k['recent'], 'subjects': []}
    real = collections.Counter(code(r).split('-')[0] for r in mcq if r['pyq'])
    bp = collections.Counter()
    for n, ss in k['sec']:
        tot = sum(real[s] for s in ss)
        raw = {s: n * real[s] / tot if tot else n / len(ss) for s in ss}
        got = {s: math.floor(v) for s, v in raw.items()}
        for s in sorted(ss, key=lambda s: (got[s] - raw[s], s))[:n - sum(got.values())]:
            got[s] += 1
        for s, v in got.items():
            bp[sub_of[s]] += v
    assert sum(bp.values()) == k['pat'][0], (ex, bp)
    for sid, hi, en, cs in SUBJECTS:
        mine = [t for t in rows if t[3:6].upper().strip('-') in cs]
        if not mine:
            continue
        S = {'id': sid, 'hi': hi, 'en': en, 'q': 0, 'ol': 0, 'parts': 0, 'loose': 0, 'chapters': [], 'qtc': {}, 'pyc': {}, 'rec_basis': 'none', **({'bp': bp[sid]} if bp[sid] else {})}
        flat, line = [], []
        for ch in sorted({t.rsplit('-', 1)[0] for t in mine}, key=lambda c: (cs.index(c[3:].split('-')[0].upper()), rank.get(c[3:].upper(), 0), c)):
            cc = ch[3:].upper()
            hi2, en2 = CHAP.get(cc) or (chap[cc]['hi'], CHAPTER_EN.get(cc) or names_en[chap[cc]['hi']])
            C = {'id': ch, 'hi': hi2, 'en': en2, 'pro': len(S['chapters']) >= 2, 'q': 0, 'topics': [], 'qtc': {}, 'pyq': 0}
            for t in sorted(t for t in mine if t.rsplit('-', 1)[0] == ch):
                qs = sorted(rows[t], key=lambda q: (q['or'] != 'pyq', -(q.get('y') or 0), q['id']))
                T = {'id': t, 'hi': notes[t]['title'], 'en': notes[t]['title_en'], 'notes': True, 'ol': 0, 'q': 0, 'parts': [], **({'mt': t[3:].upper()} if t[3:].upper() in TREE else {}), 'qtc': {}, 'pyc': {}, 'pyq': 0, 'pyq5': 0}
                for q in qs:
                    if q['or'] == 'pyq':
                        for x in (S, T):
                            x['pyc'].setdefault(q.get('qt', 'simple'), [0, 0, 0])[1] += 1
                        C['pyq'] += 1
                        T['pyq'] += 1
                        T['pyq5'] += q['y'] >= k['recent']
                flat += qs
                o = sorted((o for o in ols if o['t'] == t), key=lambda o: o['tier'] != 1)
                line += [{'id': f"{ex}-{r['id'].split('-', 1)[1]}", 's': sid, 'c': ch, 't': t, 'x': r['x'], 'tier': r['tier'], 'xe': r['xe']} for r in o]
                T['ol'] = len(o)
                C['topics'].append(T)
                n = dict(notes[t])
                assert n['md'] and n['md_en'], t
                write(f'{base}/notes/{t}.json.gz', n)
            S['chapters'].append(C)
        man['subjects'].append(S)
        for n in range(0, len(flat), 600):
            write(f'{base}/q/{sid}/{n // 600}.json.gz', flat[n:n + 600])
            bump(man, S, flat[n:n + 600], n // 600, 1)
        S['parts'], S['ol'] = math.ceil(len(flat) / 600), len(line)
        assert len({r['id'] for r in line}) == len(line), sid
        write(f'{base}/ol/{sid}.json.gz', line)
        man['counts']['ol'] += len(line)
    index, small = [], []
    for slug, p in sorted(meta.items()):
        qs = [q for _, q in sorted(papers[slug], key=lambda x: x[0])]
        if len(qs) < .8 * p['n']:  # ऐप भी 80% से कम वाला पेपर नहीं दिखाता (MockMeta.usable); प्रश्न टॉपिक में हैं
            small.append((slug, len(qs), p['n']))
            continue
        m = {'id': f'{ex}-mock-pyq-{slug}', 'kind': 'pyq_paper', 'hi': p['hi'] + ' (PYQ)', 'en': p['en'] + ' (PYQ)', 'year': int(p['day'][:4]), 'date': p['day'], 'n': len(qs), 'total_q': p['n'], 'own_total': True, 'dropped': p['n'] - len(qs),
             'duration_min': math.ceil(p['min'] * len(qs) / p['n']), 'orig_duration_min': p['min'], 'marking': {'correct': p['mark'], 'wrong': p['neg'], 'basis': 'info_json', 'note': rule(p['neg'])},
             'complete': False, **({'note_hi': p['note'], 'note_en': p['note_en']} if p['note'] else {}), 'source': p['src']}
        assert m['dropped'] >= 0, m['id']
        index.append(m)
        write(f"{base}/mocks/{m['id']}.json.gz", {**m, 'questions': qs})
    index.sort(key=lambda m: (-m['year'], m['id']))
    write(f'{base}/mocks/index.json.gz', index)
    man['counts'].update(notes=len(notes), mocks=len(index))
    write(f'{base}/manifest.json.gz', man)
    write(f'{base}/info.json.gz', info)
    n, minute, mark, neg = k['pat']
    counts = {s: bp[s] for s, *_ in SUBJECTS if bp[s]}
    write(f'{base}/blueprint.json.gz', {'exam': ex, 'total_q': n, 'duration_min': minute, 'marks_per_q': mark, 'negative': neg, 'weights': {s: float(v) for s, v in counts.items()}, 'counts': counts,
                                        'basis': k['basis'], 'source': info['source'], 'part_d': None})
    write(f'{base}/essentials.json.gz', read(f"{PACK}/{k['kit']}/essentials.json.gz"))
    ix = [e for e in read(f'{PACK}/index.json.gz') if e['exam'] != ex]
    write(f'{PACK}/index.json.gz', ix + [{'exam': ex, 'name_hi': info['name_hi'], 'name_en': info['name_en'], 'available': True, 'counts': man['counts']}])
    print(ex, man['counts'], 'खाका', counts, 'मॉक नहीं बना' if small else '', small)


if __name__ == '__main__':
    clear()
    if '--clear' not in sys.argv:
        chap = {c['code']: c for s in read(f'{ROOT}/app/assets/master/tree.json.gz')['subjects'] for c in s['chapters']}
        names_en = json.load(open(f'{ROOT}/app/assets/master/names_en.json', encoding='utf-8'))
        for e in NEW:
            make(e, chap, names_en)
