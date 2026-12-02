"""Build essentials.json (OP Essentials). Run: python3 -W ignore tools/build_all.py"""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import build_maths, build_reasoning, build_english, build_hindi, build_science, build_polity, build_gk
from build_common import KITS, kit_id

MCG = 'McGregor, Oxford Hindi-English Dictionary (DSAL) — https://dsal.uchicago.edu/dictionaries/mcgregor/'
KIN = [  # (term, meaning_hi, english, mcgregor page, evidence gloss)
    ('चाचा', 'पिता का छोटा भाई', 'paternal uncle (father\'s younger brother)', 310, "father's younger brother"),
    ('ताऊ', 'पिता का बड़ा भाई', 'father\'s elder brother', 446, "father's elder brother"),
    ('बुआ (फूफी)', 'पिता की बहन', 'paternal aunt', 743, 'paternal aunt'),
    ('फूफा', 'बुआ का पति', 'husband of paternal aunt', 687, 'husband of paternal aunt'),
    ('मामा', 'माँ का भाई', 'maternal uncle', 807, 'maternal uncle'),
    ('मामी', 'मामा की पत्नी', 'wife of maternal uncle', 807, 'wife of a maternal uncle'),
    ('मौसी', 'माँ की बहन', 'maternal aunt', 839, 'maternal aunt'),
    ('भतीजा / भतीजी', 'भाई का बेटा / भाई की बेटी', 'brother\'s son / daughter (nephew / niece)', 758, "brother's son, nephew"),
    ('भानजा (भांजा) / भानजी', 'बहन का बेटा / बहन की बेटी', 'sister\'s son / daughter (nephew / niece)', 764, "sister's son, nephew"),
    ('दादा / दादी', 'पिता के पिता / पिता की माँ', 'paternal grandfather / grandmother', 489, 'paternal grandfather'),
    ('नाना / नानी', 'माँ के पिता / माँ की माँ', 'maternal grandfather / grandmother', 552, 'maternal grandfather'),
    ('पोता / पोती', 'बेटे का बेटा / बेटे की बेटी', 'son\'s son / son\'s daughter', 648, "son's son, grandson"),
    ('नाती', 'बेटी का बेटा', 'daughter\'s son', 552, "daughter's son, grandson"),
    ('ससुर / सास', 'पति या पत्नी के पिता / माता', 'father-in-law / mother-in-law', 996, 'father-in-law (of husband or wife)'),
    ('साला / साली', 'पत्नी का भाई / पत्नी की बहन', 'wife\'s brother / wife\'s sister', 1009, "wife's brother, brother-in-law"),
    ('बहनोई', 'बहन का पति', 'sister\'s husband', 715, "sister's husband, brother-in-law"),
    ('देवर', 'पति का छोटा भाई', 'husband\'s younger brother', 511, "husband's younger brother"),
    ('जेठ', 'पति का बड़ा भाई', 'husband\'s elder brother', 380, "a husband's elder brother"),
    ('ननद', 'पति की बहन', 'husband\'s sister', 543, "husband's sister"),
    ('भौजाई', 'भाई की पत्नी', 'brother\'s wife', 775, "brother's wife"),
    ('दामाद', 'बेटी का पति', 'son-in-law', 491, 'son-in-law'),
    ('बहू (पतोहू)', 'बेटे की पत्नी', 'daughter-in-law', 717, 'daughter-in-law'),
    ('समधी', 'बेटे या बेटी के ससुर', 'father of a son- or daughter-in-law', 985, 'father of a son- or daughter-in-law'),
]


def main():
    kin_rows = [dict(front_hi=f'{t} = ?', back_hi=m, front_en=t, back_en=e, source=f'{MCG} (p. {p})', evidence=ev) for t, m, e, p, ev in KIN]
    decks = []
    decks += build_maths.build()
    decks += build_reasoning.build(kin_rows)
    # attach evidence for kinship cards
    for d in decks:
        if d['id'] == 'reasoning-relations':
            for c, r in zip(d['cards'], kin_rows):
                c['evidence'] = r['evidence']
    decks += build_english.build()
    decks += build_hindi.build()
    decks += build_science.build()
    decks += build_polity.build()
    decks += build_gk.build()
    kits = [{'kit': kit_id(k), 'subject': k, 'name_hi': f'{v[0]} Essential Kit', 'name_en': f'{v[1]} Essential Kit',
             'decks': [d['id'] for d in decks if d['subject'] == k]} for k, v in KITS.items()]
    out = {'section': 'OP Essentials', 'version': 1, 'generated': '2026-11-29',
           'note_hi': 'OP Essentials — हर विषय की Essential Kit: रटने लायक ज़रूरी तथ्य। गणना वाले कार्ड Python से बने (VALIDATE.py से जाँचे), तथ्य वाले कार्डों पर स्रोत लिखा है।',
           'kits': kits, 'decks': decks}
    p = os.path.join(os.path.dirname(__file__), '..', 'essentials.json')
    json.dump(out, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    n = sum(len(d['cards']) for d in decks)
    print(f'decks={len(decks)} cards={n}')
    for k in kits:
        print(k['kit'], len(k['decks']), sum(len(d['cards']) for d in decks if d['subject'] == k['subject']))


if __name__ == '__main__':
    main()
