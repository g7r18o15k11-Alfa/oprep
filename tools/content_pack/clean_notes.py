#!/usr/bin/env python3
"""व्याख्या से भीतरी टिप्पणी हटाना: "YCT … से भी सहमत", "प्रकाशक ने (a) छापा …
मुद्रण-त्रुटि मानकर", "YCT प्र. 41"। छात्र के काम की बात ("आयोग का उत्तर यह है,
असल तथ्य यह है") रहती है। एक-एक करके बदले वाक्य: content/fixes/explain_notes.json
{id: [[पुराना टुकड़ा, नया], …]}। दोबारा चलाने पर कुछ नहीं बदलता।"""
import json, os, re

_S = r'[^।;\n()]*(?:\([^)\n]*\)[^।;\n()]*)*'
_R = [re.compile(r) for r in (
    r'\s*(?:\|\s*)?YCT सॉल्व्ड पेपर की कुंजी से भी सहमत[।.]?',
    r'\s*(?:\|\s*)?YCT प्र\. ?\d+(?=\s*(?:$|\|))',
    r'\s*\((?:नोट|ध्यान दें): (?:एक )?प्रकाशक[^()]*(?:\([a-d]\)[^()]*)*\)',
    r'\s*\((?:कुछ|एक) प्रकाशक[^()]*(?:\([a-d]\)[^()]*)*\)',
    r'\s*प्रकाशक ने' + _S + r'(?:छापा|लिखा|दिया)' + _S + r'; ?(?:इसे )?मुद्रण-त्रुटि मानकर' + _S + '।',
    r'\s*प्रकाशक का उत्तर-अक्षर' + _S + r'; ?मुद्रण-त्रुटि मानकर' + _S + '।',
    r'\s*प्रकाशक-कुंजी \([a-d]\)[^।;(]*ग़?लत(?: है)?(?: \([^)\n]*\))?(?:।|;(?: उसकी' + _S + '।)?)',
    r'\s*;? *कुछ प्रकाशकों' + _S + r'ग़?लत है(?=।)',
    # मॉक पेपर के अंत का प्रचार-पाठ
    r'\s*आपकी ?कामयाबी संसार में केवल दो लोग.*$',
)]
_F = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'content', 'fixes', 'explain_notes.json')
HAND = json.load(open(_F, encoding='utf-8')) if os.path.exists(_F) else {}


def notes(qid, x):
    if not x:
        return x
    y = x
    for r in _R:
        y = r.sub('', y)
    for old, new in HAND.get(qid, ()):
        if old == '*':
            y = new
        elif old in y:
            y = y.replace(old, new)
    return y if y == x else re.sub(r'  +', ' ', y).strip()


_SE = r'[^.;|\n]*(?:\.(?=\d|[a-z])[^.;|\n]*)*'
_RE = [re.compile(r, re.I) for r in (
    r'\s*(?:\|\s*)?[^.|\n]*\b(?:agree[sd]?|match(?:es)?)\b[^.|\n]*YCT[^.|\n]*(?:\.|$)',
    r'\s*(?:\|\s*)?The (?:answer key of the YCT solved paper|YCT solved paper answer key) also agrees\.?',
    r'\s*(?:\|\s*)?\bYCT Q\. ?\d+\.?(?=\s*(?:$|\|))',
    r'\s*\((?:Note: )?(?:one|some|the) publishers?\b[^()]*(?:\([^()]*\)[^()]*)*\)',
    r"\s*(?:The )?publisher'?s?[- ](?:answer |answer-)?key \([a-d]\)" + _SE + r'\b(?:wrong|incorrect)\b(?: \([^)\n]*\))?(?:\.|;' + _SE + r'\.)',
    r"\s*(?:The )?publisher(?:'s)? " + _SE + r"(?:;" + _SE + r")?\b(?:printing error|misprint|kept|taken|retained)\b" + _SE + r'\.',
    r"\s*;?\s*(?:but |the )?(?:some|one) publishers?'?s?'?" + _SE + r'(?:,|which)?' + _SE + r'\b(?:wrong)\b(?=\.)\.?',
)]
_FE = _F.replace('explain_notes.json', 'explain_notes_en.json')
HAND_EN = json.load(open(_FE, encoding='utf-8')) if os.path.exists(_FE) else {}


def notes_en(qid, x):
    """वही सफ़ाई English व्याख्या पर; HAND_EN {id: [[पुराना टुकड़ा, नया], …]}"""
    if not x:
        return x
    y = x
    for old, new in HAND_EN.get(qid, ()):
        y = new if old == '*' else y.replace(old, new)
    for r in _RE:
        y = r.sub('', y)
    y = y if y == x else re.sub(r'  +', ' ', y).strip()
    return y if y == x or not y or y[-1] in '.)?!:;%' or not x.rstrip().endswith('.') else y + '.'


INTERNAL_EN = re.compile(r"YCT|\bpublishers?\b(?! changed)|misprint|printing error|web[- ]key|\bv7\b|PDF key|our answer|we (?:have )?keep|we have kept", re.I)
