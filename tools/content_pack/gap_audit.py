#!/usr/bin/env python3
"""सामग्री-कमी रिपोर्ट → content/_gaps/OPrep-content-gaps.xlsx (+ gaps.json)

build.py की छँटाई/टॉपिक-मिलान मेमोरी में दोहराकर (link_topics.simulate) हर परीक्षा › विषय › अध्याय › टॉपिक के लिए
नोट्स (हाँ/नहीं, अक्षर), वन-लाइनर, टॉपिक-MCQ (अभी / लिंक-patch के बाद), PYQ आवृत्ति और "ज़रूरी" गिनता है।
कुछ नहीं लिखता सिवाय content/_gaps/ के।   python3 -I tools/content_pack/gap_audit.py
"""
from __future__ import annotations

import json
import os
import re
import sys
from collections import Counter, defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import build as B  # noqa: E402
import link_topics as L  # noqa: E402

OUTD = f'{B.SRC}/_gaps'
EXAM_HI = {'sipahi': 'बिहार पुलिस सिपाही', 'daroga': 'बिहार दरोगा (SI)', 'ntpc': 'RRB NTPC',
           'sscgd': 'SSC GD', 'agniveer': 'अग्निवीर GD'}
MCQ_OK = 10
FACTS_MIN = 8


def usable_exp(e: str) -> bool:
    e = (e or '').strip()
    if len(e) < 30 or e.startswith('उत्तर:') or 'YCT' in e or 'कुंजी' in e:
        return False
    return True


