#!/usr/bin/env python3
"""लाइट रूप की पूरी सूची: कोड का हर पन्ना, खिड़की, शीट, सूचना, मेन्यू, ख़ाली और लोड होने की जगह, और वह किस चित्र में दिखी।

    flutter test --update-goldens --dart-define=LOOK=light --dart-define=LOOK_OUT=/tmp/light test/
    python3 tools/plain_inventory.py /tmp/light [और फ़ोल्डर …] > सूची.md
"""
import collections, glob, os, re, sys
from urllib.parse import unquote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
KIND = [
    ('पन्ने', r'\bScaffold\('),
    ('खिड़कियाँ (dialog)', r'\b\w*[sS]how\w*Dialog\b.*\('),
    ('नीचे की शीट', r'\bshowModalBottomSheet\b'),
    ('ऊपर की परत', r'\bOverlayEntry\('),
    ('मेन्यू और समय-चुनाव', r'\bshowMenu\b|PopupMenuButton<|DropdownButton<|DropdownButtonFormField<|showDatePicker|showTimePicker'),
    ('छोटी सूचना (नीचे से)', r'\bSnackBar\('),
    ('ख़ाली होने का संदेश', r'(?<!class )\bEmpty\w+\('),
    ('लोड होने की जगह', r'\b(CircularProgressIndicator|LinearProgressIndicator|MbLoading)\('),
]
# वेब वाले पन्नों का रूप tools/plain_web.py से; साझा टुकड़े (ख़ाली, लोड) हर जगह एक ही widget, उसका चित्र plain_catalog_test.dart में
WEB = {'ai_lesson.dart': 'वेब पन्ना (plain_web.py)', 'study_bot.dart': 'वेब पन्ना (plain_web.py)', 'mind_map.dart': 'वेब पन्ना (plain_web.py)'}
SHARED = {k: 'साझा टुकड़ा (catalog_लोड_और_ख़ाली)' for k in ('ख़ाली होने का संदेश', 'लोड होने की जगह')}
DECL = re.compile(r'\s{0,2}(?:static )?(?:Future<.*?>\??|void|Widget|bool|\w+\??)\s+(\w+)\(')


def items():
    for g in ('app/lib', 'packages/oprep_arcade/lib', 'packages/oprep_physical/lib', 'packages/oprep_avatar/lib'):
        for p in sorted(glob.glob(f'{ROOT}{g}/**/*.dart', recursive=True)):
            L, cls, fn = open(p, encoding='utf-8').read().split('\n'), '', ''
            for i, x in enumerate(L):
                if m := re.match(r'(?:final |abstract )?class (\w+)', x):
                    cls, fn = m[1], ''
                elif m := DECL.match(x):
                    fn = m[1]
                    if not x.startswith(' '):
                        cls = ''
                code = x.split('//')[0]
                if re.match(r'\s*(import|export)', code) or DECL.match(code) and 'show' in fn.lower() and fn in code:
                    continue
                for k, r in KIND:
                    if re.search(r, code):
                        # उस टुकड़े की आख़िरी पंक्ति: वही या कम हाशिये पर लौटने तक
                        ind = len(x) - len(x.lstrip())
                        e = i + 1
                        while e < len(L) and (not L[e].strip() or len(L[e]) - len(L[e].lstrip()) > ind):
                            e += 1
                        yield k, p[len(ROOT):], i + 1, max(e + 1, i + 2), (cls + '.' if cls else '') + fn


def main():
    seen = collections.defaultdict(dict)
    for d in sys.argv[1:]:
        for p in glob.glob(d + '/seen_*.txt'):
            for l in open(p, encoding='utf-8'):
                n, at = l.rstrip('\n').split('\t')
                f, ln = at.rsplit(':', 1)
                seen[f].setdefault(int(ln), unquote(n)[:-4])
    out = collections.OrderedDict((k, []) for k, _ in KIND)
    for k, f, a, b, n in items():
        # खिड़की/शीट: बनाने वाली पंक्ति के भीतर का कोई widget; अलग class में हो तो उसी class की पंक्तियाँ
        hit = next((seen[f][x] for x in sorted(seen[f]) if a <= x <= b), None)
        if hit is None and k not in ('पन्ने', 'ख़ाली होने का संदेश', 'लोड होने की जगह'):
            body = open(ROOT + f, encoding='utf-8').read().split('\n')
            for w in re.findall(r'\b(_?[A-Z]\w+)\(', '\n'.join(body[a - 1:b])):
                for i, x in enumerate(body):
                    if re.match(rf'class (_?{w.lstrip("_")})(State)?\b|class _{w.lstrip("_")}State\b', x):
                        e = next((j for j in range(i + 1, len(body)) if body[j].startswith('}')), len(body))
                        hit = hit or next((seen[f][y] for y in sorted(seen[f]) if i < y <= e + 1), None)
        # पन्ना: Scaffold साझा खोल से बने तो उसी class की कोई भी दिखी पंक्ति
        if hit is None and k == 'पन्ने':
            body = open(ROOT + f, encoding='utf-8').read().split('\n')
            i = max((j for j in range(a) if re.match(r'(final |abstract )?class ', body[j])), default=0)
            e = next((j for j in range(a, len(body)) if body[j].startswith('}')), len(body))
            hit = next((seen[f][y] for y in sorted(seen[f]) if i < y <= e + 1), None)
        if hit is None:
            hit = WEB.get(f.split('/')[-1]) if k == 'पन्ने' else SHARED.get(k)
        out[k].append((f.replace('/lib', '').replace('packages/', ''), a, n, hit))
    t = sum(map(len, out.values()))
    ok = sum(1 for v in out.values() for x in v if x[3])
    print(f'# OPrep लाइट रूप: कोड से निकली पूरी सूची\n\nकुल {t}, चित्र में देखे {ok}, बाकी {t - ok}\n')
    for k, v in out.items():
        print(f'\n## {k}: {sum(1 for x in v if x[3])}/{len(v)}\n')
        for f, a, n, h in v:
            print(f'- {"✅" if h else "⬜"} {n} · {f}:{a}' + (f' · चित्र {h}' if h else ''))


main()
