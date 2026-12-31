#!/usr/bin/env python3
"""नई परीक्षा का पैक बनाता है: विश्लेषण-पुस्तिकाओं (exam_packs/subject_books), स्टडी नोट्स और मास्टर बैंक से। नया तथ्य या प्रश्न नहीं लिखता।

निदेशक, 26 दिसं 2026: हर दिखने वाली परीक्षा का अपना विश्लेषण, ALFA नोट, वन-लाइनर और MCQ; पहले बिहार की परीक्षाएँ।
टॉपिक = जिनका QA-पास ALFA नोट है। बनता है:
  app/assets/content/<exam>/  manifest, q/, mocks/, ol/ (ख़ाली), blueprint, info, essentials
  content/fixes/study_notes_map.json, content/exam_notes/<exam>.json.gz, content/fill_oneliners/exam_rows.json.gz में उसी परीक्षा का हिस्सा
नोट, वन-लाइनर और कम MCQ वाले टॉपिक की भराई इसके बाद की कड़ी करती है:
  python3 -I tools/content_pack/add_exam.py bssc <मास्टर पैक का full फ़ोल्डर>
  python3 tools/guru/gen_topic_analysis.py bssc && tools/content_pack/run_fixes.sh
एक ही इनपुट पर हर बार वही नतीजा। पहले से छपी परीक्षा पर दोबारा न चलाएँ (छात्र की प्रगति प्रश्न-ID पर टिकी है; ID नहीं बदलतीं, पर प्रश्न घट सकते हैं)।
"""
import collections, csv, fcntl, glob, hashlib, json, math, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from own_codes import own_codes  # noqa: E402
from add_study_notes import write  # noqa: E402
from apply_fixes import PACK, ROOT, read  # noqa: E402
from clean_text import clean  # noqa: E402
from fix_print_marks import fix as clean_marks  # noqa: E402
from fill_mcq import good, key as hkey, plain, words  # noqa: E402

MNT = '/mnt/project-files/exam_packs/'
sys.path.append(MNT + 'exam_analysis/tools')
from forms import form  # noqa: E402

SUBJECTS = [  # पैक का विषय, हिंदी, English, मास्टर बैंक के विषय
    ('history', 'इतिहास', 'History', ['HIS']), ('geography', 'भूगोल', 'Geography', ['GEO']), ('polity', 'भारतीय राजव्यवस्था', 'Indian Polity', ['POL']),
    ('economy', 'अर्थव्यवस्था', 'Economy', ['ECO']), ('bihar_gk', 'बिहार सामान्य ज्ञान', 'Bihar GK', ['BHR']), ('physics', 'भौतिकी', 'Physics', ['PHY']),
    ('chemistry', 'रसायन विज्ञान', 'Chemistry', ['CHE']), ('bio', 'जीव विज्ञान', 'Biology', ['BIO']),
    ('general_science', 'पर्यावरण, कंप्यूटर और विज्ञान-तकनीक', 'Environment, Computer & Sci-Tech', ['ENV', 'STC']),
    ('misc', 'स्थिर सामान्य ज्ञान और कला-संस्कृति', 'Static GK, Art & Culture', ['SGK', 'ART']), ('current_affairs', 'समसामयिकी', 'Current Affairs', ['CA']),
    ('maths', 'गणित', 'Mathematics', ['MAT']), ('reasoning', 'तर्कशक्ति (मानसिक क्षमता)', 'Reasoning (Mental Ability)', ['REA']), ('comprehension', 'गद्यांश और निर्णय', 'Comprehension and Decision Making', ['CMP']), ('hindi', 'हिंदी', 'Hindi', ['HIN']),
    ('english', 'अंग्रेज़ी', 'English', ['ENG'])]
QT = {'नकारात्मक (कौन नहीं)': 'negative', 'कथन वाले': 'statement', 'सुमेलन (जोड़ी)': 'match', 'क्रम / कालक्रम': 'sequence', 'अभिकथन-कारण': 'assertion', 'गणना': 'numeric'}
CHAPTER_EN = {'STC-COM': 'Computer and Information Technology'}
TOPIC_EN = {}
CFG = {
    'bssc': {
        'ab': 'BSC', 'src': ('subject_books/BSC_COMMON/bsc_pyq_questions.json', 'subject_books/BSC_COMMON/bsc_pyq_hin.json'), 'missing': ('missing_topics_25dec/bssc',),
        'recent': 2020, 'updated': '2026-12-26', 'n': 150, 'min': 135, 'mark': 4, 'neg': 1,
        'sections': [(50, ['HIS', 'GEO', 'POL', 'ECO', 'BHR', 'SGK', 'ART', 'CA']), (50, ['PHY', 'CHE', 'BIO', 'ENV', 'STC', 'MAT']), (50, ['REA'])],
        'like': 'inter',  # विषय-अनुपात इंटर स्तर की प्रारंभिक पालियों से
        # 15 में से केवल वे पालियाँ जिनका असली रूप साफ़ है: 16.02.2015 में दो सेट मिले हैं और 24.12.2022 की पाली दर्ज नहीं
        'papers': {
            'BSSC-2020-12-25-S1-HIN': ('BSSC प्रथम इंटर स्तरीय मुख्य परीक्षा: हिंदी, 25.12.2020', 'BSSC 1st Inter Level Mains: Hindi, 25.12.2020', 100, 135),
            'BSSC-2018-12-08-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 08.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 08.12.2018, Shift 1', 150, 135),
            'BSSC-2018-12-08-S2': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 08.12.2018, पाली 2', 'BSSC 1st Inter Level (re-exam) 08.12.2018, Shift 2', 150, 135),
            'BSSC-2018-12-09-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 09.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 09.12.2018, Shift 1', 150, 135),
            'BSSC-2018-12-09-S2': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 09.12.2018, पाली 2', 'BSSC 1st Inter Level (re-exam) 09.12.2018, Shift 2', 150, 135),
            'BSSC-2018-12-10-S1': ('BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा) 10.12.2018, पाली 1', 'BSSC 1st Inter Level (re-exam) 10.12.2018, Shift 1', 150, 135),
            'BSSC-2016-03-27-S1-GS': ('BSSC द्वितीय स्नातक स्तरीय मुख्य परीक्षा: सामान्य ज्ञान, 27.03.2016', 'BSSC 2nd Graduate Level Mains: General Knowledge, 27.03.2016', 150, 135),
            'BSSC-2013-01-27-S1-GS': ('BSSC संयुक्त स्नातक स्तरीय मुख्य परीक्षा: सामान्य ज्ञान, 27.01.2013', 'BSSC Graduate Level Mains: General Knowledge, 27.01.2013', 150, 135)},
        'label': {'2011-12-18': 'BSSC सचिवालय सहायक प्रारंभिक परीक्षा', '2013-01-27': 'BSSC संयुक्त स्नातक स्तरीय मुख्य परीक्षा',
                  **dict.fromkeys(('2015-02-16', '2015-02-23'), 'BSSC द्वितीय स्नातक स्तरीय प्रारंभिक परीक्षा'), '2016-03-27': 'BSSC द्वितीय स्नातक स्तरीय मुख्य परीक्षा',
                  **dict.fromkeys(('2017-01-29', '2017-02-05'), 'BSSC प्रथम इंटर स्तरीय प्रारंभिक परीक्षा'),
                  **dict.fromkeys(('2018-12-08', '2018-12-09', '2018-12-10'), 'BSSC प्रथम इंटर स्तरीय (पुनर्परीक्षा)'),
                  '2020-12-25': 'BSSC प्रथम इंटर स्तरीय मुख्य परीक्षा', '2022-12-24': 'BSSC तृतीय स्नातक स्तरीय प्रारंभिक परीक्षा'},
        # बिना चित्र के हल न होने वाले या मिटे/ग़लत छपे प्रश्न
        'drop': {'MQ-097042', 'MQ-097041', 'MQ-107460', 'MQ-091025'},
        'basis': 'खंड: सामान्य अध्ययन 50, सामान्य विज्ञान और गणित 50, मानसिक क्षमता 50; खंड के भीतर इंटर स्तर की असली प्रारंभिक पालियों (2017–18) का अनुपात',
        'ca': 'agniveer', 'ca_more': ('ntpc', 'mb-ca-bhr-01')},
    'ssc_chsl': {
        # 2024–25 के पूरे पेपर केवल अंग्रेज़ी में मिले, इसलिए पूरा असली पेपर नहीं; असली प्रश्न: मास्टर बैंक (हिंदी वाले) और पुस्तिका के द्विभाषी
        'ab': 'CHL', 'src': (), 'count': 'subject_books/CHL_COMMON/chl_pyq_questions.json', 'oc': 'ssc_chsl', 'name': 'SSC CHSL', 'missing': ('missing_topics_25dec/chsl', 'missing_topics_26dec/chsl'),
        'recent': 2022, 'updated': '2026-12-26', 'n': 100, 'min': 60, 'mark': 2, 'neg': .5,
        'sections': [(25, ['ENG']), (25, ['REA']), (25, ['MAT']), (25, ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'SGK', 'ART', 'CA'])],
        'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'sscgd',
        'basis': 'खंड: अंग्रेज़ी 25, तर्क 25, गणित 25, सामान्य जागरूकता 25; सामान्य जागरूकता के भीतर 2024–25 की असली पालियों का अनुपात'},
    'capf': {
        # पूरे पेपरों का हिंदी पाठ नहीं (2017–24 का केवल अंग्रेज़ी सार), इसलिए पूरा असली पेपर नहीं; असली प्रश्न: मास्टर बैंक के और पुस्तिका के QA-पास
        'ab': 'CAP', 'src': (), 'count': 'subject_books/CAP_COMMON/cap_pyq_questions.json', 'oc': 'capf', 'name': 'UPSC CAPF (AC)', 'missing': ('missing_topics_26dec/capf',),
        'recent': 2022, 'updated': '2026-12-26', 'n': 125, 'min': 120, 'mark': 2, 'neg': 2 / 3,
        'sections': [(125, ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'SGK', 'ART', 'CA', 'MAT', 'REA'])],
        # बिखरा अंग्रेज़ी पाठ, मिटे सूत्र या टूटे अक्षर
        'papers': {}, 'label': {}, 'drop': {'MQ-079007', 'MQ-072065', 'MQ-078022', 'MQ-069182', 'MQ-007620', 'MQ-022704', 'MQ-095347', 'MQ-020597'}, 'ca': 'agniveer', 'kit': 'daroga',
        'basis': 'पेपर-1 के 125 प्रश्न; विषयों का अनुपात 2017–2020 और 2022–2025 के 8 असली पेपरों (1,000 प्रश्न) से'},
}
X5 = 'subject_books/X5_COMMON/'
CFG['ssc_cgl'] = {
    # पूरा असली पेपर नहीं: दोहराव, कटे पाठ और बिना चित्र वाले हटाकर किसी पाली के 59 से ज़्यादा प्रश्न साफ़ नहीं बचते
    # विश्लेषण और विषय-अनुपात: टियर-1 की पूरी पालियाँ (X5_COMMON, वही गिनती जो छात्र-PDF में); नोट: टियर-1 वाले, न हों तो टियर-2 वाले
    # drop: QA दौर 1 में हटाए (दो सही उत्तर, पुराना तथ्य, टूटा विकल्प)
    'ab': 'CG2', 'src': (), 'count': tuple(f'{X5}cgl1_{s}_pyq.json' for s in ('gk', 'mat', 'rea', 'eng')), 'oc': 'ssc_cgl', 'name': 'SSC CGL', 'missing': ('missing_topics_25dec/cgl1', 'missing_topics_26dec/cgl1', 'missing_topics_26dec/cgl_oneliner_नए'), 'newer': True,
    'recent': 2022, 'updated': '2026-12-26', 'n': 100, 'min': 60, 'mark': 2, 'neg': .5,
    'sections': [(25, ['ENG']), (25, ['REA']), (25, ['MAT']), (25, ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'SGK', 'ART', 'CA'])],
    'papers': {}, 'label': {}, 'drop': {'MQ-130446', 'MQ-044408', 'MQ-001553'}, 'ca': 'agniveer', 'kit': 'sscgd',
    'basis': 'खंड: अंग्रेज़ी 25, तर्क 25, गणित 25, सामान्य जागरूकता 25; सामान्य जागरूकता के भीतर 2015–2023 की 75 असली पालियों का अनुपात'}
