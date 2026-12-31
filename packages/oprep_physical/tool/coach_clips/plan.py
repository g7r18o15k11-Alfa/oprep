#!/usr/bin/env python3
"""The list of the coach's Hindi clips -> clips.json: {key: {text, say}}.

text = exactly how the coach writes it (digits); the app finds its clips by this text (lib/src/coach_clips.dart).
say  = what the voice model reads (numbers in words, so that 35 is always पैंतीस).
A text without its final mark fits before any mark; "200 मीटर।" and "200 मीटर" are two takes with their own melody.
test/coach_clips_test.dart checks that every sentence of the coach can be built from this list.
"""
import json, pathlib, re

NUM = """शून्य एक दो तीन चार पाँच छह सात आठ नौ
दस ग्यारह बारह तेरह चौदह पंद्रह सोलह सत्रह अठारह उन्नीस
बीस इक्कीस बाईस तेईस चौबीस पच्चीस छब्बीस सत्ताईस अट्ठाईस उनतीस
तीस इकतीस बत्तीस तैंतीस चौंतीस पैंतीस छत्तीस सैंतीस अड़तीस उनतालीस
चालीस इकतालीस बयालीस तैंतालीस चौवालीस पैंतालीस छियालीस सैंतालीस अड़तालीस उनचास
पचास इक्यावन बावन तिरपन चौवन पचपन छप्पन सत्तावन अट्ठावन उनसठ
साठ इकसठ बासठ तिरसठ चौंसठ पैंसठ छियासठ सड़सठ अड़सठ उनहत्तर
सत्तर इकहत्तर बहत्तर तिहत्तर चौहत्तर पचहत्तर छिहत्तर सतहत्तर अठहत्तर उनासी
अस्सी इक्यासी बयासी तिरासी चौरासी पचासी छियासी सत्तासी अट्ठासी नवासी
नब्बे इक्यानवे बानवे तिरानवे चौरानवे पचानवे छियानवे सत्तानवे अट्ठानवे निन्यानवे""".split()
assert len(NUM) == 100


