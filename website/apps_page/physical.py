#!/usr/bin/env python3
"""ALFA Physical का डाउनलोड पन्ना: python3 physical.py → out/physical/physical.html
ढाँचा out/gurukul/gurukul.html से (पहले gurukul.py)। संस्करण/आकार/हैश/चित्र apps.json के id=physical से।
पाठ का स्रोत: physical_app/store/विवरण.md ("न लिखें" वाला हिस्सा मानें)।"""
import json, re
from pathlib import Path
from urllib.parse import quote
H = Path(__file__).resolve().parent
A = next(a for a in json.loads((H/'apps.json').read_text())['apps'] if a['id'] == 'physical')
s = (H/'out/gurukul/gurukul.html').read_text()
MB = round(A['bytes']/1e6)
NEW = ['शुरुआत से पूरी दौड़ तक एक ही पन्ना: परीक्षा, लक्ष्य और घड़ी', 'चार घड़ियाँ: सुई वाली, डिजिटल, ट्रैक और रेसिंग', '3-2-1 की गिनती, गन की आवाज़ और दौड़ पूरी होने की आवाज़']
ic = lambda p: f'<svg class="i" viewBox="0 0 24 24" aria-hidden="true">{p}</svg>'
DOWN = ic('<path d="M12 4v11M7 11l5 5 5-5M5 20h14"/>')
CHAT = ic('<path d="M4 5h16v11H9l-5 4z"/>')
btn = lambda l: f'<a class="ap-dl" data-dl href="{A["url"]}" rel="noopener">{l}</a>'
FEAT = [
 ('<path d="M4 10v4h4l6 5V5L8 10zM17 9a4 4 0 0 1 0 6"/>', 'बोलने वाला कोच', 'हर 200 मीटर पर समय, अनुमानित अंक और सलाह, सीधे कान में।'),
 ('<path d="M4 20V10M10 20V4M16 20v-7M21 20H3"/>', 'दौड़ते समय अनुमानित अंक', 'इस रफ़्तार से कितने में पहुँचेंगे और कितने अंक बनेंगे। तेज़, ठीक या धीमे का रंगीन इशारा साथ में।'),
 ('<circle cx="12" cy="13" r="8"/><path d="M12 13V9M10 2h4"/>', 'चार घड़ियाँ', 'सुई वाली, डिजिटल, ट्रैक और रेसिंग। शुरुआत 3-2-1 की गिनती और गन की आवाज़ से।'),
 ('<rect x="3" y="6" width="18" height="12" rx="6"/><rect x="8" y="10" width="8" height="4" rx="2"/>', '400 मीटर ट्रैक पर चक्कर', 'चक्कर अपने-आप गिने जाते हैं। दौड़ते समय कोई बटन नहीं दबाना पड़ता।'),
 ('<path d="M5 21V5l7-2 7 2v16M9 21v-5h6v5M9 9h6"/>', 'कूद और गोला भी', 'ऊँची कूद, लंबी कूद और गोला फेंक के अंक, ग्राफ़, फ़ोटो डायरी और BMI।'),
 ('<circle cx="6" cy="12" r="2.500"/><circle cx="18" cy="6" r="2.500"/><circle cx="18" cy="18" r="2.500"/><path d="M8.200 11l7.600-4M8.200 13l7.600 4"/>', 'रिपोर्ट शेयर करें', 'दौड़ का नतीजा और प्रगति रिपोर्ट, चित्र या PDF में।'),
]
EXAMS = ['बिहार पुलिस सिपाही', 'बिहार दारोगा', 'होमगार्ड', 'SSC GD', 'अग्निवीर GD']
FAQ = [
 ('“परख संस्करण” का क्या मतलब है?', 'ऐप नया है और मैदान में अलग-अलग फ़ोन पर अभी परखा जा रहा है। दूरी, चक्कर या आवाज़ में गड़बड़ दिखे तो WhatsApp पर बताएँ, अगले संस्करण में सुधरेगी।'),
 ('क्या ये अंक असली भर्ती में माने जाएँगे?', 'नहीं। अंक अभ्यास का अनुमान हैं, सरकारी नतीजा नहीं। असली अंक भर्ती बोर्ड की नाप से ही बनते हैं।'),
 ('दूरी कितनी सही नापता है?', 'नाप फ़ोन के GPS से होती है, इसलिए समय में कुछ सेकंड का फ़र्क़ हो सकता है। खुले मैदान में दौड़ें और ऊपर GPS हरा होने पर शुरू करें।'),
 ('क्या login या इंटरनेट चाहिए?', 'नहीं। डाउनलोड के बाद ऐप बिना login और बिना इंटरनेट चलता है। आपका सारा रिकॉर्ड आपके फ़ोन में ही रहता है।'),
 ('ऐप कौन-सी अनुमति माँगता है?', 'दो: लोकेशन, दौड़ नापने के लिए; और सूचना, दौड़ चलते समय दिखाने के लिए।'),
 ('इंस्टॉल नहीं हो रहा, क्या करें?', f'देखें कि फ़ाइल पूरी ({MB} MB) उतरी है, फ़ोन में जगह ख़ाली है और फ़ोन Android {A["minAndroid"]} या उससे नया है। फिर फ़ाइल दोबारा उतारें। तब भी न हो तो स्क्रीनशॉट WhatsApp पर भेजें।'),
 ('क्या iPhone पर चलेगा?', 'नहीं, अभी केवल Android फ़ोन पर।'),
]
WA = 'https://wa.me/919955150786?text=' + quote('ALFA Physical ऐप में मदद चाहिए।')
li = ''.join(f'<li><button type="button" data-z="{i}"><img src="{u}" width="540" height="1200" alt="{alt}"{"" if i < 3 else " loading=lazy"}><b>{t}</b></button></li>' for i, (u, t, alt) in enumerate(A['shots']))
MAIN = f'''<main class="ap">
<div class="ap-hero"><div class="w">
  <div class="ap-id"><img src="{A['icon']}" width="104" height="104" alt="ALFA Physical का चिह्न">
    <div><h1 class="hi">ALFA Physical</h1><p>दौड़, कूद और गोला, भर्ती के मानक से</p><p><a href="/index.html">ALFA ACADEMY</a></p></div></div>
  <div class="ap-act">
    <ul class="ap-facts"><li><b>₹0</b>मुफ़्त</li><li><b>{MB} MB</b>डाउनलोड</li><li><b>{A['minAndroid']}+</b>Android</li><li><b>बिना</b>login, नेट</li></ul>
    {btn(DOWN + 'डाउनलोड करें')}
    <p class="ap-sub"><b>संस्करण {A['version']} (परख संस्करण)</b> · {A['date']}</p>
    <div class="ap-msg" id="msg" role="status" hidden></div>
  </div>
</div></div>
<section class="ap-shots" aria-label="ऐप की तस्वीरें"><ul class="ap-row gk" id="row" tabindex="0">{li}</ul>
  <div class="ap-nav"><button type="button" data-go="-1" aria-label="पिछली तस्वीरें">‹</button><button type="button" data-go="1" aria-label="अगली तस्वीरें">›</button></div></section>
<div class="w ap-main">
<section class="ap-sec"><h2>दौड़ते-दौड़ते पता चले, कितने अंक बनेंगे</h2><p>अपनी परीक्षा और लक्ष्य चुनिए, फिर दौड़ शुरू कीजिए। कोच बोलकर बताता है कि इस रफ़्तार से आप कितने समय में पहुँचेंगे और लक्ष्य के लिए कितना तेज़ होना है।</p></section>
<section class="ap-sec"><h2>किन परीक्षाओं के मानक हैं</h2><ul class="ap-ex">{''.join(f'<li>{e}</li>' for e in EXAMS)}</ul></section>
<section class="ap-sec"><h2>ऐप में क्या मिलेगा</h2><ul class="ap-feat">{''.join(f'<li><span>{ic(p)}</span><div><b>{t}</b><p>{d}</p></div></li>' for p, t, d in FEAT)}</ul>
<p class="ap-warn" style="margin-top:1.1rem"><b>अंक अभ्यास का अनुमान हैं, सरकारी नतीजा नहीं।</b> फ़ोन के GPS की नाप में कुछ सेकंड का फ़र्क़ हो सकता है।</p></section>

<section class="ap-sec" id="install"><h2>इंस्टॉल कैसे करें</h2>
<ol class="ap-steps">
  <li><b class="t">ऊपर वाला डाउनलोड बटन दबाएँ</b><p>Chrome पूछे तो “फिर भी डाउनलोड करें” चुनें। वेबसाइट से आने वाली हर APK फ़ाइल पर Chrome यह पूछ सकता है।</p></li>
  <li><b class="t">फ़ाइल खोलकर इंस्टॉल करें</b><p>नीचे आए “खोलें / Open” को छुएँ, या Files ऐप › Downloads में {A['file']} छुएँ। पहली बार फ़ोन अनुमति माँगे तो यह स्विच चालू करके वापस आएँ।</p>
    <div class="ap-ui sw"><div>इस स्रोत से अनुमति दें<small>Allow from this source</small></div><u></u></div></li>
  <li><b class="t">Play Protect पूछे तो जाँच होने दें</b><p>“ऐप स्कैन करें / Scan app” चुनें, जाँच पूरी होने पर इंस्टॉल करें।</p></li>
  <li><b class="t">लोकेशन और सूचना की अनुमति दें</b><p>लोकेशन के बिना दौड़ की दूरी नहीं नापी जा सकती।</p></li>
  <li><b class="t">परीक्षा और लक्ष्य चुनकर दौड़ शुरू करें</b><p>खुले मैदान में रहें, GPS हरा होने दें और दौड़ते समय स्क्रीन चालू रखें।</p></li>
</ol>
<a class="ap-wa" href="{WA}" rel="noopener">{CHAT}अटक गए? WhatsApp पर पूछें</a>
<p class="ap-warn"><b>Play Protect बंद न करें।</b> वह ऐप को नुक़सानदेह बताकर रोक दे, तो ज़बरदस्ती इंस्टॉल न करें। स्क्रीनशॉट 9955150786 पर WhatsApp करें। ऐप केवल <b>alfaacademy.in</b> से लें, किसी की भेजी APK फ़ाइल न खोलें।</p></section>

<section class="ap-sec"><h2>संस्करण {A['version']} में नया</h2><p style="color:#5a5a5a;margin-bottom:.4rem">{A['date']}</p>
<ul class="ap-list">{''.join(f'<li>{n}</li>' for n in NEW)}</ul>
<p style="margin-top:.7rem">नया संस्करण भी इसी पन्ने पर आएगा। पुराने के ऊपर ही इंस्टॉल करें। ऐप हटाने पर आपका रिकॉर्ड भी मिट जाएगा।</p></section>

<section class="ap-sec"><h2>अक्सर पूछे जाने वाले सवाल</h2>
{''.join(f'<details><summary>{q}</summary><p>{a}</p></details>' for q, a in FAQ)}
<details><summary>असली फ़ाइल की पहचान</summary><p>नाम: {A['file']}<br>आकार: {A['bytes']:,} bytes<br>Package: <code>{A['package']}</code><br>SHA-256: <code>{A['sha256']}</code></p></details></section>
<p class="ap-end">लिखित परीक्षा की तैयारी के लिए <a href="/oprep">OPrep ऐप</a> · <a href="/privacy.html">निजता</a> · <a href="/contact-us.html">संपर्क</a></p>
</div>
<div class="ap-bar" id="bar"><b>ALFA Physical<small>संस्करण {A['version']} · {MB} MB</small></b>{btn('डाउनलोड')}</div>
<dialog class="ap-zoom" id="zoom" aria-label="ऐप की तस्वीर"><img alt="" width="540" height="1200"><p></p><div><button type="button" data-s="-1">पिछली</button><button type="button" data-x>बंद करें</button><button type="button" data-s="1">अगली</button></div></dialog>
</main>'''
TITLE = 'ALFA Physical ऐप | दौड़, कूद और गोला की तैयारी | ALFA ACADEMY'
DESC = 'ALFA Physical: भर्ती के फ़िज़िकल टेस्ट की तैयारी, आपकी परीक्षा के मानक से। बोलने वाला कोच, दौड़ते समय अनुमानित अंक, कूद और गोला। मुफ़्त, बिना login।'
def sub(p, r, fl=0):
    global s
    s, n = re.subn(p, r, s, count=1, flags=fl); assert n == 1, p