# रेलवे की दो परीक्षाएँ: असली पेपर अपने ही (रिस्पॉन्स-शीट), मास्टर बैंक में नहीं; हिंदी पाठ पहले पुस्तिका का साफ़ किया हुआ
CFG['rpf'] = {
    'ab': 'RPF', 'src': (), 'own': 'subject_books/RPF_COMMON/rpf_pyq_questions.json', 'count': 'subject_books/RPF_COMMON/rpf_pyq_questions.json', 'name': 'RPF',
    'missing': ('missing_topics_25dec/rpf', 'missing_topics_26dec/rpf'), 'recent': 2024, 'bp_from': 2024, 'updated': '2026-12-26', 'n': 120, 'min': 90, 'mark': 1, 'neg': 1 / 3,
    'sections': [(50, ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'SGK', 'ART', 'CA']), (35, ['MAT']), (35, ['REA'])],
    'post': {'SI': ('RPF सब-इंस्पेक्टर', 'RPF Sub-Inspector'), 'CON': ('RPF सिपाही', 'RPF Constable')},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'sscgd',
    'basis': 'खंड: सामान्य जागरूकता 50, अंकगणित 35, सामान्य बुद्धि और तर्क 35; सामान्य जागरूकता के भीतर 2024–25 की 51 असली पालियों का अनुपात (दोनों पद बराबर)'}
CFG['alp'] = {
    'ab': 'ALP', 'src': (), 'own': 'subject_books/ALP_COMMON/alp_pyq_questions.json', 'count': 'subject_books/ALP_COMMON/alp_pyq_questions.json', 'name': 'RRB ALP CBT-1', 'newer': True,
    'missing': ('missing_topics_25dec/alp', 'missing_topics_26dec/alp'), 'recent': 2025, 'bp_from': 2026, 'updated': '2026-12-26', 'n': 75, 'min': 60, 'mark': 1, 'neg': 1 / 3,
    # RRB केवल कुल 75 बताता है, खंड नहीं; यह बाँट असली पालियों का है
    'sections': [(75, ['MAT', 'REA', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'HIS', 'GEO', 'POL', 'ECO', 'SGK', 'ART', 'CA'])],
    'post': {None: ('RRB ALP CBT-1', 'RRB ALP CBT-1')},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'ntpc',
    'basis': '75 प्रश्न; विषयों का अनुपात नवंबर 2026 की 9 असली पालियों से'}
# Group-D, NTPC CBT-2: असली पालियाँ X5_COMMON की (दोहराव हटे हुए, वही गिनती जो छात्र-PDF में); मास्टर पैक में इनका हिंदी पाठ नहीं
# MTS: असली प्रश्न मास्टर बैंक से (CGL जैसे)। तीनों: नोट, वन-लाइनर missing_topics_25dec; MCQ MCQ_4परीक्षा (ऐप के जाँचे प्रश्न)
GK = ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'SGK', 'ART', 'CA']
CFG['rrb_groupd'] = {
    'ab': 'GRD', 'src': (), 'own': tuple(f'{X5}grd_{s}_pyq.json' for s in ('gk', 'mat', 'rea')), 'count': tuple(f'{X5}grd_{s}_pyq.json' for s in ('gk', 'mat', 'rea')), 'name': 'RRB Group-D', 'share': 'grd',
    'missing': ('missing_topics_25dec/grd',), 'recent': 2022, 'updated': '2026-12-26', 'n': 100, 'min': 90, 'mark': 1, 'neg': 1 / 3,
    'sections': [(25, ['PHY', 'CHE', 'BIO']), (25, ['MAT']), (30, ['REA']), (20, ['HIS', 'GEO', 'POL', 'ECO', 'ENV', 'STC', 'SGK', 'ART', 'CA'])],
    'post': {None: ('RRB Group-D', 'RRB Group-D')},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'ntpc',
    'basis': 'खंड: सामान्य विज्ञान 25, गणित 25, तर्क 30, सामान्य जागरूकता 20; विज्ञान और सामान्य जागरूकता के भीतर 2018 और 2022 की 117 असली पालियों का अनुपात'}
CFG['ntpc_cbt2'] = {
    'ab': 'NT2', 'src': (), 'own': tuple(f'{X5}nt2_{s}_pyq.json' for s in ('gk', 'mat', 'rea')), 'count': tuple(f'{X5}nt2_{s}_pyq.json' for s in ('gk', 'mat', 'rea')), 'name': 'RRB NTPC CBT-2', 'share': 'nt2',
    'missing': ('missing_topics_25dec/nt2',), 'recent': 2025, 'updated': '2026-12-26', 'n': 120, 'min': 90, 'mark': 1, 'neg': 1 / 3,
    'sections': [(50, GK), (35, ['MAT']), (35, ['REA'])],
    'post': {None: ('RRB NTPC CBT-2', 'RRB NTPC CBT-2')},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'ntpc',
    'basis': 'खंड: सामान्य जागरूकता 50, गणित 35, तर्क 35; सामान्य जागरूकता के भीतर 2017, 2022 और 2025–26 की 31 असली पालियों का अनुपात'}
CFG['ssc_mts'] = {
    'ab': 'MTS', 'src': (), 'count': tuple(f'{X5}mts_{s}_pyq.json' for s in ('gk', 'mat', 'rea', 'eng')), 'oc': 'ssc_mts', 'name': 'SSC MTS', 'share': 'mts',
    'missing': ('missing_topics_25dec/mts',), 'recent': 2023, 'updated': '2026-12-26', 'n': 90, 'min': 90, 'mark': 3, 'neg': 1,
    'sections': [(20, ['MAT']), (20, ['REA']), (25, GK), (25, ['ENG'])],
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'sscgd',
    'basis': 'सत्र 1: गणित 20, तर्क 20 (कटौती नहीं); सत्र 2: सामान्य जागरूकता 25, अंग्रेज़ी 25 (ग़लत पर 1 अंक कटे); सामान्य जागरूकता के भीतर 2017–2023 की 32 असली पालियों का अनुपात'}
CFG['ssc_cpo'] = {
    # पेपर-1; 2026 से 100 प्रश्न (पहले 200)। तर्क के असली CPO-पेपर हमारे पास नहीं: वे टॉपिक cpo_reasoning (QA PASS) से
    'ab': 'CPO', 'src': (), 'count': tuple(f'{X5}cpo_{s}_pyq.json' for s in ('gk', 'mat', 'eng')), 'oc': 'ssc_cpo', 'name': 'SSC CPO', 'share': ('MCQ_4परीक्षा/cpo.json', 'cpo_reasoning/mcq.json'),
    'missing': ('missing_topics_25dec/cpo', 'missing_topics_26dec/cpo_reasoning'), 'recent': 2017, 'updated': '2026-12-26', 'n': 100, 'min': 60, 'mark': 1, 'neg': .25,
    'sections': [(25, ['REA']), (25, GK), (25, ['MAT']), (25, ['ENG'])],
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'daroga',
    'basis': 'पेपर-1 के खंड: तर्क 25, सामान्य जागरूकता 25, गणित 25, अंग्रेज़ी 25; सामान्य जागरूकता के भीतर 2003–2017 की 23 असली पालियों का अनुपात'}
B26 = 'missing_topics_26dec/'
CFG['bpsc'] = {
    # 11 असली पेपर (60–62वीं से 71वीं), आयोग की अंतिम कुंजी; पाँचवाँ विकल्प जहाँ छपा था वहीं
    'ab': 'BPS', 'src': (), 'name': 'BPSC', 'missing': tuple(B26 + d for d in ('bpsc', 'bpsc_economy_polity', 'bpsc_geography', 'bpsc_science_ca_maths')), 'plus': B26 + 'bpsc_जोड़', 'ca_keep': True,
    'sets': tuple(B26 + f for f in ('bpsc/mcq.json', 'bpsc_economy_polity/mcq.json', 'bpsc_geography/mcq.json', 'bpsc_science_ca_maths/mcq.json', 'bpsc_जोड़/mcq_जोड़.json')),
    'recent': 2023, 'updated': '2026-12-26', 'n': 150, 'min': 120, 'mark': 1, 'neg': 1 / 3,
    'sections': [(150, [*GK, 'BHR', 'MAT', 'REA'])],
    'dates': {'60': ('2017-02-12', '60–62वीं', '60th–62nd'), '63': ('2018-07-01', '63वीं', '63rd'), '64': ('2018-12-16', '64वीं', '64th'), '65': ('2019-10-15', '65वीं', '65th'), '66': ('2020-12-27', '66वीं', '66th'),
              '67': ('2022-09-30', '67वीं', '67th'), '68': ('2023-02-12', '68वीं', '68th'), '69': ('2023-09-30', '69वीं', '69th'), '70': ('2024-12-13', '70वीं', '70th'), '70r': ('2025-01-04', '70वीं (पुनर्परीक्षा)', '70th (re-exam)'),
              '71': ('2025-09-13', '71वीं', '71st')},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'daroga',
    'basis': 'एक पेपर, 150 प्रश्न; विषयों का अनुपात 68वीं से 71वीं तक के 5 असली पेपरों (2023–2025) से'}
CFG['bpsc_ldc'] = {
    # BPSC की तीन लिपिक/लेखा परीक्षाएँ एक साथ (निदेशक, 26 दिसं): 8 असली पेपर, आयोग की कुंजी। अंक LDC 2025 के छपे पर्चे से (150 प्रश्न, 600 अंक, 2 घंटे 15 मिनट, ग़लत पर 1 अंक);
    # अंकेक्षक के पर्चे पर 150 अंक, 2 घंटे, ग़लत पर 1/3: उन दो पेपरों पर वही
    'ab': 'BPA', 'src': (), 'name': 'BPSC LDC', 'missing': (B26 + 'bpsc_ldc_aso',), 'ol_from': B26 + 'ऐप_के_लिए_27dec/bpsc_ldc', 'ca_keep': True, 'sets': (B26 + 'bpsc_ldc_aso/mcq.json',), 'pre': 'bpa',
    'recent': 2025, 'updated': '2026-12-26', 'n': 150, 'min': 135, 'mark': 4, 'neg': 1,
    'sections': [(150, [*GK, 'BHR', 'MAT', 'REA'])],
    'dates': {'aud21': ('2021-08-29', 'अंकेक्षक प्रारंभिक', 'Auditor Prelims'), 'ldc22': ('2022-02-26', 'LDC प्रारंभिक', 'LDC Prelims'), 'ldc22m': ('2022-11-20', 'LDC मुख्य', 'LDC Mains'),
              'aso23': ('2023-04-28', 'ASO प्रारंभिक', 'ASO Prelims'), 'ldc25': ('2025-09-20', 'LDC', 'LDC'), 'aso25': ('2025-09-10', 'ASO प्रारंभिक', 'ASO Prelims'),
              'aso26m': ('2026-02-27', 'ASO मुख्य', 'ASO Mains'), 'aud26': ('2026-07-05', 'अंकेक्षक प्रारंभिक', 'Auditor Prelims')},
    'own_marks': {'aud21': (1, 1 / 3, 120), 'aud26': (1, 1 / 3, 120)},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'daroga',
    'basis': 'सामान्य ज्ञान का पेपर, 150 प्रश्न; विषयों का अनुपात 2025–26 के 4 असली पेपरों (LDC, ASO, अंकेक्षक) से'}
