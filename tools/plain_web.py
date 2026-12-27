#!/usr/bin/env python3
"""वेब वाले तीन पन्नों (AI पाठ, Study Bot, माइंड मैप) का सादा लाइट रूप।

पैकेज की फ़ाइलें अपरिवर्तित रहती हैं। यह औज़ार उनकी CSS का हर रंग, ढाल, छाया, कटा कोना और दोहराता एनिमेशन पढ़कर
app/lib/core/plain_web.dart में ऊपर से लगने वाली CSS लिखता है। पैकेज बदले तो दोबारा चलाएँ:

    python3 tools/plain_web.py            लिखो
    python3 tools/plain_web.py --check    पुराना तो नहीं (test/plain_light_test.dart भी यही देखता है)

रंग: सफ़ेद, नीला, लाल, हरा, काला (plain_light.py जैसे)। अलग से सुधारना हो तो नीचे EXTRA में।
"""
import colorsys, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/app/'
OUT = ROOT + 'lib/core/plain_web.dart'
WHITE, SOFT, LINE, INK, MUTED = '#FFFFFF', '#F3F6FA', '#D5DCE6', '#17212F', '#56657A'
BLUE, PALE, GREEN, GPALE, RED, RPALE = '#1457B8', '#E6EEFA', '#157A3C', '#E6F4EB', '#C62828', '#FDEBEA'
STRONG = {BLUE, GREEN, RED}

COLOR = r'#[0-9A-Fa-f]{3,8}\b|rgba?\([^()]*\)|\b(?:white|black)\b'
FLAT = '*,*::before,*::after{text-shadow:none!important;clip-path:none!important}'