def audit_exam(exam: str):
    src = f'{B.SRC}/{exam}'
    if not os.path.exists(f'{src}/manifest.json'):
        return None
    manifest, kept = L.simulate(exam)
    links = {}
    lp = f'{src}/_topic_links/patch.jsonl'
    if os.path.exists(lp):
        links = {r['id']: r for r in B.read_jsonl(lp)}
    years = [((k['q'].get('pyq') or {}).get('year') or 0) for k in kept if k['q'].get('origin') == 'pyq']
    recent_from = (max(years) - 4) if years else 0
    q_b, q_a, pyq_b, pyq_a, pyw_a, exp_facts = Counter(), Counter(), Counter(), Counter(), Counter(), defaultdict(set)
    subj_q, subj_unl_b, subj_unl_a = Counter(), Counter(), Counter()
    subj_pyq = Counter()
    for k in kept:
        q, s = k['q'], k['s']
        t_after = k['t'] or (links.get(q['id']) or {}).get('topic')
        subj_q[s] += 1
        is_pyq = q.get('origin') == 'pyq'
        if is_pyq:
            subj_pyq[s] += 1
        if k['t']:
            q_b[k['t']] += 1
            pyq_b[k['t']] += is_pyq
        else:
            subj_unl_b[s] += 1
        if t_after:
            q_a[t_after] += 1
            if is_pyq:
                pyq_a[t_after] += 1
                pyw_a[t_after] += 2 if ((q.get('pyq') or {}).get('year') or 0) >= recent_from else 1
            if usable_exp(q.get('exp_hi')):
                exp_facts[t_after].add(re.sub(r'\s+', ' ', q['exp_hi'].strip()))
        else:
            subj_unl_a[s] += 1
    ol = Counter(o.get('topic') for o in B.read_jsonl(f'{src}/oneliners.jsonl') if o.get('topic') and not B.blank(o.get('text_hi')))
    notes = {}
    for p in sorted(os.listdir(f'{src}/notes')) if os.path.isdir(f'{src}/notes') else []:
        if p.endswith('.md'):
            n = B.parse_note(f'{src}/notes/{p}')
            notes[n['topic'] or p[:-3]] = len(n['md'])
    # "ज़रूरी" (build.py का नियम, लिंक के बाद की PYQ गिनती पर)
    rec = {}
    by_subj = defaultdict(dict)
    for s in manifest['subjects']:
        for c in s.get('chapters', []):
            for t in c.get('topics', []):
                if pyq_a.get(t['id']):
                    by_subj[s['id']][t['id']] = (pyq_a[t['id']], pyw_a[t['id']])
    for s, items in by_subj.items():
        rec.update(B.pyq_recommend(items, sum(v[0] for v in items.values())))
    rows = []
    for s in manifest['subjects']:
        for c in s.get('chapters', []):
            for t in c.get('topics', []):
                tid = t['id']
                nf = ol.get(tid, 0) + len(exp_facts.get(tid, ()))
                missing = []
                if tid not in notes:
                    missing.append('नोट्स')
                if not ol.get(tid):
                    missing.append('वन-लाइनर')
                if q_a.get(tid, 0) < MCQ_OK:
                    missing.append(f'MCQ<{MCQ_OK}')
                if tid in notes:
                    plan = ''
                elif nf >= FACTS_MIN:
                    plan = 'संकलित नोट्स संभव (ALFA वन-लाइनर/व्याख्या से)'
                else:
                    plan = 'ALFA सामग्री चाहिए'
                rows.append(dict(exam=exam, subject=s['id'], subject_hi=s['name_hi'], chapter=c['id'], chapter_hi=c['name_hi'],
                                 topic=tid, topic_hi=t['name_hi'], notes=tid in notes, notes_chars=notes.get(tid, 0),
                                 ol=ol.get(tid, 0), mcq_before=q_b.get(tid, 0), mcq_after=q_a.get(tid, 0),
                                 pyq_before=pyq_b.get(tid, 0), pyq_after=pyq_a.get(tid, 0), pyq_recent=0,
                                 zaroori=rec.get(tid), facts=nf, missing=', '.join(missing), plan=plan))
    subj = []
    for s in manifest['subjects']:
        tr = [r for r in rows if r['subject'] == s['id']]
        subj.append(dict(exam=exam, subject=s['id'], subject_hi=s['name_hi'], topics=len(tr),
                         notes=sum(r['notes'] for r in tr), ol_topics=sum(1 for r in tr if r['ol']),
                         mcq10_before=sum(1 for r in tr if r['mcq_before'] >= MCQ_OK),
                         mcq10_after=sum(1 for r in tr if r['mcq_after'] >= MCQ_OK),
                         complete_before=sum(1 for r in tr if r['notes'] and r['ol'] and r['mcq_before'] >= MCQ_OK),
                         complete_after=sum(1 for r in tr if r['notes'] and r['ol'] and r['mcq_after'] >= MCQ_OK),
                         q=subj_q.get(s['id'], 0), unlinked_before=subj_unl_b.get(s['id'], 0),
                         unlinked_after=subj_unl_a.get(s['id'], 0), pyq=subj_pyq.get(s['id'], 0),
                         can_compile=sum(1 for r in tr if r['plan'].startswith('संकलित')),
                         need_alfa=sum(1 for r in tr if r['plan'] == 'ALFA सामग्री चाहिए')))
    return dict(rows=rows, subjects=subj)


