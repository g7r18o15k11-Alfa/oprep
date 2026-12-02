"""facts.py की सीमाएँ — चलाएँ: python3 -I tools/content_pack/test_facts.py"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import facts as F  # noqa: E402


def idx(facts, extra_docs=()):
    # सामान्य शब्दों वाला corpus (असली build में ~17,000 प्रश्न): दुर्लभ शब्द = ऊँचा idf
    base = ['भारत की राजधानी क्या है', 'बिहार का सबसे बड़ा जिला', 'राष्ट्रपति कौन चुनता है', 'संविधान कब लागू हुआ',
            'गंगा नदी कहाँ से निकलती है', 'सबसे लंबी नदी कौन', 'प्रधानमंत्री की नियुक्ति', 'लोकसभा के सदस्य', 'किस राज्य में है', 'कौन-सा राज्य सबसे बड़ा']
    docs = [F.tokens(f'{t} {i}') for i in range(40) for t in base] + [F.tokens(t) for t in extra_docs]
    return F.FactIndex(facts, docs)


def fact(text, topic='t1', kind='note'):
    return F.Fact(text, None, kind, topic, 'c1')


def test_clean_noise():
    assert F.clean_fact('**दाद** कवक से होता है (वन 2020)') == 'दाद कवक से होता है'
    assert F.clean_fact('जाइलम जल ढोता है (2017, वन 2019, वन 2020, 2024)') == 'जाइलम जल ढोता है'
    assert 'कुंजी' not in F.clean_fact('पटना राजधानी है। 27 जुलाई 2025 के प्रश्न की कुंजी में यह विवादित था।')
    assert F.oneliner_fact({'text_hi': 'राज्यपाल: प्रश्न के समय X, अब Y'}) is None


def test_related_fact_kept_unrelated_dropped():
    related = fact('कालाजार लीशमैनिया परजीवी से होता है और बालू मक्खी इसे फैलाती है; बिहार में इसका विशेष महत्व है।')
    unrelated = fact('मिशन इंद्रधनुष बच्चों और गर्भवती महिलाओं के टीकाकरण से संबंधित है।')
    only_answer = fact('कपास का प्रथम राज्य गुजरात है, फिर महाराष्ट्र और तेलंगाना।')
    ix = idx([related, unrelated, only_answer], ['कालाजार का वाहक कौन', 'सहकारी दुग्ध आंदोलन कहाँ'])
    got = ix.pick('कालाजार रोग का वाहक कौन है?', 'बालू मक्खी', '', 't1', 'c1')
    assert related in got and unrelated not in got
    # सिर्फ़ उत्तर-शब्द ("गुजरात") साझा — प्रश्न का कोई विषय-शब्द नहीं → नहीं
    got2 = ix.pick('भारत में सहकारी दुग्ध आंदोलन किस राज्य से शुरू हुआ?', 'गुजरात', '', 't1', 'c1')
    assert only_answer not in got2


def test_restatement_dropped():
    same = fact('दाद रोग कवक से होता है।')
    ix = idx([same], ['दाद रोग किससे'])
    assert ix.pick('दाद रोग किसके कारण होता है?', 'कवक', 'दाद रोग कवक से होता है।', 't1', 'c1') == []


def test_other_topic_not_used_and_cap():
    far = fact('कालाजार बालू मक्खी से फैलता है और लीशमैनिया इसका कारण है।', topic='t9')
    ix = idx([far], ['कालाजार का वाहक'])
    assert ix.pick('कालाजार रोग का वाहक कौन है?', 'बालू मक्खी', '', 't1', None) == []
    assert len(F.cap('क ' * 200)) <= F.MAX_LEN + 1


def test_subject_filter():
    assert not F.wants_facts('maths', '7')
    assert not F.wants_facts('english', 'Large')
    assert not F.wants_facts('polity', 'A-3, B-4, C-1, D-2')
    assert F.wants_facts('bio', 'बालू मक्खी')


if __name__ == '__main__':
    n = 0
    for k, v in list(globals().items()):
        if k.startswith('test_') and callable(v):
            v()
            n += 1
    print(f'facts tests ok: {n}')
