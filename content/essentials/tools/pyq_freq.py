"""PYQ-frequency analysis for OPrep essentials.
Method: for every PYQ row (origin == "pyq") in sipahi/daroga/ntpc questions.jsonl,
build text = q_hi + q_en + all options (hi+en). Duplicate question texts inside one exam
are counted once. Each "family" is a case-insensitive regex; a question counts once per
family. Item-level counters (article numbers, vitamins ...) count questions mentioning the item.
SSC GD bank has no PYQ (only mock/quiz) -> reported separately as 'sscgd_mock'.
Run: python3 tools/pyq_freq.py  -> writes pyq_freq.json next to this folder's parent."""
import json, re, collections, os, sys
BASE = '/home/claude/oprep/content'
OUT = os.path.join(BASE, 'essentials', 'pyq_freq.json')

def load(exam, origins=('pyq',)):
    seen, out = set(), []
    for line in open(f'{BASE}/{exam}/questions.jsonl', encoding='utf-8'):
        r = json.loads(line)
        if r.get('origin') not in origins: continue
        parts = [r.get('q_hi') or '', r.get('q_en') or '']
        for k in ('options_hi', 'options_en'):
            if r.get(k): parts += [str(o) for o in r[k]]
        key = re.sub(r'\s+', ' ', (r.get('q_hi') or r.get('q_en') or '')).strip()
        if key in seen: continue
        seen.add(key)
        r['_t'] = '\n'.join(parts)
        out.append(r)
    return out

EXAMS = {'sipahi': load('sipahi'), 'daroga': load('daroga'), 'ntpc': load('ntpc'),
         'sscgd_mock': load('sscgd', ('mock', 'quiz'))}

# subject groups for restricting families
SUBJ = {
 'maths': {'maths'}, 'reasoning': {'reasoning'}, 'english': {'english'}, 'hindi': {'hindi'},
 'science': {'physics', 'chemistry', 'bio', 'general_science', 'environment', 'general_awareness', 'misc', 'gk'},
 'gk': {'history', 'geography', 'polity', 'economy', 'gk', 'bihar_gk', 'general_awareness', 'misc', 'current_affairs', 'environment'},
 'any': None,
}