N27 = B26 + 'ऐप_के_लिए_27dec/'  # merge_pack_27.py से
CFG['bpsc_aedo'] = {
    # सहायक शिक्षा विकास पदाधिकारी, अप्रैल 2026: भाषा (केवल पास होना), सामान्य अध्ययन, मानसिक योग्यता; हर पेपर 100 प्रश्न, 100 अंक, 2 घंटे, ग़लत पर 1/3
    'ab': 'AED', 'src': (), 'name': 'BPSC AEDO', 'missing': (N27 + 'bpsc_aedo',), 'ca_keep': True, 'sets': (N27 + 'bpsc_aedo/mcq.json',), 'pre': 'aedo',
    'recent': 2026, 'updated': '2026-12-27', 'n': 100, 'min': 120, 'mark': 1, 'neg': 1 / 3, 'src_note': 'BPSC का पर्चा; उत्तर ALFA ने हल किए, आयोग की कुंजी सार्वजनिक नहीं मिली',
    'sections': [(100, [*GK, 'BHR'])],
    'dates': {f'{d}{p}': (f'2026-04-{d}', f'AEDO {hi}', f'AEDO {en}') for d, ps in (('14', 'lg'), ('15', 'a'), ('17', 'lg'), ('18', 'a'), ('20', 'lg'))
              for p, hi, en in (('l', 'सामान्य भाषा', 'General Language'), ('g', 'सामान्य अध्ययन', 'General Studies'), ('a', 'सामान्य योग्यता (गणित, तर्क)', 'General Aptitude (Maths, Reasoning)')) if p in ps},
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'daroga',
    'basis': 'सामान्य अध्ययन का पेपर, 100 प्रश्न; विषयों का अनुपात अप्रैल 2026 के 3 असली पेपरों से'}
_CC = {'cc16a': ('2016-07-17', 'लिपिक 2016', 'Clerk 2016', 100), 'cc16b': ('2016-08-21', 'लिपिक 2016', 'Clerk 2016', 100), 'cc24a': ('2024', 'लिपिक प्रारंभिक 2024, पाली 1', 'Clerk Prelims 2024, Shift 1', 90),
       'cc24b': ('2024', 'लिपिक प्रारंभिक 2024, पाली 2', 'Clerk Prelims 2024, Shift 2', 90), 'cc25m': ('2025', 'लिपिक मुख्य 2025', 'Clerk Mains 2025', 0),
       'ccp26a': ('2026', 'परिचारी 2026, पाली 1', 'Peon 2026, Shift 1', 85), 'ccp26b': ('2026', 'परिचारी 2026, पाली 2', 'Peon 2026, Shift 2', 85)}
CFG['bihar_civil_court'] = {
    # लिपिक और परिचारी: 2016 और 2024 के लिपिक पर्चों पर छपा: हर प्रश्न 1 अंक, 2 घंटे, ग़लत पर कोई कटौती नहीं। परिचारी 2026 की प्रति में निर्देश-पन्ना नहीं: वही नियम, यह बात मॉक पर लिखी है।
    # लिपिक मुख्य 2025 में केवल कुछ प्रश्न MCQ थे: उसका मॉक नहीं, प्रश्न टॉपिक में
    'ab': 'BCC', 'src': (), 'name': 'बिहार सिविल कोर्ट', 'org': ('बिहार सिविल कोर्ट', 'Bihar Civil Court'), 'missing': (N27 + 'bihar_civil_court',), 'ca_keep': True, 'sets': (N27 + 'bihar_civil_court/mcq.json',), 'pre': 'bcc',
    'recent': 2024, 'updated': '2026-12-27', 'n': 90, 'min': 120, 'mark': 1, 'neg': 0, 'src_note': 'असली पर्चा; 2024 के उत्तर आधिकारिक कुंजी से, बाकी ALFA ने हल किए',
    'sections': [(20, ['ENG']), (20, ['HIN']), (15, ['STC']), (15, [*(x for x in GK if x != 'STC'), 'BHR']), (10, ['MAT']), (10, ['REA'])],
    'dates': {p: v[:3] for p, v in _CC.items()}, 'own_n': {p: v[3] for p, v in _CC.items()},
    'mark_note': {p: 'हमारी प्रति में इस पर्चे का निर्देश-पन्ना नहीं; समय और अंक लिपिक वाले पर्चे के नियम से, ग़लत उत्तर पर कोई कटौती नहीं' for p in ('ccp26a', 'ccp26b')},
    'mark_note_en': 'Our copy of this paper has no instruction page; time and marks follow the Clerk paper, no marks are cut for a wrong answer',
    'papers': {}, 'label': {}, 'drop': set(), 'ca': 'agniveer', 'kit': 'daroga',
    'basis': 'लिपिक प्रारंभिक परीक्षा, 90 प्रश्न; विषयों का अनुपात 2024 की 2 असली पालियों से'}
TOP = 40  # हर टॉपिक में कम से कम इतने प्रश्न, जहाँ तक बैंक में हिंदी + English + व्याख्या वाले हों
DEV = re.compile('[ऀ-ॿ]')
JUNK = re.compile(r'\d{1,3}\s*\.\s*(?=\S.*(?:\(\s*1\s*\)|\?))')  # विकल्प में घुसा अगला प्रश्न: "स्वामी अग्निवेश134.1860 में…(1)…"
OLD = [('पेफ', 'फे'), ('पुफ', 'फु'), ('पैफ', 'फै'), ('पफ', 'फ'), ('वुफ', 'कु'), ('आॅ', 'ऑ'), ('अॅ', 'ऑ'), ('अॉ', 'ऑ')]  # पुराने फ़ॉन्ट के टूटे अक्षर

LIST = re.compile(r'(?<=[ऀ-ॿ:])([1-9])\.(?=[ऀ-ॿA-Z])')  # "करें:1.गरीबी2.जनसंख्या" की पंक्तियाँ अलग
GLUE = re.compile(r'(?<=\d)(?=[अ-ह])(?!(?:वें|वीं|वाँ|वां|वी|वा|रा|री|ला|ली|था|थी|ठा|ठी)(?![ऀ-ॿ]))|(?<![A-Za-z])(?<=[A-Z])(?=[क-ह])')  # "50रुपए", "Bखोल"


def key(q):
    return hkey(q) if q.get('o') else re.sub(r'\W+', '', q['qe'] + '|'.join(q['oe']))  # "Choose the correct spelling" वाले कई प्रश्न


def tidy(s):
    s = re.sub(' *[\ue000-\uf8ff]+ *', ' □ ', clean(str(s)))  # किताब के फ़ॉन्ट का ख़ाली डिब्बा
    for a, b in OLD:
        s = s.replace(a, b)
    s = LIST.sub(lambda m: f'\n{m[1]}. ', s) if len(LIST.findall(s)) > 2 else s
    return GLUE.sub(' ', s).strip()


def option(s):
    return tidy(JUNK.split(str(s), maxsplit=1)[0]) or tidy(s)


def word_row(it):
    """हिंदी की शब्द-सूची की पंक्ति: "अंत का विलोम: आदि", "सप्ताह → साप्ताहिक (विशेषण)" """
    w, a, h = it['word'], it['answer'], it['head'][1]
    if h in ('पर्याय', 'विलोम', 'एक अर्थ'):
        return f'{w} का {h}: {a}'
    if h in ('विशेषण', 'स्त्रीलिंग'):
        return f'{w} → {a} ({h})'
    return f'शुद्ध रूप: {w} (अशुद्ध: {a})' if it['head'][0] == 'शुद्ध' else f'{w}: {a}'


def ol_row(it):
    lay = int(it.get('layer') or 2)
    if not it.get('hi') and it.get('title') and it.get('en'):  # अंग्रेज़ी विषय: नियम अंग्रेज़ी में ही
        t = f"{it['title']}: {it['en']}"
        return [t, t, lay]
    if it.get('type') == 'word' and not DEV.search(' '.join(it['head'])):
        t = f"{it['word']}: {it['answer']} ({it['head'][1].replace(' (key)', '')})"
        return [t, t, lay]
    return [tidy(it.get('hi') or word_row(it)), it.get('en') or '', lay]


def texts(x):
    return [o['text'] if isinstance(o, dict) else str(o) for o in x.get('options') or []]


def broken(q):
    t = q['q'] + ' '.join(q['o'])
    return len({re.sub(r'\s', '', x) for x in q['o']}) < 4 or any(not x for x in q['o']) or any(len(x) > 160 for x in q['o']) or '�' in t or re.search('[ा-ौ][ा-ौ]|(?<![ऀ-ॿ])[ा-ौ]', t)


ASKS, NOT = re.compile('कौन|किस|किन|क्या|पहचान|चुन|ज्ञात|पता|बता'), re.compile('नहीं|असंगत|ग़लत|गलत|भिन्न|असत्य|विषम')


def fields(hq, ho, a, en, x, xe, s, d):
    q = {'q': tidy(hq), 'o': [option(o) for o in ho], 'a': a}
    if en and en[0] and len(en[1]) == len(ho) and not DEV.search(en[0] + ' '.join(en[1])):
        q['qe'] = clean(en[0]).strip()
        if [clean(o).strip() for o in en[1]] != q['o']:
            q['oe'] = [clean(o).strip() for o in en[1]]
    q['df'] = d
    f = QT.get(form({'T': q['q'], 'O': q['o'], 's': s}))
    if s == 'REA' and f == 'negative' and not any(ASKS.search(x) and NOT.search(x) for x in re.split(r'[।\n]|(?<=\?)', re.sub(r'\([^)]*\)', '', q['q']))):
        f = None  # पहेली की शर्त में "नहीं" है, पूछा सीधा है
    if s == 'MAT':
        f = f or 'numeric'
    if f:
        q['qt'] = f
    if x:
        q['x'] = tidy(x)
        if xe and not DEV.search(xe):
            q['xe'] = xe
    return q


FLAT = re.compile(r'(?<![\d.,/:])\d{1,3} \d{1,3}(?![\d,.:])|(?<![\d,])\d{8,}|√ ?(?:$|[^\d(a-zA-Z{])|\bcm ?[23]\b|[a-z]\d(?!\d)')  # मिटी भिन्न, घात या मूल
FIG = re.compile(r'चित्र|आकृति|आरेख|ग्राफ|तालिका|सारणी|\b(figure|diagram|graph|table|pie chart|histogram)s?\b', re.I)