def words(n):
    out = []
    for unit, w in ((1000, "हज़ार"), (100, "सौ")):
        if n >= unit:
            out += [NUM[n // unit], w]
            n %= unit
    if n or not out:
        out.append(NUM[n])
    return " ".join(out)


clips = {}


def add(key, text, say=None, extra=False):
    """extra: the coach has another recorded line, or is silent, until this one is recorded; it does not count as missing."""
    say = say or re.sub(r"\d+", lambda m: words(int(m[0])), text)
    assert key not in clips and text not in (c["text"] for c in clips.values()), key
    clips[key] = {"text": text, "say": say if say[-1] in "।,?!" else say + "।"} | ({"extra": True} if extra else {})


# numbers
for n in range(100):
    add(f"sec_{n}", f"{n} सेकंड")
# no time from 41 minutes on is spoken (RunCoach.maxForecastSec, maxFinishSec)
for n in range(1, 41):
    add(f"min_{n}", f"{n} मिनट")
for d in sorted({*range(200, 5001, 200), *range(100, 1601, 100)}):
    add(f"d_{d}", f"{d} मीटर।")
MARKS = [20, 24, 30, 36, 40, 48, 50, 60]
for m in MARKS:
    add(f"marks_{m}", f"{m} अंक")
    add(f"to_marks_{m}", f"तो {m} अंक")
for m in (10, 12):
    add(f"gain_{m}", f"{m} अंक और")
for n in range(1, 7):
    add(f"cut_{n}", f"हर 200 में {n} सेकंड कम")
for n in range(1, 11):
    add(f"faster_{n}", f"बस {n} सेकंड तेज़")
# whole phrases for what is heard most: no join between a word and its number
for n in [*range(30, 51)]:
    add(f"sec_in_{n}", f"{n} सेकंड में")
for n in [*range(3, 9), *range(18, 27)]:
    add(f"whole_{n}", f"पूरी दौड़ {n} मिनट")


def paces():
    """Every pace of the "too fast" line: 200 m of the coach's lap (RunTarget)."""
    out = set()
    for metres, secs in [(1609.344, [320, 340, 360, 375, 390]), (1000, [240, 260, 280, 300, 330, 345, 360]),
                         (1600, [330, 345, 360, 375, 390, 405, 420, 450, 480, 495, 510]), (5000, [1320, 1380, 1440]), (800, [270, 285, 300])]:
        out |= {int(int(s * 400 / metres * .93 + .5) / 2 + .5) for s in secs}
    return sorted(out | {35, 40})


for n in paces():
    add(f"pace_{n}", f"{n} सेकंड की लय रखें")

FIXED = {
    "start": "दौड़ शुरू", "test": "आवाज़ की जाँच",
    "last200": "पिछले 200 मीटर", "k200": "200 मीटर", "in": "में", "at_pace": "इसी रफ़्तार से", "whole": "पूरी दौड़",
    "pass": "पास", "to_pass": "तो पास", "to_goal": "तो लक्ष्य पूरा", "limit_by": "समय-सीमा से", "late": "देर",
    "rhythm_ok": "लय ठीक है", "too_fast": "रफ़्तार लक्ष्य से तेज़ है", "keep": "यही रफ़्तार बनाए रखें",
    "drop": "रफ़्तार कम हुई", "at_this": "इस रफ़्तार पर", "drop_fail": "इस रफ़्तार पर समय-सीमा पार हो जाएगी",
    "c_early1": "जल्दी मत करें, रफ़्तार बाँधें", "c_early2": "शुरू में दम बचाएँ, लय बनाएँ",
    "c_early3": "गहरी साँस लें, शरीर ढीला रखें", "c_own": "अपनी लय में दौड़ें, अभी किसी को ओवरटेक नहीं",
    "c_nose": "नाक से साँस लें, मुँह से छोड़ें", "c_upright": "शरीर सीधा रखें, हाथ चलाते रहें",
    "c_sync": "हाथ, पैर और साँस, तीनों एक लय में", "c_catch": "अब आगे वाले को धीरे-धीरे पकड़ें",
    "c_arms_fast": "हाथ तेज़ चलाएँ, पैर अपने-आप तेज़ होंगे", "c_fold": "पैर पीछे कूल्हे तक पूरा मोड़ें",
    "c_power": "अब पूरी ताक़त, साँस ज़ोर से खींचें", "c_hold": "आप कर सकते हैं, रफ़्तार गिरने न दें",
    "c_pass": "ताक़त लगाएँ, आगे वाले को पीछे छोड़ें",
    "c_unsteady": "आप बार-बार रफ़्तार बढ़ा-घटा रहे हैं, इससे लय बिगड़ेगी और आप थकेंगे",
    "c_steady": "शाबाश, लय बढ़िया है, यही बनाए रखें", "c_can": "आप कर सकते हैं", "c_good": "शाबाश, आप अच्छा कर रहे हैं",
    "best_by": "पिछली सबसे अच्छी दौड़ से", "ahead": "आगे चल रहे हैं", "c_final": "आख़िरी 200 मीटर, अब पूरा ज़ोर",
    "safety": "सीने में दर्द या चक्कर हो तो रुक जाएँ",
    "finish": "दौड़ पूरी", "time": "समय", "over": "समय-सीमा पार", "bravo": "शाबाश",
    "cool_now": "अचानक न रुकें, धीरे-धीरे चलते रहें", "cool_stretch": "अब अच्छी तरह स्ट्रेचिंग करें",
}
for k, v in FIXED.items():
    add(k, v)

# laps of a 400 m track (5 km = 12.5), the countdown (one clip a number: the joiner sets one second between them)
for n in range(1, 13):
    add(f"lap_{n}", f"चक्कर {n} पूरा", extra=True)
for k, v in {"count_3": "तीन", "count_2": "दो", "count_1": "एक", "go": "दौड़ो!",
             "vehicle": "यह रफ़्तार दौड़ की नहीं, किसी वाहन की लगती है", "not_counted": "यह दौड़ गिनी नहीं जाएगी"}.items():
    add(k, v, extra=True)
add("not_track", "यह ट्रैक 400 मीटर का नहीं लगता, GPS से नाप रहा हूँ", "यह ट्रैक चार सौ मीटर का नहीं लगता, जी पी एस से नाप रहा हूँ।", extra=True)

if __name__ == "__main__":
    p = pathlib.Path(__file__).with_name("clips.json")
    p.write_text("{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v, ensure_ascii=False)}" for k, v in clips.items()) + "\n}\n")
    print(len(clips), "clips ->", p)
