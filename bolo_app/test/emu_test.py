"""असली Android emulator पर पूरी जाँच (नक़ली Google)। हर जाँच PASS/FAIL, चित्र out/ में। FLAG_SECURE वाले मुख्य पन्ने का चित्र काला आता है।"""
import json, re, subprocess, sys, time, urllib.parse, urllib.request
PKG, OUT = "in.alfaacademy.bolo", sys.argv[1]; IME = f"{PKG}/.BoloIme"; K1, K2 = "AIzaTESTniji000000000000000001", "AIzaTESTmuft000000000000000002"
log = open(f"{OUT}/log.txt", "w"); fails = 0
def say(*a): s = " ".join(map(str, a)); print(s, flush=True); log.write(s + "\n"); log.flush()
def adb(*a):
    try: return subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=60).stdout.strip()
    except subprocess.TimeoutExpired: say("  (adb अटका)", a[:3]); return ""
def sh(c): return adb("shell", c)
def srv(**k): return json.load(urllib.request.urlopen("http://127.0.0.1:8793/set?" + urllib.parse.urlencode(k)))
def rx(**k): r = sh(f"am broadcast -n {PKG}/.TestRx " + " ".join(f"--es {a} '{b}'" for a, b in k.items())); m = re.search(r'data="(.*)"', r, re.S); return m[1] if m else r
def check(n, ok, extra=""):
    global fails; fails += not ok; say("PASS" if ok else "FAIL", n, extra if not ok else "")
    if not ok:
        shot(f"FAIL_{fails}"); w = sh("dumpsys window windows")
        say("   ·", re.findall(r"mWakefulness=\w+", sh("dumpsys power"))[:1], re.findall(r"mCurrentFocus=.*", sh("dumpsys window displays"))[:2], [re.sub(r"\s+", " ", x) for x in re.findall(r"Window #\d+ Window\{\S+ u0 InputMethod\}[\s\S]*?Frames: ([^\n]*)", w)][:1], [x[:1] + x[2:] for x in ime_nodes()][:3])
    return ok
def ime_nodes():
    r = []
    for x in rx(dump="1").split("|"):
        p = x.rsplit("~", 2)
        if len(p) == 3 and re.fullmatch(r"[-\d,]+", p[2]): r.append((p[0], p[1], list(map(int, p[2].split(",")))))
    return r
def nodes():
    for _ in range(3):
        if "dumped" in sh("uiautomator dump /sdcard/u.xml"):
            r = []
            for m in re.finditer(r"<node [^>]*>", adb("exec-out", "cat", "/sdcard/u.xml")):
                g = dict(re.findall(r'([\w-]+)="([^"]*)"', m[0])); r.append((g.get("text", ""), g.get("content-desc", ""), list(map(int, re.findall(r"-?\d+", g.get("bounds", "0 0 0 0"))))))
            return r
        time.sleep(.7)
    return []
def find(s, t=8, src=ime_nodes):
    e = time.time() + t
    while True:
        n = [x for x in src() if s in x[0] or s in x[1]]
        if n or time.time() > e: return n
        time.sleep(.4)
def tap(s, t=8, src=ime_nodes):
    n = find(s, t, src)
    if not n: say("  (नहीं मिला:", s, ")"); return False
    a, b, c, d = sorted(n, key=lambda x: x[0] != s and x[1] != s)[0][2];      # संदेश में वही शब्द हों तो भी बटन ही
    sh(f"input tap {(a+c)//2} {(b+d)//2}"); time.sleep(.7); return True
