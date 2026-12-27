#!/usr/bin/env python3
"""कड़े मिलान के नियमों की जाँच। python3 -I tools/content_pack/test_copy_explanations.py"""
import os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from match_copy_explanations import build  # noqa: E402

Q, O = 'भारत का सबसे ऊँचा बाँध कौन-सा है?', ['टिहरी', 'भाखड़ा', 'हीराकुड', 'नागार्जुन']
WEAK = 'भारत का सबसे ऊँचा बाँध टिहरी है।'
GOOD = 'टिहरी बाँध उत्तराखंड में भागीरथी नदी पर बना है और लगभग 260 मीटर ऊँचा है।'


def row(i, x, o=O, a=0, q=Q, **k):
    return {'id': i, 'q': q, 'o': list(o), 'a': a, 'x': x, '_e': 'sipahi', '_s': 'geography', **k}


def filled(*rows, bank=()):
    out, conflicts, _ = build(list(rows), list(bank))
    return out, conflicts


assert filled(row('w', WEAK), row('g', GOOD))[0]['w']['src'] == 'g'
assert filled(row('w', ''), row('g', GOOD))[0]['w']['x'] == GOOD
assert not filled(row('w', WEAK), row('g', GOOD, a=1))[0]  # सही उत्तर अलग
assert not filled(row('w', WEAK), row('g', GOOD, o=O[:3] + ['सरदार सरोवर']))[0]  # एक विकल्प अलग
assert not filled(row('w', WEAK), row('g', GOOD, q=Q + ' (2019)'))[0]  # प्रश्न अलग
swapped = [O[1], O[0], O[2], O[3]]
assert filled(row('w', WEAK), row('g', GOOD, o=swapped, a=1))[0]  # क्रम अलग, अक्षर नहीं: ठीक
assert not filled(row('w', WEAK), row('g', '(b) ' + GOOD, o=swapped, a=1))[0]  # क्रम अलग और अक्षर: नहीं
assert not filled(row('w', WEAK), row('g', 'विकल्प B सही है। ' + GOOD, o=swapped, a=1))[0]
assert filled(row('w', WEAK), row('g', '(a) ' + GOOD))[0]  # क्रम वही तो अक्षर चलेगा
other = 'टिहरी बाँध की ऊँचाई 855 फ़ीट है और इसका निर्माण 2006 में पूरा हुआ।'
out, conflicts = filled(row('w', WEAK), row('g', GOOD), row('h', other))
assert 'w' not in out and conflicts  # दो स्रोत टकराए: न भरो, सूची में
assert not filled(row('w', WEAK), row('g', GOOD + ' यही प्रश्न 2013 में भी आया था।'))[0]
assert not filled(row('w', 'कथन 2 गलत है।'), row('g', GOOD))[0]
decimal = ['1.5', '2.5', '3.5', '4.5']
assert not filled(row('w', '', o=decimal), row('g', GOOD, o=['15', '25', '35', '45']))[0]  # दशमलव अलग
print('ठीक')