sub(r'<title>.*?</title>', lambda m: f'<title>{TITLE}</title>')
sub(r'(<meta name="description" content=")[^"]*', lambda m: m[1]+DESC)
sub(r'(<meta property="og:title" content=")[^"]*', lambda m: m[1]+TITLE)
s = re.sub(r'(<meta property="og:description" content=")[^"]*', lambda m: m[1]+DESC, s)
s = s.replace('https://www.alfaacademy.in/gurukul"', 'https://www.alfaacademy.in/physical"')
LD = {"@context": "https://schema.org", "@type": "MobileApplication", "name": "ALFA Physical", "operatingSystem": f"Android {A['minAndroid']}+", "applicationCategory": "HealthApplication", "softwareVersion": A['version'], "datePublished": A['dateISO'], "fileSize": f"{MB}MB", "offers": {"@type": "Offer", "price": "0", "priceCurrency": "INR"}, "author": {"@type": "Organization", "name": "ALFA ACADEMY", "url": "https://www.alfaacademy.in"}}
sub(r'<script type="application/ld\+json">.*?</script>', lambda m: f'<script type="application/ld+json">{json.dumps(LD, ensure_ascii=False)}</script>', re.S)
sub(r'<main.*?</main>', lambda m: MAIN, re.S)
s = s.replace('गुरुकुल अभी केवल Android फ़ोन पर चलता है', 'ALFA Physical अभी केवल Android फ़ोन पर चलता है')
s = s.replace('<a href="/gurukul" aria-current="page">', '<a href="/gurukul">')
P = '<a href="/physical" aria-current="page">'
s = s.replace('<a href="/physical">', P)
s = s.replace('6 कदम देखें', '5 कदम देखें')
assert s.count(P) == 2, s.count(P)
assert 'Gurukul-' not in s and '@gmail' not in s
O = H/'out/physical'; O.mkdir(parents=True, exist_ok=True)
(O/'physical.html').write_text(s); print(len(s), A['version'], len(A['shots']))
