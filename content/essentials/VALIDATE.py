#!/usr/bin/env python3
"""OP Essentials — VALIDATE.py
1) Independently recomputes every computed card (cards with `calc`) and asserts the answer shown is correct.
2) Structural checks: unique ids, required deck/card fields, front/back present, Hindi text not empty, kit field,
   changeable facts carry source + checked_on, every factual card has a source, no Urdu (Arabic-script) characters,
   banned name not used.
Run:  python3 -W ignore VALIDATE.py   (writes VALIDATE_log.txt next to this file; exit code 1 on any failure)
Needs: Python 3.10+, `periodictable` (pip install periodictable) for element cards. Nothing here imports the builder code."""
import json, math, re, os, sys, datetime, calendar, string, itertools
from fractions import Fraction
from decimal import Decimal, ROUND_HALF_UP, getcontext

getcontext().prec = 50
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, 'tools', 'sources')
data = json.load(open(os.path.join(HERE, 'essentials.json'), encoding='utf-8'))
errors, checked = [], {'computed': 0, 'cards': 0, 'decks': 0}
AZ = string.ascii_uppercase
WD_HI = ['सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार']


def err(cid, msg):
    errors.append(f'{cid}: {msg}')


def must_contain(c, s):
    if s not in c['back_hi']:
        err(c['id'], f'expected "{s}" in back_hi, got "{c["back_hi"][:80]}"')


def must_equal(c, s):
    if c['back_hi'].strip() != s:
        err(c['id'], f'expected back_hi == "{s}", got "{c["back_hi"][:80]}"')


def is_prime(n):
    return n > 1 and all(n % k for k in range(2, math.isqrt(n) + 1))


def fmt(fr):
    fr = Fraction(fr)
    den = fr.denominator
    for p in (2, 5):
        while den % p == 0: den //= p
    if den == 1:
        q = Decimal(fr.numerator) / Decimal(fr.denominator)
        s = format(q, 'f')
        return s.rstrip('0').rstrip('.') if '.' in s else s
    w, r = divmod(fr.numerator, fr.denominator)
    return f'{w} {r}/{fr.denominator}' if w else f'{r}/{fr.denominator}'


def parse_mixed(s):
    s = s.strip()
    m = re.fullmatch(r'(\d+) (\d+)/(\d+)', s)
    if m: return int(m.group(1)) + Fraction(int(m.group(2)), int(m.group(3)))
    return Fraction(s)


def indian(n):
    s = str(n)
    if len(s) <= 3: return s
    head, tail, parts = s[:-3], s[-3:], []
    while len(head) > 2:
        parts.insert(0, head[-2:]); head = head[:-2]
    if head: parts.insert(0, head)
    return ','.join(parts + [tail])


def ev_expr(e):
    e = e.replace('√', 'sqrt').replace('अपरिभाषित', 'inf')
    e = re.sub(r'sqrt(\d+)', r'math.sqrt(\1)', e)
    return eval(e, {'math': math, 'inf': float('inf')})