F = {  # family -> (subject group, regex)
 # MATHS
 'maths.percent_fraction_values': ('maths', r'(12\.5|16\s?⅔|16\s?2/3|33\s?⅓|33\s?1/3|66\s?⅔|66\s?2/3|37\.5|62\.5|87\.5|14\s?2/7|11\s?1/9|9\s?1/11|8\s?1/3|6\s?1/4|6\.25|83\s?1/3)\s?%'),
 'maths.percentage_any': ('maths', r'%|प्रतिशत|percent'),
 'maths.square_root_or_square': ('maths', r'√|वर्गमूल|square root|पूर्ण वर्ग|perfect square|\^2|²|वर्ग संख्या|squares?\b'),
 'maths.cube_or_cube_root': ('maths', r'∛|घनमूल|cube root|\^3|³|पूर्ण घन|perfect cube|\bcubes?\b'),
 'maths.si_ci': ('maths', r'साधारण ब्याज|चक्रवृद्धि|simple interest|compound interest|ब्याज|interest'),
 'maths.profit_loss_discount': ('maths', r'लाभ|हानि|profit|loss|discount|बट्टा|छूट|marked price|अंकित मूल्य'),
 'maths.speed_kmph_mps': ('maths', r'km/h|km/hr|kmph|किमी/घंटा|किमी/घं|किमी प्रति घंटा|m/s\b|m/sec|मी/से|मीटर/सेकंड|मीटर प्रति सेकंड'),
 'maths.mensuration': ('maths', r'क्षेत्रफल|आयतन|परिमाप|परिधि|area|volume|perimeter|circumference|radius|त्रिज्या|surface'),
 'maths.average': ('maths', r'औसत|average|mean\b|माध्य'),
 'maths.ratio': ('maths', r'अनुपात|ratio|समानुपात|proportion'),
 'maths.prime': ('maths|reasoning', r'अभाज्य|prime'),
 'maths.divisibility': ('maths', r'विभाज्य|divisible|भाज्य|शेषफल|remainder'),
 'maths.lcm_hcf': ('maths', r'ल\.स\.|म\.स\.|LCM|HCF|GCD|लघुत्तम|महत्तम'),
 'maths.trig_values': ('maths', r'\bsin|\bcos|\btan|\bcot|\bsec|cosec|त्रिकोणमिति'),
 'maths.time_work': ('maths', r'काम|कार्य|work|pipe|नल|टंकी|tank'),
 'maths.powers_exponents': ('maths', r'\^\s?\d|घात|power|exponent|[⁰¹²³⁴⁵⁶⁷⁸⁹]{1,}|indices'),
 'maths.unit_digit': ('maths', r'इकाई अंक|इकाई का अंक|unit digit|unit\'s digit|units digit'),
 'maths.fraction_decimal': ('maths', r'भिन्न|fraction|दशमलव|decimal|\d/\d'),
 'maths.algebra_identities': ('maths', r'\(a\s?[+-]\s?b\)|a\^?2\s?\+\s?b|a²|x\s?\+\s?1/x|x\+\(1/x\)|बीजगणित'),
 # REASONING (count only reasoning subject)
 'reasoning.coding_decoding': ('reasoning', r'कूट|कोड|code|coded|coding'),
 'reasoning.letter_series_or_position': ('reasoning', r'\b[A-Z]{3,}\b|अक्षर|letter|alphabet|वर्णमाला'),
 'reasoning.number_series': ('reasoning', r'series|श्रृंखला|शृंखला|श्रेणी|अनुक्रम'),
 'reasoning.calendar': ('reasoning', r'कैलेंडर|calendar|leap year|लीप|सप्ताह का कौन|day of the week|which day|कौन सा दिन|कौन-सा दिन'),
 'reasoning.clock': ('reasoning', r'घड़ी|clock|minute hand|hour hand|सुई'),
 'reasoning.direction': ('reasoning', r'दिशा|direction|towards the (north|south|east|west)|उत्तर की ओर|दक्षिण की ओर|पूर्व की ओर|पश्चिम की ओर|turns? (left|right)|बाएँ मुड़|दाएँ मुड़'),
 'reasoning.blood_relation': ('reasoning', r'blood relat|रक्त संबंध|रिश्ते|related to|father|mother|brother|sister|son\b|daughter|uncle|aunt|nephew|niece|husband|wife|पिता|माता|भाई|बहन|पुत्र|पुत्री|चाचा|मामा|भतीज|भांज|पति|पत्नी'),
 'reasoning.venn': ('reasoning', r'venn|वेन|आरेख'),
 'reasoning.analogy': ('reasoning', r'analog|सादृश्य|same way as|उसी प्रकार|is related to|संबंधित है'),
 'reasoning.classification_odd': ('reasoning', r'odd one|बेमेल|विषम|does not belong|असंगत'),
 'reasoning.mirror_water_image': ('reasoning', r'mirror|दर्पण|water image|जल प्रतिबिंब|जल-प्रतिबिंब'),
 'reasoning.dice_cube': ('reasoning', r'dice|पासा|पासे|\bdie\b'),
 'reasoning.syllogism': ('reasoning', r'statements?.*conclusion|कथन.*निष्कर्ष|syllogism'),
 'reasoning.math_operations': ('reasoning', r'interchang|चिह्नों|symbols|signs|गणितीय संक्रिया|mathematical operation|[+×÷−-] means'),
 # ENGLISH
 'english.synonym': ('english', r'synonym|similar in meaning|same meaning|पर्यायवाची'),
 'english.antonym': ('english', r'antonym|opposite in meaning|opposite meaning|विलोम'),
 'english.one_word': ('english', r'one word|single word|एक शब्द'),
 'english.idiom_phrase': ('english', r'idiom|phrase|मुहावर'),
 'english.voice': ('english', r'passive|active voice|वाच्य'),
 'english.narration': ('english', r'direct|indirect|narration|speech|कथन'),
 'english.spelling': ('english', r'spell|वर्तनी'),
 'english.article_options': ('english', r'(^|\n)\s*(a|an|the)\s*(\n|$)'),
 'english.preposition_options': ('english', r'(^|\n)\s*(in|on|at|of|for|with|by|to|from|into|about|since|over)\s*(\n|$)'),
 # HINDI
 'hindi.sandhi': ('hindi', r'संधि'),
 'hindi.samas': ('hindi', r'समास'),
 'hindi.paryay': ('hindi', r'पर्याय'),
 'hindi.vilom': ('hindi', r'विलोम|विपरीतार्थ'),
 'hindi.tatsam_tadbhav': ('hindi', r'तत्सम|तद्भव'),
 'hindi.muhavare_lokokti': ('hindi', r'मुहावर|लोकोक्ति|कहावत'),
 'hindi.ling': ('hindi', r'लिंग|पुल्लिंग|स्त्रीलिंग'),
 'hindi.vachan': ('hindi', r'वचन|बहुवचन|एकवचन'),
 'hindi.varn_uchcharan': ('hindi', r'वर्ण|स्वर|व्यंजन|उच्चारण|कंठ्य|तालव्य|मूर्धन्य|दंत्य|ओष्ठ्य|अनुस्वार|अनुनासिक|विसर्ग'),
 'hindi.upsarg_pratyay': ('hindi', r'उपसर्ग|प्रत्यय'),
 'hindi.ek_shabd': ('hindi', r'एक शब्द|अनेक शब्दों'),
 'hindi.karak': ('hindi', r'कारक'),
 'hindi.alankar_ras_chhand': ('hindi', r'अलंकार|रस\b|छंद|छन्द'),
 'hindi.sahitya_lekhak': ('hindi', r'रचना|रचयिता|लेखक|कवि|उपन्यास|कहानी'),
 # SCIENCE
 'science.vitamin': ('science', r'विटामिन|vitamin'),
 'science.si_unit': ('science', r'मात्रक|इकाई|S\.?I\.? unit|unit of|SI इकाई'),
 'science.chemical_formula_or_common_name': ('science', r'सूत्र|formula|बेकिंग|धोने का सोडा|baking soda|washing soda|प्लास्टर|plaster|bleaching|विरंजक|बुझा|slaked|quick ?lime|चूना|जिप्सम|gypsum'),
 'science.element_symbol': ('science', r'प्रतीक|संकेत|symbol'),
 'science.blood_group': ('science', r'रक्त समूह|blood group|सर्वदाता|सर्वग्राही|universal donor|universal recipient'),
 'science.human_body_numbers': ('science', r'हड्डि|अस्थि|bones?\b|दाँत|teeth|गुणसूत्र|chromosom|रक्तचाप|blood pressure|शरीर का तापमान|body temperature'),
 'science.instrument': ('science', r'यंत्र|मीटर\b|meter\b|scope\b|ग्राफ|graph\b|मापने|measur'),
 'science.lens_mirror': ('science', r'लेंस|lens|दर्पण|mirror|फोकस|focal|dioptre|डायोप्टर|प्रकाश'),
 'science.disease': ('science', r'रोग|disease|बीमारी|deficiency|कमी से'),
 'science.ph_acid_base': ('science', r'pH|अम्ल|क्षार|acid|base\b|alkali'),
 # GK
 'gk.article': ('gk', r'अनुच्छेद|article'),
 'gk.schedule': ('gk', r'अनुसूची|schedule'),
 'gk.constitution_part': ('gk', r'भाग\s?[IVX\d]|part\s?[IVX\d]|संविधान के किस भाग|which part of the constitution'),
 'gk.amendment': ('gk', r'संशोधन|amendment'),
 'gk.national_symbol': ('gk', r'राष्ट्रीय (पशु|पक्षी|पुष्प|फूल|वृक्ष|फल|नदी|जलीय|गीत|गान|ध्वज|चिह्न|प्रतीक|पंचांग|खेल|विरासत)|national (animal|bird|flower|tree|fruit|river|aquatic|song|anthem|flag|emblem|calendar|heritage)|अशोक चक्र|सत्यमेव'),
 'gk.important_days': ('gk', r'दिवस|\bday\b|मनाया|celebrated|observed'),
 'gk.state_capital': ('gk', r'राजधानी|capital'),
 'gk.bihar_district_division': ('gk', r'जिल|ज़िल|district|प्रमंडल|division'),
 'gk.river': ('gk', r'नदी|river'),
 'gk.dynasty_founder': ('gk', r'वंश|dynasty|संस्थापक|founder|स्थापना|founded'),
 'gk.movement_year': ('gk', r'आंदोलन|movement|सत्याग्रह|satyagraha|विद्रोह|revolt'),
 'gk.first_in': ('gk', r'प्रथम|पहली|पहला|first'),
 'gk.headquarters': ('gk', r'मुख्यालय|headquarter'),
 'gk.full_forms': ('gk', r'पूर्ण रूप|full form|stands for|का अर्थ है'),
 'gk.books_authors': ('gk', r'पुस्तक|लेखक|book|author|written by|लिखी'),
 'computer.any': ('any', r'computer|कंप्यूटर|कम्प्यूटर|CPU|\bRAM\b|\bROM\b|byte|बाइट|keyboard|कीबोर्ड|shortcut|Ctrl|MS Word|Excel|PowerPoint|software|hardware|internet|इंटरनेट|e-mail|ईमेल|URL|HTTP|operating system'),
}

