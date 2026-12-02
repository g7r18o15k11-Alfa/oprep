"""Reasoning Essential Kit — alphabet, calendar, clock, direction, series, coding are computed; kinship terms verified."""
import datetime, string
from build_common import Deck

SRC_CALC = 'गणना: Python (tools/build_reasoning.py), VALIDATE.py द्वारा दोबारा जाँची गई'
EX = ['daroga', 'ntpc', 'sscgd', 'agniveer']
A = string.ascii_uppercase
WD_HI = ['सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार']
WD_EN = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']


def build(kin_rows):
    decks = []
    d = Deck('reasoning-alphabet-forward', 'reasoning', 'अक्षरों का स्थान: A = 1 से Z = 26', 'Alphabet positions A = 1 … Z = 26', 'beginner', EX,
             'कोडिंग-डिकोडिंग और अक्षर-श्रृंखला (NTPC PYQ में 600+ प्रश्न) का आधार।', 5, 'table', SRC_CALC)
    for i, ch in enumerate(A, 1):
        d.card(f'{ch} = ?', str(i), f'{ch} = ?', str(i), tags=['अक्षर-स्थान'], calc={'fn': 'alpha_pos', 'args': [ch]})
    decks.append(d)

    d = Deck('reasoning-alphabet-reverse', 'reasoning', 'उल्टा स्थान: A = 26 से Z = 1', 'Reverse positions A = 26 … Z = 1', 'beginner', EX,
             'उल्टी कोडिंग में तुरंत काम आता है: उल्टा स्थान = 27 − सीधा स्थान।', 4, 'table', SRC_CALC)
    for i, ch in enumerate(A, 1):
        d.card(f'{ch} का उल्टा स्थान', str(27 - i), f'Reverse position of {ch}', str(27 - i), tags=['अक्षर-स्थान'], calc={'fn': 'alpha_rev', 'args': [ch]})
    decks.append(d)

    d = Deck('reasoning-alphabet-anchors', 'reasoning', 'EJOTY, स्वर और पहचान-बिंदु', 'EJOTY, vowels and anchor letters', 'beginner', EX,
             'हर अक्षर गिनने की बजाय पहचान-बिंदुओं (5, 10, 15 …) से छलाँग लगाइए।', 5, 'flash', SRC_CALC)
    for ch in 'EJOTY':
        d.card(f'EJOTY: {ch} = ?', str(A.index(ch) + 1), f'EJOTY: {ch} = ?', str(A.index(ch) + 1), tags=['EJOTY'], calc={'fn': 'alpha_pos', 'args': [ch]})
    d.card('EJOTY में अक्षर किस संख्या के गुणज पर हैं?', '5 (E=5, J=10, O=15, T=20, Y=25)', 'EJOTY letters sit at multiples of', '5 (E=5, J=10, O=15, T=20, Y=25)', tags=['EJOTY'], calc={'fn': 'multiples_letters', 'args': [5]})
    d.card('3 के गुणज वाले स्थानों पर अक्षर', ', '.join(A[i - 1] for i in range(3, 27, 3)), 'Letters at multiples of 3', ', '.join(A[i - 1] for i in range(3, 27, 3)), tags=['अक्षर-स्थान'], calc={'fn': 'multiples_letters', 'args': [3]})
    d.card('4 के गुणज वाले स्थानों पर अक्षर', ', '.join(A[i - 1] for i in range(4, 27, 4)), 'Letters at multiples of 4', ', '.join(A[i - 1] for i in range(4, 27, 4)), tags=['अक्षर-स्थान'], calc={'fn': 'multiples_letters', 'args': [4]})
    for ch in 'AEIOU':
        d.card(f'स्वर {ch} का स्थान', str(A.index(ch) + 1), f'Position of vowel {ch}', str(A.index(ch) + 1), tags=['स्वर'], calc={'fn': 'alpha_pos', 'args': [ch]})
    d.card('अंग्रेज़ी वर्णमाला के 5 स्वरों के स्थानों का योग', str(sum(A.index(c) + 1 for c in 'AEIOU')), 'Sum of positions of the 5 vowels', str(sum(A.index(c) + 1 for c in 'AEIOU')), tags=['स्वर'], calc={'fn': 'vowel_sum'})
    d.card('वर्णमाला के बीच के दो अक्षर (13वाँ और 14वाँ)', 'M (13) और N (14)', 'Middle letters (13th, 14th)', 'M (13) and N (14)', tags=['अक्षर-स्थान'], calc={'fn': 'middle_letters'})
    d.card('A से Z तक सभी स्थानों का योग', str(sum(range(1, 27))), 'Sum of all positions A..Z', str(sum(range(1, 27))), tags=['अक्षर-स्थान'], calc={'fn': 'alpha_total'})
    decks.append(d)

    d = Deck('reasoning-opposite-letters', 'reasoning', 'विपरीत अक्षर-जोड़े (A↔Z, B↔Y …)', 'Opposite letter pairs (A↔Z, B↔Y …)', 'beginner', EX,
             'उल्टी कोडिंग (CAT → XZG) के प्रश्न: जोड़े का योग हमेशा 27।', 5, 'table', SRC_CALC)
    for i in range(13):
        d.card(f'{A[i]} ↔ ?', A[25 - i], f'{A[i]} ↔ ?', A[25 - i], tags=['विपरीत अक्षर'], calc={'fn': 'opp', 'args': [A[i]]})
    decks.append(d)

    # coding basics (examples computed)
    d = Deck('reasoning-coding-basics', 'reasoning', 'कोडिंग-डिकोडिंग के मूल पैटर्न', 'Coding-decoding basic patterns', 'intermediate', EX,
             'NTPC PYQ में 600+ कोडिंग प्रश्न; ज़्यादातर इन्हीं पैटर्न से बनते हैं।', 4, 'flash', SRC_CALC)
    for w, k in [('CAT', 1), ('DOG', 2), ('BOOK', -1), ('RAIN', 3)]:
        enc = ''.join(A[(A.index(c) + k) % 26] for c in w)
        d.card(f'हर अक्षर {k:+d} खिसकाएँ: {w} → ?', enc, f'Shift each letter by {k:+d}: {w} → ?', enc, tags=['कोडिंग', 'shift'], calc={'fn': 'code_shift', 'args': [w, k]})
    for w in ['CAT', 'GOLD', 'MILK']:
        enc = ''.join(A[25 - A.index(c)] for c in w)
        d.card(f'विपरीत अक्षर से कोड: {w} → ?', enc, f'Opposite-letter code: {w} → ?', enc, tags=['कोडिंग', 'opposite'], calc={'fn': 'code_rev', 'args': [w]})
    for w in ['CAT', 'BAD', 'PEN', 'ACE']:
        s = sum(A.index(c) + 1 for c in w)
        d.card(f'स्थान-योग कोड: {w} = ?', str(s), f'Position-sum code: {w} = ?', str(s), tags=['कोडिंग', 'sum'], calc={'fn': 'word_sum', 'args': [w]})
    for w in ['PLAY', 'STAR']:
        d.card(f'उल्टा लिखें: {w} → ?', w[::-1], f'Write in reverse: {w} → ?', w[::-1], tags=['कोडिंग', 'reverse'], calc={'fn': 'word_reverse', 'args': [w]})
    decks.append(d)

    # number series patterns
    series = [
        ('squares', 'n²', [1, 4, 9, 16, 25]), ('cubes', 'n³', [1, 8, 27, 64, 125]), ('primes', 'अभाज्य संख्याएँ', [2, 3, 5, 7, 11]),
        ('sq_plus1', 'n² + 1', [2, 5, 10, 17, 26]), ('sq_minus1', 'n² − 1', [0, 3, 8, 15, 24]), ('cube_plus1', 'n³ + 1', [2, 9, 28, 65, 126]),
        ('fib', 'पिछले दो पदों का योग (फिबोनाची)', [1, 1, 2, 3, 5, 8]), ('triangular', 'त्रिभुजीय संख्याएँ n(n+1)/2', [1, 3, 6, 10, 15]),
        ('x2', 'हर बार × 2', [3, 6, 12, 24, 48]), ('x2p1', '× 2 + 1', [1, 3, 7, 15, 31]), ('x3m1', '× 3 − 1', [2, 5, 14, 41, 122]),
        ('diff_inc', 'अंतर 1, 2, 3, 4 … बढ़ता है', [5, 6, 8, 11, 15]), ('diff_odd', 'अंतर विषम संख्याएँ (3, 5, 7 …)', [1, 4, 9, 16, 25]),
        ('nxn1', 'n × (n + 1)', [2, 6, 12, 20, 30]), ('prime_sq', 'अभाज्य संख्याओं के वर्ग', [4, 9, 25, 49, 121]), ('alt_add', 'बारी-बारी +3, ×2', [2, 5, 10, 13, 26]),
    ]
    d = Deck('reasoning-number-series', 'reasoning', 'संख्या-श्रृंखला के आम पैटर्न', 'Common number-series patterns', 'intermediate', EX,
             'हमारे बैंक में 1,100+ श्रृंखला प्रश्न (ज़्यादातर NTPC); पैटर्न पहचानना ही आधा हल है।', 4, 'flash', SRC_CALC)
    for sid, rule, terms in series:
        nxt = next_term(sid, terms)
        d.card(', '.join(map(str, terms)) + ', ?', f'{nxt}  (नियम: {rule})', ', '.join(map(str, terms)) + ', ?', f'{nxt}', tags=['श्रृंखला'], calc={'fn': 'series', 'id': sid, 'args': terms})
    decks.append(d)

    # calendar
    d = Deck('reasoning-calendar', 'reasoning', 'कैलेंडर: विषम दिन और लीप वर्ष', 'Calendar: odd days & leap years', 'intermediate', EX,
             'कैलेंडर प्रश्न कम आते हैं पर नियम याद हो तो पक्के अंक।', 3, 'flash', SRC_CALC)
    d.card('साधारण वर्ष में कितने विषम दिन (odd days)?', f'{365 % 7}  (365 = 52 सप्ताह + 1 दिन)', 'Odd days in an ordinary year', f'{365 % 7}', tags=['कैलेंडर'], calc={'fn': 'odd_days_days', 'args': [365]})
    d.card('लीप वर्ष में कितने विषम दिन?', f'{366 % 7}  (366 = 52 सप्ताह + 2 दिन)', 'Odd days in a leap year', f'{366 % 7}', tags=['कैलेंडर'], calc={'fn': 'odd_days_days', 'args': [366]})
    for c in [100, 200, 300, 400]:
        v = century_odd(c)
        d.card(f'{c} वर्षों में कितने विषम दिन?', str(v), f'Odd days in {c} years', str(v), tags=['कैलेंडर'], calc={'fn': 'century_odd', 'args': [c]})
    d.card('लीप वर्ष की पहचान', 'साधारण वर्ष: 4 से विभाज्य हो तो लीप। शताब्दी वर्ष (जैसे 1900, 2000): 400 से विभाज्य हो तभी लीप। जैसे 2000 लीप, 1900 लीप नहीं।',
           'Leap-year rule', 'Divisible by 4 → leap; a century year is leap only if divisible by 400 (2000 yes, 1900 no).', tags=['कैलेंडर', 'लीप वर्ष'], calc={'fn': 'leap_rule'})
    for y in [1900, 2000, 2024, 2100]:
        v = 'हाँ' if (y % 4 == 0 and (y % 100 != 0 or y % 400 == 0)) else 'नहीं'
        d.card(f'क्या {y} लीप वर्ष है?', v, f'Is {y} a leap year?', 'Yes' if v == 'हाँ' else 'No', tags=['लीप वर्ष'], calc={'fn': 'is_leap', 'args': [y]})
    months = [('जनवरी', 31), ('फ़रवरी (साधारण वर्ष)', 28), ('फ़रवरी (लीप वर्ष)', 29), ('अप्रैल', 30), ('जुलाई', 31)]
    for m, days in months:
        d.card(f'{m} में कितने विषम दिन?', str(days % 7), f'Odd days in {m}', str(days % 7), tags=['कैलेंडर'], calc={'fn': 'odd_days_days', 'args': [days]})
    d.card('विषम दिन संख्या → सप्ताह का दिन (गणना रविवार = 0 से)', '0 रविवार, 1 सोमवार, 2 मंगलवार, 3 बुधवार, 4 गुरुवार, 5 शुक्रवार, 6 शनिवार',
           'Odd-day number → weekday (Sunday = 0)', '0 Sun, 1 Mon, 2 Tue, 3 Wed, 4 Thu, 5 Fri, 6 Sat', tags=['कैलेंडर'], calc={'fn': 'oddday_map'})
    for dt in ['1947-08-15', '1950-01-26', '2000-01-01', '2001-01-01', '2026-01-01']:
        wd = datetime.date.fromisoformat(dt).weekday()
        y, m_, dd = dt.split('-')
        d.card(f'{int(dd)}-{int(m_)}-{y} को सप्ताह का कौन-सा दिन था?', WD_HI[wd], f'Weekday on {dt}?', WD_EN[wd], tags=['कैलेंडर', 'तिथि'], calc={'fn': 'weekday', 'args': [dt]})
    d.card('किसी साधारण वर्ष का कैलेंडर अगली बार कब दोहराता है? (उदाहरण 2025)', f'{repeat_year(2025)}', 'Next year with the same calendar as 2025', str(repeat_year(2025)), tags=['कैलेंडर'], calc={'fn': 'repeat_year', 'args': [2025]})
    d.card('लीप वर्ष 2024 का कैलेंडर अगली बार किस वर्ष दोहराएगा?', f'{repeat_year(2024)}', 'Next year with the same calendar as 2024', str(repeat_year(2024)), tags=['कैलेंडर'], calc={'fn': 'repeat_year', 'args': [2024]})
    decks.append(d)

    # clock
    d = Deck('reasoning-clock', 'reasoning', 'घड़ी: कोण और सुइयों के नियम', 'Clock: angles and hand rules', 'intermediate', EX,
             'घड़ी के प्रश्न सूत्र से 30 सेकंड में हल होते हैं।', 3, 'flash', SRC_CALC)
    d.card('घंटे और मिनट की सुई के बीच कोण का सूत्र (H घंटे M मिनट)', 'कोण = |30H − 5.5M|  (360 से ज़्यादा आए तो 360 में से घटाएँ)', 'Angle between hands at H:M', 'θ = |30H − 5.5M|', tags=['घड़ी'], calc={'fn': 'clock_formula'})
    d.card('मिनट की सुई 1 मिनट में कितने अंश घूमती है?', '6°', 'Minute hand per minute', '6°', tags=['घड़ी'], calc={'fn': 'clock_rate', 'args': ['min']})
    d.card('घंटे की सुई 1 मिनट में कितने अंश घूमती है?', '0.5° (1 घंटे में 30°)', 'Hour hand per minute', '0.5° (30° per hour)', tags=['घड़ी'], calc={'fn': 'clock_rate', 'args': ['hour']})
    for h, m in [(3, 0), (6, 0), (9, 0), (3, 30), (4, 20), (7, 20), (2, 15), (5, 30)]:
        ang = clock_angle(h, m)
        d.card(f'{h}:{m:02d} बजे सुइयों के बीच (छोटा) कोण', f'{ang}°', f'Angle at {h}:{m:02d}', f'{ang}°', tags=['घड़ी'], calc={'fn': 'clock_angle', 'args': [h, m]})
    n = clock_events()
    for key, hi, en in [('coincide', 'दिन (24 घंटे) में सुइयाँ कितनी बार एक-दूसरे पर आती हैं?', 'Hands coincide in 24 hours'),
                        ('straight', 'दिन में सुइयाँ कितनी बार एक सीध में विपरीत (180°) होती हैं?', 'Hands opposite (180°) in 24 hours'),
                        ('right', 'दिन में सुइयाँ कितनी बार समकोण (90°) बनाती हैं?', 'Hands at right angle in 24 hours')]:
        d.card(hi, str(n[key]), en, str(n[key]), tags=['घड़ी'], calc={'fn': 'clock_events', 'args': [key]})
    for h, m in [(3, 40), (8, 15), (10, 10)]:
        mh, mm = mirror_time(h, m)
        d.card(f'दर्पण में {h}:{m:02d} कैसा दिखेगा?', f'{mh}:{mm:02d}  (नियम: 11:60 में से घटाएँ)', f'Mirror image of {h}:{m:02d}', f'{mh}:{mm:02d}', tags=['घड़ी', 'दर्पण'], calc={'fn': 'mirror_time', 'args': [h, m]})
    decks.append(d)

    # direction
    D_HI = {'N': 'उत्तर', 'E': 'पूर्व', 'S': 'दक्षिण', 'W': 'पश्चिम', 'NE': 'उत्तर-पूर्व', 'SE': 'दक्षिण-पूर्व', 'SW': 'दक्षिण-पश्चिम', 'NW': 'उत्तर-पश्चिम'}
    D_EN = {'N': 'North', 'E': 'East', 'S': 'South', 'W': 'West', 'NE': 'North-East', 'SE': 'South-East', 'SW': 'South-West', 'NW': 'North-West'}
    d = Deck('reasoning-direction', 'reasoning', 'दिशा: मुड़ने के नियम', 'Directions: turning rules', 'beginner', EX,
             'दिशा के प्रश्न (NTPC में ~290) में "दाएँ-बाएँ मुड़ने" की तालिका याद हो तो चित्र बनाना आसान।', 4, 'table', SRC_CALC)
    for face in ['N', 'E', 'S', 'W']:
        for turn, th in [('R', 'दाएँ'), ('L', 'बाएँ'), ('U', 'पीछे (180°)')]:
            r = turn_dir(face, turn)
            d.card(f'मुँह {D_HI[face]} की ओर, {th} मुड़े → ?', D_HI[r], f'Facing {D_EN[face]}, turn {dict(R="right", L="left", U="back")[turn]} → ?', D_EN[r], tags=['दिशा'], calc={'fn': 'turn', 'args': [face, turn]})
    for face, deg, cw in [('N', 45, True), ('E', 135, False), ('S', 225, True)]:
        r = turn_deg(face, deg, cw)
        d.card(f'मुँह {D_HI[face]} की ओर, {deg}° {"दक्षिणावर्त (clockwise)" if cw else "वामावर्त (anticlockwise)"} → ?', D_HI[r],
               f'Facing {D_EN[face]}, {deg}° {"clockwise" if cw else "anticlockwise"} → ?', D_EN[r], tags=['दिशा'], calc={'fn': 'turn_deg', 'args': [face, deg, cw]})
    for a, b in [(3, 4), (6, 8), (5, 12)]:
        dist = int((a * a + b * b) ** 0.5)
        d.card(f'{a} किमी उत्तर, फिर {b} किमी पूर्व — आरंभ से सीधी दूरी?', f'{dist} किमी (पाइथागोरस)', f'{a} km north then {b} km east — straight distance?', f'{dist} km', tags=['दिशा'], calc={'fn': 'pyth_dist', 'args': [a, b]})
    decks.append(d)

    # kinship terms
    d = Deck('reasoning-relations', 'reasoning', 'रक्त-संबंध के शब्द (हिंदी-अंग्रेज़ी)', 'Blood-relation terms (Hindi-English)', 'beginner', EX,
             'रक्त-संबंध NTPC का बड़ा टॉपिक (~800 प्रश्नों में रिश्तों के शब्द); हिंदी माध्यम के प्रश्नों में चाचा, मामा, भांजा जैसे शब्द सीधे आते हैं।', 4, 'table',
             'हिंदी शब्दसागर (नागरी प्रचारिणी सभा), hi.wikisource.org; अंग्रेज़ी अर्थ: WordNet 3.0 (Princeton)')
    for r in kin_rows:
        d.card(r['front_hi'], r['back_hi'], r.get('front_en'), r.get('back_en'), tags=['रक्त-संबंध'], source=r['source'])
    decks.append(d)

    # venn basics (logic)
    d = Deck('reasoning-venn', 'reasoning', 'वेन आरेख: तीन मूल स्थितियाँ', 'Venn diagram: three basic cases', 'beginner', EX,
             'वर्गों के आपसी संबंध पहचानने का तरीका; उदाहरण तर्क से जाँचे जा सकते हैं।', 2, 'flash',
             'तर्कशास्त्र का समुच्चय-संबंध नियम (उदाहरण स्वयं लिखे गए)')
    for fh, bh, fe, be in [
        ('एक वर्ग पूरा दूसरे में शामिल (जैसे: गुलाब, फूल)', 'एक वृत्त दूसरे वृत्त के अंदर (हर गुलाब फूल है)', 'One class inside another (rose, flower)', 'One circle inside the other'),
        ('दो वर्ग जिनमें कुछ सदस्य साझा (जैसे: डॉक्टर, महिलाएँ)', 'दो कटते (overlapping) वृत्त', 'Two classes sharing some members (doctors, women)', 'Two overlapping circles'),
        ('दो वर्ग जिनमें कोई साझा सदस्य नहीं (जैसे: बिल्ली, कुत्ता)', 'दो अलग-अलग वृत्त', 'Two classes with nothing in common (cat, dog)', 'Two separate circles'),
        ('तीन वर्ग एक के अंदर एक (जैसे: पटना, बिहार, भारत)', 'तीन वृत्त एक-दूसरे के भीतर', 'Three nested classes (Patna, Bihar, India)', 'Three concentric/nested circles'),
        ('एक बड़ा वर्ग जिसमें दो अलग वर्ग (जैसे: पशु, गाय, घोड़ा)', 'बड़े वृत्त के अंदर दो अलग वृत्त', 'One big class containing two separate ones (animal, cow, horse)', 'Two separate circles inside a big circle'),
        ('दो अलग वर्ग, दोनों तीसरे से कुछ साझा (जैसे: पुरुष, महिलाएँ, शिक्षक)', 'दो अलग वृत्त, तीसरा वृत्त दोनों को काटे', 'Two separate classes both overlapping a third (men, women, teachers)', 'Third circle cuts both separate circles'),
    ]:
        d.card(fh, bh, fe, be, tags=['वेन'])
    decks.append(d)
    return [x.out() for x in decks]


