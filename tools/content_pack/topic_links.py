"""build.py के लिए छोटा helper: content/<exam>/_topic_links/patch.jsonl से प्रश्न→टॉपिक लिंक लगाना।

patch link_topics.py बनाता है (हाथ-जाँच: content/sipahi/_topic_links/PRECISION.md — 95.1% सही)।
सिर्फ़ उन प्रश्नों पर लगता है जिनका टॉपिक build.py का TopicMatcher नहीं ढूँढ पाया; पहले से मिला टॉपिक
कभी नहीं बदलता। विषय मेल न खाए या टॉपिक manifest में न हो तो लिंक छोड़ दिया जाता है।

build.py में जोड़ना (coordinator, v0.3.2 के बाद) — दो पंक्तियाँ + एक import:

    import topic_links  # noqa: E402            (ऊपर, `import qlayout` के पास)

    # build_exam() में, `matcher = TopicMatcher(exam, manifest)` के ठीक बाद:
    links = topic_links.load(exam) if topic_links.ENABLED else {}

    # प्रश्न-लूप में, `cid, tid, how = matcher.match(s, q)` के ठीक बाद:
    cid, tid, how = topic_links.apply(links, q['id'], s, cid, tid, how, matcher.ids)

    # (वैकल्पिक) रिपोर्ट: rep['topic_links'] = topic_links.STATS.get(exam)

बंद करना: नीचे ENABLED = False (या env OPREP_TOPIC_LINKS=0)।
"""
from __future__ import annotations

import json
import os
from collections import Counter

ENABLED = os.environ.get('OPREP_TOPIC_LINKS', '1') != '0'
ROOT = os.environ.get('OPREP_ROOT', '/home/claude/oprep') + '/content'
STATS: dict = {}


class Links(dict):
    """{qid: row} + exam का नाम (गिनती के लिए)"""
    exam = ''


def load(exam: str) -> Links:
    p = f'{ROOT}/{exam}/_topic_links/patch.jsonl'
    out = Links()
    out.exam = exam
    if os.path.exists(p):
        with open(p, encoding='utf-8') as f:
            for line in f:
                if line.strip():
                    r = json.loads(line)
                    out[r['id']] = r
    STATS[exam] = Counter(loaded=len(out))
    return out


def apply(links: dict, qid: str, subject: str, cid, tid, how, topic_chapter: dict):
    """(cid, tid, how) लौटाता है। topic_chapter = matcher.ids (topic_id -> chapter_id)।"""
    if tid or not links:
        return cid, tid, how
    r = links.get(qid)
    if not r:
        return cid, tid, how
    st = STATS.setdefault(getattr(links, 'exam', ''), Counter())
    t = r.get('topic')
    if r.get('subject') != subject or t not in topic_chapter:
        st['skipped_mismatch'] += 1
        return cid, tid, how
    if cid and topic_chapter[t] != cid:
        st['skipped_chapter_conflict'] += 1
        return cid, tid, how
    st['applied'] += 1
    return topic_chapter[t], t, 'link_patch'