def write_xlsx(res: dict, extra_subjects: list, path: str):
    from openpyxl import Workbook
    from openpyxl.formatting.rule import CellIsRule, FormulaRule
    from openpyxl.styles import Alignment, Font, PatternFill
    from openpyxl.utils import get_column_letter

    HDR = PatternFill('solid', fgColor='1F3864')
    RED = PatternFill('solid', fgColor='F8CBAD')
    YEL = PatternFill('solid', fgColor='FFE699')
    GRN = PatternFill('solid', fgColor='C6E0B4')
    wb = Workbook()

    def sheet(ws, headers, data, widths):
        ws.append(headers)
        for c in ws[1]:
            c.fill, c.font = HDR, Font(bold=True, color='FFFFFF')
            c.alignment = Alignment(wrap_text=True, vertical='center')
        for r in data:
            ws.append(r)
        for i, w in enumerate(widths, 1):
            ws.column_dimensions[get_column_letter(i)].width = w
        ws.freeze_panes = 'B2' if ws.title != 'सार' else 'C2'
        ws.auto_filter.ref = ws.dimensions
        ws.row_dimensions[1].height = 34

    # ---- सार
    ws = wb.active
    ws.title = 'सार'
    H = ['परीक्षा', 'विषय', 'टॉपिक', 'नोट्स वाले', 'नोट्स %', 'वन-लाइनर वाले', '≥10 MCQ (अभी)', '≥10 MCQ (लिंक के बाद)',
         'पूरे टॉपिक (अभी)', 'पूरे % (अभी)', 'पूरे (लिंक के बाद)', 'पूरे % (बाद)', 'कुल प्रश्न', 'PYQ',
         'बिना टॉपिक प्रश्न (अभी)', 'बिना टॉपिक (बाद)', 'संकलित नोट्स संभव', 'ALFA सामग्री चाहिए']
    data = []
    for exam, r in res.items():
        for s in r['subjects']:
            n = s['topics'] or 0
            pct = lambda x: round(100 * x / n, 1) if n else 0  # noqa: E731
            data.append([EXAM_HI[exam], s['subject_hi'], n, s['notes'], pct(s['notes']), s['ol_topics'], s['mcq10_before'],
                         s['mcq10_after'], s['complete_before'], pct(s['complete_before']), s['complete_after'],
                         pct(s['complete_after']), s['q'], s['pyq'], s['unlinked_before'], s['unlinked_after'],
                         s['can_compile'], s['need_alfa']])
    for e in extra_subjects:
        data.append([EXAM_HI[e['exam']], e['subject_hi'], 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, e['q'], e['pyq'], e['q'], e['q'], 0, 0])
    sheet(ws, H, data, [20, 26] + [11] * 16)
    last = ws.max_row
    for col in ('E', 'J', 'L'):
        rng = f'{col}2:{col}{last}'
        ws.conditional_formatting.add(rng, CellIsRule(operator='lessThan', formula=['50'], fill=RED))
        ws.conditional_formatting.add(rng, CellIsRule(operator='between', formula=['50', '89.9'], fill=YEL))
        ws.conditional_formatting.add(rng, CellIsRule(operator='greaterThanOrEqual', formula=['90'], fill=GRN))
    ws.conditional_formatting.add(f'C2:C{last}', CellIsRule(operator='equal', formula=['0'], fill=RED))
    ws.conditional_formatting.add(f'R2:R{last}', CellIsRule(operator='greaterThan', formula=['0'], fill=RED))

    # ---- हर परीक्षा
    TH = ['विषय', 'अध्याय', 'टॉपिक id', 'टॉपिक', 'नोट्स', 'नोट्स (अक्षर)', 'वन-लाइनर', 'MCQ अभी', 'MCQ लिंक के बाद',
          'PYQ (अभी)', 'PYQ (लिंक के बाद)', 'ज़रूरी क्रम', 'उपयोगी तथ्य (वन-लाइनर+व्याख्या)', 'क्या कमी है', 'कैसे भरें']
    for exam, r in res.items():
        ws = wb.create_sheet(exam)
        data = [[x['subject_hi'], x['chapter_hi'], x['topic'], x['topic_hi'], 'हाँ' if x['notes'] else 'नहीं', x['notes_chars'],
                 x['ol'], x['mcq_before'], x['mcq_after'], x['pyq_before'], x['pyq_after'], x['zaroori'] or '',
                 x['facts'], x['missing'], x['plan']] for x in r['rows']]
        sheet(ws, TH, data, [18, 26, 20, 34, 7, 10, 9, 9, 10, 9, 10, 9, 12, 26, 38])
        last = ws.max_row
        ws.conditional_formatting.add(f'E2:E{last}', CellIsRule(operator='equal', formula=['"नहीं"'], fill=RED))
        ws.conditional_formatting.add(f'G2:G{last}', CellIsRule(operator='equal', formula=['0'], fill=RED))
        for col in ('H', 'I'):
            ws.conditional_formatting.add(f'{col}2:{col}{last}', CellIsRule(operator='lessThan', formula=[str(MCQ_OK)], fill=RED))
        ws.conditional_formatting.add(f'O2:O{last}', FormulaRule(formula=[f'O2="ALFA सामग्री चाहिए"'], fill=RED))
        ws.conditional_formatting.add(f'O2:O{last}', FormulaRule(formula=['LEFT(O2,5)="संकलित"'], fill=YEL))
    for e in sorted({x['exam'] for x in extra_subjects}):
        ws = wb.create_sheet(e)
        data = [[x['subject_hi'], x['q'], x['pyq'], 'टॉपिक-ढाँचा (manifest में अध्याय/टॉपिक) नहीं — टॉपिक-वार नोट्स/क्विज़ संभव नहीं']
                for x in extra_subjects if x['exam'] == e]
        sheet(ws, ['विषय', 'प्रश्न (ऐप में)', 'PYQ', 'कमी'], data, [26, 14, 10, 70])
        ws.conditional_formatting.add(f'D2:D{ws.max_row}', FormulaRule(formula=['LEN(D2)>0'], fill=RED))

    # ---- प्राथमिकता
    pr = []
    for exam, r in res.items():
        for x in r['rows']:
            if not x['missing']:
                continue
            pr.append(x)
    pr.sort(key=lambda x: (0 if x['zaroori'] else 1, -(x['pyq_after']), 0 if x['exam'] == 'sipahi' else 1,
                           x['zaroori'] or 999, x['topic']))
    data = [[i + 1, EXAM_HI[x['exam']], x['subject_hi'], x['topic_hi'], 'हाँ' if x['zaroori'] else '', x['pyq_after'],
             x['missing'], x['ol'], x['mcq_after'], x['facts'], x['plan'] or 'MCQ/वन-लाइनर जोड़ें'] for i, x in enumerate(pr)]
    ws = wb.create_sheet('प्राथमिकता')
    sheet(ws, ['क्रम', 'परीक्षा', 'विषय', 'टॉपिक', 'ज़रूरी', 'PYQ (लिंक के बाद)', 'क्या कमी है', 'वन-लाइनर',
               'MCQ (बाद)', 'उपयोगी तथ्य', 'कैसे भरें'], data, [6, 18, 18, 36, 7, 10, 26, 9, 9, 10, 40])
    last = ws.max_row
    ws.conditional_formatting.add(f'G2:G{last}', FormulaRule(formula=['ISNUMBER(SEARCH("नोट्स",G2))'], fill=RED))
    ws.conditional_formatting.add(f'K2:K{last}', FormulaRule(formula=['K2="ALFA सामग्री चाहिए"'], fill=RED))
    ws.conditional_formatting.add(f'E2:E{last}', FormulaRule(formula=['E2="हाँ"'], fill=YEL))
    wb.save(path)


def main():
    os.makedirs(OUTD, exist_ok=True)
    res = {}
    for e in ('sipahi', 'daroga'):
        res[e] = audit_exam(e)
    extra = []
    for e in ('ntpc', 'sscgd'):
        if not os.path.exists(f'{B.SRC}/{e}/manifest.json'):
            continue
        _, kept = L.simulate(e)
        c, p = Counter(k['s'] for k in kept), Counter(k['s'] for k in kept if k['q'].get('origin') == 'pyq')
        for s in sorted(c):
            extra.append(dict(exam=e, subject=s, subject_hi=B.SUBJECT_EN.get(s, s), q=c[s], pyq=p[s]))
    write_xlsx(res, extra, f'{OUTD}/OPrep-content-gaps.xlsx')
    json.dump(dict(exams=res, no_topic_exams=extra), open(f'{OUTD}/gaps.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    for e, r in res.items():
        tot = Counter()
        for s in r['subjects']:
            for k, v in s.items():
                if isinstance(v, int):
                    tot[k] += v
        print(e, dict(tot))
    print('no-topic exams:', Counter(x['exam'] for x in extra), sum(x['q'] for x in extra))


if __name__ == '__main__':
    main()