def next_term(sid, t):
    n = len(t) + 1
    if sid == 'squares': return n * n
    if sid == 'cubes': return n ** 3
    if sid == 'primes': return next_prime(t[-1])
    if sid == 'sq_plus1': return n * n + 1
    if sid == 'sq_minus1': return n * n - 1
    if sid == 'cube_plus1': return n ** 3 + 1
    if sid == 'fib': return t[-1] + t[-2]
    if sid == 'triangular': return n * (n + 1) // 2
    if sid == 'x2': return t[-1] * 2
    if sid == 'x2p1': return t[-1] * 2 + 1
    if sid == 'x3m1': return t[-1] * 3 - 1
    if sid == 'diff_inc': return t[-1] + (t[-1] - t[-2]) + 1
    if sid == 'diff_odd': return t[-1] + (t[-1] - t[-2]) + 2
    if sid == 'nxn1': return n * (n + 1)
    if sid == 'prime_sq': p = next_prime(round(t[-1] ** 0.5)); return p * p
    if sid == 'alt_add': return t[-1] + 3
    raise ValueError(sid)


def next_prime(x):
    y = x + 1
    while any(y % k == 0 for k in range(2, int(y ** 0.5) + 1)):
        y += 1
    return y


def century_odd(c):
    days = c * 365 + (c // 4 - c // 100 + c // 400)
    return days % 7


def repeat_year(y):
    import calendar
    ref = (datetime.date(y, 1, 1).weekday(), calendar.isleap(y))
    z = y + 1
    while (datetime.date(z, 1, 1).weekday(), calendar.isleap(z)) != ref:
        z += 1
    return z


def clock_angle(h, m):
    a = abs(30 * h - 5.5 * m) % 360
    a = min(a, 360 - a)
    return int(a) if a == int(a) else a


def clock_events():
    # simulate in 1/11-minute steps over 24h (exact fractions)
    from fractions import Fraction
    res = {'coincide': 0, 'straight': 0, 'right': 0}
    step = Fraction(1, 11)
    t = Fraction(0)
    while t < 24 * 60:
        rel = (Fraction(11, 2) * t) % 360  # minute hand ahead of hour hand
        if rel == 0: res['coincide'] += 1
        if rel == 180: res['straight'] += 1
        if rel in (90, 270): res['right'] += 1
        t += step
    return res


def mirror_time(h, m):
    total = (11 * 60 + 60) - (h * 60 + m)
    mh, mm = divmod(total, 60)
    if mh > 12: mh -= 12
    if mh == 0: mh = 12
    return mh, mm


def turn_dir(face, turn):
    order = ['N', 'E', 'S', 'W']
    i = order.index(face)
    return order[(i + {'R': 1, 'L': -1, 'U': 2}[turn]) % 4]


def turn_deg(face, deg, cw):
    order = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW']
    i = order.index(face)
    k = deg // 45
    return order[(i + (k if cw else -k)) % 8]