def grp_ok(r, grp):
    if grp == 'any': return True
    subs = set()
    for g in grp.split('|'): subs |= SUBJ[g] or set()
    return r['subject'] in subs

res = {'method': __doc__, 'exam_sizes': {e: len(v) for e, v in EXAMS.items()}, 'families': {}, 'items': {}}
for fam, (grp, rx) in F.items():
    c = re.compile(rx, re.I | re.M)
    res['families'][fam] = {e: sum(1 for r in rows if grp_ok(r, grp) and c.search(r['_t'])) for e, rows in EXAMS.items()}
    res['families'][fam]['total_pyq'] = sum(v for k, v in res['families'][fam].items() if k != 'sscgd_mock')

# subject totals
res['subject_totals'] = {e: dict(collections.Counter(r['subject'] for r in rows)) for e, rows in EXAMS.items()}

def item_count(name, grp, patterns):
    d = {}
    for item, rx in patterns.items():
        c = re.compile(rx, re.I)
        d[item] = sum(1 for e, rows in EXAMS.items() if e != 'sscgd_mock' for r in rows if grp_ok(r, grp) and c.search(r['_t']))
    res['items'][name] = dict(sorted(d.items(), key=lambda kv: -kv[1]))

# articles: numbers mentioned after अनुच्छेद/Article
art = collections.Counter(); sch = collections.Counter(); amd = collections.Counter()
for e, rows in EXAMS.items():
    if e == 'sscgd_mock': continue
    for r in rows:
        if not grp_ok(r, 'gk'): continue
        t = r['_t']
        nums = set(re.findall(r'(?:अनुच्छेद|article|Art\.)\s*[-–]?\s*(\d{1,3}[A-Z]?)', t, re.I))
        # options that are bare article numbers when question asks about article
        if re.search(r'अनुच्छेद|article', t, re.I):
            for o in (r.get('options_hi') or []) + (r.get('options_en') or []):
                m = re.fullmatch(r'\s*(?:अनुच्छेद|Article)?\s*(\d{1,3}[A-Z]?)\s*', str(o), re.I)
                if m: nums.add(m.group(1))
        art.update(nums)
        s = set(re.findall(r'(\d{1,2})\s*(?:वीं|वाँ|वां|th|st|nd|rd)?\s*(?:अनुसूची|schedule)', t, re.I))
        s |= set(re.findall(r'(?:अनुसूची|schedule)\s*(\d{1,2})', t, re.I))
        hi_ord = {'पहली':'1','प्रथम':'1','दूसरी':'2','तीसरी':'3','चौथी':'4','पाँचवीं':'5','पांचवीं':'5','छठी':'6','सातवीं':'7','आठवीं':'8','नौवीं':'9','नवीं':'9','दसवीं':'10','ग्यारहवीं':'11','बारहवीं':'12'}
        en_ord = {'first':'1','second':'2','third':'3','fourth':'4','fifth':'5','sixth':'6','seventh':'7','eighth':'8','ninth':'9','tenth':'10','eleventh':'11','twelfth':'12'}
        for w, n in {**hi_ord, **en_ord}.items():
            if re.search(w + r'\s*(अनुसूची|schedule)', t, re.I): s.add(n)
        sch.update(s)
        a = set(re.findall(r'(\d{1,3})\s*(?:वें|वाँ|वां|th|st|nd|rd)\s*(?:संविधान\s*)?(?:संशोधन|(?:constitutional\s*)?amendment)', t, re.I))
        amd.update(a)