CAPS = re.compile(r'(?:(?<![\w])[A-Z] ){2,}[A-Z]\b')  # चित्र के बिखरे अक्षर
UNDER, MARKED = re.compile(r'underlin|\bbold\b|bracketed|रेखांकित|मोटे अक्षर', re.I), re.compile(r'[‘\'“"(\[]')
SKILL, SKEEP = 60, ('q', 'o', 'a', 'df', 'x', 'qe', 'oe', 'xe', 'qt')
CLOZE = re.compile(r'blank (?:no\.?|number)|passage|गद्यांश', re.I)
ENG_ASK = re.compile(r'\b(select|choose|identify|rearrange|spelt|spelling|synonym|antonym|opposite)\b|^(find|pick|which|the following|given|out of|read)\b', re.I)


TAIL = re.compile(r'((?:किन्तु|किंतु|परन्तु) कथन II,? (?:सत्य|सही) है).+', re.S)


SPELL = {'कवेल': 'केवल', 'बेहतर शतें': 'बेहतर शर्तें', 'प्राचीन धमों': 'प्राचीन धर्मों', 'आयों ने': 'आर्यों ने', 'पदाथों': 'पदार्थों', 'बर्प': 'बर्फ', 'बादृा': 'बाह्य', 'मंे': 'में', 'डंे': 'डें', 'प्लेमिंग': 'फ्लेमिंग',
         'कर्नार्टक': 'कर्नाटक', 'प्लुओराइट': 'फ्लुओराइट', 'प्लोराइड': 'फ्लोराइड', 'प्लक्स': 'फ्लक्स', 'शातकणीं': 'शातकर्णी', 'अंगेजों': 'अंग्रेजों', 'जमीनदारों': 'जमींदारों', 'सम्राज्य': 'साम्राज्य', 'पद्यराग': 'पद्मराग',
         'विश्वाविद्यालय': 'विश्वविद्यालय', 'सृदृढ़': 'सुदृढ़', 'पैंपफलेट्स': 'पैम्फलेट्स', 'पैंफलेट्स': 'पैम्फलेट्स', 'विचाराधारा': 'विचारधारा', 'उपजवाली': 'उपज वाली', 'इंजीनीयरिंग': 'इंजीनियरिंग', 'रचनाओें': 'रचनाओं', 'थियोसोफिल': 'थियोसोफिकल',
         'स्थपत्यकला': 'स्थापत्यकला', 'पुनरूत्थान': 'पुनरुत्थान', 'एडमिनिस्ट्र्रेशन': 'एडमिनिस्ट्रेशन', 'धर्मशास्रों': 'धर्मशास्त्रों', 'कोशिकओं': 'कोशिकाओं', 'प्रवणत्ता': 'प्रवणता', 'तादात्य': 'तादात्म्य', 'जिजया': 'जजिया',
         'पृथ्वी के कोड़': 'पृथ्वी के क्रोड़', 'में में': 'में', 'सहस्रम': 'सहसराम', 'वृतिकाएँ': 'वृत्तिकाएँ', 'डेविट ': 'डेविड ',
         'न्यूक्लिोइड': 'न्यूक्लिओइड', 'प्रचािfलत': 'प्रचालित', 'आंरभ': 'आरंभ', 'प्रांरभ': 'प्रारंभ'}


def fixed(s):  # CAPF के स्कैन की पक्की छपाई-भूलें
    for a, b in SPELL.items():
        s = s.replace(a, b)
    s = re.sub(r'^/(?=[ऀ-ॿ])', '', s)
    return s


STALE = re.compile(r'हाल ही|नवीनतम (?:पुस्तक|ऑपरेटिंग)|वर्तमान सरकार|इस समय भारत')  # पुराने पेपर की "ताज़ा" बात अब ग़लत हो सकती है
DEGREE = re.compile(r'(?:कोण|∠ ?[A-Z]{1,3} ?=|\b(?:sin|cos|tan|cot|sec|cosec) ?)[^।?\d]{0,25}(?:[2-9]\d|1[2358]|18)0(?![\d.,°º])(?! ?(?:मी|सेमी|km|cm|m\b))|\)[23](?![\d.])')  # मिटा अंश-चिह्न (60° → 600) या घात


def halves(x):
    """UPSC के द्विभाषी विकल्प "Rubber / रबर" या "Rubber रबर" → (हिंदी, English); साफ़ न बँटे तो None"""
    x = re.sub(r'\s+', ' ', x).strip(' /')
    if not DEV.search(x) or not re.search('[A-Za-z]', x):
        return x, None
    ok = [(x[i + 1:].strip(), x[:i].strip()) for i, ch in enumerate(x) if ch == '/' and DEV.search(x[i + 1:]) and not DEV.search(x[:i]) and re.search('[A-Za-z0-9]', x[:i])]
    ok = [p for p in ok if not re.match('[a-z]{3}', p[0])]
    if ok:
        hi, en = ok[-1]
    else:
        i = DEV.search(x).start()
        en, hi = x[:i].rstrip(), x[i:]
        if en and (en[-1] in '‘“(' or en[-1] in '\'"' and en.count(en[-1]) % 2):
            en, hi = en[:-1].rstrip(), en[-1] + hi
        m = re.search(r'(?:^|\s)(\d+)$', en)
        if m and not re.search(rf'(?<!\d){m[1]}(?!\d)', hi):  # "…Rs. 50 Lakhs 50 लाख"
            en, hi = en[:m.start()].rstrip(), m[1] + ' ' + hi
        if not re.search('[A-Za-z]{2}', en):
            return None
    return TAIL.sub(r'\1', hi), en


def lost_parts(q):
    """जिस प्रश्न के कथन, सूची या क्रमांक पाठ में बचे ही न हों वह हल नहीं हो सकता।"""
    t, o = q['q'], q['o']
    if any('कथन' in x and 'II' in x for x in o) and not re.search(r'कथन[- –]*(?:II|2)\s*[:：]', t):
        return True
    refs = sum(bool(re.search(r'(?<![\d.,])[1-5](?![\d.,]*\d)', x)) for x in o) >= 3 and all(len(re.sub(r'केवल|कवेल|दोनों|तथा|और|एवं|न तो|न ही|सभी|उपर्युक्त|में से|कोई|नहीं|[\s\d,–().-]', '', x)) < 3 for x in o)
    many = refs and (any(re.search(r'केवल|कवेल|और|तथा|एवं|न तो', x) for x in o) or all(len(re.findall(r'\d', x)) >= 3 and re.fullmatch(r'[1-6 ,–-]+', x) for x in o))
    if many and not re.search(r'(?<!\d)2\s*[.):]', t):
        return True
    return 'सूची' in t and all(re.fullmatch(r'[1-5](?:[ ,–-]+[1-5]){3}', x.strip()) for x in o) and not re.search(r'B\s*[.):]', t)


