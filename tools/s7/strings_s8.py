# v0.3.8 (सामाजिक हिस्सा) के s8_ पाठ — strings_hi/en.dart में जोड़ता/बदलता है। idempotent: हर बार फ़ाइल ठीक लिखने से
# पहले दोबारा पढ़ता है, सिर्फ़ इन keys को छूता है (दूसरे agent की keys नहीं)। चलाएँ: python3 -I tools/s7/strings_s8.py
import json, re, sys
HI = {
 's8_ch_rule': 'जितने चाहें संदेश भेजें · फ़ोन नंबर/लिंक और गाली अपने-आप छिपते हैं · संदेश दबाकर रखें = Report',
 's8_gr_rules': 'ग्रुप में अधिकतम 10 छात्र। पढ़ाई की बातें करें — फ़ोन नंबर और गाली अपने-आप छिपते हैं, ग़लत संदेश पर Report।',
 's8_ch_retry': 'संदेश नहीं गया — एक पल बाद फिर भेजें।',
 's8_gm_line': '@{u}: {t}',
 # "शाबाश" → "बहुत बढ़िया" (निदेशक, मेरे हिस्से के popup/पंक्तियाँ)
 'lb_top_you': 'तुम सबसे ऊपर हो — बहुत बढ़िया! बढ़त बनाए रखो।',
 'lv_after_game': 'बहुत बढ़िया! किसी दोस्त के साथ इसी विषय का लाइव मैच खेलें?',
}
EN = {
 's8_ch_rule': 'Send as many messages as you like · phone numbers/links and abuse are hidden automatically · long-press a message = Report',
 's8_gr_rules': 'Up to 10 students per group. Talk about studies — phone numbers and abuse are hidden automatically; Report a wrong message.',
 's8_ch_retry': 'The message was not sent — try again in a moment.',
 's8_gm_line': '@{u}: {t}',
}
assert set(HI) - {'lb_top_you', 'lv_after_game'} == set(EN), set(HI) ^ set(EN)

def esc(v):
    return v.replace('\\', '\\\\').replace("'", "\\'")

def apply(path, d):
    src = open(path, encoding='utf-8').read()  # लिखने से ठीक पहले पढ़ें (दूसरा agent भी लिखता है)
    for k, v in d.items():
        line = f"  '{k}': '{esc(v)}',"
        pat = re.compile(r"^  '" + re.escape(k) + r"': '(?:[^'\\]|\\.)*',$", re.M)
        if pat.search(src):
            src = pat.sub(lambda m: line, src, count=1)
        else:
            i = src.rstrip().rfind('};')
            src = src[:i] + line + '\n' + src[i:]
    open(path, 'w', encoding='utf-8').write(src)

root = sys.argv[1] if len(sys.argv) > 1 else 'app/lib/core'
apply(f'{root}/strings_hi.dart', HI)
apply(f'{root}/strings_en.dart', EN)
print(len(HI), 'keys')
