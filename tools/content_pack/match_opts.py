"""सुमेलन के विकल्प-कूट एक ही रूप में: "A 2 b 1 c 4 d 3" → "a-2, b-1, c-4, d-3"; "a = 3, b = 1" → "a-3, b-1";
"a b c d 3 4 2 1" → "3 4 2 1"।

केवल लिखावट बदलती है, जोड़ी नहीं। जो विकल्प पहले से साफ़ है या कूट नहीं है ("इनमें से कोई नहीं"), वह जैसा है वैसा रहता है।
"""
import re

_R = r'(?:[1-9]|i{1,3}|iv|vi{0,3}|I{1,3}|IV|VI{0,3})'
_PAIR = re.compile(r'(?<![A-Za-z0-9])\(?(iv|vi{0,3}|i{1,3}|[A-Ha-h])\)?\s*[-–—=]?\s*\(?(' + _R + r')\)?(?![A-Za-z0-9])')
_CLEAN = re.compile(r'^\(?[A-Ha-h]\)?\s*[-–—→:]\s*\(?' + _R + r'\)?')
_HEAD = re.compile(r'^\(?a\)?\s+\(?b\)?\s+\(?c\)?(?:\s+\(?d\)?)?(?:\s+\(?e\)?)?\s+((?:\(?' + _R + r'\)?[\s,]*){3,5})$', re.I)


# किताब में सूची-I अक्षरों की है पर कूट उलटी ओर से लिखा ("iii-B i-C ii-A"): वही जोड़ियाँ सूची-I के क्रम में
FLIP = {
    ('i-B ii-C iii-A', 'i-C ii-B iii-A', 'iii-B i-C ii-A', 'i-C ii-B iii-A'):
        ['A-iii, B-i, C-ii', 'A-iii, B-ii, C-i', 'A-ii, B-iii, C-i', 'A-iii, B-ii, C-i'],
}

# स्कैन की चूक: "iii" की जगह "iji"; शहर का नाम संस्था के नाम के बीच (English विकल्प में क्रम सही है)
TYPO = {
    'a-ii, b-i, c-iji, d-iv': 'a-ii, b-i, c-iii, d-iv',
    'केंद्रीय भवन-निर्माण रूड़की अनुसंधान संस्थान': 'केंद्रीय भवन-निर्माण अनुसंधान संस्थान, रूड़की',
    'केंद्रीय शुष्क क्षेत्र जोधपुर अनुसंधान संस्थान': 'केंद्रीय शुष्क क्षेत्र अनुसंधान संस्थान, जोधपुर',
    'केंद्रीय औषध कानपुर अनुसंधान संस्थान': 'केंद्रीय औषध अनुसंधान संस्थान, कानपुर',
    'केंद्रीय खनन व ईंधन धनबाद अनुसंधान संस्थान': 'केंद्रीय खनन व ईंधन अनुसंधान संस्थान, धनबाद',
}


def _one(o, lower):
    o = TYPO.get(o, o)
    m = _HEAD.match(o.strip())
    if m:
        return m.group(1).strip()
    p = _PAIR.findall(o)
    if len(p) < 2 or _PAIR.sub('', o).strip(' ,;'):
        return o
    letters = [a for a, _ in p]
    roman = letters == ['i', 'ii', 'iii', 'iv', 'v', 'vi'][:len(p)]
    if not roman and [a.lower() for a in letters] != list('abcdefgh')[:len(p)]:
        return o
    if roman and re.search('[-–—:→]', o):
        return o
    mixed = not roman and len({a.islower() for a in letters}) > 1
    if _CLEAN.match(o.strip()) and not mixed:
        return o
    low = any(b.isalpha() and b.islower() for _, b in p)  # "(a) iii … (d) IV"
    return ', '.join(f'{a.lower() if lower else a}-{b.lower() if low else b}' for a, b in p)


def nopt(options):
    if not options:
        return options
    if tuple(options) in FLIP:
        return list(FLIP[tuple(options)])
    lower = any(re.search(r'(?<![A-Za-z])[b-h](?![A-Za-z])', o) for o in options)
    return [_one(o, lower) for o in options]