res['items']['constitution_articles_top40'] = dict(art.most_common(40))
res['items']['constitution_schedules'] = dict(sorted(sch.items(), key=lambda kv: -kv[1]))
res['items']['constitution_amendments_top20'] = dict(amd.most_common(20))

item_count('vitamins', 'science', {f'vit_{v}': rf'(विटामिन|vitamin)\s*-?\s*{v}\b' for v in ['A', 'B', 'B1', 'B2', 'B3', 'B6', 'B7', 'B9', 'B12', 'C', 'D', 'E', 'K']} | {'vit_hi_A': r'विटामिन\s*-?\s*ए\b', 'vit_hi_C': r'विटामिन\s*-?\s*सी\b', 'vit_hi_D': r'विटामिन\s*-?\s*डी\b', 'vit_hi_K': r'विटामिन\s*-?\s*के\b'})
item_count('deficiency_diseases', 'science', {'scurvy': r'स्कर्वी|scurvy', 'rickets': r'रिकेट्स|सूखा रोग|rickets', 'night_blindness': r'रतौंधी|night blindness', 'beriberi': r'बेरी-?बेरी|beri-?beri', 'pellagra': r'पेलाग्रा|pellagra', 'goitre': r'घेंघा|goit', 'anaemia': r'एनीमिया|रक्ताल्पता|anaemi|anemi', 'kwashiorkor': r'क्वाशियोरकर|kwashiorkor', 'marasmus': r'मरास्मस|marasmus', 'osteomalacia': r'ऑस्टियोमलेशिया|osteomalacia'})
item_count('instruments', 'science', {k: v for k, v in {
  'barometer': r'बैरोमीटर|barometer|वायुदाबमापी', 'hygrometer': r'हाइग्रोमीटर|hygrometer|आर्द्रतामापी', 'lactometer': r'लैक्टोमीटर|lactometer|दुग्धमापी',
  'hydrometer': r'हाइड्रोमीटर|hydrometer', 'ammeter': r'अमीटर|अमीटर|ammeter|एमीटर', 'voltmeter': r'वोल्टमीटर|voltmeter', 'galvanometer': r'गैल्वेनोमीटर|galvanometer',
  'seismograph': r'सीस्मोग्राफ|seismograph|भूकंपलेखी', 'anemometer': r'एनीमोमीटर|anemometer|पवनवेगमापी', 'odometer': r'ओडोमीटर|odometer', 'speedometer': r'स्पीडोमीटर|speedometer',
  'thermometer': r'थर्मामीटर|thermometer|तापमापी', 'sphygmomanometer': r'स्फिग्मोमैनोमीटर|sphygmomanometer|रक्तदाबमापी', 'stethoscope': r'स्टेथोस्कोप|stethoscope',
  'pyrometer': r'पायरोमीटर|pyrometer', 'altimeter': r'अल्टीमीटर|altimeter', 'manometer': r'मैनोमीटर|manometer', 'ammeter_hi2': r'एम्मीटर', 'rain_gauge': r'वर्षामापी|rain gauge|udometer|ombrometer',
  'periscope': r'पेरिस्कोप|periscope', 'microscope': r'माइक्रोस्कोप|सूक्ष्मदर्शी|microscope', 'telescope': r'टेलीस्कोप|दूरबीन|दूरदर्शी|telescope', 'audiometer': r'ऑडियोमीटर|audiometer', 'tachometer': r'टैकोमीटर|tachometer'}.items()})