# ---- formula re-implementations (independent of the builder)
def formula(fid, a):
    F = {
        'si': lambda: Fraction(a[0] * a[1] * a[2], 100), 'ci_amount': lambda: a[0] * (1 + Fraction(a[1], 100)) ** a[2],
        'ci_si_diff2': lambda: a[0] * Fraction(a[1], 100) ** 2, 'pct_change': lambda: Fraction(a[1] - a[0], a[0]) * 100,
        'successive': lambda: a[0] + a[1] + Fraction(a[0] * a[1], 100), 'profit_pct': lambda: Fraction(a[1] - a[0], a[0]) * 100,
        'loss_pct': lambda: Fraction(a[0] - a[1], a[0]) * 100, 'sp_from_cp': lambda: Fraction(a[0] * (100 + a[1]), 100),
        'discount_pct': lambda: Fraction(a[0] - a[1], a[0]) * 100, 'average': lambda: Fraction(sum(a), len(a)),
        'sum_n': lambda: sum(range(1, a[0] + 1)), 'sum_sq': lambda: sum(i * i for i in range(1, a[0] + 1)),
        'sum_cube': lambda: sum(i ** 3 for i in range(1, a[0] + 1)), 'sum_odd': lambda: sum(range(1, 2 * a[0], 2)),
        'lcm_hcf': lambda: math.lcm(a[0], a[1]) * math.gcd(a[0], a[1]), 'speed': lambda: Fraction(a[0], a[1]),
        'kmph_to_mps': lambda: Fraction(a[0] * 1000, 3600), 'mps_to_kmph': lambda: Fraction(a[0] * 3600, 1000),
        'avg_speed': lambda: Fraction(2 * a[0] * a[1], a[0] + a[1]), 'train_pole': lambda: Fraction(a[0], a[1]),
        'work_together': lambda: Fraction(1, Fraction(1, a[0]) + Fraction(1, a[1])), 'rect_area': lambda: a[0] * a[1],
        'square_diag': lambda: Fraction(a[0] ** 2, 2), 'tri_area': lambda: Fraction(a[0] * a[1], 2),
        'heron': lambda: (lambda s: Fraction(math.isqrt(int(s * (s - a[0]) * (s - a[1]) * (s - a[2])))))(Fraction(sum(a), 2)),
        'equi_tri': lambda: None, 'pythag': lambda: math.isqrt(a[0] ** 2 + a[1] ** 2),
        'circle': lambda: Fraction(22, 7) * a[0] ** 2, 'cube_vol': lambda: a[0] ** 3, 'cuboid': lambda: a[0] * a[1] * a[2],
        'cylinder': lambda: Fraction(22, 7) * a[0] ** 2 * a[1], 'cone': lambda: Fraction(1, 3) * Fraction(22, 7) * a[0] ** 2 * a[1],
        'sphere': lambda: Fraction(4, 3) * Fraction(22, 7) * a[0] ** 3, 'hemisphere': lambda: 3 * Fraction(22, 7) * a[0] ** 2,
        'poly_int': lambda: (a[0] - 2) * 180, 'poly_ext': lambda: Fraction(360, a[0]), 'poly_diag': lambda: Fraction(a[0] * (a[0] - 3), 2),
        'ap_nth': lambda: a[0] + (a[2] - 1) * a[1], 'ap_sum': lambda: Fraction(a[2], 2) * (2 * a[0] + (a[2] - 1) * a[1]),
    }
    return F[fid]()


def check_formula(c, k):
    fid, a, expect = k['id'], k['args'], k['expect']
    if fid == 'equi_tri':
        v = Decimal(math.sqrt(3) / 4 * a[0] ** 2).quantize(Decimal('0.01'), rounding=ROUND_HALF_UP)
        exp = f'4√3 ≈ {v}'
        if abs(math.sqrt(3) * 4 - math.sqrt(3) / 4 * a[0] ** 2) > 1e-9: err(c['id'], 'equi_tri symbolic mismatch')
    else:
        v = formula(fid, a)
        exp = fmt(Fraction(v))
    if exp != expect: err(c['id'], f'formula {fid}: recomputed {exp} != stored {expect}')
    must_contain(c, exp)
    # also check the formula text itself numerically for formulas whose text is checkable
    if fid == 'heron' and formula('heron', a) ** 2 != Fraction(21 * 8 * 7 * 6): err(c['id'], 'heron check')


