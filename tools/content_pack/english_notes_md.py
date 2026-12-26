#!/usr/bin/env python3
"""सिपाही अंग्रेज़ी पुस्तिका (QA पास, 25 दिसं 2026) के टॉपिक-वार JSON से 9 स्टडी नोट: content/sipahi/notes/mb-eng-*.md

python3 -I tools/content_pack/english_notes_md.py <sipahi_english_topics.json>   फिर pack_sipahi_notes.py
नियम, तालिकाएँ, शब्द-सूची और आयोग के असली प्रश्न हूबहू; यहाँ कुछ नया नहीं लिखा जाता।
"""
import itertools, json, os, re, sys

sys.dont_write_bytecode = True
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
WORDS = {'synonym': ('समानार्थी (Synonyms)', ['Word', 'Synonym', 'हिंदी अर्थ'], ('term', 'ans', 'hi')),
         'antonym': ('विलोम (Antonyms)', ['Word', 'Antonym', 'हिंदी अर्थ'], ('term', 'ans', 'hi')),
         'idiom': ('मुहावरे (Idioms)', ['Idiom', 'Meaning', 'हिंदी'], ('term', 'en', 'hi')),
         'spelling': ('सही वर्तनी', ['सही', 'ग़लत', 'अर्थ'], ('term', 'wrong', 'hi')),
         'one_word': ('अनेक शब्दों के लिए एक शब्द', ['One Word', 'अर्थ'], ('ans', 'hi'))}


def tidy(s):
    s = re.sub(r'<u>\s*(.*?)\s*</u>', r'**\1**', str(s or ''))
    return re.sub(r'\s*\n\s*', ' ', s).strip()


def table(cols, rows):
    row = lambda r: '| ' + ' | '.join(tidy(c).replace('|', '/') for c in r) + ' |'  # noqa: E731
    return [row(cols), '|' + '---|' * len(cols), *map(row, rows), '']


def md_of(t, title):
    asked = [f'{y} में {n}' for y, n in t['asked'].items() if n]
    out, n = [f'# {title}', '', '**परीक्षा की नज़र से**', '', f"**आयोग ने पूछे प्रश्न**: {', '.join(asked)}।", ''], itertools.count(1)
    rules = [o for o in t['oneliners'] if o['type'] == 'rule']
    for head, items in itertools.groupby(rules, key=lambda o: o['head']):
        out += [f'### {next(n)}. {head}', ''] + ['- ' + tidy(o['text']) for o in items] + ['']
    for tb in t['tables']:
        out += [f"### {next(n)}. {tb['head']}", ''] + table(tb['cols'], tb['rows'])
    for kind, (head, cols, keys) in WORDS.items():
        rows = [o for o in t['oneliners'] if o['type'] == kind]
        for ask, name in ((True, 'सिपाही में पूछे जा चुके'), (False, 'और ज़रूरी शब्द')):
            part = [[o.get(k) for k in keys] for o in rows if bool(o.get('asked')) == ask]
            if part:
                out += [f'### {next(n)}. {head}: {name}', ''] + table(cols, part)
    out += [f'### {next(n)}. आयोग के पूछे प्रश्न, हल के साथ', '']
    for i, q in enumerate(t['mcq'], 1):
        opts = '  '.join(f'({"abcde"[k]}) {tidy(o)}' for k, o in enumerate(q['o']))
        out += [f"**{i}.** {tidy(q['q'])} ({q['tag'] if str(q['year']) in q['tag'] else q['year']})", '', opts, '',
                f"**उत्तर: ({'abcde'[q['a']]}) {tidy(q['o'][q['a']])}**", '', f"**क्यों:** {tidy(q['ex'])}", '']
    return '\n'.join(out).strip() + '\n'


def main(src):
    name, topics = os.path.basename(src), json.load(open(src, encoding='utf-8'))['topics']
    lst = os.path.join(ROOT, 'content', 'fixes', 'sipahi_pdf_notes.json')
    ids = json.load(open(lst, encoding='utf-8'))
    for t in topics:
        tid = 'mb-' + t['codes'][0].lower()
        head = f"---\ntopic: {tid}\ntitle: {t['name']}\nkind: alfa\nsource: ALFA Bihar Police Constable English 2026-12-25 | {name}\n---\n\n"
        with open(os.path.join(ROOT, 'content', 'sipahi', 'notes', f'{tid}.md'), 'w', encoding='utf-8') as f:
            f.write(head + md_of(t, t['name']))
        ids = sorted({*ids, tid})
    with open(lst, 'w', encoding='utf-8') as f:
        json.dump(ids, f, ensure_ascii=False, indent=0)
    print('अंग्रेज़ी के नोट', len(topics), '| कुल सूची', len(ids))


if __name__ == '__main__':
    main(sys.argv[1])
