"""RPF और ALP के असली प्रश्नों के जाँचे हुए टॉपिक-कोड: {प्रश्न-ID: उप-टॉपिक कोड}

पहले विषय-पुस्तिकाओं की हाथ से पढ़ी लेबल-फ़ाइलें (छात्र-PDF यही गिनते हैं), फिर 26 दिसंबर की ग़लत-टॉपिक सूची।
"""
import csv, glob

P = '/mnt/project-files/exam_packs/'
FIX = P + 'missing_topics_26dec/गलत_टॉपिक_में_दर्ज_प्रश्न_ALP_RPF.tsv'


def own_codes(ab):
    out = {}
    for f in sorted(glob.glob(f'{P}subject_books/{ab}_*/data/pyq_labels.tsv')):
        for line in open(f, encoding='utf-8'):
            c = line.rstrip('\n').split('\t')
            if not line.startswith('#') and len(c) > 1 and c[1].count('-') >= 2:
                out[c[0]] = c[1]
    for r in csv.DictReader(open(FIX, encoding='utf-8'), delimiter='\t'):
        if r['सही_कोड'].count('-') >= 2:
            out[r['प्रश्न_id']] = r['सही_कोड']
    return out
