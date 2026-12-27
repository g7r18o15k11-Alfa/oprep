#!/usr/bin/env python3
"""परीक्षा की जानकारी (info.json.gz) से जाँच के भीतरी नोट हटाओ: छात्र को "not found", "WebFetch", "इस वातावरण से नहीं खुली" नहीं दिखना चाहिए।

content/<परीक्षा>/info.json (मूल, जाँच का रिकॉर्ड) वैसा ही रहता है; केवल ऐप की प्रति साफ़ होती है। तथ्य और अंक नहीं बदलते।
दोबारा चलाने पर 0 बदलाव। भीतरी शब्द बच जाए तो गिरता है।
python3 -I tools/content_pack/tidy_info.py
"""
import glob, json, os, re, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from apply_fixes import PACK, read, write  # noqa: E402

# पूरा पाठ → नया पाठ (None = वह खाना हटे)
WHOLE = {
    'आधिकारिक विषय-वार प्रश्न-संख्या/भार नहीं दिया गया — not found।': 'आधिकारिक सूचना में विषय-वार प्रश्न-संख्या नहीं दी गई।',
    'प्रश्न-पत्र की भाषा का स्पष्ट उल्लेख विज्ञापन में नहीं मिला — not found।': 'विज्ञापन में प्रश्न-पत्र की भाषा साफ़ नहीं लिखी।',
    'प्रश्न-पत्र की भाषा का स्पष्ट उल्लेख not found।': 'विज्ञापन में प्रश्न-पत्र की भाषा साफ़ नहीं लिखी।',
    'आधिकारिक विषय-वार भार not found।': 'आधिकारिक सूचना में विषय-वार प्रश्न-संख्या नहीं दी गई।',
    'लिखित परीक्षा का कोटिवार कट-ऑफ अंक आधिकारिक PET-परिणाम (26.09.2025) में नहीं मिला — not found।': 'आयोग के PET-परिणाम (26.09.2025) में लिखित परीक्षा का कोटिवार कट-ऑफ नहीं दिया गया।',
    'दोनों आधिकारिक; बाद वाला नियम लागू हुआ। ऐप में नया नियम दिखाएँ।': 'दोनों सूचनाएँ आधिकारिक हैं; बाद वाला नियम लागू हुआ।',
    'RRB की आधिकारिक वेबसाइटें इस वातावरण से नहीं खुलीं (connection reset)। यह globaldrishti.in पर होस्ट CEN 06/2026 की प्रति है, जिसका दावा है कि पेज 2 से आधिकारिक CEN \'unchanged\' है — इसलिए secondary चिह्नित।': 'यह CEN 06/2026 की दूसरी वेबसाइट पर रखी प्रति से है; फ़ैसले से पहले RRB की आधिकारिक सूचना देखें।',
    'विवाह-स्थिति की कोई सामान्य शर्त not found (केवल विधवा/तलाकशुदा महिलाओं की आयु-छूट)।': 'विवाह-स्थिति की कोई सामान्य शर्त नहीं मिली (केवल विधवा/तलाकशुदा महिलाओं को आयु में छूट)।',
    'आधिकारिक RRB PDF (12.06.2026) — WebFetch से पढ़ा; पर यह बिहार के RRB का नहीं।': 'RRB कोलकाता की आधिकारिक PDF (12.06.2026) से; यह बिहार के RRB का नहीं है।',
    'WebFetch से पढ़ा गया; पेज की कैश-प्रति में CEN 06/2026 व 07/2026 नहीं दिखे।': None,
    'सूचना में विवाह-स्थिति की कोई शर्त not found।': 'सूचना में विवाह-स्थिति की कोई शर्त नहीं मिली।',
    'राज्य-वार रिक्तियाँ SSC वेबसाइट (Tentative Vacancy) पर — बिहार का आँकड़ा not found': 'राज्य-वार रिक्तियाँ SSC की वेबसाइट पर (Tentative Vacancy) देखें।',
    'केवल बिहार UR पुरुष का आँकड़ा मिला; अन्य कोटि/महिला not found। आधिकारिक कट-ऑफ SSC परिणाम-PDF के annexure में।': 'यहाँ केवल बिहार के UR पुरुष का आँकड़ा है। बाकी कोटियों का कट-ऑफ SSC के परिणाम वाली PDF में देखें।',
    'CBE परिणाम 12.10.2026 घोषित; आगे PET/PST — तिथि secondary स्रोत में नहीं।': 'CBE का परिणाम 12.10.2026 को आया; आगे PET/PST है, जिसकी तिथि अभी नहीं मिली।',
    "Careers360 (13.10.2026): GD 2027 सूचना अभी जारी नहीं — 'To be announced'; ~25,000 रिक्तियाँ अनुमानित (अपुष्ट); CBE संभावित जनवरी–मार्च 2027।": 'GD 2027 की सूचना 13.10.2026 तक जारी नहीं हुई थी। दूसरे स्रोत लगभग 25,000 रिक्तियाँ और जनवरी–मार्च 2027 में CBE का अनुमान लिखते हैं (अपुष्ट)।',
    "कैलेंडर की तिथि निकल चुकी पर जारी होने की पुष्टि नहीं; ssc.gov.in की सूची इस वातावरण से पढ़ी नहीं जा सकी। 'लंबित/अपुष्ट' दिखाएँ।": 'कैलेंडर की तिथि निकल चुकी, पर सूचना जारी होने की पुष्टि नहीं हुई; ssc.gov.in देखें।',
    'जाति/कोटि-आधारित आयु-छूट का उल्लेख not found।': 'सूचना में जाति या कोटि के आधार पर आयु-छूट का उल्लेख नहीं है।',
    'यह अधिसूचना केवल अविवाहित पुरुषों के लिए; महिला अग्निवीर (Women Military Police) की अलग अधिसूचना — विवरण not found।': 'यह अधिसूचना केवल अविवाहित पुरुषों के लिए है। महिला अग्निवीर (Women Military Police) की अधिसूचना अलग आती है।',
    'अधिसूचना में negative marking का उल्लेख नहीं — not found।': 'अधिसूचना में नेगेटिव मार्किंग का उल्लेख नहीं है।',
    'CEE का विषय-वार सिलेबस इस अधिसूचना में नहीं — joinindianarmy.nic.in पर होता है, जो इस वातावरण से नहीं खुली — not found।': 'CEE का विषय-वार सिलेबस इस अधिसूचना में नहीं है; joinindianarmy.nic.in पर देखें।',
    'सेना कोटि-वार कट-ऑफ अंक प्रकाशित नहीं करती (केवल मेरिट वाले रोल नंबर) — not found।': 'सेना कोटि-वार कट-ऑफ अंक प्रकाशित नहीं करती, केवल मेरिट वाले रोल नंबर देती है।',
    'यह ARO-सूची नहीं, परीक्षा-केंद्र (typing test facility) सूची है। किशनगंज किस ARO में है — इस अधिसूचना में नहीं, not found।': 'यह ARO की सूची नहीं, परीक्षा-केंद्रों (typing test facility) की सूची है।',
    'अगले भर्ती वर्ष (2028) की अधिसूचना 28.11.2026 तक not found।': 'अगले भर्ती वर्ष (2028) की अधिसूचना 28.11.2026 तक नहीं मिली।',
}
PART = [
    (r' — ऐप में \'नई मुख्य परीक्षा तिथि लंबित\' दिखाएँ।', '। नई मुख्य परीक्षा की तिथि आनी बाकी है।'),
    (r' टॉपिक-स्तर का आधिकारिक सिलेबस not found।', ' टॉपिक-स्तर का आधिकारिक सिलेबस आयोग ने नहीं दिया।'),
    (r' RRB-वार \(पटना/मुज़फ्फरपुर\) not found।', ''),
    (r'CAT_NO = पद-कोटि क्रमांक \(किस पद का कौन-सा क्रमांक, PDF में not found\)', 'कोटि क्रमांक = पद की कोटि का क्रमांक'),
    (r' joinindianarmy\.nic\.in इस वातावरण से नहीं खुली।', ''),
    (r' — इस वातावरण से नहीं खुलीं।', '।'),
    (r'छूट cumulative नहीं;', 'एक से ज़्यादा छूटें जुड़ती नहीं;'),
    (r'केवल secondary से — PDF पढ़ा नहीं गया।', 'दूसरे स्रोत से है।'),
    (r'टाइपिंग टेस्ट हटाने की बात secondary स्रोत में।', 'टाइपिंग टेस्ट हटाने की बात दूसरे स्रोत में है।'),
    (r'\(secondary, ', '(दूसरा स्रोत, '),
    (r'अधिसूचना की प्रति \(secondary\) — RRB साइट से मिलान बाकी।', 'अधिसूचना की प्रति; RRB की वेबसाइट से मिला लें।'),
    (r'copy of the notice \(secondary\) — not yet matched with the RRB site\.', 'a copy of the notice; please check it on the RRB site.'),
    (r'169 cm — secondary source, not confirmed from a Bihar ARO notice\.', '169 cm (second source; check the Bihar ARO notice).'),
    (r'^(?:आधिकारिक सूचना का पन्ना|आधिकारिक वेबसाइट \S+|\S+ का पेज) इस जाँच में नहीं खुल[ाी]; यह दूसरे स्रोत से है। (?:आवेदन या तैयारी के )?फ़ैसले से पहले (.+?) देखें।$', r'यह दूसरे स्रोत से है; फ़ैसले से पहले \1 देखें।'),
]
# शक वाले आँकड़े (SC का कट-ऑफ UR से ऊपर) छात्र को नहीं
DROP = {('ntpc', 'cutoffs'): ('cen_06_2025_cbt1_patna_muzaffarpur', 'cen_07_2025_ug')}
BAD = re.compile(r'WebFetch|not found|connection reset|इस वातावरण|secondary|कैश-प्रति|To be announced|cumulative|इस जाँच में नहीं|ऐप में .*दिखा')