EXTRA = {
    'lesson': '''
.gb:before,.ib:before,#spd button:before,.ask:before,.strip:after,.strip:before,nav:before,header:after,#start .card:before,.gb.ok:not([disabled]):after{display:none!important}
.gb{height:36px;padding:0 4px;font-size:13.5px;gap:3px;border-radius:6px}.gb span{transform:none}.gb.stack i{display:none}.gb.stack{height:36px}.gb.stack span{font-size:12px;line-height:1.05}
.gb.ok{font-size:13.5px;background:#157A3C;color:#fff}.gb.no{background:#C62828;color:#fff}.gb.up,.gb.dn{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}
.gb i,.gb.up:not([disabled]) i,.gb.dn:not([disabled]) i{animation:none!important}.gb[disabled]{filter:none;opacity:.45}
.ib,#spd button{background:#fff;box-shadow:inset 0 0 0 1px #B9C4D3;border-radius:6px}.ib{width:40px;height:36px}#spd button{height:32px;color:#17212F;padding:0}
.ib svg{stroke:#17212F}#pp{background:#1457B8;box-shadow:none}#pp svg{stroke:#fff;fill:#fff}#pp.pulse:before{animation:none}
.ask{height:36px;background:#1457B8;color:#fff;border-radius:6px;padding:0 10px}.ask .hand{font-size:18px;filter:none}
header{border-bottom:1px solid #D5DCE6}.logo{background:#1457B8;color:#fff}.ttl b{font-size:20px}.ttl span{font-size:14px}
#trkbar{height:8px;border-radius:4px}#trkbar u{display:none}#trk{--tc:#157A3C!important}#trk.low{--tc:#C62828!important}#trkfill{background:var(--tc)!important}#trk .tl svg{stroke:#56657A}
#dots i{transform:none;border-radius:50%}#dots i.on{animation:none}
#wrap{box-shadow:0 0 0 1px #D5DCE6;background:#fff}#board>rect{fill:#fff}
#hdr rect{fill:#1457B8}#hdr rect+rect{fill:#123F86}#hdr text{fill:#fff}
#board [fill="#C9F24D"],#board [fill="#FFF3A3"]{fill:#DBE7F8}#board [stroke="#C9F24D"]{stroke:#1457B8}#hdr text[fill]{fill:#fff}
#board [fill="#13A35B"]{fill:#157A3C}#board [stroke="#13A35B"]{stroke:#157A3C}#board [fill="#E0393E"]{fill:#C62828}#board [stroke="#E0393E"]{stroke:#C62828}
#board [fill="#F3F5EF"]{fill:#F3F6FA}#pen [fill="#C9F24D"]{fill:#1457B8}
.btn{min-height:40px;border-radius:6px;box-shadow:none}#lvl button,#start .card .btn{min-height:44px;padding:5px 12px}.btn:not(.sec) small{color:#fff}
.btn.sec{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}#lvl .btn.sec small{color:#56657A}
#start.ov{background:#F3F6FA}#start .card p[style]{color:#17212F!important}#end p[style]{color:#157A3C!important}
.hello .fr{background:#1457B8;border-radius:6px}.hello video{border-radius:5px;background:#F3F6FA}.hello .tag{border-radius:4px}
#fx.ok:before,#fx.bad:before,#fx .cf{display:none!important}#fx .st{border-radius:6px}#fx.ok .st,#fx.bad .st{color:#fff}
#pad button{box-shadow:inset 0 0 0 1px #B9C4D3;background:#fff;color:#17212F}#pad button[data-k=ok]{box-shadow:none;background:#1457B8;color:#fff}
.card li b{background:#E6EEFA;color:#1457B8}.sug button{border-radius:6px;min-height:32px}#mic svg{stroke:#1457B8}#mic.on svg{stroke:#fff}
''',
    'bot': '''
header{background:#1457B8;border-bottom:0}.badge{background:#fff;border-radius:6px;height:34px}.badge span{color:#1457B8}
.ttl b{background:none;color:#fff;font-size:14.5px}.hstat{font-size:12.5px;gap:1px}.ttl small{color:#DBE7F8}#langBtn,#menuBtn{padding:0 6px}#menuBtn{width:30px}#hStreak,#hPts{color:#fff}
#langBtn{background:#fff;color:#1457B8;height:28px}#menuBtn{background:none;color:#fff}
#chat{background-color:#fff!important;background-image:none!important}
#chat .bub{border:1px solid #D5DCE6;border-radius:8px}.bot .bub::before,.me .bub::after{display:none}#chat .me .bub{background:#E6EEFA;border-color:#DBE7F8}
.big,#chat .big{background:none;color:#1457B8}
#chat .chip{box-shadow:inset 0 0 0 1px #1457B8;color:#1457B8;border-radius:6px;min-height:34px;padding:5px 12px}#chat .chip.gold,#chat .chip.sel{color:#fff}#chat .chip.ghost{box-shadow:inset 0 0 0 1px #B9C4D3;color:#56657A}
.ncell{box-shadow:inset 0 0 0 1px #D5DCE6;min-height:44px}#chat .ncell.sel,#chat .ncell.sel b,#chat .ncell.sel small{color:#fff}
#goal,#load{background:#F3F6FA}#goal .gb{background:#D5DCE6}#goalBar{background:#1457B8!important}
.cx{background:#fff;color:#17212F;box-shadow:inset 0 0 0 1px #B9C4D3}#ctx{background:#fff}
#composer{background:#fff;border-top:1px solid #D5DCE6}#inp{background:#fff;border:1px solid #B9C4D3;border-radius:6px;color:#17212F}#inp::placeholder{color:#66758A}
#mic,#navBtn,.pk #navBtn{background:#E6EEFA;color:#1457B8}#mic.live{background:#C62828;color:#fff}#send{color:#fff}
.phead{background:#E6EEFA}.phead b{color:#17212F}.phead small{color:#56657A}
.prow,.pcell{background:#fff;color:#17212F;box-shadow:inset 0 0 0 1px #D5DCE6;min-height:36px}.prow.sel{color:#fff}.prow.sel i,.prow.sel em{color:#fff}.prow.red span{color:#C62828}
.lrow{background:#F3F6FA}.lrow.cur,.lrow.cur b{color:#fff}.lrow.cur{background:#1457B8}.lrow.done span{color:#157A3C}
.sbtn,.segb{background:#fff;color:#1457B8;box-shadow:inset 0 0 0 1px #1457B8}.sbtn.gold,.segb.sel{background:#1457B8;color:#fff}.sbtn.red{background:#fff;color:#C62828;box-shadow:inset 0 0 0 1px #C62828}
.pk #drawer,.sh{border-top:1px solid #D5DCE6}.grab{background:#B9C4D3!important}.hintBtn,#chat .hintBtn{border:1px solid #1457B8}
.pq li.ok,#chat .pq li.ok{color:#157A3C}
''',
    'map': '''
.bgfx{display:none!important}
[style*="--c:"],[style*="--c :"]{--c:#1457B8!important}[style*="--rc"]{--rc:#1457B8!important}.rb{background:#fff!important;border:1px solid #1457B8!important;color:#1457B8!important}
#links path{stroke:#7FA3DA!important}#links path:not([fill=none]){fill:#7FA3DA!important}svg .pr{stroke:#1457B8!important}
.lseg button{border-radius:5px}
''',
}


def rgba(s):
    s = s.strip().lower()
    if s in ('white', 'black'):
        return (255, 255, 255, 1) if s == 'white' else (0, 0, 0, 1)
    if s[0] == '#':
        h = s[1:]
        if len(h) < 6:
            h = ''.join(c * 2 for c in h)
        return (*(int(h[i:i + 2], 16) for i in (0, 2, 4)), int(h[6:8], 16) / 255 if len(h) == 8 else 1)
    v = [float(x.strip('%')) for x in re.findall(r'[\d.]+%?', s)]
    return (v[0], v[1], v[2], v[3] if len(v) > 3 else 1)


