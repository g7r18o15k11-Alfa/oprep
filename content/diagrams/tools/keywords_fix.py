"""Keyword clean-up applied at manifest build time (generic words removed, specific ones added)."""
DROP = {
    "bio-blood-components": ["रक्त"], "bio-ear": ["कान", "कर्ण"], "bio-joints": ["जोड़"], "bio-five-kingdoms": ["संघ"],
    "phy-prism-dispersion": ["लाल"], "phy-levers": ["भार"], "phy-newton-laws": ["क्रिया", "बल"], "phy-si-units": ["मीटर"],
    "phy-temperature-scales": ["ताप"], "phy-solar-system": ["ग्रह"], "chem-states-of-matter": ["द्रव", "गैस"],
    "chem-periodic-table-20": ["समूह"], "chem-atom-structure": ["कोश"], "chem-reactivity-series": ["सक्रिय"],
    "chem-common-names-formulae": ["सूत्र"], "geo-earth-interior": ["सीमा"],
    "pol-three-organs": ["संसद", "राष्ट्रपति", "सर्वोच्च न्यायालय", "राज्यपाल", "उच्च न्यायालय"],
    "pol-parliament-structure": ["अध्यक्ष"], "pol-constitution-parts": ["भाग", "अनुच्छेद"],
    "pol-seventh-schedule-lists": ["शिक्षा", "वन", "पुलिस"], "pol-judiciary-writs": ["रिट"], "pol-president-election": ["निर्वाचन"],
    "his-magadha-dynasties": ["पाल", "नंद", "गुप्त"], "math-pythagoras": ["लंब", "आधार"],
    "math-area-perimeter-2d": ["वर्ग"], "math-speed-distance-time": ["समय", "नाव"], "math-simple-compound-interest": ["अंतर"],
    "rea-direction-compass": ["उत्तर", "दक्षिण", "पूर्व", "पश्चिम", "चलता है"], "rea-venn-diagrams": ["वर्ग", "आरेख", "सम्बन्ध"],
    "rea-calendar-odd-days": ["जनवरी", "सोमवार", "रविवार", "तारीख"], "rea-dice-cube": ["विपरीत", "सतह", "टुकड़े"],
    "rea-mirror-water-image": ["दर्पण", "प्रतिबिंब", "उल्टा"], "rea-clock-angles": ["कोण"],
    "math-angles-parallel-lines": ["कोण"], "bio-diseases-pathogens": ["रोग"],
}
ADD = {
    "bio-ear": ["कान के", "कान का", "कान की", "कान में", "मध्य कर्ण", "आंतरिक कर्ण", "बाह्य कर्ण"],
    "bio-joints": ["जोड़ों"], "phy-newton-laws": ["गति का प्रथम", "गति का पहला", "गति का दूसरा", "गति का तृतीय", "गति का तीसरा"],
    "phy-solar-system": ["ग्रहों"], "chem-states-of-matter": ["द्रव अवस्था", "ठोस अवस्था", "गैसीय अवस्था"],
    "pol-constitution-parts": ["भाग IX", "भाग XVIII", "भाग V", "भाग XX"], "pol-judiciary-writs": ["रिट याचिका", "रिट जारी", "रिटें"],
    "his-magadha-dynasties": ["गुप्त वंश", "नंद वंश", "पाल वंश", "मौर्य वंश", "हर्यक वंश"],
    "math-area-perimeter-2d": ["वर्ग का", "आयत का", "वर्ग की भुजा"], "math-speed-distance-time": ["नाव की", "धारा की चाल"],
    "rea-direction-compass": ["उत्तर दिशा", "दक्षिण दिशा", "पूर्व दिशा", "पश्चिम दिशा", "की ओर मुड़", "उत्तर की ओर", "दक्षिण की ओर", "पूर्व की ओर", "पश्चिम की ओर", "मुँह", "मुंह"],
    "rea-mirror-water-image": ["पानी में", "दर्पण में"], "rea-clock-angles": ["घड़ी की सुइयों", "सुइयों के बीच", "डिग्री"],
    "math-angles-parallel-lines": ["कोणों"], "bio-diseases-pathogens": ["रोगाणु", "से होने वाला रोग", "जनित रोग"],
    "rea-dice-cube": ["पासे के", "पासा फेंक"],
}


def fix(mid, kws):
    out = [k for k in kws if k not in DROP.get(mid, [])]
    for k in ADD.get(mid, []):
        if k not in out:
            out.append(k)
    return out


def fix_subjects(mid, subs):
    out = list(subs)
    if mid.startswith(("bio-", "phy-", "chem-")) and "general_science" not in out:
        out.append("general_science")
    if mid.startswith("env-"):
        out += [s for s in ("general_science", "geography") if s not in out]
    if mid == "gk-computer-basics":
        out += ["misc"]
    if mid.startswith("his-freedom") and "bihar_gk" not in out:
        out.append("bihar_gk")
    if mid.startswith("geo-") and "general_science" not in out and mid in ("geo-water-cycle", "geo-atmosphere-layers"):
        out.append("general_science")
    return out