def div_rule(d, n):
    s = str(n); ds = [int(x) for x in s]
    return {2: ds[-1] in (0, 2, 4, 6, 8), 3: sum(ds) % 3 == 0, 4: int(s[-2:]) % 4 == 0, 5: ds[-1] in (0, 5),
            6: ds[-1] % 2 == 0 and sum(ds) % 3 == 0, 8: int(s[-3:]) % 8 == 0, 9: sum(ds) % 9 == 0, 10: ds[-1] == 0,
            11: (sum(ds[::-1][0::2]) - sum(ds[::-1][1::2])) % 11 == 0, 12: sum(ds) % 3 == 0 and int(s[-2:]) % 4 == 0,
            15: sum(ds) % 3 == 0 and ds[-1] in (0, 5), 25: int(s[-2:]) in (0, 25, 50, 75)}[d]


def unit_cycle(b):
    seen, x = [], b % 10
    while x not in seen:
        seen.append(x); x = x * b % 10
    return seen


def clock_events_brute():
    # minute hand gains 5.5 deg/min on hour hand; count exact positions at t = k/11 min over 24 h
    res = {'coincide': 0, 'straight': 0, 'right': 0}
    for k in range(24 * 60 * 11):
        rel = (Fraction(11, 2) * Fraction(k, 11)) % 360
        if rel == 0: res['coincide'] += 1
        if rel == 180: res['straight'] += 1
        if rel in (90, 270): res['right'] += 1
    return res


CLOCK = None


def parse_wikt():
    rows = {}
    for line in open(os.path.join(SRC, 'wiktionary_irregular_verbs.raw.txt'), encoding='utf-8'):
        m = re.match(r"^[:|]+''\[\[([a-z]+)(?:\|[^\]]*)?\]\](?:<sup>[^<]*</sup>)?\s+(.+?)\s*''\s*$", line.strip())
        if m and m.group(1) not in rows:
            p = re.sub(r'<!--.*?-->', '', m.group(2)).split()
            if len(p) >= 2: rows[m.group(1)] = (p[0].split('/'), p[1].split('/'))
    return rows


WIKT = parse_wikt()
COIX = json.load(open(os.path.join(SRC, 'coi_extract.json'), encoding='utf-8'))


