"""Simulate build.py's question filtering + topic matching in memory (writes nothing to app/)."""
import sys, os, json, re
from collections import Counter, defaultdict
sys.path.insert(0, '/home/claude/oprep/tools/content_pack')
import build as B

def simulate(exam):
    src = f'{B.SRC}/{exam}'
    manifest = json.load(open(f'{src}/manifest.json', encoding='utf-8'))
    alias = B.SUBJECT_ALIAS.get(exam, {})
    sub = lambda s: alias.get(s, s)
    for s in manifest['subjects']:
        s['id'] = sub(s['id'])
    matcher = B.TopicMatcher(exam, manifest)
    ov = B.load_overrides()
    qs_raw = B.read_jsonl(f'{src}/questions.jsonl')
    rep = {}
    B.apply_enrich(exam, qs_raw, (ov.get('web_import') or {}).get('enrich_patch'), rep)
    override_ex = {x['id']: x['reason'] for x in ov.get('exclude', []) if x.get('exam') == exam}
    mf_clear, mf_exclude, mf_ts = B.apply_match_fix(exam, qs_raw, rep)
    override_ex.update(mf_exclude)
    rp = f'{B.SRC}/_repair/{exam}/flags.jsonl'
    if os.path.exists(rp):
        for r in B.read_jsonl(rp):
            if str(r.get('severity')).strip() not in ('कम', 'low'):
                override_ex.setdefault(r['id'], 'source_defect')
    extras = B.web_extras(exam, ov, rep)
    qs_raw = qs_raw + extras
    tags = B.load_tags(exam)
    kept = []
    for q in qs_raw:
        reason = override_ex.get(q['id']) or B.exclusion_reason(q)
        if not reason and q['id'] not in mf_clear and 'match_list_missing' in ((tags.get(q['id']) or {}).get('signals') or []):
            reason = 'match_list_missing'
        if reason:
            continue
        s = sub(q['subject'])
        cid, tid, how = matcher.match(s, q)
        kept.append(dict(q=q, s=s, c=cid, t=tid, how=how))
    return manifest, kept, matcher

if __name__ == '__main__':
    for ex in sys.argv[1:]:
        m, kept, _ = simulate(ex)
        print(ex, len(kept), Counter(k['how'] for k in kept), sum(1 for k in kept if not k['t']))