def real_more(k, exam, M, book, sub_of, codes, stat):
    """असली प्रश्न जो पूरे पेपर के रूप में नहीं: मास्टर बैंक में इस परीक्षा के नाम वाले, और पुस्तिका के द्विभाषी (हिंदी अनुवाद वाले)।"""
    def flat(q, s):
        t = ' | '.join([q.get('q') or q['qe'], *(q.get('o') or q['oe'])])
        return s in ('MAT', 'REA', 'PHY', 'CHE') and FLAT.search(t) or s == 'MAT' and DEGREE.search(t) or s not in ('MAT', 'REA', 'ENG') and STALE.search(t) or s == 'MAT' and CAPS.search(t) or FIG.search(t)

    def english(qe, oe, a, xe, d):
        return {'qe': re.sub(r' +([.,?])(?= |$)', r'\1', clean(qe)).strip(), 'oe': [clean(x).strip() for x in oe], 'a': a, 'df': d, **({'xe': xe} if xe and not DEV.search(xe) else {})}

    def ask(m):
        """पेपर में निर्देश ऊपर अलग से छपा था, बैंक में केवल शब्द/वाक्य है: निर्देश उप-टॉपिक से (हर प्रश्न के तथ्य से मिलाया हुआ)।"""
        q, u, o = m['qe'].strip(), m['u'][4:], [x.strip() for x in m['oe']]
        if ENG_ASK.search(q) and (u != 'VOC-02-01' or re.search('one[- ]word|substitut|select|choose|identify|express', q, re.I)):
            return q
        blank, last = '__' in q or '…' in q, o[-1].lower().rstrip('.')
        if any(x.lower().startswith('no error') for x in o):
            t = 'Find the part that has an error. If there is none, choose “No error”.'
        elif last.startswith('no improvement'):
            t = 'Choose the best improvement for the sentence. If none is needed, choose “No improvement”.'
        elif blank:
            t = 'Fill in the blank.'
        elif all(re.fullmatch('[A-S]{3,6}', x) for x in o):
            t = 'Arrange the parts in the right order.'
        elif u == 'VOC-01-01' or u == 'VOC-01-02':
            t = 'Select the ' + ('synonym' if u[-1] == '1' else 'antonym') + (' of the given word.' if len(q.split()) < 4 else ' of the highlighted word.')
            if len(q.split()) >= 4 and '(' not in q and '‘' not in q and '"' not in q and '“' not in q:
                return None  # कौन-सा शब्द रेखांकित था, पता नहीं
        else:
            t = {'VOC-02-01': 'Select the one word for the given meaning.', 'VOC-03-01': 'Choose the meaning of the idiom' + (' used in the sentence.' if len(q.split()) > 6 else '.'),
                 'GRM-02-02': 'Change the voice (active/passive).', 'GRM-02-03': 'Change the narration (direct/indirect speech).'}.get(u)
        return t and t + '\n' + q

    text = json.load(open(f'{ROOT}/content/capf/question_text.json', encoding='utf-8')) if k['ab'] == 'CAP' else {}  # क्रमांक और सूचियाँ वापस (अंग्रेज़ी पाठ से मिलाकर)
    two = {}  # प्रश्न-बैंक ID → पुस्तिका का साफ़ किया हिंदी पाठ (वही प्रश्न)
    if k['ab'] == 'CAP':
        ref = json.load(open(MNT + k['count'], encoding='utf-8'))
        ref = {r['id']: r for r in (ref if isinstance(ref, list) else ref['questions'])}
        book = {i: m for i, m in book.items() if not (ref.get(m['mq'][3:]) or {}).get('uncertain')}
        for i, m in book.items():
            j = (ref.get(m['mq'][3:]) or {}).get('qbank_id')
            if j and len(texts(m.get('hi') or {})) == 4:
                two[j] = m
        book = {i: m for i, m in book.items() if not (ref.get(m['mq'][3:]) or {}).get('qbank_id')}

    for i, m in sorted(M.items()):
        o = max((x for x in m.get('oc') or [] if x and x[0] == k['oc'] and x[2]), key=lambda x: x[2], default=None)
        code = m['t']
        if m['or'] != 'pyq' or not o or code not in codes or code.startswith('CA-') or i in k['drop']:
            continue
        s = code[:3]
        if s == 'ENG':
            if not m.get('qe') or len(m.get('oe') or []) != 4 or DEV.search(m['qe'] + ' '.join(m['oe'])):
                continue
            text = ask(m)
            if not text:
                stat['निर्देश नहीं मिला'] += 1
                continue
            q = english(text, m['oe'], m['a'], m.get('xe'), m.get('df') or 2)
            x = tidy(' '.join(m.get('f') or []))
            if len(x) > 8:
                q['x'] = x
        elif m.get('q') and len(m.get('o') or []) == 4:
            x = m.get('x') or (m.get('f') or [None])[0]
            if k['ab'] == 'CAP':
                h, qe = [halves(fixed(v)) for v in m['o']], re.sub(r'^\d+[.)] (?!.*\b2[.)])', '', (m.get('qe') or '').strip(' /'), flags=re.S)
                qe = re.sub(r'(?:[\s/]*(?:A\.? B\.? C\.? D\.?|Code\s*:?))+\s*$', '', re.sub(r'\bHIV(?= (?:Select|4\.)|$)|\bINC(?= (?:2\.|Select)|$)', '', qe)).strip(' /')
                qe = re.sub(r'[ /]+(?=[1-6]\. ?[A-Z])', '\n', qe) if re.search(r'\b2\. ?[A-Z]', qe) else qe
                if None in h:
                    stat['विकल्प नहीं बँटे'] += 1
                    continue
                b = (two.get(i) or {}).get('hi') or {}
                same = b and 'abcd'.index(b['answer']) == m['a']
                m = {**m, 'q': fixed(text[i]) if i in text else fixed('\n'.join(filter(None, [b.get('passage'), b['q']])) if same else m['q']), 'o': [TAIL.sub(r'\1', fixed(v)) for v in texts(b)] if same else [v[0] for v in h],
                     'qe': qe if len(re.findall('[A-Za-z]{3,}', qe)) > 2 and not re.search(r'\(A\) \(B\) \(', qe) else None, 'oe': [v[1] or v[0] for v in h]}
                x = same and (b.get('solution') or b.get('fact')) or x
            q = fields(m['q'], m['o'], m['a'], (m.get('qe'), m.get('oe') or m['o']), x if x and len(x) > 8 else None, m.get('xe'), s, m.get('df') or 2)
        else:
            continue
        if k['ab'] == 'CAP' and lost_parts(q):
            stat['कथन या सूची छूटी'] += 1
            os.environ.get('LOST') and print('LOST', i, '|', q['q'], '|', (m.get('qe') or '-')[:700], '|', q['o'], q['a'])
            continue
        if flat(q, s) or s != 'ENG' and broken(q) or s == 'ENG' and len(set(q['oe'])) < 4:
            stat['टूटा पाठ या बिना चित्र'] += 1
            continue
        when = '-'.join(reversed(o[3].split('.'))) if o[3] and re.fullmatch(r'\d\d\.\d\d\.\d{4}', o[3]) else str(o[2])
        stat['असली (बैंक)'] += 1
        tier = '' if k['ab'] != 'CG2' else ' Tier-2' if re.search(r'Tier-II|मुख्य', o[1]) else ' Tier-1' if re.search(r'Tier-I|प्रारंभिक', o[1]) else ''
        yield f'{exam}-q-{i[3:]}', {'id': f'{exam}-q-{i[3:]}', 's': sub_of[s.split('-')[0]], **q, 'or': 'pyq', 'y': o[2], 'pl': f"{k['name']}{tier} {when}" + (f', पाली {o[4]}' if o[4] else ''), 'c': 'mb-' + code[:7].lower(), 't': 'mb-' + code.lower()}
    for i, m in sorted(book.items()):
        code, h, e = m['sid'][:10], m.get('hi') or {}, m.get('en') or {}
        w = re.match(r'[A-Z]+-(\d{4}-\d\d-\d\d)-S(\d)-(\d+)$', m['mq'].split(':')[-1]) or re.match(r'CAP-(\d{4})()-\d+$', m['mq'].split(':')[-1])
        if not w or m.get('exam') != k['ab'] or 'असली' not in m['kind'] or code not in codes or code.startswith('CA-') or 'संदिग्ध' in str(m.get('verified')):
            continue
        s = code[:3]
        if s == 'ENG' and len(texts(e)) == 4 and e.get('answer'):
            q = english('\n'.join(filter(None, [e.get('passage'), e['q']])), texts(e), 'abcd'.index(e['answer']), e.get('explanation') or e.get('solution'), 2)
        elif len(texts(h)) == 4:
            q = fields('\n'.join(filter(None, [h.get('passage'), h['q']])), texts(h), 'abcd'.index(h['answer']), ('\n'.join(filter(None, [e.get('passage'), e.get('q')])), texts(e)) if e else None,
                       h.get('solution') or h.get('fact'), e.get('solution') or e.get('fact'), s, 2)
        else:
            continue
        if FIG.search(q.get('qe') or q['q']) or k['ab'] == 'CAP' and lost_parts(q) or s != 'ENG' and broken(q) or s == 'ENG' and len(set(q['oe'])) < 4:
            stat['टूटा पाठ या बिना चित्र'] += 1
            continue
        stat['असली (पुस्तिका)'] += 1
        j = f"{exam}-q-{m['mq'].split(':')[-1].lower()}"
        yield j, {'id': j, 's': sub_of[s], **q, 'or': 'pyq', 'y': int(w[1][:4]), 'pl': f"{k['name']}{' Tier-2' if k['ab'] == 'CG2' else ''} {w[1]}" + (f', पाली {w[2]}' if w[2] else ''), 'c': 'mb-' + code[:7].lower(), 't': 'mb-' + code.lower()}


SLASH = re.compile(r'(?<=[ऀ-ॿ)])\s?/(?=\s|$|(?:आपको|निम्न|इनमें|कथन|निष्कर्ष|गद्यांश|दिए|यदि|आज|अपने)\b)')  # 2018–19 के पाठ में पूर्णविराम की जगह


SPLIT = {a: a.replace(' ', '') for a in ('कें द्र', 'नि म्न', 'स्लि प', 'बिस्कि ट', 'क्रिके टर', 'प्रा प्त', 'श ब्द', 'प्र त्येक', 'फ्रैं कलिन', 'प ढ़िए', 'प ढ़ि ए', 'ध्यान पूर्वक', 'वासु देव')} | {'प्रत्येक ठीक पहले': 'प्रत्येक के ठीक पहले', 'प्राकृतिक श्रोतों': 'प्राकृतिक स्रोतों'}  # छपाई में बीच से टूटे शब्द
LOST_NUM = re.compile(r'^\s*(?:का|के|की|को|से|में|है|पर)\s|प्रति [^स\s]|अनुपात में से|और का अनुपात|यदि बहुलक से|\(\s*(?:का|के|को|=)\s')  # बीच का मान/सूत्र छूटा


def own_text(s):
    s = re.sub(r'([ा-्ँंः])\1+', r'\1', re.sub('ोंों', 'ों', (s or '').replace('\u200d ', '')))
    for a, b in SPLIT.items():
        s = s.replace(a, b)
    # नवंबर 2026 की फ़ाइलों में "व्यक्तियों" दो पंक्तियों में टूटा और "यक्तियों" कहीं और चला गया
    s = re.sub(r'व्(की|का|के)(?= )', r'व् \1', s)
    if n := len(re.findall(r'(?<!\S)व्(?!\S)', s)):
        if n == len(re.findall(r'(?<!\S)यक्तियों(?!\S)', s)):
            s = re.sub(r'(?<!\S)व्(?!\S)', 'व्यक्तियों', re.sub(r'(?<!\S)यक्तियों\s*', '', s))
    s = re.sub(r'प्रश्न ?- ?चिह्न (?:[^?\n]*‘\?’[^?\n]*)(?:=\s*)?\?\?(?:\s*आएगा)?', 'प्रश्न-चिह्न ‘?’ के स्थान पर क्या आएगा?\n', s)
    s = re.sub(r'(है|हैं|था|थे|करें|बताएं|कीजिए)\s?/(?=["”]|\s|$|(?!हैं?\b|करत|था|थे|सकत|गए|गई)[ऀ-ॿ(])', r'\1। ', s)
    s = re.sub(r'(\S)\s?\?\?(?=\s*$)', r'\1 ?', SLASH.sub('।', s.replace('प्रश्न - चिह्न', 'प्रश्न-चिह्न')))
    return re.sub(r'(?<=\S)\s*["”]\s*$', '', s) if s.count('"') + s.count('”') == 1 and '“' not in s else re.sub('। +(["”])', r'।\1', s.replace('।।', '।').strip())


def lost_own(q, s):
    t = q['q']
    return LOST_NUM.search(t) or re.search(r'(?<!\S)(?:व्|यक्तियों)(?!\S)', t) or s == 'MAT' and len(t.split()) <= 8 and not re.search(r'\d', t) and re.match(r'\s*(?:हल|सरल|मान|गणना|निम्न|[a-zA-Z] का मान|का|दिए गए)', t)


def own_papers(k, exam, book, sub_of, codes, stat, real, papers):
    """अपने असली पेपर (RPF, ALP): real और papers भरता है; पूरा पेपर वही जिसका कम से कम 75% हिंदी में साफ़ हो।"""
    x5 = isinstance(k['own'], tuple)
    code_fix = {} if x5 else own_codes(k['ab'])  # X5_COMMON में पुस्तिका वाले कोड पहले से
    hand = {m['mq'][3:]: m for m in book.values() if m['mq'].startswith('MQ:')}
    rows = [r for p in (k['own'] if x5 else (k['own'],)) for d in [json.load(open(MNT + p, encoding='utf-8'))] for r in (d if isinstance(d, list) else d['questions'])]
    if x5:  # प्रश्न-बैंक का ही ID, ताकि छिपाने और सुधारने की सूचियाँ लगें; पेपर में असली क्रम
        rows = [{**r, 'id': r['qbank_id'], 'no': int(r['no']), 'hi_bad': not r['has_hi'] or r['qbank_id'] in k['drop']} for r in rows]
    for r in rows:
        b = hand.get(r['id']) or {}
        h, e = b.get('hi') or {}, b.get('en') or {}
        hq, ho, a = '\n'.join(filter(None, [h.get('passage'), h.get('q')])), texts(h) if h else [], h.get('answer') and 'abcd'.index(h['answer'])
        if len(ho) != 4 or not DEV.search(hq) or re.match(r'\[(?:EN|टूट)', h['q']) or b.get('hi_pending'):
            hq, ho, a, h = r['hq'], r['ho'], r['a'] - 1, {}
            if r['ast'] != 'ok' or r.get('hi_bad'):
                hq = ''
        if not DEV.search(hq or '') or len(ho) != 4 or a is None or a < 0:
            stat['हिंदी पाठ नहीं'] += 1
            continue
        if a != r['a'] - 1 or 'संदिग्ध' in str(b.get('verified')) or r['id'] in k['drop']:
            stat['कुंजी पर संदेह'] += 1
            continue
        code = code_fix.get(r['id'], r['code'])[:10]
        s = code[:3] if code[:3] in sub_of else 'SGK'
        en = ('\n'.join(filter(None, [e.get('passage'), e.get('q')])), texts(e)) if e and len(texts(e)) == 4 else (r['eq'], r['eo'])
        q = fields(own_text(hq), [own_text(o) for o in ho], a, en, own_text(h.get('solution') or h.get('fact') or (r.get('fact') if x5 and len(r.get('fact') or '') > 8 else None)) or None, e.get('solution') or e.get('fact'), s, {'E': 1, 'M': 2, 'H': 3}.get(r.get('d'), 2))
        t = ' | '.join([q['q'], *q['o']])
        if broken(q) or lost_parts(q) or lost_own(q, s) or FIG.search(q['q']) or re.search('[A-Za-z]{3,}', re.sub(r'\([^)]*\)', '', q['q'])) and not DEV.search(q['q']) or s in ('MAT', 'REA', 'PHY', 'CHE') and FLAT.search(t) or s == 'MAT' and (DEGREE.search(t) or CAPS.search(t)) or r.get('fig'):
            stat['टूटा पाठ या बिना चित्र'] += 1
            continue
        hi, _ = k['post'][r.get('post')]
        q = {'id': f"{exam}-q-{r['id'][3:] if x5 else r['id'].lower()}", 's': sub_of[s], **q, 'or': 'pyq', 'y': int(r['date'][:4]), 'pl': f"{hi} {r['date']}, पाली {r['shift'][1:]}"}
        if code in codes:
            q.update(c='mb-' + code[:7].lower(), t='mb-' + code.lower())
        real[q['id']] = clean_marks(q)
        stat['असली'] += 1
        papers[r['paper']].append((r['no'], real[q['id']]))
    for p in list(papers):
        papers[p] = [q for _, q in sorted(papers[p], key=lambda x: x[0])]
        m = re.search(r'(SI|CON)?-?(\d{4})-(\d\d)-(\d\d)-S(\d)(?:-[A-Z0-9]+)?$', p)
        if len(papers[p]) >= .75 * k['n']:
            hi, en = k['post'][m[1]]
            k['papers'][p] = (f'{hi}: {m[4]}.{m[3]}.{m[2]}, पाली {m[5]}', f'{en}: {m[4]}.{m[3]}.{m[2]}, Shift {m[5]}', k['n'], k['min'])