def clean(n):
    if isinstance(n, dict):
        out = {k: (v if k in ('source_url', 'negative_source_url', 'source', 'secondary') else clean(v)) for k, v in n.items()}
        return {k: v for k, v in out.items() if v is not None or n[k] is None}
    if isinstance(n, list):
        return [clean(x) for x in n]
    if isinstance(n, str):
        if n in WHOLE:
            return WHOLE[n]
        for a, b in PART:
            n = re.sub(a, b, n)
    return n


def words(n, key=''):
    if isinstance(n, dict):
        for k, v in n.items():
            yield from words(v, k)
    elif isinstance(n, list):
        for x in n:
            yield from words(x, key)
    elif isinstance(n, str) and 'source' not in key and key != 'basis_url':
        yield n


def gd_marking():
    """SSC GD के PRAHAR मॉक पर पुरानी कटौती (0.50) छपी थी; अधिसूचना (info.json) में 0.25 है"""
    wrong, n = read(f'{PACK}/sscgd/info.json.gz')['rules']['written']['negative'], 0
    for p in sorted(glob.glob(f'{PACK}/sscgd/mocks/*.json.gz')):
        d = read(p)
        for m in d if isinstance(d, list) else [d]:
            if m['id'].startswith('sscgd-mock-prahar') and m['marking']['wrong'] != wrong:
                m['marking'] = {'correct': 2, 'wrong': wrong, 'basis': 'info_json', 'note': f'80 प्रश्न, 160 अंक, 60 मिनट, हर ग़लत उत्तर पर {wrong} अंक कटेगा (SSC की अधिसूचना)'}
                n += 1
        if n:
            write(p, d)
    print('SSC GD मॉक की कटौती:', n)


def main():
    gd_marking()
    c, left = 0, []
    for p in sorted(glob.glob(f'{PACK}/*/info.json.gz')):
        ex, d = p.split('/')[-2], read(p)
        n = clean(d)
        for (e, s), ks in DROP.items():
            if e == ex:
                for k in ks:
                    n['sections'].get(s, {}).pop(k, None)
        if json.dumps(n) != json.dumps(d):
            write(p, n)
            c += 1
        left += [(ex, w[:160]) for w in words(n) if BAD.search(w)]
    print('जानकारी साफ़:', c, '| भीतरी शब्द बचे:', len(left))
    for x in left:
        print('  ', *x)
    sys.exit(bool(left))


if __name__ == '__main__':
    main()