def family(c):
    r, g, b, a = c
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    h *= 360
    chroma = (max(r, g, b) - min(r, g, b)) / 255
    if chroma < .19 or l < .24 and 170 < h < 290 or l < .10:
        return 'n', l, a
    return ('red' if h < 18 or h > 335 else 'gold' if h < 68 else 'green' if h < 168 else 'blue'), l, a


def fill(c):
    f, l, a = family(c)
    if a == 0:
        return 'transparent'
    if f == 'n':
        if c[:3] == (0, 0, 0) and .3 < a < 1:
            return f'rgba(23,33,47,{a:g})'
        return WHITE if a > .3 and l < .24 or l > .97 and a > .5 else SOFT
    pale = a < .45 or l > .82
    if f == 'green':
        return GPALE if pale or l < .2 else GREEN
    if f == 'red':
        return RPALE if pale else RED
    return PALE if pale else BLUE


def text(c, on):
    f, l, a = family(c)
    if a == 0:
        return 'transparent'
    if on in STRONG:
        return WHITE
    if f == 'n':
        return INK if (l > .84 or l < .3) and a > .7 else MUTED
    return {'green': GREEN, 'red': RED}.get(f, BLUE)


def line(c):
    f, l, a = family(c)
    if a == 0:
        return 'transparent'
    if f == 'n' or a < .45 or l > .82:
        return LINE
    return {'green': GREEN, 'red': RED}.get(f, BLUE)


def resolve(v, table):
    for _ in range(6):
        w = re.sub(r'var\((--[\w-]+)(?:,([^()]*(?:\([^()]*\))?[^()]*))?\)', lambda m: table.get(m[1], m[2] or 'none'), v)
        if w == v:
            break
        v = w
    # color-mix(in srgb, A p%, B): A का हिस्सा कम हो तो हल्का, वरना A
    def mix(m):
        a, p, b = m[1], int(m[2] or 50), m[3].strip()
        x, y = (rgba(re.search(COLOR, z)[0]) if re.search(COLOR, z) else (255, 255, 255, 0) for z in (a, b))
        return 'rgba(%d,%d,%d,%.2f)' % (*(x[i] * p / 100 + y[i] * (1 - p / 100) for i in range(3)), x[3] * p / 100 + y[3] * (1 - p / 100))
    return re.sub(rf'color-mix\(in srgb,\s*({COLOR})\s*(\d+)?%?\s*,\s*({COLOR}|transparent)[^)]*\)', mix, v)


def top_split(v, sep):
    out, d, cur = [], 0, ''
    for ch in v:
        d += (ch == '(') - (ch == ')')
        if ch == sep and d == 0:
            out.append(cur)
            cur = ''
        else:
            cur += ch
    return [x.strip() for x in out + [cur] if x.strip()]