def given(k, exam, sub_of, codes, stat, real, papers, fresh):
    """QA PASS टॉपिक-वार सेट (BPSC): असली प्रश्न real और papers में; बाकी (बैंक वाले) लौटाता है"""
    bank = []
    for p, r in ((p, r) for p in k['sets'] for r in json.load(open(MNT + p, encoding='utf-8'))):
        d, code = os.path.dirname(p), r['t'][3:].upper()
        r = {**r, **{f: fresh(d, 'mcq.json', r['id'], f, r[f]) for f in ('q', 'qe', 'x', 'xe') if r.get(f)}, 'o': [fresh(d, 'mcq.json', r['id'], f'o{n}', o) for n, o in enumerate(r['o'])]}
        s = code.split('-')[0]
        q = clean_marks(fields(r['q'], r['o'], r['a'], (r.get('qe'), r.get('oe') or r['o']), r.get('x'), r.get('xe'), s, 2))
        if not r['pyq']:
            bank.append((code, 'sh-' + r['id'][len(k.get('pre', exam)) + 1:], q))
            continue
        _, _, p, no = r['id'].split('-')
        day, hi, en = k['dates'][p]
        i = f"{exam}-{r['id'].split('-', 1)[1]}"
        org, org_en = k.get('org', ('BPSC', 'BPSC'))
        q = {'id': i, 's': sub_of[s], **q, 'or': 'pyq', 'y': int(day[:4]), 'pl': f'{org} {hi}' + ('' if day[:4] in hi else f', {day[:4]}') if k.get('pre') else f'BPSC {hi} प्रारंभिक, {day[:4]}'}
        if code in codes:  # 63-90 का टॉपिक (एक ही प्रश्न) सूची में नहीं: वह केवल असली पेपर में
            q.update(c=r['t'][:-3], t=r['t'])
        assert i not in real, i
        real[i] = q
        stat['असली'] += 1
        if not k.get('own_n', {}).get(p, 1):
            continue
        papers[f'BPSC-{day}-{p}'].append((int(no), q))
        if k.get('pre'):
            d1 = f', {day[8:]}.{day[5:7]}.{day[:4]}' if len(day) > 4 else ''  # तारीख़ पर्चे पर हो तभी
            k['papers'][f'BPSC-{day}-{p}'] = (f'{org} {hi}{d1}', f'{org_en} {en}{d1}', k.get('own_n', {}).get(p, k['n']), k.get('own_marks', {}).get(p, (0, 0, k['min']))[2])
            continue
        k['papers'][f'BPSC-{day}-{p}'] = (f'BPSC {hi} प्रारंभिक परीक्षा, {day[8:]}.{day[5:7]}.{day[:4]}', f'BPSC {en} Prelims, {day[8:]}.{day[5:7]}.{day[:4]}', k['n'], k['min'])
    for p in papers:
        papers[p] = [q for _, q in sorted(papers[p], key=lambda x: x[0])]
    return bank


def shared(M, marks, k):
    """छोड़ने वाले प्रश्न। प्रति छूटे तो उसका परीक्षा-टैग मुख्य को; मुख्य का पाठ कटा हो और प्रति साफ़, तो प्रति ही रहती है।"""
    cut, drop = set(marks['cut']), set()
    if not k.get('oc'):  # पुस्तिका वाले पेपर (BSSC, RPF): प्रति तभी छूटे जब मुख्य उसी पेपर में हो
        ids = collections.defaultdict(set)
        for src in k['src']:
            d = json.load(open(MNT + src, encoding='utf-8'))
            for r in d if isinstance(d, list) else d['questions']:
                ids[r['paper']].add(r.get('qbank_id'))
        # duplicate_pyq.json: QA को मिले दोहरे, जो बैंक की सूची में नहीं
        return {i for v in ids.values() for i in v if marks['copies'].get(i) in v} | {b for _, b in json.load(open(f'{ROOT}/content/fixes/duplicate_pyq.json', encoding='utf-8')).get(k['exam'], [])}
    for i, main in marks['copies'].items():
        if i in M and main in M:
            lose, keep = (main, i) if main in cut and i not in cut else (i, main)
            M[keep]['oc'] = (M[keep].get('oc') or []) + [x for x in M[lose].get('oc') or [] if x not in (M[keep].get('oc') or [])]
            drop.add(lose)
    for v in marks['conflict']:  # वही प्रश्न, दो अलग उत्तर: कुंजी तय होने तक नई परीक्षाओं से बाहर
        v = [i for i in v if i in M and len(M[i].get('o') or []) == 4]
        if len({re.sub(r'\W', '', M[i]['o'][M[i]['a']]) for i in v}) > 1:
            drop.update(v)
    return drop | cut


