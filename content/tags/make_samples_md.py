#!/usr/bin/env python3
"""tags/SAMPLES.md बनाता है: _samples.jsonl + _judgements.json (qtype की ग़लतियाँ) + _diff_judgements.json (स्तर पर राय)।"""
import json, os, re, collections
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = [json.loads(l) for l in open(f'{ROOT}/tags/_samples.jsonl', encoding='utf-8')]
J = json.load(open(f'{ROOT}/tags/_judgements.json', encoding='utf-8'))
D = json.load(open(f'{ROOT}/tags/_diff_judgements.json', encoding='utf-8'))
BORDER = {
 'sipahi-q-006193': 'अभाव-प्रश्न ("किन रंगों में भेद नहीं कर पाता") — negative शब्द-रचना, पर एक ही उत्तर; स्वीकार्य',
 'sipahi-q-002537': '(a)/(b)/"दोनों"/"कोई नहीं" वाला मिश्र रूप — simple रखा (कथन-जैसा, पर विकल्प पूरे वाक्य)',
 'ntpc-q-018625': '"(i) True, (ii) False" विकल्प — कथन-प्रश्न माना',
 'ntpc-q-007985': '"(i) True, (ii) False" विकल्प — कथन-प्रश्न माना',
 'daroga-q-004503': 'Data Sufficiency (गणित) — numeric माना',
 'ntpc-q-008391': 'बैठक-पहेली में i-Z कूट — रूप से match',
 'ntpc-q-008561': 'बैठक-पहेली में i-Z कूट — रूप से match',
}
NAME = {'simple': 'सरल MCQ', 'statement': 'कथन-आधारित', 'negative': 'नकारात्मक (कौन नहीं/असत्य)', 'match': 'जोड़ी मिलाओ',
        'assertion': 'कथन-कारण', 'sequence': 'सही क्रम', 'numeric': 'संख्यात्मक'}
EXN = {'sipahi': 'सिपाही', 'daroga': 'दारोगा', 'ntpc': 'RRB NTPC', 'sscgd': 'SSC GD'}
def short(x, L=150):
    q = x['q'].split(' || ')[0] if x['q'].split(' || ')[0].strip() else x['q']
    q = re.sub(r'\s+', ' ', q).replace('|', '/')
    if len(q) > L: q = q[:L - 45] + ' … ' + q[-40:]
    o = ' / '.join((s or '').split('\n')[0][:18].replace('|', '/') for s in x['o'])
    return q + (f' ‖ {o}' if o.strip(' /') else '')
L = ['# हाथ से जाँच के नमूने (SAMPLES)', '',
     'हर परीक्षा × हर qtype से 40 प्रश्न (कम हों तो सब) और हर स्तर से 40 (परीक्षाओं में बाँटकर) — चुनाव id के md5 से, ताकि नियम बदलने पर भी वही प्रश्न आएँ।',
     'हर प्रश्न को पढ़कर तय किया कि टैग सही है या नहीं। ✓ = सही, ✗ = ग़लत (सही प्रकार साथ में), ~ = सही माना पर सीमा पर।', '',
     '## सुधार के दौर (क्या-क्या पकड़ा गया)', '',
     '| दौर | समूह | पहली बार सटीकता | पकड़ी गई गड़बड़ी | सुधार |', '|---|---|---|---|---|',
     '| 1 | सिपाही statement | 39/40 | "वाक्यों को क्रम से लिखिए" (2,4,3,1 विकल्प) statement बना | विकल्प एक-दूसरे के क्रमचय हों तो statement नहीं, sequence |',
     '| 1 | सिपाही negative | 38/40 | "अशुद्ध धातुओं", "अशुद्ध नमूने" (विशेषण) negative बने | "अशुद्ध" केवल "अशुद्ध है/वर्तनी/वाक्य…" पर |',
     '| 1 | सिपाही negative | — | "केंद्रक के अलावा", "मान्यता" (syllogism भ्रम) | "के अलावा/को छोड़कर" हटाया; syllogism-नियम सख़्त |',
     '| 1 | दारोगा statement | 38/40 | "कालानुक्रम में व्यवस्थित" वाले प्रश्न statement बने | क्रम-शब्द + 3+ बिंदु हों तो statement नहीं |',
     '| 1 | दारोगा negative | 38/40 | "किस अनुच्छेद में कहा गया है कि … नहीं", "किसी भी सतह … नहीं" (कितने) | "कि"-उपवाक्य, "कितने", "किसी" को प्रश्नवाचक न मानना |',
     '| 1 | NTPC statement | ~15/40 | अकेले "1/2/3/4" या "I/II/III" विकल्प (गिनती, बक्सा-पहेली, योजना-चयन) statement बने | कूट-विकल्प में योजक शब्द (केवल/और/दोनों…) या 2+ लेबल ज़रूरी; गणित/तर्क में "कथन" शब्द ज़रूरी |',
     '| 1 | NTPC negative | 32/40 | "false balance", "wrongly entered", "but not lawyers", पहेली के संकेत "A is NOT …" | प्रश्न-वाक्य = पहला + आख़िरी वाक्य; अपवाद-सूची; गणित में केवल "NOT/सही नहीं" |',
     '| 1 | NTPC sequence | 12/16 | कोडिंग-समूह (W A Z R), Data-Sufficiency में "increasing order" | बिना क्रम-शब्द के क्रमचय तभी, जब विकल्प 1/2/3 जैसे लेबल हों |',
     '| 1 | SSC GD statement | 0/2 | "कथन: सभी/कुछ …" (syllogism, निष्कर्ष छपे नहीं) | तर्कशक्ति में सभी/कुछ/कोई वाले कथन = syllogism → simple |',
     '| 2 | सिपाही negative | 38/40 | "k के किस मान के लिए कोई हल नहीं" (गणित), "त्वचा नम होती है और शल्क नहीं" | गणित में soft "नहीं" नहीं; "और … नहीं" विवरण है |',
     '', '## अंतिम सटीकता (qtype)', '', '| परीक्षा | qtype | नमूना | सही | सटीकता |', '|---|---|---|---|---|']