def decls(body, table):
    ds = []
    for d in top_split(body, ';'):
        k, _, v = d.partition(':')
        ds.append((k.strip(), v.strip()))
    bg = None
    for k, v in ds:
        if k in ('background', 'background-color') and (cs := re.findall(COLOR, resolve(v, table))):
            cs = [rgba(c) for c in cs]
            solid = [c for c in cs if c[3] > .45] or cs
            bg = fill(solid[len(solid) // 2])
    if any(k.endswith('background-clip') for k, _ in ds):
        bg = None
    out = []
    for k, v in ds:
        imp = '!important' if '!important' in v else ''
        r = resolve(v.replace('!important', ''), table)
        cs = re.findall(COLOR, r)
        new = None
        if k in ('background', 'background-color', 'background-image'):
            if cs and bg:
                new = bg
                k = 'background'
        elif k in ('color', 'fill', 'stroke') and cs:
            new = text(rgba(cs[0]), bg if k == 'color' else None)
        elif k.startswith('border') and k != 'border-radius' and cs and 'style' not in k and 'width' not in k:
            new = re.sub(COLOR, lambda m: line(rgba(m[0])), r)
        elif k in ('outline', 'outline-color') and cs:
            new = re.sub(COLOR, BLUE, r)
        elif k == 'border-radius' and re.fullmatch(r'\d+px', r) and int(r[:-2]) > 8:
            new = '8px'
        elif k == 'clip-path' and 'polygon' in r:
            k, new = 'border-radius', '6px'
        elif k in ('box-shadow', 'filter') and r != 'none':
            new = 'none'
        elif k == 'backdrop-filter' or k == '-webkit-backdrop-filter':
            new = 'none'
        elif k == 'animation' and 'infinite' in r:
            new = 'none'
        if new is not None:
            out.append(f'{k}:{new}{imp}')
    return ';'.join(dict.fromkeys(out))


def rules(css):
    """(आगे का @media, selector, body)"""
    css = re.sub(r'/\*.*?\*/', '', css, flags=re.S)
    i, n = 0, len(css)
    while i < n:
        j = css.find('{', i)
        if j < 0:
            return
        sel, d, k = css[i:j].strip().split(';')[-1].strip(), 1, j + 1
        while d:
            d += (css[k] == '{') - (css[k] == '}')
            k += 1
        body = css[j + 1:k - 1]
        i = k
        if sel.startswith('@media'):
            for _, s, b in rules(body):
                yield sel, s, b
        elif not sel.startswith('@'):
            yield '', sel, body


def build(name, css, scope=''):
    dark, light = {}, {}
    for _, s, b in rules(css):
        for k, v in (d.split(':', 1) for d in top_split(b, ';') if d.startswith('--')):
            if s == ':root':
                dark[k.strip()] = v.strip()
            elif s == 'body.light' or s == '*':
                light[k.strip()] = v.strip()
    table = {**dark, **light, '--c': BLUE, '--bc': BLUE, '--lip': BLUE}
    out = []
    for media, s, b in rules(css):
        if s in (':root', 'body.light'):
            continue
        if 'var(--wm)' in b or 'var(--dot)' in b:  # बहुत हल्का वॉटरमार्क जैसा का तैसा
            continue
        d = decls(b, table)
        if not d:
            continue
        if scope:
            s = ','.join(x if x.startswith(scope) else f'{scope} {x}' if x.split()[0] not in ('html', 'body') else x.replace('body', scope, 1) for x in top_split(s, ','))
        r = f'{s}{{{d}}}'
        out.append(f'{media}{{{r}}}' if media else r)
    # चर: जो रंग JS या बची हुई जगह सीधे var() से लेती है
    vs = []
    for k, v in {**dark, **light}.items():
        c = re.findall(COLOR, resolve(v, table))
        if not c or 'polygon' in v or k in ('--wm', '--dot'):
            continue
        role = line if re.search('line|ln', k) else text if re.search('ink|txt|mute|dim|gold|cy|gr|red|ok|bad|hl|lime|pur|paper', k) and not (name != 'map' and 'ink' in k) else fill
        x = rgba(c[len(c) // 2])
        vs.append(f'{k}:{role(x, None) if role is text else role(x)}')
    head = f'{scope or ":root"}{{{";".join(vs)};color-scheme:light}}'
    extra = EXTRA[name].strip().split('\n')
    if scope:
        extra = [re.sub(r'(^|\})([^{}]+)\{', lambda m: m[1] + ','.join(f'{scope} {x}' for x in top_split(m[2], ',')) + '{', x) for x in extra]
        flat = FLAT.replace('*,*::before,*::after', f'{scope} *,{scope} *::before,{scope} *::after')
    else:
        flat = FLAT
    return '\n'.join([head, *out, flat, *extra])


def main():
    def style(p):
        s = open(ROOT + p, encoding='utf-8').read()
        return s if p.endswith('.css') else '\n'.join(re.findall(r'<style[^>]*>(.*?)</style>', s, re.S))
    src = {'lesson': 'assets/ai_lesson/site/index.html', 'bot': 'assets/study_bot/site/index.html', 'map': 'assets/mindmap/www/style.css'}
    css = {k: build(k, style(p), 'body.light' if k == 'map' else '') for k, p in src.items()}
    size = {p: os.path.getsize(ROOT + p) for p in src.values()}
    o = '''// ⚠ tools/plain_web.py का लिखा हुआ: हाथ से न बदलें।
// AI पाठ, Study Bot और माइंड मैप (WebView) का सादा लाइट रूप: पैकेज की फ़ाइलें अपरिवर्तित, यह CSS केवल लाइट में ऊपर से लगती है।

/// जिस नाप की पैकेज-फ़ाइल से यह बना (बदले तो औज़ार दोबारा चलाना है)
const kPlainWebSrc = <String, int>{
''' + ''.join(f"  '{p}': {n},\n" for p, n in size.items()) + '};\n'
    for k, v in css.items():
        v = v.replace("'", '"')
        assert '\\' not in v.replace('\\00', '') and '$' not in v, k
        o += f"\nconst kPlainWeb{k.capitalize()} = r'''\n{v}\n''';\n"
    old = open(OUT, encoding='utf-8').read() if os.path.exists(OUT) else ''
    if '--check' in sys.argv:
        print('ठीक' if o == old else 'पुराना: python3 tools/plain_web.py')
        sys.exit(o != old)
    open(OUT, 'w', encoding='utf-8').write(o)
    print({k: len(v) for k, v in css.items()})


main()