def main(exam, master):
    k, base = CFG[exam], os.path.join(PACK, exam)
    # एक ही पाली का वही प्रश्न बैंक में दो बार (पेपर दो किताबों से आया; QA, 26 दिसं 2026): जोड़े का पहला ही
    # बैंक की साझा सूची (QA PASS, 26 दिसं 2026): एक ही पाली की प्रति, कटा या बिगड़ा पाठ; छात्र-PDF भी इसी पर
    marks = json.load(open(f'{ROOT}/content/fixes/bank_marks.json', encoding='utf-8'))
    names_en = json.load(open(f'{ROOT}/app/assets/master/names_en.json', encoding='utf-8'))
    tree = read(f'{ROOT}/app/assets/master/tree.json.gz')
    chap = {c['code']: c for s in tree['subjects'] for c in s['chapters']}
    top = {t['code']: t['hi'] for c in chap.values() for t in c['topics']}
    known = {}  # ऐप में पहले से चल रहे नाम
    for p in sorted(glob.glob(f'{PACK}/*/manifest.json.gz')):
        if f'/{exam}/' not in p:
            for t in (t for s in read(p)['subjects'] for c in s['chapters'] for t in c['topics']):
                if t.get('mt') and t['id'] == 'mb-' + t['mt'].lower():
                    known.setdefault(t['mt'], (t['hi'], t['en']))

    # ---- नोट: विषय-पुस्तिकाओं वाले (नक़्शे से) और छूटे टॉपिक वाले (पाठ सहित)
    note_map, ready = {}, {}
    for p in sorted(glob.glob(f"{MNT}study_notes/2026-12-24/{k['ab']}/json/*.json")):
        for b in json.load(open(p, encoding='utf-8'))['blocks']:
            for t in b.get('topics') or []:
                note_map.setdefault('mb-' + t['key'].lower(), []).append([f"{k['ab']}/json/{os.path.basename(p)}", t['key']])
    swap = collections.defaultdict(list)  # पुराने सेट की बदली पंक्तियाँ (BPSC): (फ़ोल्डर, फ़ाइल, id, खाना) → [(पुराना, नया)]
    if k.get('plus'):
        for r in csv.DictReader(open(f"{MNT}{k['plus']}/पुराने_सेट_की_बदली_पंक्तियाँ.tsv", encoding='utf-8'), delimiter='\t'):
            swap[r['फ़ोल्डर'], r['फ़ाइल'], r['id'], r['खाना']].append((r['पुराना'], r['नया']))

    def fresh(d, name, i, f, v):
        for a, b in swap.pop((os.path.basename(d), name, i, f), []):
            assert a in v or b in v, (d, i, f, a[:60])
            v = v if b in v and a not in v else v.replace(a, b)
        return v
    for d in (d for d in k['missing'] if os.path.exists(f'{MNT}{d}/notes.json')):
        for i, n in json.load(open(f'{MNT}{d}/notes.json', encoding='utf-8')).items():
            assert i not in ready, i
            ready[i] = {f: fresh(d, 'notes.json', i, f, n[f]) for f in ('md', 'md_en') if n.get(f)}
    for d, i in ((d, i) for d in k['missing'] if not os.path.exists(f'{MNT}{d}/notes.json') and not os.path.exists(f'{MNT}{d}/oneliners.json') for i in open(f'{MNT}{d}/PASS_सूची.txt', encoding='utf-8').read().split()):
        n = json.load(open(next(p for p in (f'{MNT}{d}/notes/{i}.json', f'{MNT}{d}/notes_QA_बाकी/{i}.json') if os.path.exists(p)), encoding='utf-8'))
        ready[i] = {'md': n['md'], **({'md_en': n['md_en']} if n.get('md_en') else {})}
    # समसामयिकी: वही ताज़ा नोट, जिनमें किसी दूसरी परीक्षा में पूछे जाने का दावा नहीं
    for p in sorted(glob.glob(f"{PACK}/{k['ca']}/notes/mb-ca-*.json.gz")):
        n = read(p)
        if not (k.get('ca_keep') and n['topic'] in ready):  # BPSC के समसामयिकी नोट अपने (पूछे गए वर्ष सहित)
            ready[n['topic']] = {f: n[f] for f in ('md', 'md_en') if n.get(f)}
    if k.get('ca_more'):
        ex2, tid = k['ca_more']
        md = read(f'{PACK}/{ex2}/notes/{tid}.json.gz')['md']
        ready[tid] = {'md': re.sub(r' \(202\d(?:, 202\d)*\)', '', re.sub(r'^> \*\*[^\n]*वर्ष वाली[^\n]*\n\n|^> वर्ष वाली[^\n]*\n\n', '', md, flags=re.M))}
    note_map = {t: v for t, v in note_map.items() if t[3:6].upper() != 'LAW' and not (k.get('newer') and t in ready)}  # दोनों हों तो नया (टियर-1 वाला)
    assert not set(note_map) & set(ready), set(note_map) & set(ready)
    codes = {i[3:].upper() for i in (*note_map, *ready)}

    # ---- प्रश्न
    M = {}
    for p in sorted(glob.glob(f'{master}/subjects/*/*.json.gz')):
        for q in read(p)['q']:
            M[q['id']] = q
    k['drop'] = k['drop'] | shared(M, marks, {**k, 'exam': exam}) | (set(marks['cut']) if isinstance(k.get('own'), tuple) else set())
    book = {}
    ab = k['ab'].lower()
    for p in sorted(glob.glob(f"{MNT}subject_books/{k['ab']}_*/{ab}_*_mcq.json")):
        for m in json.load(open(p, encoding='utf-8'))['items']:
            book.setdefault('MQ-' + m['mq'].split('MQ-')[-1], m)
    sub_of = {c: s for s, _, _, cs in SUBJECTS for c in cs}
    real, papers, stat = {}, collections.defaultdict(list), collections.Counter()
    for src in k['src']:
        d = json.load(open(MNT + src, encoding='utf-8'))
        for r in d if isinstance(d, list) else d['questions']:
            i, code = r['qbank_id'], r['code'][:10]
            if i in k['drop']:
                stat['चित्र के बिना या टूटे'] += 1
                continue
            m, b = M.get(i), book.get(i)
            if not m or not m.get('o') or len(m['o']) != 4 or b and 'संदिग्ध' in str(b.get('verified')):
                stat['मास्टर बैंक से बाहर (अधूरा/चित्र)'] += 1
                continue
            hq, ho, a, x, en, xe = m['q'], m['o'], m['a'], m.get('x') or r.get('fact'), (m.get('qe'), m.get('oe') or m['o']), m.get('xe')
            if b:
                h, e = b.get('hi') or {}, b.get('en')
                opts = texts(h)
                if len(opts) == 4 and 'abcd'.index(h['answer']) == a:  # पुस्तिका का साफ़ किया पाठ
                    hq, ho = '\n'.join(filter(None, [h.get('passage'), h['q']])), opts
                    x = h.get('solution') or h.get('fact') or x
                    if e and len(texts(e)) == 4:
                        en = ('\n'.join(filter(None, [e.get('passage'), e['q']])), texts(e))
                        xe = e.get('solution') or e.get('fact') or xe
            q = fields(hq, ho, a, en, x if x and len(x) > 8 else None, xe, r['s'], m.get('df') or 2)
            if broken(q):
                stat['टूटा पाठ'] += 1
                continue
            s = sub_of[code.split('-')[0]]
            q = {'id': f'{exam}-q-{i[3:]}', 's': s, **q, 'or': 'pyq', 'y': r['year'], 'pl': k['label'][r['date']] + ' ' + r['date'] + (f", पाली {r['shift'][1:]}" if r['date'].startswith('2018') else '')}
            if code in codes:
                q.update(c='mb-' + code[:7].lower(), t='mb-' + code.lower())
            if q['id'] not in real:
                real[q['id']] = q
                stat['असली'] += 1
            papers[r['paper']].append(real[q['id']])
    if k.get('own'):
        own_papers(k, exam, book, sub_of, codes, stat, real, papers)
    bank = given(k, exam, sub_of, codes, stat, real, papers, fresh) if k.get('sets') else []
    if k.get('oc'):
        for i, q in real_more(k, exam, M, book, sub_of, codes, stat):
            t = (q.get('q') or '') + (q.get('qe') or '')
            if CLOZE.search(t) and len(t) < 200:  # गद्यांश साथ नहीं
                stat['गद्यांश छूटा'] += 1
                continue
            if UNDER.search(t) and not MARKED.search(t):  # कौन-सा शब्द रेखांकित था, पता नहीं
                stat['रेखांकन छूटा'] += 1
                continue
            real.setdefault(i, clean_marks(q))
    rows = collections.defaultdict(list)
    block = set(json.load(open(f'{ROOT}/content/fixes/mcq_block.json', encoding='utf-8')))  # QA की रोक सूची: अभ्यास में नहीं
    seen = set()
    for q in real.values():
        if plain(q.get('q')) not in block and plain(q.get('qe')) not in block and q.get('t') and not q['t'].startswith('mb-ca-') and key(q) not in seen:  # 2011–2022 की ख़बरें केवल असली पेपर में, अभ्यास में नहीं
            seen.add(key(q))
            rows[q['t']].append(q)
    near = {t: [words(q) for q in v] for t, v in rows.items()}

    def add(code, i, q, src):
        t = 'mb-' + code.lower()
        w = words(q)
        if key(q) in seen or plain(q.get('q')) in block or t not in rows and code not in codes or any(len(w & b) >= .75 * min(len(w), len(b)) for b in near.setdefault(t, [])) and code[:3] not in ('MAT', 'REA'):
            return
        seen.add(key(q))
        near[t].append(w)
        rows[t].append({'id': f'{exam}-{i}', 's': sub_of[code.split('-')[0]], 'c': t[:-3], 't': t, **q, 'or': 'bank'})
        stat[src] += 1

    for i, m in sorted(book.items()):  # पुस्तिका के बाकी MCQ (दूसरी परीक्षाओं के, नाम हटाकर)
        code, h, e = (m['sid'] or '')[:10], m.get('hi') or {}, m.get('en')
        if f'{exam}-q-{i[3:]}' in real or code not in codes or len(texts(h)) != 4 or 'BSSC' in m['kind'] or m['mq'].startswith('MQ:'):
            continue
        q = fields('\n'.join(filter(None, [h.get('passage'), h['q']])), texts(h), 'abcd'.index(h['answer']),
                   ('\n'.join(filter(None, [e.get('passage'), e['q']])), texts(e)) if e else None,
                   h.get('solution') or h.get('fact'), (e or {}).get('solution') or (e or {}).get('fact') or (M.get(i) or {}).get('xe'), code[:3], (M.get(i) or {}).get('df') or 2)
        if not broken(q):
            add(code, 'bk-' + i[3:], q, 'पुस्तिका')
    # गणित और तर्क हर परीक्षा में एक-से: NTPC/GD के व्याख्या और English वाले जाँचे प्रश्न, उस परीक्षा का नाम हटाकर ("+" वाले मॉक के लिए)
    for ex in ('ntpc', 'sscgd'):
        for sid in ('maths', 'reasoning'):
            more = [q for p in sorted(glob.glob(f'{PACK}/{ex}/q/{sid}/*.json.gz')) for q in read(p) if '-mqf-' not in q['id'] and (q.get('t') or '')[3:].upper() in codes]
            for q in sorted(more, key=lambda q: hashlib.md5(q['id'].encode()).hexdigest()):
                code = q['t'][3:].upper()
                if '-mq-' in q['id'] and f"{exam}-q-{q['id'].rsplit('-', 1)[-1]}" in real:  # वही बैंक-प्रश्न इस परीक्षा का अपना है; पाठ सुधरने से चाबी अलग हो सकती है
                    continue
                if sum(bool(x.get('x')) for x in rows[q['t']]) < SKILL and q.get('xe') and good(q, sid) and not broken(q) and not FLAT.search(' | '.join([q['q'], *q['o']])):
                    add(code, 'sk-' + q['id'], {x: q[x] for x in SKEEP if q.get(x) is not None}, 'गणित-तर्क')
    if k.get('share'):  # QA PASS टॉपिक-वार सूची: ऐप के ही प्रश्न; पाठ ताज़ा पैक से, दूसरी परीक्षा का साल और पेपर हटाकर
        live = {q['id']: q for p in sorted(glob.glob(f'{PACK}/*/q/*/*.json.gz')) if f'/{exam}/' not in p for q in read(p)}
        files = k['share'] if isinstance(k['share'], tuple) else (f"MCQ_4परीक्षा/{k['share']}.json",)
        for t, v in (x for f in files for x in sorted(json.load(open(f'{MNT}missing_topics_26dec/{f}', encoding='utf-8')).items())):
            for r in v:
                q = live.get(r['id'])
                if q and r.get('xe') and not q.get('xe') and q.get('x') == r['x']:
                    q = {**q, 'xe': r['xe']}
                if not q and '-alfa-' in r['id']:  # इसी सेट के नए बने प्रश्न (आकृति वाले तर्क-टॉपिक)
                    q = fields(r['q'], r['o'], r['a'], (r['qe'], r['oe']), r['x'], r['xe'], t[3:6].upper(), 2)
                if not q:
                    stat['साझा: ऐप में नहीं मिला'] += 1
                elif t[3:].upper() in codes:
                    add(t[3:].upper(), 'sh-' + r['id'], {x: q[x] for x in (*SKEEP, 'ml', 'mle') if q.get(x) is not None}, 'साझा सूची')
    for code, i, q in bank:
        add(code, i, q, 'सेट का बैंक-प्रश्न')
    by = collections.defaultdict(list)
    for i, m in M.items():
        if m['or'] == 'alfa' and m['t'] in codes and not m['t'].startswith('CA-') and m.get('x') and m.get('xe') and len(m.get('o') or []) == 4:
            by[m['t']].append(m)
    for code in sorted(by):
        for m in sorted(by[code], key=lambda m: (hashlib.md5(m['id'].encode()).hexdigest())):
            if len(rows['mb-' + code.lower()]) >= TOP:
                break
            q = fields(m['q'], m['o'], m['a'], (m.get('qe'), m.get('oe') or m['o']), re.sub(r'^\([a-d]\)\s*', '', m['x']), m['xe'], code[:3], m.get('df') or 2)
            if good(q, sub_of[code.split('-')[0]]) and not broken(q):
                add(code, 'al-' + m['id'][3:], q, 'मास्टर बैंक')
    caman = read(f"{PACK}/{k['ca']}/manifest.json.gz")
    for n in range(next(s['parts'] for s in caman['subjects'] if s['id'] == 'current_affairs')):
        for q in read(f"{PACK}/{k['ca']}/q/current_affairs/{n}.json.gz"):
            if q.get('t') in ready and q.get('or') != 'pyq' and '-ca-' in q['id']:
                j = q['id'].split('-ca-')[-1]
                add(q['t'][3:].upper(), 'ca-' + j, {f: q[f] for f in ('q', 'qe', 'o', 'oe', 'a', 'df', 'qt', 'x', 'xe') if q.get(f) is not None}, 'समसामयिकी')

    # ---- वन-लाइनर: परीक्षा की पुस्तिका (hi + en) और छूटे टॉपिक; भराई fill_oneliners.py में
    ol = collections.defaultdict(list)
    # Group-D, CBT-2, MTS (share): इनकी QA-पास वन-लाइनर सूची 'missing' में है; पुस्तिका की कच्ची फ़ाइलें (26 दिसं शाम से) उसी पर दोबारा न जुड़ें
    for p in sorted(glob.glob(f"{MNT}subject_books/{k['ab']}_*/{ab}_*_oneliners.json")) if not k.get('share') else ():
        for st in json.load(open(p, encoding='utf-8'))['subtopics']:
            for it in st['items']:
                if it.get('head') == ['पूरा मुहावरा', 'रिक्त में आया शब्द']:  # छपी सूची का रूप; अकेली पंक्ति में अर्थ नहीं बनता
                    continue
                ol['mb-' + st['id'][:10].lower()].append(ol_row(it))
    lists = [(d, json.load(open(next(p for p in (f"{MNT}{k.get('ol_from', d)}/ol.json", f'{MNT}{d}/ol_QA_बाकी.json', f'{MNT}{d}/oneliners.json') if os.path.exists(p)), encoding='utf-8'))) for d in k['missing']]
    if k.get('plus'):
        lists.append((k['plus'], json.load(open(f"{MNT}{k['plus']}/ol_जोड़.json", encoding='utf-8'))))
    for n, (d, j) in enumerate(lists):
        if isinstance(j, list):  # एक ही सूची: टॉपिक-वार बाँटो
            g = collections.defaultdict(list)
            for r in j:
                g[r['t']].append({**r, **{f: fresh(d, 'ol.json', r['id'], f, r[f]) for f in ('x', 'xe') if r.get(f)}})
            lists[n] = (d, g)
    assert not swap, list(swap)[:3]
    for t, v in (x for _, j in lists for x in j.items()):
        v = sorted(v, key=lambda r: ('-olb-a' not in r.get('id', ''), r['tier'] != 1 if k.get('sets') else 0))  # असली पेपर में पूछे तथ्य पहले
        ol[t] += [[tidy(r['x']), r.get('xe') or '', r['tier'], *([1] if r.get('id', '').startswith(f'{exam}-olg-') else [])] for r in v]  # 1 = पूरी सूची, 40 की सीमा नहीं
    for r in read(f"{PACK}/{k['ca']}/ol/current_affairs.json.gz"):
        if r.get('t') in ready:
            ol[r['t']].append([r['x'], r.get('xe') or '', r.get('tier') or 2])
    ol = {t: v for t, v in sorted(ol.items()) if t[3:].upper() in codes}

    # ---- पैक
    man = {'exam': exam, 'available': True, 'updated': k['updated'], 'stars': {'1': 'notes', '2': 'oneliners', '3': 'quiz80'}, 'free_chapters': 2,
           'counts': {'q': 0, 'ol': 0, 'notes': 0, 'mocks': 0, 'master_notes': 0}, 'qtc': {}, 'pyq_recent_from': k['recent'], 'subjects': []}

    def tally(acc, q):
        acc.setdefault(q.get('qt', 'simple'), [0, 0, 0])[q['df'] - 1] += 1

    count = k.get('count') or (k['src'][0] if k['src'] else ())
    real_w = [{'s': r['t'][3:].upper().split('-')[0]} for p in k['sets'] for r in json.load(open(MNT + p, encoding='utf-8')) if r['pyq'] and r['y'] >= k['recent']] if k.get('sets') else [r for p in ([count] if isinstance(count, str) else count) for d in [json.load(open(MNT + p, encoding='utf-8'))] for r in (d if isinstance(d, list) else d['questions'])]
    if k.get('bp_from'):  # ताज़ा चक्र का ही अनुपात, हर पद का भार बराबर
        new = [r for r in real_w if r['year'] >= k['bp_from']]
        n = collections.Counter(r.get('post') for r in new)
        real_w, labels = collections.Counter(), own_codes(k['ab'])
        for r in new:
            real_w[(labels.get(r['id']) or r['code'])[:3].strip('-')] += 1 / n[r.get('post')]
    else:
        real_w = collections.Counter(r['s'] for r in real_w if 'like' not in k or r['level'] == k['like'] and r['stage'] == 'prelim')
    bp = collections.Counter()
    for n, ss in k['sections']:  # खंड के भीतर बड़े शेष से पूर्णांक
        tot = sum(real_w[s] for s in ss)
        raw = {s: n * real_w[s] / tot if tot else n / len(ss) for s in ss}  # CPO तर्क: एक ही विषय, असली पेपर नहीं
        got = {s: math.floor(v) for s, v in raw.items()}
        for s in sorted(ss, key=lambda s: (got[s] - raw[s], s))[:n - sum(got.values())]:
            got[s] += 1
        for s, v in got.items():
            bp[sub_of[s]] += v
    for sid, hi, en, cs in SUBJECTS:
        if not any(t.startswith(x + '-') for x in cs for t in codes):  # इस परीक्षा में यह विषय नहीं
            continue
        S = {'id': sid, 'hi': hi, 'en': en, 'q': 0, 'ol': 0, 'parts': 0, 'loose': 0, 'chapters': [], 'qtc': {}, 'pyc': {}, 'rec_basis': 'none'}
        flat = []
        for c in (c for x in cs for c in sorted(chap) if c.startswith(x + '-') and any(t.startswith(c + '-') for t in codes)):
            C = {'id': 'mb-' + c.lower(), 'hi': chap[c]['hi'], 'en': CHAPTER_EN.get(c) or names_en[chap[c]['hi']], 'pro': len(S['chapters']) >= 2, 'q': 0, 'topics': [], 'qtc': {}, 'pyq': 0}
            for t in sorted(t for t in codes if t.startswith(c + '-')):
                tid = 'mb-' + t.lower()
                hi2, en2 = known.get(t) or (top[t], TOPIC_EN.get(t) or names_en[top[t]])
                T = {'id': tid, 'hi': hi2, 'en': en2, 'notes': False, 'ol': 0, 'q': 0, 'parts': [], 'mt': t, 'qtc': {}, 'pyc': {}, 'pyq': 0, 'pyq5': 0}
                qs = sorted(rows[tid], key=lambda q: (q['or'] != 'pyq', -(q.get('y') or 0), q['id']))
                for q in qs:
                    T['parts'] = sorted({*T['parts'], len(flat) // 600})
                    flat.append(q)
                    for x in (man, S, C, T):
                        tally(x['qtc'], q)
                    for x in (S, C, T):
                        x['q'] += 1
                    if q['or'] == 'pyq':
                        tally(S['pyc'], q), tally(T['pyc'], q)
                        C['pyq'] += 1
                        T['pyq'] += 1
                        T['pyq5'] += q['y'] >= k['recent']
                C['topics'].append(T)
            S['chapters'].append(C)
        for f in glob.glob(f'{base}/q/{sid}/*.json.gz'):  # पिछली बार हिस्से ज़्यादा थे तो फ़ालतू फ़ाइल न बचे
            os.remove(f)
        for n in range(0, len(flat), 600):
            write(f'{base}/q/{sid}/{n // 600}.json.gz', flat[n:n + 600])
        S['parts'] = math.ceil(len(flat) / 600)
        man['counts']['q'] += len(flat)
        if bp[sid]:
            S['bp'] = bp[sid]
        man['subjects'].append(S)
        write(f'{base}/ol/{sid}.json.gz', [])
    index = []
    for pid, (hi, en, total, mins) in k['papers'].items():
        qs = papers[pid]
        assert len(qs) >= .75 * total, (pid, len(qs))
        day = re.search(r'\d{4}(?:-\d\d-\d\d)?', pid)[0]
        y = int(day[:4])
        mark, neg, _ = k.get('own_marks', {}).get(pid.rsplit('-', 1)[-1], (k['mark'], k['neg'], 0))
        meta = {'id': f'{exam}-mock-pyq-' + (pid if k.get('own') else pid[5:]).lower(), 'kind': 'pyq_paper', 'hi': hi + ' (PYQ)', 'en': en + ' (PYQ)', 'year': y, 'date': day, 'n': len(qs), 'total_q': total, 'dropped': total - len(qs),
                'duration_min': math.ceil(mins * len(qs) / total), 'orig_duration_min': mins,
                'marking': {'correct': mark, 'wrong': neg, 'basis': 'info_json', 'note': k.get('mark_note', {}).get(pid.rsplit('-', 1)[-1]) or (f"हर ग़लत उत्तर पर {round(neg, 2)} अंक कटेगा" if neg else 'ग़लत उत्तर पर कोई कटौती नहीं')}, 'complete': False, **({'note_hi': k['mark_note'][x], 'note_en': k['mark_note_en']} if (x := pid.rsplit('-', 1)[-1]) in k.get('mark_note', {}) else {}), 'source': f"असली रिस्पॉन्स-शीट ({k['name']})" if k.get('own') else k.get('src_note', 'BPSC का पर्चा और अंतिम कुंजी') if k.get('sets') else 'ALFA प्रश्न-बैंक v1.3 (BSSC)'}
        index.append(meta)
        write(f"{base}/mocks/{meta['id']}.json.gz", {**meta, 'questions': qs})
    index.sort(key=lambda m: (-m['year'], m['id']))
    write(f'{base}/mocks/index.json.gz', index)
    man['counts']['mocks'] = len(index)
    write(f'{base}/manifest.json.gz', man)
    counts = {s: bp[s] for s, *_ in SUBJECTS if bp[s]}
    info = json.load(open(f'{ROOT}/content/{exam}/info.json', encoding='utf-8'))
    write(f'{base}/info.json.gz', info)
    write(f'{base}/blueprint.json.gz', {'exam': exam, 'total_q': k['n'], 'duration_min': k['min'], 'marks_per_q': k['mark'], 'negative': k['neg'], 'weights': {s: float(v) for s, v in counts.items()}, 'counts': counts,
                                        'basis': k['basis'], 'source': info.get('source'), 'part_d': None})
    write(f'{base}/essentials.json.gz', read(f"{PACK}/{k.get('kit', 'daroga')}/essentials.json.gz"))
    # ---- कड़ी के इनपुट
    lock = open(f'{ROOT}/.git/add_exam.lock' if os.path.isdir(f'{ROOT}/.git') else '/tmp/add_exam.lock', 'w')  # साथ चलती दूसरी परीक्षा इन्हीं साझा फ़ाइलों को न काटे (कार्यक्रम ख़त्म होते ही खुलता है)
    fcntl.flock(lock, fcntl.LOCK_EX)
    p = f'{ROOT}/content/fixes/study_notes_map.json'
    plan = json.load(open(p, encoding='utf-8'))
    plan[exam] = dict(sorted(note_map.items()))
    with open(p, 'w', encoding='utf-8') as f:
        json.dump(plan, f, ensure_ascii=False, indent=0)
    write(f'{ROOT}/content/exam_notes/{exam}.json.gz', dict(sorted(ready.items())))
    for tid, extra in json.load(open(f'{ROOT}/content/fill_oneliners/extra_rows.json', encoding='utf-8')).items():  # उसी टॉपिक के पास हुए नोट से
        if tid in ready or tid in note_map:
            ol[tid] = ol.get(tid) or extra
    p = f'{ROOT}/content/fill_oneliners/exam_rows.json.gz'
    write(p, {**read(p), exam: ol})
    p = f'{PACK}/index.json.gz'
    ix, me = read(p), {'exam': exam, 'name_hi': info['name_hi'], 'name_en': info['name_en'], 'available': True, 'counts': man['counts']}
    write(p, [me if e['exam'] == exam else e for e in ix] + ([] if any(e['exam'] == exam for e in ix) else [me]))
    print(exam, man['counts'], dict(stat), 'टॉपिक', len(codes), 'नोट', len(note_map), '+', len(ready), 'वन-लाइनर', sum(map(len, ol.values())), 'English', sum(bool(r[1]) for v in ol.values() for r in v))
    print('blueprint', counts)
    n = sorted((len(rows['mb-' + c.lower()]), c) for c in codes)
    print('कम प्रश्न', n[:25], 'व्याख्या बिना', sum(not q.get('x') for v in rows.values() for q in v), 'English बिना', sum(not q.get('qe') for v in rows.values() for q in v))


if __name__ == '__main__':
    main(*sys.argv[1:3])