def app(s, t=8): return find(s, t, nodes)
def shot(n): subprocess.run(f"adb exec-out screencap -p > {OUT}/{n}.png", shell=True, timeout=60)
def val(d): n = app(d, 4); return n[0][0] if n else None
def now(): return sh("settings get secure default_input_method")
def main(): sh(f"am start -n {PKG}/.MainActivity"); time.sleep(2)
def other(b="PLAIN"): sh("input keyevent 3"); sh("am force-stop com.none"); sh(f"am start -f 0x10008000 -n {PKG}/.TestActivity"); time.sleep(2); tap(b, src=nodes); time.sleep(.8)
def bolo(): sh(f"ime set {OLD}"); time.sleep(1); sh(f"ime set {IME}")
def scroll_to(s):
    for _ in range(12):
        n = [x for x in nodes() if s in x[0] or s in x[1]]
        if n and n[0][2][3] - n[0][2][1] > 20 and n[0][2][3] < HH - 60: return True
        sh(f"input swipe {W//2} {int(HH*.7)} {W//2} {int(HH*.45)} 400"); time.sleep(.6)
    return False

API = int(sh("getprop ro.build.version.sdk")); W, HH = map(int, re.findall(r"(\d+)x(\d+)", sh("wm size"))[-1]); OLD = now(); srv(); say("Android", sh("getprop ro.build.version.release"), W, HH, OLD)
sh("settings put secure show_ime_with_hard_keyboard 1; svc power stayon true; settings put system screen_off_timeout 1800000; wm dismiss-keyguard")
# 0 emulator को जमने दो: अपना launcher अटका हो तो उसका संदेश हटाओ
for _ in range(12):
    sh("input keyevent 3"); time.sleep(5); f = sh("dumpsys window displays | grep mCurrentFocus")
    if "Not Responding" in f: tap("Wait", 2, nodes)
    elif "auncher" in f: calm = locals().get("calm", 0) + 1
    if locals().get("calm", 0) >= 3: break
