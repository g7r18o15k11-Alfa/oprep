#!/usr/bin/env python3
"""करंट अफेयर्स के प्रश्न की "घटना": प्रश्न और सही उत्तर के ख़ास नाम (व्यक्ति, जगह, आयोजन, योजना, खेल)।
एक मॉक में ऐसे दो प्रश्न नहीं आते जिनका कोई ख़ास नाम साझा हो (practice_pool.py निशान लगाता है, pg_engine.dart रोकता है)।
आम शब्द और देशों के नाम STOP में: वे घटना नहीं बताते। साझा नाम पर शक हो तो रोकना ही ठीक, पूल में प्रश्न काफ़ी हैं।"""
import re

STOP = set("""
Which What Who Whom Whose Where When Why How In On At As By To From For With Under During After Before About Between Into Of And Or The A An It Its Is Are Was Were Both
Neither Nor None All Only One Two Three Four Five First Second Third According Consider Match List Statement Statements Assertion Reason Correct Incorrect True False Not NOT Each Every Many Much Some This That These Those His Her He She They Their If
January February March April May June July August September October November December Monday Tuesday Wednesday Thursday Friday Saturday Sunday FY Year Years Day Days Week Month
India Indian Bharat Bharatiya National International World Global State States Union Central Centre Government Ministry Minister Ministers Chief Prime Vice Deputy President Governor Lieutenant General Secretary Chairman Chairperson Director Commissioner Commission Committee Council Board Department Authority Office Officer Cabinet Parliament Assembly Party Leader Member Head CEO MD PM CM Dr Shri Sri Smt Mr Ms Justice Judge Court Supreme High
Award Awards Prize Medal Gold Silver Bronze Best Cup Games Championship Championships Tournament Trophy Open League Series Final Winner Player Players Team Men Women Mens Womens Junior Senior Youth Sports Sport Major Person Event Edition Festival Day Divas Diwas Jayanti Anniversary
Summit Conference Meeting Forum Session Convention Congress Agreement Treaty Partnership Cooperation Association Organisation Organization Institute University College School Centre Academy Society Foundation Federation Limited Ltd Company Corporation Group Bank Fund Trade Economic Economy Finance Financial Development Research Science Sciences Technology Education Health Energy Environment Climate Human Rights Public Service Services Special New Old Next Great Grand Big North South East West Northern Southern Eastern Western Asia Africa African European Europe Pacific
Scheme Yojana Mission Programme Program Project Policy Act Bill Rules Law Amendment Report Index Survey List Launch Launched Exercise Operation Defence Force Forces Army Navy Air Station Park City District Village River Sea Ocean Airport Railway Express Line Bridge Tunnel Port Book Film Author Writer Country Countries Nation Nations United Republic Kingdom Capital Digital Green Smart Future Innovation Information Security Protection Affairs Home Press Rural Water Industry System Control Data Generation Vehicle Test
Delhi Mumbai Pradesh Bengal Uttar Madhya Singh Kumar Sharma Gupta Yadav Shah Khan Devi Narendra Modi Ram Lal Nath Das Roy
China Japan Russia Pakistan Nepal Bangladesh Lanka France Germany Italy Brazil Australia Canada Britain England UK US USA UAE America American Zealand Korea Switzerland Spain Singapore Thailand Indonesia Malaysia Vietnam Egypt Oman Saudi Arabia Israel Turkey Netherlands Belgium Sweden Norway Finland Denmark Austria Poland Kenya Ethiopia Tanzania Mauritius Maldives Bhutan Myanmar Kazakhstan Uzbekistan Mexico Argentina Hungary Greece Portugal
Bihar Jharkhand Maharashtra Gujarat Rajasthan Punjab Haryana Kerala Karnataka Telangana Andhra Tamil Nadu Odisha Assam Goa Himachal Uttarakhand Chhattisgarh Jammu Kashmir Ladakh Manipur Meghalaya Mizoram Nagaland Tripura Sikkim Arunachal Patna Bengaluru Chennai Kolkata Hyderabad Lucknow Ahmedabad Geneva Paris London
II III IV VI
""".split())
SPORT = {k: re.compile(p, re.I) for k, p in {
    'cricket': r'\b(cricket|ICC|IPL|WPL|Ranji|T20|ODI|BCCI|WTC|Champions Trophy)\b', 'hockey': r'\bhockey|\bFIH\b', 'chess': r'\bchess|\bFIDE\b|grandmaster', 'football': r'\bfootball|\bFIFA\b|\bUEFA\b|Ballon', 'tennis': r'\btennis|Wimbledon|French Open|US Open|Australian Open|Davis Cup',
    'badminton': r'\bbadminton|\bBWF\b|Thomas Cup|Uber Cup', 'kabaddi': r'\bkabaddi', 'wrestling': r'\bwrestl', 'boxing': r'\bboxing|\bboxer', 'shooting': r'\bshooting|\bshooter|ISSF', 'athletics': r'\bathletics|javelin|marathon|steeplechase|\bsprint', 'archery': r'\barcher', 'mountain': r'\bEverest|mountaineer', 'f1': r'Formula|Grand Prix',
    'गणतंत्र दिवस': r'Republic Day', 'पहलगाम-सिंदूर': r'Pahalgam|Sindoor', 'मुख्य न्यायाधीश': r'Chief Justice', 'जनगणना': r'\bCensus', 'कुंभ': r'Kumbh', 'एक्सिओम-4': r'Axiom|Ax-4|Shubhanshu',
    'आर्थिक सर्वेक्षण': r'Economic Survey', 'यूरोपीय संघ': r'European Union|India-EU|\bEU\b', 'श्रम बल': r'labou?r force|LFPR|PLFS', 'ईरान युद्ध': r'\bIran|Hormuz|Epic Fury', 'दिल्ली चुनाव': r'Delhi.*(election|Chief Minister)|assembly election', 'गरीबी-मुक्त': r'extreme poverty|poverty-free'}.items()}
WORD = re.compile(r"[A-Z][A-Za-z]*(?:-?\d+)?[A-Za-z]*|\b\d+(?:st|nd|rd|th)\b")
CODE = re.compile(r'^[A-F]-?\d*$|^List')


FUNC = set('''the and for with was were are has have had been being its his her their this that these those which what who whom whose where when how many much did does done not only also from into onto upon
after before during under over between about against than then there here will would can could should shall may might must one two three four five six first second third per cent consider following statement statements correct incorrect
according given match list code codes select option options both neither nor none all above below each other another any some such held win won year years india indian recently launched released called known named announced'''.split())


def phrases(q):
    """प्रश्न के साथ-साथ आए दो ख़ास शब्द ("extreme poverty"): गिने-चुने प्रश्नों में ही मिलें तो एक ही बात के निशान (गिनती practice_pool.py देखता है)"""
    w = re.findall(r"[a-z]+|[^a-z\s]", (q.get('qe') or '').lower())
    return {f'{a} {b}' for a, b in zip(w, w[1:]) if len(a) > 2 and len(b) > 2 and a not in FUNC and b not in FUNC}


def events(q):
    """प्रश्न (ऐप का रिकॉर्ड) → घटना के निशान"""
    o = q.get('oe') or q.get('o')
    s = f"{q.get('qe') or ''} | {o[q['a']]}"
    out = {w for w in WORD.findall(s) if w not in STOP and w.rstrip('s') not in STOP and not CODE.match(w) and len(w) > 1 and not w[0].isdigit()}
    return {w.lower() for w in out} | {'~' + k for k, p in SPORT.items() if p.search(s)}