item_count('si_units', 'science', {u: rf'{u}' for u in ['न्यूटन|newton', 'जूल|joule', 'वाट|watt', 'पास्कल|pascal', 'हर्ट्ज|hertz', 'कूलॉम|कूलाम|coulomb', 'वोल्ट|volt\\b', 'ओम|ohm', 'एम्पियर|ampere', 'केल्विन|kelvin', 'कैंडेला|candela', 'मोल\\b|\\bmole?\\b', 'टेस्ला|tesla', 'वेबर|weber', 'फैराड|farad', 'हेनरी|henry', 'डायोप्टर|dioptre|diopter', 'प्रकाश वर्ष|light year', 'डेसिबल|decibel', 'नॉट|knot']})
item_count('blood_group_terms', 'science', {'universal_donor': r'सर्वदाता|universal donor', 'universal_recipient': r'सर्वग्राही|universal recipient', 'landsteiner': r'लैंडस्टीनर|landsteiner', 'rh_factor': r'(?-i:\bRh\b)'})
item_count('body_numbers', 'science', {'bones_206': r'206\s*(हड्डि|अस्थि|bones)|(हड्डि|अस्थि|bones).{0,40}206', 'bones_any': r'हड्डि|अस्थि|bones?\b', 'teeth_32': r'32\s*(दाँत|दांत|teeth)|(दाँत|दांत|teeth).{0,40}32', 'chromosomes': r'गुणसूत्र|chromosom', 'rbc_life': r'120 दिन|120 days', 'body_temp': r'98\.6|(शरीर|body).{0,60}37|37\s?°\s?C', 'heart_chambers': r'(हृदय|heart).{0,60}(कक्ष|chamber)|(कक्ष|chamber).{0,60}(हृदय|heart)', 'largest_gland_liver': r'सबसे बड़ी ग्रंथि|largest gland', 'smallest_bone': r'सबसे छोटी (हड्डी|अस्थि)|smallest bone', 'largest_bone': r'सबसे (बड़ी|लंबी) (हड्डी|अस्थि)|(largest|longest) bone'})
item_count('chem_common_names', 'science', {'baking_soda': r'बेकिंग सोडा|baking soda|खाने का सोडा', 'washing_soda': r'धोने का सोडा|washing soda|धावन सोडा', 'bleaching_powder': r'विरंजक चूर्ण|ब्लीचिंग|bleaching', 'plaster_of_paris': r'प्लास्टर ऑफ पेरिस|प्लास्टर ऑफ़ पेरिस|plaster of paris', 'gypsum': r'जिप्सम|gypsum', 'quick_lime': r'बिना बुझा चूना|quick ?lime|कली चूना', 'slaked_lime': r'बुझा हुआ चूना|बुझा चूना|slaked lime', 'limestone_caco3': r'चूना पत्थर|limestone|CaCO', 'common_salt': r'साधारण नमक|common salt|NaCl', 'laughing_gas': r'हँसाने वाली|हंसाने वाली|laughing gas|N2O|N₂O', 'dry_ice': r'शुष्क बर्फ|सूखी बर्फ|dry ice', 'heavy_water': r'भारी जल|heavy water|D2O', 'caustic_soda': r'कास्टिक सोडा|caustic soda|NaOH', 'blue_vitriol': r'नीला थोथा|blue vitriol|CuSO', 'alum': r'फिटकरी|alum\b', 'marsh_gas_methane': r'मार्श गैस|मीथेन|marsh gas|methane', 'vinegar': r'सिरका|vinegar|एसिटिक|acetic'})
item_count('national_symbols', 'gk', {'animal': r'राष्ट्रीय पशु|national animal', 'bird': r'राष्ट्रीय पक्षी|national bird', 'flower': r'राष्ट्रीय (पुष्प|फूल)|national flower', 'tree': r'राष्ट्रीय वृक्ष|national tree', 'fruit': r'राष्ट्रीय फल|national fruit', 'river': r'राष्ट्रीय नदी|national river', 'aquatic': r'राष्ट्रीय जलीय|national aquatic', 'heritage_animal': r'राष्ट्रीय विरासत पशु|national heritage animal', 'anthem': r'राष्ट्रगान|राष्ट्रीय गान|national anthem|जन गण मन', 'song': r'राष्ट्रगीत|राष्ट्रीय गीत|national song|वन्दे मातरम्|वंदे मातरम', 'flag': r'राष्ट्रीय ध्वज|तिरंगा|national flag', 'emblem': r'राष्ट्रीय (चिह्न|प्रतीक)|national emblem|सत्यमेव जयते|सारनाथ', 'calendar': r'राष्ट्रीय पंचांग|शक संवत|national calendar|saka'})
item_count('bihar_rivers', 'gk', {'ganga': r'गंगा|ganga', 'kosi': r'कोसी|kosi', 'gandak': r'गंडक|gandak', 'son': r'सोन\b|\bson river|\bSone\b', 'ghaghra': r'घाघरा|सरयू|ghaghara|ghaghra', 'bagmati': r'बागमती|bagmati', 'punpun': r'पुनपुन|punpun', 'falgu': r'फल्गु|falgu|phalgu', 'karmanasa': r'कर्मनाशा|karmanasa', 'mahananda': r'महानंदा|mahananda', 'burhi_gandak': r'बूढ़ी गंडक|burhi gandak', 'kamla': r'कमला|kamla', 'kiul': r'किऊल|क्यूल|kiul', 'durgawati': r'दुर्गावती|durgawati'})
item_count('dates_days', 'gk', {k: v for k, v in {'jan12_youth': r'12 जनवरी|12 january|january 12', 'jan26': r'26 जनवरी|26 january', 'mar22_bihar_diwas': r'22 मार्च|22 march|बिहार दिवस', 'mar8_women': r'8 मार्च|8 march', 'apr7_health': r'7 अप्रैल|7 april', 'jun5_env': r'5 जून|5 june', 'jun21_yoga': r'21 जून|21 june', 'aug29_sports': r'29 अगस्त|29 august', 'sep5_teacher': r'5 सितंबर|5 september', 'sep14_hindi': r'14 सितंबर|14 september|हिंदी दिवस|hindi diwas', 'oct2': r'2 अक्टूबर|2 october', 'nov14_children': r'14 नवंबर|14 november', 'nov26_constitution': r'26 नवंबर|26 november', 'dec1_aids': r'1 दिसंबर|1 december', 'feb28_science': r'28 फरवरी|28 february', 'dec10_human_rights': r'10 दिसंबर|10 december', 'nov11_education': r'11 नवंबर|11 november', 'jan25_voters': r'25 जनवरी|25 january', 'apr22_earth': r'22 अप्रैल|22 april', 'oct16_food': r'16 अक्टूबर|16 october', 'may1_labour': r'1 मई|(?-i:\b1(st)? May\b)|(?-i:\bMay 1\b)|मजदूर दिवस|श्रमिक दिवस|labou?r day', 'jul11_population': r'11 जुलाई|11 july', 'oct31_unity': r'31 अक्टूबर|31 october', 'apr14_ambedkar': r'14 अप्रैल|14 april', 'sep8_literacy': r'8 सितंबर|8 september'}.items()})
item_count('computer_terms', 'any', {'cpu': r'\bCPU\b|सीपीयू', 'ram_rom': r'\bRAM\b|\bROM\b', 'byte_bit': r'byte|बाइट|\bbit\b|बिट', 'input_output': r'input|output|इनपुट|आउटपुट', 'shortcut_ctrl': r'ctrl|shortcut|शॉर्टकट', 'os_windows': r'operating system|ऑपरेटिंग|windows', 'internet_www': r'internet|इंटरनेट|www|http|URL|browser|ब्राउज़र', 'virus_malware': r'virus|वायरस|malware|phishing|फ़िशिंग', 'ms_office': r'MS Word|Excel|PowerPoint|spreadsheet|word processor', 'binary': r'binary|बाइनरी|द्विआधारी', 'father_of_computer': r'babbage|बैबेज|father of computer|कंप्यूटर का जनक'})

json.dump(res, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print(json.dumps({k: v for k, v in res.items() if k not in ('method',)}, ensure_ascii=False, indent=0)[:12000])
