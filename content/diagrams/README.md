# OPrep explanation diagrams

106 original diagrams (Hindi labels, Mukta font) for MCQ explanations.
Dark theme: background `#151A23`, accent lime `#C9F24D`.

```
diagrams/
  manifest.json      list of diagrams + match data (read this in the pipeline)
  img/<id>.webp      1080 px wide WebP (what the app ships)
  src/<id>.svg       SVG source (text as <text>, font-family Mukta)
  tools/             generator (Python) — d_*.py = one module per subject
  PLAN.md            why each diagram exists and which topics it serves
```

## manifest.json

```json
{"version":1, "count":106, "match_rule":"...",
 "diagrams":[{
   "id":"bio-heart", "file":"img/bio-heart.webp", "src":"src/bio-heart.svg",
   "title_hi":"…", "title_en":"…", "caption_hi":"…", "caption_en":"…",
   "topics":["bio-1-1"],                       // sipahi topic ids (= topics_by_exam.sipahi)
   "topics_by_exam":{"sipahi":["bio-1-1"], "daroga":["bio-1-10","bio-1-11"]},
   "keywords_hi":["हृदय","निलय", …],
   "subjects":["bio","general_science"],
   "source":"original", "licence":"Original work by ALFA Academy / OPrep …",
   "checked":true, "check_note":"…", "width":1080, "height":1290, "bytes":57000}]}
```

**Bundle only `checked: true` entries.** (All 106 are checked as of 2026-11-29.)

## How the content pipeline should attach an image

For each question `q` (fields from `questions.jsonl`):

1. **Topic match (preferred).** Attach diagram `d` if
   `q.topic` is in `d.topics_by_exam[q.exam]`.
   Use `topics_by_exam`, not just `topics`: daroga topic ids reuse the same
   strings as sipahi ids with different meanings (daroga `physics-1-1` =
   electricity, sipahi `physics-1-1` = units). `topics` alone is the sipahi list.
2. **Keyword match (fallback — sipahi questions have no topic id).** Attach `d` if
   `q.subject` is in `d.subjects` **and** at least **2 distinct** entries of
   `d.keywords_hi` occur in `q_hi + options_hi + exp_hi`.
   Count keywords longest-first and blank out each hit before testing shorter
   ones, so `"हृदय गति"` and `"हृदय"` in the same phrase count once:

```python
def kw_score(text, keywords):
    score = 0
    for k in sorted(keywords, key=len, reverse=True):
        if k in text:
            score += 1
            text = text.replace(k, " ")
    return score
```

```dart
int kwScore(String text, List<String> kws) {
  final ks = [...kws]..sort((a, b) => b.length.compareTo(a.length));
  var t = text, s = 0;
  for (final k in ks) { if (t.contains(k)) { s++; t = t.replaceAll(k, ' '); } }
  return s;
}
```

3. **Show at most one image per question.** If several match: topic match first,
   then the highest keyword score, then the first in manifest order.
   The aim is "where essential", not a picture on every question.
4. Show `caption_hi` under the image and `title_hi` as alt text (`title_en` /
   `caption_en` for English mode). Images are 1080 px wide; scale to the
   explanation width and allow pinch-zoom (some tables use 19–21 px text).

At the time of writing this rule attaches a diagram to ~4,200 sipahi and ~2,200
daroga questions; NTPC/SSC GD questions are mostly English-only, so they rarely match.
A hand spot-check of keyword-only matches found roughly 85% on target.
If a mismatch shows up, fix it in `tools/keywords_fix.py` (DROP/ADD per id).
Do not change `questions.jsonl`.

## Rebuilding

```
python3 tools/build.py            # all;  python3 tools/build.py bio- phy-eye   # some
python3 tools/match_stats.py      # match counts per diagram
```

Needs `rsvg-convert` (librsvg), Pillow with WebP+RAQM, fontTools, and the Mukta
fonts installed for fontconfig (`cp app/assets/fonts/Mukta-*.ttf ~/.local/share/fonts && fc-cache -f`).
WebP quality starts at 82 and drops (not below 58) to stay near 60 KB.
`tools/checks.py` is the fact-check log; a diagram becomes `checked` only when it has an entry there.

## Rules followed

- All drawings are original (SVG drawn in Python). No third-party images, no Wikimedia files.
- No maps of India, states or international boundaries.
- Labels in Hindi (Devanagari), English term in brackets where it is the exam-standard term.
- Facts checked to NCERT level; Parliament strengths web-checked. Time-sensitive values
  (current rates, office-holders) are not drawn.
