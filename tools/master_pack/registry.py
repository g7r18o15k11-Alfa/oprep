"""परीक्षा-रजिस्टर (मास्टर पैक) — ALFA मास्टर बैंक v1.2 की occurrence-तालिका (संस्था, परीक्षा) से ऐप की परीक्षा-ID।

नियम: हर (संस्था, परीक्षा) जोड़ी ठीक एक परीक्षा-ID में जाती है (या कहीं नहीं — शिक्षक-भर्ती जैसी, जिनका विषय अलग)।
छोटी परीक्षाएँ समूह में ("SSC की अन्य परीक्षाएँ", "अन्य राज्य PSC")। ID पुराने पैकों से मेल खाती हैं
(sipahi, daroga, ntpc, sscgd, agniveer) ताकि ऐप की पुरानी सुविधाएँ उसी ID से चलें।
"""

# विषय-कोड (मास्टर बैंक): ART BHR BIO CA CHE ECO ENG ENV GEO HIN HIS LAW MAT PHY POL REA SGK STC
GS = ['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'STC', 'SGK', 'ART', 'ENV', 'CA']

# id, हिंदी नाम, English नाम, समूह, भाषाएँ, विषय (None = PYQ-आवृत्ति से), हमेशा जोड़ें, कभी नहीं
EXAMS = [
    dict(id='sipahi', hi='बिहार पुलिस सिपाही (CSBC)', en='Bihar Police Constable (CSBC)', group='bihar', langs=['hi'],
         always=['HIN', 'BHR', 'CA'], never=['ENG'], note_hi='सिर्फ़ हिंदी (निदेशक का फ़ैसला)'),
    dict(id='daroga', hi='बिहार पुलिस दरोगा (BPSSC/BPSC SI)', en='Bihar Police Sub-Inspector (BPSSC)', group='bihar',
         always=['HIN', 'BHR', 'CA']),
    dict(id='bssc', hi='BSSC (बिहार कर्मचारी चयन आयोग)', en='BSSC (Bihar SSC)', group='bihar', always=['BHR', 'CA']),
    dict(id='bpsc', hi='BPSC (बिहार लोक सेवा आयोग)', en='BPSC (Bihar PSC)', group='bihar', always=['BHR', 'CA']),
    dict(id='bpsc_ldc', hi='BPSC LDC, ASO और अंकेक्षक', en='BPSC LDC, ASO and Auditor', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='LDC, ASO और अंकेक्षक के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bpsc_aedo', hi='BPSC AEDO (सहायक शिक्षा विकास पदाधिकारी)', en='BPSC AEDO (Assistant Education Development Officer)', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA', 'HIN', 'ENG'],
         note_hi='AEDO के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bihar_civil_court', hi='बिहार सिविल कोर्ट: लिपिक, परिचारी', en='Bihar Civil Court: Clerk, Peon', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA', 'HIN', 'ENG'],
         note_hi='सिविल कोर्ट के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='vidhan_parishad', hi='बिहार विधान परिषद: सहायक, DEO', en='Bihar Vidhan Parishad: Assistant, DEO', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='विधान परिषद के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='patna_high_court', hi='पटना उच्च न्यायालय: असिस्टेंट, मज़दूर', en='Patna High Court: Assistant, Mazdoor', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA', 'HIN', 'ENG'],
         note_hi='उच्च न्यायालय के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bihar_fireman_homeguard', hi='बिहार फ़ायरमैन और होमगार्ड', en='Bihar Fireman and Home Guard', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA', 'HIN', 'ENG'],
         note_hi='फ़ायरमैन और होमगार्ड के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bssc_office_attendant', hi='BSSC कार्यालय परिचारी', en='BSSC Office Attendant', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'HIN'],
         note_hi='कार्यालय परिचारी के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bssc_field_assistant', hi='BSSC क्षेत्र सहायक', en='BSSC Field Assistant', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='क्षेत्र सहायक के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='bssc_ldc_welfare', hi='BSSC कल्याण व्यवस्थापक और LDC', en='BSSC Welfare Organiser and LDC', group='bihar',
         subjects=['BHR', 'HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'ENG'],
         note_hi='इस परीक्षा के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='ntpc', hi='RRB NTPC (रेलवे)', en='RRB NTPC (Railways)', group='railway', always=['CA']),
    dict(id='rrb_groupd', hi='RRB ग्रुप-D (रेलवे)', en='RRB Group-D (Railways)', group='railway', always=['MAT', 'REA', 'PHY', 'CHE', 'BIO', 'CA']),
    dict(id='rpf', hi='RPF सब-इंस्पेक्टर और सिपाही (रेलवे)', en='RPF Sub-Inspector and Constable (Railways)', group='railway',
         subjects=['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='RPF के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='alp', hi='RRB ALP (सहायक लोको पायलट) CBT-1', en='RRB ALP (Assistant Loco Pilot) CBT-1', group='railway',
         subjects=['MAT', 'REA', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'HIS', 'GEO', 'POL', 'ECO', 'SGK', 'ART', 'CA'],
         note_hi='ALP के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='ntpc_cbt2', hi='RRB NTPC CBT-2 (रेलवे)', en='RRB NTPC CBT-2 (Railways)', group='railway',
         subjects=['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='CBT-2 के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='je', hi='JE (SSC/RRB) — सामान्य भाग', en='JE (SSC/RRB) — general part', group='ssc', always=['CA']),
    dict(id='ssc_cgl', hi='SSC CGL', en='SSC CGL', group='ssc', always=['MAT', 'REA', 'ENG', 'CA']),
    dict(id='ssc_chsl', hi='SSC CHSL', en='SSC CHSL', group='ssc', always=['MAT', 'REA', 'ENG', 'CA']),
    dict(id='ssc_mts', hi='SSC MTS', en='SSC MTS', group='ssc', always=['MAT', 'REA', 'ENG', 'CA']),
    dict(id='sscgd', hi='SSC GD कांस्टेबल', en='SSC GD Constable', group='ssc', always=['MAT', 'REA', 'HIN', 'ENG', 'CA']),
    dict(id='ssc_cpo', hi='SSC CPO (दिल्ली पुलिस SI/CAPF SI)', en='SSC CPO (Delhi Police SI/CAPF SI)', group='ssc',
         always=['MAT', 'REA', 'ENG', 'CA']),
    dict(id='ssc_matric', hi='SSC मैट्रिक स्तरीय', en='SSC Matric level', group='ssc', always=['MAT', 'REA', 'CA']),
    dict(id='ssc_steno', hi='SSC स्टेनोग्राफर', en='SSC Stenographer', group='ssc', always=['REA', 'ENG', 'CA']),
    dict(id='ssc_other', hi='SSC की अन्य परीक्षाएँ (सेक्शन ऑफिसर, टैक्स असिस्टेंट, FCI आदि)',
         en='Other SSC exams (Section Officer, Tax Assistant, FCI etc.)', group='ssc', always=['MAT', 'REA', 'ENG', 'CA']),
    dict(id='upsc_cse', hi='UPSC सिविल सेवा (प्रारंभिक)', en='UPSC Civil Services (Prelims)', group='upsc', always=['CA']),
    dict(id='upsc_prelims', hi='UPSC सिविल सेवा: प्रारंभिक (GS + CSAT)', en='UPSC Civil Services: Prelims (GS + CSAT)', group='upsc',
         subjects=['HIS', 'GEO', 'POL', 'ECO', 'PHY', 'CHE', 'BIO', 'ENV', 'STC', 'ART', 'SGK', 'CA', 'MAT', 'REA'],
         note_hi='UPSC के असली पेपर ऊपर "पढ़ाई" में हैं; यहाँ उन्हीं विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='nda', hi='UPSC NDA', en='UPSC NDA', group='defence', always=['CA']),
    dict(id='cds', hi='UPSC CDS', en='UPSC CDS', group='defence', always=['CA']),
    dict(id='capf', hi='UPSC CAPF (AC)', en='UPSC CAPF (AC)', group='defence', always=['CA']),
    dict(id='agniveer', hi='भारतीय सेना अग्निवीर (जनरल ड्यूटी)', en='Indian Army Agniveer (General Duty)', group='defence',
         subjects=['HIS', 'GEO', 'POL', 'SGK', 'ART', 'CA', 'PHY', 'CHE', 'BIO', 'MAT', 'REA'],
         # GD गणित में त्रिकोणमिति, श्रेढ़ी, समुच्चय/कलन, सांख्यिकी-DI-प्रायिकता, त्रिविमीय क्षेत्रमिति, स्टॉक-शेयर नहीं (ई-बुक 22.1(ग))
         exclude=['MAT-GEO-04', 'MAT-GEO-03', 'MAT-ALG-03', 'MAT-ALG-04', 'MAT-DAT', 'MAT-ARI-12'],
         syllabus=dict(
             hi='लिखित परीक्षा (CEE): 50 प्रश्न, 100 अंक (2 अंक प्रति प्रश्न) — सामान्य ज्ञान 15, सामान्य विज्ञान 15 '
                '(भौतिकी, रसायन, जीव विज्ञान — 10वीं स्तर), गणित 15, तर्कशक्ति 5। कोई negative marking नहीं।',
             en='Written exam (CEE): 50 questions, 100 marks (2 per question) — General Knowledge 15, General Science 15 '
                '(Physics, Chemistry, Biology — Class 10 level), Maths 15, Logical Reasoning 5. No negative marking.',
             sources=['https://joinindianarmy.nic.in/writereaddata/Portal/Images/pdf/Amdt_e_Book_Agniveer_and_Recruitment_Process_11_FEB_2026.pdf'],
             checked='2026-12-05',
             how='सेना की आधिकारिक ई-बुक (संशोधन 11.02.2026) पैरा 22.1 और 27.3 — tools/info_pack/AGNIVEER_REPORT.md। '
                 'GK → इतिहास, भूगोल, राजव्यवस्था, स्थिर GK, कला-संस्कृति, समसामयिकी; विज्ञान → भौतिकी, रसायन, जीव विज्ञान; '
                 'गणित → अंकगणित + सरल बीजगणित, प्रारंभिक ज्यामिति, द्विविमीय क्षेत्रमिति; तर्कशक्ति → सामान्य तर्कशक्ति '
                 '(ई-बुक में तर्कशक्ति की टॉपिक-सूची नहीं — यह ALFA का मिलान)।'),
         note_hi='अग्निवीर के PYQ बैंक में नहीं — सिलेबस के विषयों के प्रश्न दूसरी परीक्षाओं से'),
    dict(id='up_si', hi='UP पुलिस SI/ASI (UPPRPB)', en='UP Police SI/ASI (UPPRPB)', group='up', always=['HIN', 'CA']),
    dict(id='up_constable', hi='UP पुलिस कांस्टेबल (UPPRPB)', en='UP Police Constable (UPPRPB)', group='up', always=['HIN', 'CA']),
    dict(id='upsssc', hi='UPSSSC (PET, VDO, लेखपाल आदि)', en='UPSSSC (PET, VDO, Lekhpal etc.)', group='up', always=['HIN', 'CA']),
    dict(id='uppsc', hi='UPPSC (उ.प्र. लोक सेवा आयोग)', en='UPPSC (UP PSC)', group='up', always=['CA']),
    dict(id='mppsc', hi='MPPSC (म.प्र. लोक सेवा आयोग)', en='MPPSC (MP PSC)', group='state_psc', always=['CA']),
    dict(id='rpsc', hi='RPSC (राजस्थान लोक सेवा आयोग)', en='RPSC (Rajasthan PSC)', group='state_psc', always=['CA']),
    dict(id='state_psc', hi='अन्य राज्य PSC (UKPSC, CGPSC, JPSC, HPPSC, HPSC)', en='Other state PSCs (UKPSC, CGPSC, JPSC, HPPSC, HPSC)',
         group='state_psc', always=['CA']),
]

GROUPS = [
    ('bihar', 'बिहार', 'Bihar'), ('railway', 'रेलवे', 'Railways'), ('ssc', 'SSC', 'SSC'), ('defence', 'रक्षा', 'Defence'),
    ('upsc', 'UPSC', 'UPSC'), ('up', 'उत्तर प्रदेश', 'Uttar Pradesh'), ('state_psc', 'राज्य PSC', 'State PSCs'),
]

_SSC_OTHER = {'सेक्शन ऑफिसर (ऑडिट)', 'सेक्शन ऑफिसर (कमर्शियल ऑडिट)', 'टैक्स असिस्टेंट', 'टैक्स असिस्टेंट (आयकर एवं केंद्रीय उत्पाद शुल्क)',
              'FCI असिस्टेंट', 'FCI असिस्टेंट ग्रेड-III', 'FCI असिस्टेंट ग्रेड-II', 'SAS (लेखा सेवा प्रशिक्षु)', 'लेखा सेवा प्रशिक्षु (SAS)',
              'सांख्यिकीय अन्वेषक ग्रेड-IV', 'दिल्ली पुलिस हेड कांस्टेबल (मिनिस्टीरियल)', 'सेलेक्शन पोस्ट (फेज-XI)'}


def exam_id(org: str, exam: str):
    """(संस्था, परीक्षा) → परीक्षा-ID या None"""
    org, exam = (org or '').strip(), (exam or '').strip()
    if org == 'CSBC':
        return 'sipahi'
    if org == 'BPSSC':
        return 'daroga'
    if org == 'BPSC':
        return {'बिहार पुलिस दरोगा (SI)': 'daroga', 'विविध': 'bpsc'}.get(exam)
    if org == 'BSSC':
        return 'bssc'
    if org == 'RRB':
        return {'NTPC': 'ntpc', 'Group-D': 'rrb_groupd', 'JE': 'je'}.get(exam)
    if org == 'SSC':
        if exam == 'CGL':
            return 'ssc_cgl'
        if exam in ('CHSL', 'DEO/LDC', 'डाटा एंट्री ऑपरेटर'):
            return 'ssc_chsl'
        if exam == 'MTS':
            return 'ssc_mts'
        if exam in ('GD कांस्टेबल', 'GD'):
            return 'sscgd'
        if exam.startswith('CPO') or exam == 'CISF ASI':
            return 'ssc_cpo'
        if exam in ('मैट्रिक स्तरीय', 'संयुक्त मैट्रिक स्तरीय'):
            return 'ssc_matric'
        if exam == 'स्टेनोग्राफर':
            return 'ssc_steno'
        if exam == 'JE':
            return 'je'
        if exam in _SSC_OTHER or exam.startswith('साइंटिफिक असिस्टेंट'):
            return 'ssc_other'
        return None
    if org == 'UPSC':
        return {'NDA': 'nda', 'CDS': 'cds', 'CAPF (AC)': 'capf'}.get(exam, 'upsc_cse')
    if org == 'UPPSC':
        return 'uppsc'
    if org == 'UPSSSC':
        return 'upsssc'
    if org == 'UPPRPB':
        if exam in ('UP SI', 'SI', 'UP ASI', 'ASI', 'UP SI (मृतक आश्रित)'):
            return 'up_si'
        if exam in ('UP पुलिस कांस्टेबल', 'कांस्टेबल'):
            return 'up_constable'
        return None
    if org == 'MPPSC':
        return 'mppsc'
    if org == 'RPSC':
        return 'rpsc'
    if org in ('UKPSC', 'CGPSC', 'JPSC', 'HPPSC', 'HPSC'):
        return 'state_psc'
    return None


def family_label_id(label: str):
    """तथ्य-तालिका का 'SSC CGL' / 'CSBC बिहार पुलिस सिपाही' जैसा परिवार-लेबल → परीक्षा-ID"""
    label = label.strip()
    org, _, exam = label.partition(' ')
    return exam_id(org, exam)