# 1 पहली बार: अनुमति, कीबोर्ड, चाबी (Android 10 के सवाल में भी Allow शब्द है, इसलिए बटन पूरा मिलाकर)
main(); check("शुरू में माइक की अनुमति माँगता है", app("1. माइक की अनुमति दें", 20)); rx(base="http://10.0.2.2:8793/models/")
sh(f"ime enable {IME}"); other(); bolo(); check("अनुमति बिना साफ़ संदेश", find("माइक की अनुमति नहीं")); shot("01_anumati")
main(); tap("1. माइक की अनुमति दें", src=nodes); time.sleep(1); shot("02_android_poochhta"); tap("While using", 6, nodes) or tap("Allow", 4, lambda: [x for x in nodes() if x[0].lower() == "allow"]); check("अनुमति मिली", app("✓ माइक की अनुमति है")); sh(f"pm grant {PKG} android.permission.RECORD_AUDIO"); check("कीबोर्ड चालू का निशान", app("✓ कीबोर्ड चालू है"))
other(); bolo(); check("चाबी बिना साफ़ संदेश", find("निजी चाबी अभी नहीं डली")); shot("03_chabi_nahi"); check("चाबी बिना कुछ नहीं भेजा", srv()["ears"] == 0)
sh(f"ime set {OLD}"); main(); scroll_to("निजी चाबी सहेजें"); tap("निजी चाबी का बॉक्स", src=nodes); sh("input text 'AIzaTESTGALAT00000000000000000'"); time.sleep(1); KHULA = "mInputShown=true" in sh("dumpsys input_method") and bool(app("निजी चाबी का बॉक्स", 2)) and bool(app("निजी चाबी सहेजें", 2)); say("  कीबोर्ड:", re.findall(r"mInputShown=\w+", sh("dumpsys input_method"))[:1], [x for x in nodes() if "चाबी" in x[1]]); tap("निजी चाबी सहेजें", src=nodes); check("ग़लत चाबी नहीं सहेजी", app("नहीं मानी") and "own= " in rx())
main(); sh(f"am force-stop {PKG}"); main(); rx(base="http://10.0.2.2:8793/models/"); scroll_to("निजी चाबी सहेजें"); tap("निजी चाबी का बॉक्स", src=nodes); sh(f"input text '{K1}'"); tap("निजी चाबी सहेजें", src=nodes); check("सही चाबी सहेजी, केवल आख़िरी 4 दिखे", app("…0001") and not [x for x in nodes() if K1 in x[0]])
check("कीबोर्ड खुला हो तब भी चाबी का बॉक्स और बटन दिखते हैं", KHULA)
if "own= " in rx(): rx(own=K1)       # यहाँ चूके तो भी आगे की जाँचें अर्थ रखें
r = rx(); check("चाबी फ़ोन में खुली नहीं पड़ी", f"own={K1}" in r and "khula=false" in r, r)
# 2 असली माइक (emulator में आवाज़ नहीं): कीबोर्ड से माइक खुलता है और चुप्पी पर कुछ नहीं जाता
def ready(): sh(f"ime enable {IME}"); rx(base="http://10.0.2.2:8793/models/", pcm="bolo.pcm")
rx(pcm="mic"); other(); bolo(); check("कीबोर्ड चुनते ही सुनना शुरू", find("हो गया, लिखो")); time.sleep(5); shot("04_sun_raha"); tap("हो गया, लिखो"); check("चुप्पी: कुछ नहीं भेजा, माइक चला", find("साफ़ आवाज़ नहीं आई") and srv()["ears"] == 0, [x[0] for x in ime_nodes()]); shot("05_chuppi")
# 3 पूरा रास्ता: बोली → साफ़ पाठ → पिछला कीबोर्ड
ready(); tap("फिर बोलें"); check("बोली पर लकीरें और समय", [1 for _ in range(12) if re.search(r"\b0:0[2-9]", " ".join(x[0] for x in ime_nodes())) or time.sleep(.4)]); shot("06_bolte_hue"); time.sleep(2); t0 = time.time(); tap("हो गया, लिखो"); time.sleep(2.5); s = srv()
check("साफ़ पाठ बॉक्स में लगा", val("PLAIN") == "मीटिंग 5 बजे रखो।", val("PLAIN")); check("पिछला कीबोर्ड अपने-आप लौटा", now() == OLD, now()); shot("07_lag_gaya")
check("आवाज़ AAC, चाबी केवल header में", s["mime"] == "audio/aac" and s["bytes"] > 8000 and s["key"] == K1 and not s["url_key"], s); check("मेरे शब्द साथ गए", "OPrep" in s["words"] and "दरोगा" in s["words"] and "=" not in s["words"], s["words"])
r = rx(); check("ख़र्च जुड़ा", 0.2 < float(re.search(r"rs=([\d.]+)", r)[1]) < .3 and "n=1" in r, r)
subprocess.run(f"cp {OUT}/aayi.aac {OUT}/emu_aac_{API}.aac", shell=True)
bolo(); find("हो गया, लिखो"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(2.5); check("दूसरी बार बीच में खाली जगह", val("PLAIN") == "मीटिंग 5 बजे रखो। मीटिंग 5 बजे रखो।", val("PLAIN"))
# 4 लौटना बंद: लिखा दिखे, हटे, और बोलें
rx(home="0"); other(); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); check("लिखा हुआ दिखा", find("लिख दिया:")); shot("08_likh_diya"); tap("हटाओ"); check("हटाओ पर बॉक्स ख़ाली", val("PLAIN") in ("", None), val("PLAIN")); rx(home="1")
# 5 रद्द
n = srv()["ears"]; tap("बोलना शुरू करें"); find("हो गया"); time.sleep(2); tap("रद्द"); time.sleep(1); check("रद्द पर कुछ नहीं भेजा", srv()["ears"] == n and find("छूकर बोलें"))
srv(wait=6); tap("बोलना शुरू करें"); time.sleep(3); tap("हो गया, लिखो"); check("काम चलता दिखा", find("समझकर लिख रहा", 3)); shot("09_kaam"); tap("रद्द करें"); time.sleep(7); check("रद्द के बाद देर का जवाब नहीं लगा", val("PLAIN") in ("", None), val("PLAIN"))
# 6 लिखते समय बॉक्स बदला
tap("बोलना शुरू करें"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(.5); tap("LINE", src=nodes); check("बॉक्स बदला: पूछता है, ख़ुद नहीं लगाता", find("बॉक्स बदल गया", 12) and val("LINE") in ("", None)); shot("10_box_badla"); srv(wait=0, heard="पहली बात\n\nदूसरी बात यह रही", pen="x"); tap("यहाँ लगाएँ"); time.sleep(1); check("यहाँ लगाएँ पर लगा", val("LINE") == "मीटिंग 5 बजे रखो।", val("LINE"))
# 7 सफ़ाई न हो पाए / मनगढ़ंत: सुना हुआ ही लगे, नई पंक्ति एक-पंक्ति वाले बॉक्स में न जाए
other("LINE"); srv(pen="यह बिल्कुल अलग बात है जो किसी ने बोली ही नहीं थी, AI ने अपने मन से एक लंबा जवाब बना दिया है और लिखता गया"); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); check("मनगढ़ंत रुका, सुना हुआ लगा", find("साफ़ नहीं हो पाया") and val("LINE") == "पहली बात दूसरी बात यह रही", val("LINE")); shot("11_kachcha")
srv(pen_err=503, heard="कल सुबह सात बजे दौड़ है"); other(); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); check("सफ़ाई वाला AI बंद: बोला हुआ फिर भी लगा", find("साफ़ नहीं हो पाया") and val("PLAIN") == "कल सुबह सात बजे दौड़ है", val("PLAIN")); srv(pen_err=0, pen="मीटिंग 5 बजे रखो।", heard="मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो")
# 8 गड़बड़ियाँ: आवाज़ बची रहे
def fail_case(name, want, **k):
    srv(**k); other(); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); ok = check(name, find(want)); srv(ear_err=0, ear_msg=""); return ok