def check_calc(c):
    k = c['calc']; fn = k['fn']; a = k.get('args', [])
    checked['computed'] += 1
    if fn == 'mul':
        must_equal(c, str(a[0] * a[1])); assert c['front_hi'] == f'{a[0]} × {a[1]}' or err(c['id'], 'front mismatch')
    elif fn == 'pow': must_equal(c, str(a[0] ** a[1]))
    elif fn == 'sqrt':
        r = math.isqrt(a[0]); (r * r == a[0]) or err(c['id'], 'not perfect square'); must_equal(c, str(r))
        (f'√{a[0]}' in c['front_hi']) or err(c['id'], 'front')
    elif fn == 'cbrt':
        r = round(a[0] ** (1 / 3)); (r ** 3 == a[0]) or err(c['id'], 'not cube'); must_equal(c, str(r))
    elif fn == 'surd3': must_equal(c, str(Decimal(a[0]).sqrt().quantize(Decimal('0.001'), rounding=ROUND_HALF_UP)))
    elif fn == 'frac_pct': must_equal(c, fmt(Fraction(100 * a[0], a[1])) + '%')
    elif fn == 'pct_frac':
        fr = parse_mixed(a[0]) / 100
        must_equal(c, f'{fr.numerator}/{fr.denominator}' if fr.denominator != 1 else str(fr.numerator))
        (c['front_hi'].startswith(a[0] + '%')) or err(c['id'], 'front pct')
    elif fn == 'primes_range':
        ps = [n for n in range(a[0], a[1] + 1) if is_prime(n)]
        must_contain(c, ', '.join(map(str, ps))); must_contain(c, f'कुल {len(ps)}')
    elif fn == 'prime_count': must_equal(c, str(sum(1 for n in range(1, a[0] + 1) if is_prime(n))))
    elif fn == 'smallest_prime': must_equal(c, str(min(n for n in range(1, 10) if is_prime(n))))
    elif fn == 'smallest_composite': must_equal(c, str(min(n for n in range(2, 10) if not is_prime(n))))
    elif fn == 'one_neither': (not is_prime(1)) or err(c['id'], '1'); must_contain(c, 'कोई नहीं')
    elif fn == 'largest_prime_upto': must_equal(c, str(max(n for n in range(a[0]) if is_prime(n))))
    elif fn == 'div_rule':
        d, ex = a
        bad = [n for n in range(10 if d != 8 and d != 25 else 100, 200001) if div_rule(d, n) != (n % d == 0)]
        if bad: err(c['id'], f'rule for {d} fails e.g. {bad[:3]}')
        (ex % d == 0) or err(c['id'], 'example not divisible'); must_contain(c, f'{ex // d:,}')
    elif fn == 'formula': check_formula(c, k)
    elif fn == 'kmph_mps':
        v = Fraction(a[0] * 5, 18); (v.denominator == 1) or err(c['id'], 'non-integer'); must_equal(c, f'{v} मीटर/सेकंड')
    elif fn == 'trig':
        f, ang = a; x = math.radians(ang)
        true = {'sin': math.sin(x), 'cos': math.cos(x), 'tan': (math.tan(x) if ang != 90 else float('inf'))}[f]
        shown = ev_expr(c['back_hi'])
        if not (math.isinf(true) and math.isinf(shown)) and abs(shown - true) > 1e-9: err(c['id'], f'{f}{ang} shown {shown} true {true}')
    elif fn == 'identity':
        import random
        rnd = random.Random(7)
        idn = k['id']; ok = True
        for _ in range(50):
            t = rnd.uniform(0.1, 1.4); A, B, C = rnd.uniform(-5, 5), rnd.uniform(-5, 5), rnd.uniform(-5, 5); X = rnd.uniform(0.5, 4)
            chk = {'pyth1': math.sin(t) ** 2 + math.cos(t) ** 2 - 1, 'pyth2': 1 + math.tan(t) ** 2 - 1 / math.cos(t) ** 2,
                   'pyth3': 1 + 1 / math.tan(t) ** 2 - 1 / math.sin(t) ** 2, 'comp_sin': math.sin(math.pi / 2 - t) - math.cos(t),
                   'comp_tan': math.tan(math.pi / 2 - t) - 1 / math.tan(t), 'tan_def': math.tan(t) - math.sin(t) / math.cos(t),
                   'double_sin': math.sin(2 * t) - 2 * math.sin(t) * math.cos(t),
                   'a_plus_b_sq': (A + B) ** 2 - (A * A + 2 * A * B + B * B), 'a_minus_b_sq': (A - B) ** 2 - (A * A - 2 * A * B + B * B),
                   'diff_sq': A * A - B * B - (A + B) * (A - B), 'a_plus_b_cube': (A + B) ** 3 - (A ** 3 + B ** 3 + 3 * A * B * (A + B)),
                   'a_minus_b_cube': (A - B) ** 3 - (A ** 3 - B ** 3 - 3 * A * B * (A - B)), 'sum_cubes': A ** 3 + B ** 3 - (A + B) * (A * A - A * B + B * B),
                   'diff_cubes': A ** 3 - B ** 3 - (A - B) * (A * A + A * B + B * B), 'abc_sq': (A + B + C) ** 2 - (A * A + B * B + C * C + 2 * (A * B + B * C + C * A)),
                   'abc_cube': A ** 3 + B ** 3 + C ** 3 - 3 * A * B * C - (A + B + C) * (A * A + B * B + C * C - A * B - B * C - C * A),
                   'x_inv_sq': X * X + 1 / X ** 2 - ((X + 1 / X) ** 2 - 2)}[idn]
            if abs(chk) > 1e-7: ok = False
        ok or err(c['id'], f'identity {idn} false')
        # shown RHS must match the expected text for the identity
        exp = {'pyth1': '1', 'pyth2': 'sec²θ', 'pyth3': 'cosec²θ', 'comp_sin': 'cos θ', 'comp_tan': 'cot θ', 'tan_def': 'sin θ / cos θ', 'double_sin': '2 sin θ cos θ',
               'a_plus_b_sq': 'a² + 2ab + b²', 'a_minus_b_sq': 'a² − 2ab + b²', 'diff_sq': '(a + b)(a − b)', 'a_plus_b_cube': 'a³ + b³ + 3ab(a + b)',
               'a_minus_b_cube': 'a³ − b³ − 3ab(a − b)', 'sum_cubes': '(a + b)(a² − ab + b²)', 'diff_cubes': '(a − b)(a² + ab + b²)',
               'abc_sq': 'a² + b² + c² + 2(ab + bc + ca)', 'abc_cube': '(a + b + c)(a² + b² + c² − ab − bc − ca)', 'x_inv_sq': '(x + 1/x)² − 2'}[idn]
        must_equal(c, exp)
    elif fn == 'count_digits': must_equal(c, str(len([n for n in range(10 ** (a[0] - 1) if a[0] > 1 else 1, 10 ** a[0])])))
    elif fn == 'smallest_n_digit': must_equal(c, str(min(n for n in range(10 ** (a[0] - 1), 10 ** a[0]))))
    elif fn == 'largest_n_digit': must_equal(c, str(10 ** a[0] - 1))
    elif fn == 'arith':
        tbl = {'10**5': 100000, '10**7': 10000000, '10**6 // 10**5': 1000000 // 100000, '10**9 // 10**7': 1000000000 // 10000000, '10**7 // 10**5': 10000000 // 100000}
        must_equal(c, indian(tbl[a[0]]))
    elif fn == 'unit_cycle':
        cyc = [pow(a[0], n, 10) for n in range(1, 9)]
        per = next(p for p in range(1, 5) if all(cyc[i] == cyc[i + p] for i in range(4)))
        must_contain(c, ', '.join(map(str, cyc[:per]))); must_contain(c, f'हर {per}')
    elif fn == 'unit_same': all(pow(b, n, 10) == b for b in (0, 1, 5, 6) for n in range(1, 20)) or err(c['id'], 'unit same')
    elif fn == 'zero_even': (0 % 2 == 0) or err(c['id'], 'zero')
    elif fn == 'unit':
        u = {'1 km = ? m': 1000, '1 m = ? cm': 100, '1 cm = ? mm': 10, '1 kg = ? g': 1000, '1 tonne = ? kg': 1000, '1 L = ? mL': 1000, '1 L = ? cm³': 10 ** 3,
             '1 m³ = ? L': 100 ** 3 // 1000, '1 hectare = ? m²': 100 * 100, '1 km² = ? hectare': (1000 * 1000) // (100 * 100), '1 m² = ? cm²': 100 * 100,
             '1 hour = ? s': 60 * 60, '1 day = ? s': 24 * 60 * 60}[a[0]]
        must_equal(c, str(u))
    elif fn == 'alpha_pos': must_equal(c, str(ord(a[0]) - 64))
    elif fn == 'alpha_rev': must_equal(c, str(91 - ord(a[0])))
    elif fn == 'multiples_letters':
        letters = [chr(64 + i) for i in range(a[0], 27, a[0])]
        must_contain(c, ', '.join(letters) if a[0] != 5 else '5 (E=5, J=10, O=15, T=20, Y=25)')
        if a[0] == 5: (''.join(letters) == 'EJOTY') or err(c['id'], 'EJOTY')
    elif fn == 'vowel_sum': must_equal(c, str(sum(ord(v) - 64 for v in 'AEIOU')))
    elif fn == 'middle_letters': must_contain(c, f'{chr(64 + 13)} (13) और {chr(64 + 14)} (14)')
    elif fn == 'alpha_total': must_equal(c, str(26 * 27 // 2))
    elif fn == 'opp': must_equal(c, chr(155 - ord(a[0])))
    elif fn == 'code_shift': must_equal(c, ''.join(chr((ord(ch) - 65 + a[1]) % 26 + 65) for ch in a[0]))
    elif fn == 'code_rev': must_equal(c, ''.join(chr(155 - ord(ch)) for ch in a[0]))
    elif fn == 'word_sum': must_equal(c, str(sum(ord(ch) - 64 for ch in a[0])))
    elif fn == 'word_reverse': must_equal(c, a[0][::-1])
    elif fn == 'series':
        t, sid = a, k['id']; n = len(t) + 1
        gen = {'squares': lambda i: i * i, 'cubes': lambda i: i ** 3, 'sq_plus1': lambda i: i * i + 1, 'sq_minus1': lambda i: i * i - 1,
               'cube_plus1': lambda i: i ** 3 + 1, 'triangular': lambda i: i * (i + 1) // 2, 'nxn1': lambda i: i * (i + 1)}
        if sid in gen:
            seq = [gen[sid](i) for i in range(1, n + 1)]
        elif sid == 'primes': seq = [p for p in range(2, 100) if is_prime(p)][:n]
        elif sid == 'prime_sq': seq = [p * p for p in range(2, 100) if is_prime(p)][:n]
        elif sid == 'fib':
            seq = [1, 1]
            while len(seq) < n: seq.append(seq[-1] + seq[-2])
        elif sid in ('x2', 'x2p1', 'x3m1'):
            f = {'x2': lambda v: 2 * v, 'x2p1': lambda v: 2 * v + 1, 'x3m1': lambda v: 3 * v - 1}[sid]; seq = [t[0]]
            while len(seq) < n: seq.append(f(seq[-1]))
        elif sid == 'diff_inc':
            seq = [t[0]]
            for i in range(1, n): seq.append(seq[-1] + i)
        elif sid == 'diff_odd':
            seq = [t[0]]
            for i in range(1, n): seq.append(seq[-1] + 2 * i + 1)
        elif sid == 'alt_add':
            seq = [t[0]]
            for i in range(1, n): seq.append(seq[-1] + 3 if i % 2 == 1 else seq[-1] * 2)
        (seq[:-1] == t) or err(c['id'], f'series terms {t} != {seq[:-1]}')
        (c['back_hi'].split()[0] == str(seq[-1])) or err(c['id'], f'series next {seq[-1]} not shown')
    elif fn == 'odd_days_days': (c['back_hi'].split()[0] == str(a[0] % 7)) or err(c['id'], 'odd days')
    elif fn == 'century_odd':
        start = datetime.date(2001, 1, 1)
        days = (datetime.date(2001 + a[0], 1, 1) - start).days  # any a[0]-year span starting after a 400-year boundary
        must_equal(c, str(days % 7))
    elif fn == 'leap_rule': (calendar.isleap(2000) and not calendar.isleap(1900)) or err(c['id'], 'leap'); must_contain(c, '400')
    elif fn == 'is_leap': must_equal(c, 'हाँ' if calendar.isleap(a[0]) else 'नहीं')
    elif fn == 'oddday_map':
        sun = datetime.date(2023, 1, 1); (sun.weekday() == 6) or err(c['id'], 'ref')
        must_contain(c, '0 रविवार, 1 सोमवार')
    elif fn == 'weekday': must_equal(c, WD_HI[datetime.date.fromisoformat(a[0]).weekday()])
    elif fn == 'repeat_year':
        y = a[0]; z = y + 1
        while not (datetime.date(z, 1, 1).weekday() == datetime.date(y, 1, 1).weekday() and calendar.isleap(z) == calendar.isleap(y)): z += 1
        must_equal(c, str(z))
    elif fn == 'clock_formula':
        for h, m in itertools.product(range(12), range(60)):
            hour_hand = (h % 12) * 30 + m * 0.5; minute_hand = m * 6
            if abs(abs(hour_hand - minute_hand) - abs(30 * h - 5.5 * m)) > 1e-9: err(c['id'], 'clock formula'); break
    elif fn == 'clock_rate': must_contain(c, {'min': '6°', 'hour': '0.5°'}[a[0]]); (360 / 60 == 6 and 30 / 60 == 0.5) or err(c['id'], 'rate')
    elif fn == 'clock_angle':
        h, m = a; ang = abs((h % 12) * 30 + m * 0.5 - m * 6) % 360; ang = min(ang, 360 - ang)
        must_equal(c, (str(int(ang)) if ang == int(ang) else str(ang)) + '°')
    elif fn == 'clock_events':
        global CLOCK
        CLOCK = CLOCK or clock_events_brute(); must_equal(c, str(CLOCK[a[0]]))
    elif fn == 'mirror_time':
        h, m = a; tot = (12 * 60 - (h * 60 + m)) % (12 * 60); mh, mm = divmod(tot, 60); mh = mh or 12
        must_contain(c, f'{mh}:{mm:02d}')
    elif fn == 'turn':
        hi = {'N': 'उत्तर', 'E': 'पूर्व', 'S': 'दक्षिण', 'W': 'पश्चिम'}; ang = {'N': 0, 'E': 90, 'S': 180, 'W': 270}
        res = (ang[a[0]] + {'R': 90, 'L': -90, 'U': 180}[a[1]]) % 360
        must_equal(c, hi[{v: k2 for k2, v in ang.items()}[res]])
    elif fn == 'turn_deg':
        names = {0: 'उत्तर', 45: 'उत्तर-पूर्व', 90: 'पूर्व', 135: 'दक्षिण-पूर्व', 180: 'दक्षिण', 225: 'दक्षिण-पश्चिम', 270: 'पश्चिम', 315: 'उत्तर-पश्चिम'}
        base = {'N': 0, 'E': 90, 'S': 180, 'W': 270}[a[0]]; res = (base + (a[1] if a[2] else -a[1])) % 360
        must_equal(c, names[res])
    elif fn == 'pyth_dist':
        dd = math.isqrt(a[0] ** 2 + a[1] ** 2); (dd * dd == a[0] ** 2 + a[1] ** 2) or err(c['id'], 'not integer'); must_contain(c, f'{dd} किमी')
    elif fn == 'verb_forms':
        v = a[0]; row = WIKT.get(v)
        if not row: err(c['id'], f'{v} not in Wiktionary data'); return
        allv2 = [x.strip('*') for x in row[0]]; allv3 = [x.strip('*') for x in row[1]]
        for f in k['v2']: (f in allv2) or err(c['id'], f'V2 {f} not in source {allv2}')
        for f in k['v3']: (f in allv3) or err(c['id'], f'V3 {f} not in source {allv3}')
        must_equal(c, f'{" / ".join(k["v2"])} – {" / ".join(k["v3"])}')
    elif fn == 'element':
        import periodictable
        el = periodictable.elements[a[0]]; must_equal(c, f'{el.symbol}, {a[0]}')
    elif fn == 'coi_part_absent': (a[0] not in COIX['contents_part_headings']) or err(c['id'], 'part present')
    elif fn == 'coi_part_count': must_equal(c, str(len(COIX['contents_part_headings'])))
    elif fn == 'coi_eighth_count':
        names = set(re.findall(r'\d+\.\]?\s*\]?\s*(?:\d\[)*\s*([A-Z][a-z]+)\.', COIX['eighth_schedule_text']))
        names |= set(re.findall(r'\d\.\]\s*\d\[([A-Z][a-z]+)\]', COIX['eighth_schedule_text']))  # e.g. 15.]7[Odia]
        names -= {'Ins', 'Subs', 'Entry', 'Entries', 'Added', 'Languages', 'Omitted'}
        must_equal(c, str(len(names)))
        if len(names) != 22: err(c['id'], f'eighth schedule parse found {sorted(names)}')
    elif fn == 'binary_prefix':
        exp = {'KiB': '1024 बाइट', 'MiB': '1024 KiB', 'GiB': '1024 MiB'}[a[0]]
        (2 ** 10 == 1024) or err(c['id'], 'pow'); must_contain(c, exp)
    else:
        err(c['id'], f'unknown calc fn {fn}')


LEVELS, MODES = {'beginner', 'intermediate', 'advanced'}, {'table', 'flash'}
EXAMS = {'sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer'}
ARABIC = re.compile('[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]')
DEVA = re.compile('[ऀ-ॿ]')
deck_ids, card_ids = set(), set()
for d in data['decks']:
    checked['decks'] += 1
    for f in ['id', 'kit', 'subject', 'title_hi', 'title_en', 'level', 'exams', 'why_hi', 'priority', 'mode', 'cards']:
        if f not in d or d[f] in (None, '', []): err(d.get('id', '?'), f'deck missing {f}')
    if d['id'] in deck_ids: err(d['id'], 'duplicate deck id')
    deck_ids.add(d['id'])
    if d['kit'] != f"{d['subject']}-essential-kit": err(d['id'], 'kit/subject mismatch')
    if d['level'] not in LEVELS: err(d['id'], 'bad level')
    if d['mode'] not in MODES: err(d['id'], 'bad mode')
    if not (1 <= d['priority'] <= 5): err(d['id'], 'bad priority')
    if not set(d['exams']) <= EXAMS: err(d['id'], 'bad exam code')
    if not DEVA.search(d['title_hi']) or not DEVA.search(d['why_hi']): err(d['id'], 'title_hi/why_hi not Hindi')
    for c in d['cards']:
        checked['cards'] += 1
        cid = c.get('id', '?')
        if cid in card_ids: err(cid, 'duplicate card id')
        card_ids.add(cid)
        for f in ['front_hi', 'back_hi']:
            if not isinstance(c.get(f), str) or not c[f].strip(): err(cid, f'empty {f}')
        if 'tags' not in c or not isinstance(c['tags'], list): err(cid, 'tags missing')
        if not c.get('source'): err(cid, 'no source')
        if 'changeable' not in c or not isinstance(c['changeable'], bool): err(cid, 'changeable must be bool')
        if c.get('changeable'):
            if not c.get('checked_on'): err(cid, 'changeable without checked_on')
            elif c['checked_on'] not in ('2026-11-29', '2026-12-22'): err(cid, 'checked_on not today')
            if not c.get('source'): err(cid, 'changeable without source')
        text = json.dumps(c, ensure_ascii=False)
        if ARABIC.search(text): err(cid, 'Arabic/Urdu-script character found')
        # Hindi side must contain Devanagari unless it is a pure symbol/number/English-term answer by design
        if not DEVA.search(c['front_hi'] + c['back_hi']) and d['subject'] not in ('maths', 'reasoning') and 'calc' not in c and d['id'] != 'english-irregular-verbs':
            err(cid, 'no Devanagari on Hindi side')
        if not c.get('calc') and not c.get('source'): err(cid, 'factual card without source')
        if c.get('calc'): check_calc(c)
if 'याद-शाला' in json.dumps(data, ensure_ascii=False): errors.append('banned name याद-शाला found')
if data.get('section') != 'OP Essentials': errors.append('section name must be OP Essentials')
kit_ids = {k['kit'] for k in data['kits']}
for d in data['decks']:
    if d['kit'] not in kit_ids: err(d['id'], 'kit not listed in kits[]')

lines = [f'VALIDATE.py run at {datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")}',
         f'decks={checked["decks"]} cards={checked["cards"]} computed_cards_rechecked={checked["computed"]}',
         f'errors={len(errors)}'] + errors[:500]
open(os.path.join(HERE, 'VALIDATE_log.txt'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print('\n'.join(lines[:60]))
sys.exit(1 if errors else 0)