groups = collections.defaultdict(list)
for x in S:
    groups[(x['kind'], x['exam'], str(x['group']))].append(x)
tot = [0, 0]
for ex in ['sipahi', 'daroga', 'ntpc', 'sscgd']:
    for qt in ['assertion', 'match', 'statement', 'sequence', 'negative', 'numeric', 'simple']:
        g = groups.get(('qtype', ex, qt), [])
        if not g: continue
        ok = sum(1 for x in g if J.get(x['tag']['id'], {}).get('label', qt) == qt)
        tot[0] += len(g); tot[1] += ok
        L.append(f'| {EXN[ex]} | {qt} ({NAME[qt]}) | {len(g)} | {ok} | {100*ok/len(g):.0f}% |')
L.append(f'| **कुल** | | **{tot[0]}** | **{tot[1]}** | **{100*tot[1]/tot[0]:.1f}%** |')
L += ['', 'ध्यान दें: छोटे समूह (NTPC assertion 4, match 7; SSC GD sequence 1) में सटीकता का अनुमान कमज़ोर है। simple की "सटीकता" = उस नमूने में कोई छूटा हुआ विशेष प्रकार नहीं मिला।', '']
for ex in ['sipahi', 'daroga', 'ntpc', 'sscgd']:
    L.append(f'## {EXN[ex]} — qtype नमूने'); L.append('')
    for qt in ['assertion', 'match', 'statement', 'sequence', 'negative', 'numeric', 'simple']:
        g = groups.get(('qtype', ex, qt), [])
        if not g: continue
        ok = sum(1 for x in g if J.get(x['tag']['id'], {}).get('label', qt) == qt)
        L.append(f'### {EXN[ex]} · {qt} ({NAME[qt]}) — {ok}/{len(g)}'); L.append('')
        for x in g:
            i = x['tag']['id']
            if i in J and J[i]['label'] != qt:
                mark = f"✗ → {J[i]['label']} ({J[i]['note']})"
            elif i in BORDER:
                mark = f'~ {BORDER[i]}'
            else:
                mark = '✓'
            L.append(f"- `{i}` स्तर {x['tag']['difficulty']} · {short(x)} — {mark}")
        L.append('')
L += ['## स्तर (difficulty) नमूने', '',
      'स्तर पर राय: ✓ = उस परीक्षा के छात्र के लिए उचित; "कम" = असल में कठिन है पर नीचा स्तर मिला; "अधिक" = आसान है पर ऊँचा स्तर मिला; "सीमा पर" = दोनों स्तर ठीक; "लागू नहीं" = प्रश्न-पाठ/विकल्प चित्र में (ऐप में वैसे भी बाहर)।', '']
dsum = collections.Counter()
for lv in ('1', '2', '3'):
    L.append(f'### स्तर {lv}'); L.append('')
    for ex in ['sipahi', 'daroga', 'ntpc', 'sscgd']:
        for x in groups.get(('difficulty', ex, lv), []):
            i = x['tag']['id']
            v = D.get(i)
            mark = '✓' if not v else f'{v[0]} — {v[1]}'
            dsum[(lv, 'ok' if not v else v[0])] += 1
            sc = [s for s in x['tag']['signals'] if s.startswith('score=')][0][6:]
            L.append(f"- `{i}` [{x['tag']['qtype']}, अंक {sc}] {short(x, 120)} — {mark}")
    L.append('')
L += ['### स्तर का सारांश', '', '| स्तर | ✓ | सीमा पर | ग़लत (कम/अधिक) | लागू नहीं |', '|---|---|---|---|---|']
for lv in ('1', '2', '3'):
    L.append(f"| {lv} | {dsum[(lv,'ok')]} | {dsum[(lv,'सीमा पर')]} | {dsum[(lv,'कम')] + dsum[(lv,'अधिक')]} | {dsum[(lv,'लागू नहीं')]} |")
L.append('')
open(f'{ROOT}/tags/SAMPLES.md', 'w', encoding='utf-8').write('\n'.join(L) + '\n')
print('ok', tot, dict(dsum))