fail_case("Google व्यस्त", "व्यस्त है", ear_err=503); shot("12_vyast"); tap("फिर भेजें"); time.sleep(2.5); check("फिर भेजने पर वही आवाज़ लिखी", val("PLAIN") == "मीटिंग 5 बजे रखो।", val("PLAIN"))
fail_case("निजी जगह पर मुफ़्त चाबी पकड़ी", "मुफ़्त project", ear_err=429, ear_msg="generate_content_free_tier_requests"); fail_case("बैलेंस ख़त्म", "बैलेंस ख़त्म", ear_err=402)
srv(heard=""); n = srv()["pens"]; other(); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); check("AI को कुछ न सुनाई दे तो कुछ नहीं लिखता", find("समझ नहीं आई") and val("PLAIN") in ("", None) and srv()["pens"] == n); srv(heard="ठीक है।"); tap("फिर बोलें"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(2); check("छोटी बात पर दूसरी AI कॉल नहीं", val("PLAIN") == "ठीक है।" and srv()["pens"] == n, val("PLAIN")); srv(heard="मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो")
sh("svc wifi disable; svc data disable"); time.sleep(3); other(); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); check("इंटरनेट बंद: आवाज़ बची", find("इंटरनेट नहीं मिला", 20)); shot("13_net"); sh("svc wifi enable; svc data enable"); time.sleep(8); tap("फिर भेजें"); time.sleep(3); check("इंटरनेट लौटने पर वही लिखा", val("PLAIN") == "मीटिंग 5 बजे रखो।" or bool(find("फिर भेजें", 1) and tap("फिर भेजें") and (time.sleep(6) or val("PLAIN") == "मीटिंग 5 बजे रखो।")), val("PLAIN"))
# 9 ख़र्च-सीमा, दो चाबियाँ
rx(rs="99.99"); n = srv()["ears"]; other(); bolo(); check("सीमा पर रुका", find("ख़र्च-सीमा पूरी") or (find("हो गया", 2) and not time.sleep(3) and tap("हो गया") and find("ख़र्च-सीमा पूरी"))); check("सीमा पर कुछ नहीं भेजा", srv()["ears"] == n); shot("14_seema")
rx(rs="1"); tap("निजी चाबी"); check("मुफ़्त चाबी न हो तो बताता है", find("मुफ़्त चाबी अभी नहीं")); rx(free=K2); other(); bolo(); find("हो गया"); tap("रद्द"); check("हर बार निजी चाबी से खुलता है", find("🔒 निजी चाबी")); tap("निजी चाबी"); check("मुफ़्त पर साफ़ चेतावनी", find("Google देख सकता है")); shot("15_muft"); tap("बोलना शुरू करें"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(2.5); r = rx(); check("मुफ़्त चाबी से गया, रुपये नहीं जुड़े", srv()["key"] == K2 and "rs=1.0 " in r and "free=1" in r, r)
# 10 पासवर्ड, छिपना, वेब, दोबारा बॉक्स पर
n = srv()["ears"]; other("SECRET"); bolo(); check("पासवर्ड बॉक्स में माइक बंद", find("पासवर्ड का बॉक्स") and not find("हो गया", 1)); shot("16_password")
other(); bolo(); find("हो गया"); time.sleep(3); sh("input keyevent 4"); time.sleep(1.5); mic = sh("dumpsys audio | grep -c 'pack:in.alfaacademy.bolo.*active'"); tap("PLAIN", src=nodes); check("छिपते ही रुका, भेजा नहीं, पूछता है", find("भेजी नहीं गई") and srv()["ears"] == n); shot("17_chhipa"); tap("अब लिखो"); time.sleep(2.5); check("पूछकर वही लिखा", val("PLAIN") == "मीटिंग 5 बजे रखो।", val("PLAIN"))
other(); b = find("SECRET", src=nodes)[0][2]; sh(f"input tap {W//2} {b[3]+100}"); time.sleep(1.5); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(3); shot("18_web"); check("वेब बॉक्स में लगा", app("मीटिंग 5 बजे रखो"))
# 11 अपने-आप रुकना, घुमाना
rx(hush="1", home="0"); other(); bolo(); check("चुप होते ही अपने-आप लिखा", find("लिख दिया:", 30)); rx(hush="0")
sh("settings put system accelerometer_rotation 0; settings put system user_rotation 1"); time.sleep(3); tap("PLAIN", src=nodes); time.sleep(1); shot("19_aada"); check("आड़े फ़ोन पर पैनल", find("वापस")); sh("settings put system user_rotation 0"); time.sleep(3); rx(home="1")
tap("PLAIN", src=nodes); tap("⌨ वापस"); time.sleep(1.5); check("वापस बटन", now() == OLD, now())
# 12 छोटा फ़ोन, बड़े अक्षर, डार्क
sh("wm size 720x1280; wm density 320; settings put system font_scale 1.3; cmd uimode night yes"); time.sleep(4); W, HH = 720, 1280; other(); bolo(); check("छोटे फ़ोन पर पूरा पैनल", (lambda n: n and n[0][2][3] <= HH)(find("हो गया, लिखो"))); shot("20_chhota"); time.sleep(2); srv(ear_err=503); tap("हो गया, लिखो"); find("व्यस्त"); shot("21_chhota_gadbad"); check("छोटे फ़ोन पर गड़बड़ के बटन दिखते हैं", (lambda n: n and n[0][2][3] <= HH)(find("फिर भेजें")))
srv(ear_err=0); main(); tap("ऐप के बारे में", src=nodes); check("ऐप के बारे में: संस्करण और ब्योरा", app("इस संस्करण में नया") and app("परख का भाग") and app("संस्करण 0.1.0")); shot("22_baare"); tap("वापस", src=nodes)
check("बड़े अक्षरों में ढंग तक पहुँच", scroll_to("ढाई सेकंड")); tap("वापस", 1)
f = sh(f"run-as {PKG} find . -type f"); check("आवाज़ की कोई फ़ाइल नहीं बनी", not re.search(r"\.(aac|wav|m4a|mp3|3gp|pcm)", f), f); check("log में चाबी नहीं", "AIzaTEST" not in re.sub(r".*(TestRx|Broadcast|input|adbd|shell).*", "", adb("logcat", "-d")))
c = adb("logcat", "-d", "-b", "crash"); check("कोई crash नहीं", PKG not in c, c[-1500:])
say("कुल FAIL:", fails)
