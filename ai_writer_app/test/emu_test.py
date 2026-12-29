"""असली Android emulator पर पूरी जाँच (नक़ली सर्वर)। हर जाँच PASS/FAIL, चित्र out/ में।"""
import json, re, subprocess, sys, time, urllib.request
PKG, OUT = "in.alfaacademy.aiwriter", sys.argv[1]
IME = f"{PKG}/.WriterIme"
log = open(f"{OUT}/log.txt", "w"); fails = 0


def say(*a): s = " ".join(map(str, a)); print(s, flush=True); log.write(s + "\n"); log.flush()
def adb(*a):
    try: return subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=60).stdout.strip()
    except subprocess.TimeoutExpired: say("  (adb अटका)", a[:3]); return ""
def sh(c): return adb("shell", c)
def srv(**k): return json.load(urllib.request.urlopen("http://127.0.0.1:8792/set?" + "&".join(f"{a}={b}" for a, b in k.items())))
def check(n, ok, extra=""):
    global fails; fails += not ok; say("PASS" if ok else "FAIL", n, extra if not ok else ""); return ok
def nodes():
    for _ in range(4):
        if "dumped" in sh("uiautomator dump --windows /sdcard/u.xml") or "dumped" in sh("uiautomator dump /sdcard/u.xml"):
            x = adb("exec-out", "cat", "/sdcard/u.xml"); r = []
            for m in re.finditer(r"<node [^>]*>", x):
                g = dict(re.findall(r'([\w-]+)="([^"]*)"', m[0])); b = list(map(int, re.findall(r"-?\d+", g.get("bounds", "0 0 0 0"))))
                r.append((g.get("text", ""), g.get("content-desc", ""), b, g))
            return r
        time.sleep(1)
    return []
def seen(s, t=10):
    e = time.time() + t
    while True:
        n = [x for x in nodes() if s in x[0] or s in x[1]]
        if n or time.time() > e: return n
        time.sleep(.6)
def tap(s, t=10, last=False):
    n = seen(s, t)
    if not n: say("  (नहीं मिला:", s, ")"); return False
    a, b, c, d = n[-1 if last else 0][2]; sh(f"input tap {(a+c)//2} {(b+d)//2}"); time.sleep(1); return True
def shot(n): subprocess.run(f"adb exec-out screencap -p > {OUT}/{n}.png", shell=True, timeout=60)
def val(d): n = seen(d, 4); return n[0][0] if n else None
def main(*x): sh(f"am start -n {PKG}/.MainActivity " + " ".join(x)); time.sleep(2.5)
def other(): sh(f"am start -n {PKG}/.TestActivity"); time.sleep(2)
def panel(): return bool(seen("लिखो", 6))
def scroll_to(s):
    for _ in range(9):
        n = [x for x in nodes() if s in x[0]]
        if n and n[0][2][3] - n[0][2][1] > 20: return True
        sh(f"input swipe {W//2} {int(HH*.72)} {W//2} {int(HH*.42)} 500"); time.sleep(.8)
    return False


W, HH = map(int, re.findall(r"(\d+)x(\d+)", sh("wm size"))[-1])
sh(f"am broadcast -n {PKG}/.TestRx --es base http://10.0.2.2:8792/w/v1"); sh("settings put secure show_ime_with_hard_keyboard 1")
say("Android", sh("getprop ro.build.version.release"), W, HH)
# 1 शर्तें
main(); shot("01_shart"); g = seen("शुरू करें")
check("शर्त माने बिना बटन बंद", g and [x for x in g if x[0] == "शुरू करें"][0][3].get("enabled") == "false")
tap("मेरी उम्र 18"); tap("शुरू करें", last=True); check("मुख्य पन्ना और मुफ़्त गिनती", seen("5/5 बाकी")); shot("02_mukhya")
check("चालू करने का बटन", seen("कीबोर्ड चालू करें"))
sh(f"ime enable {IME}"); sh(f"ime set {IME}"); main(); check("चालू होने पर निशान", seen("कीबोर्ड चालू है"))
# 2 दूसरे ऐप के बॉक्स में
other(); tap("PLAIN"); check("दूसरे ऐप में पैनल खुला", panel()); sh("input text 'me%skal%snahi%saunga'"); time.sleep(1); shot("03_panel")
tap("✓ सुधारो"); check("जवाब दिखा", seen("[fix] ठीक किया")); shot("04_jawab"); tap("✓ लगाएँ")
check("बॉक्स में लग गया", val("PLAIN") == "[fix] ठीक किया: me kal nahi aunga", val("PLAIN")); check("गिनती घटी", seen("4/5"))
tap("पहले जैसा"); check("पुराना पाठ वापस", val("PLAIN") == "me kal nahi aunga", val("PLAIN"))
tap("Hinglish"); tap("बेहतर करो"); check("भाषा गई", srv()["last"][1].get("lang") == "hing"); seen("[rewrite]"); tap("पीछे")
# 3 चुना हुआ हिस्सा ही
sh("input keyevent --longpress 59"); sh("input keycombination 113 29"); time.sleep(1)
# 4 रद्द, सर्वर बंद, सीमा
srv(wait=5); tap("✓ सुधारो"); check("काम चल रहा दिखा", seen("लिख रहा है", 3)); tap("रद्द करें", 2); time.sleep(6); check("रद्द के बाद पुराना जवाब नहीं आया", not seen("[fix]", 1) or val("PLAIN") and "[fix]" not in val("PLAIN")); srv(wait=0)
srv(err="ai_down"); tap("✓ सुधारो"); check("गड़बड़ पर साफ़ संदेश", seen("गिनती नहीं कटी")); shot("05_gadbad"); tap("पीछे")
srv(err="trial_over"); tap("✓ सुधारो"); check("मुफ़्त पूरा: Pro का रास्ता", seen("Pro देखें")); shot("06_poora"); srv(err="")
# 5 पासवर्ड
other(); tap("SECRET"); check("पासवर्ड बॉक्स में कुछ नहीं पढ़ता", seen("पासवर्ड का बॉक्स")); shot("07_password")
# 6 वेब का बॉक्स
if tap("WEBBOX", 4) or tap("WEB", 2):
    sh("input text 'web%stest'"); time.sleep(1); tap("✓ सुधारो"); seen("[fix]"); tap("✓ लगाएँ"); time.sleep(1); n = nodes(); check("वेब बॉक्स में लगा", any("[fix] ठीक किया: web test" in x[0] for x in n if "EditText" in x[3].get("class", "")), [x[0] for x in n if x[0]][:12]); shot("08_web")
# 7 Recent से हटाना + बैटरी सेवर: निदेशक की 7 दिसं वाली शिकायत
sh("dumpsys battery unplug"); sh("settings put global low_power 1"); main(); sh("input keyevent KEYCODE_APP_SWITCH"); time.sleep(2.5); shot("09_recent")
for _ in range(3): sh(f"input swipe {W//2} {HH//2} {W//2} 20 180"); time.sleep(1.2)
t = sh("dumpsys activity recents"); check("Recent से ऐप हट गया", f"{PKG}/.MainActivity" not in t.split("Visible recent")[0] or "* Recent" not in t)
sh("am start -a android.settings.SETTINGS"); time.sleep(2); other(); tap("PLAIN"); check("Recent से हटाने और बैटरी सेवर पर भी पैनल", panel()); shot("10_recent_baad")
pid = sh(f"pidof {PKG}"); sh(f"am crash {PKG}"); time.sleep(4); sh("input keyevent 4"); other(); tap("PLAIN"); check("ऐप गिरने के बाद Android ने फिर चलाया", panel() and sh(f"pidof {PKG}") != pid)
check("कीबोर्ड वही चुना हुआ", IME in sh("settings get secure default_input_method")); sh("settings put global low_power 0"); sh("dumpsys battery reset")
# 8 वापस बटन
tap("⌨ वापस"); time.sleep(2); check("वापस दबाने पर पिछला कीबोर्ड या सूची", IME not in sh("settings get secure default_input_method") or "InputMethod" in sh("dumpsys window windows | grep -i 'choose\\|picker\\|InputMethod' | head -5")); shot("11_wapas"); sh("input keyevent 4"); sh(f"ime set {IME}")
# 9 चुने पाठ वाला मेन्यू
sh(f"am start -n {PKG}/.TextActivity -a android.intent.action.PROCESS_TEXT -t text/plain --es android.intent.extra.PROCESS_TEXT namaste"); time.sleep(2); tap("→ English में"); check("चुने पाठ पर जवाब", seen("[tr_en] ठीक किया: namaste")); shot("12_chuna"); sh("input keyevent 4")
sh(f"am start -n {PKG}/.TextActivity -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT sandesh"); time.sleep(2); tap("↩ जवाब दो"); check("शेयर किए पाठ पर केवल कॉपी", seen("कॉपी करें") and not seen("✓ लगाएँ", 1)); sh("input keyevent 4")
# 10 भुगतान
main("--ez pay true"); check("दाम वाला हिस्सा", scroll_to("₹149")); shot("13_pro")
srv(rs=199); tap("₹149"); check("दाम बदला हो तो पन्ना नहीं खुलता", srv()["paid"] == 0); srv(rs=0); time.sleep(4)
scroll_to("₹149"); tap("₹149"); time.sleep(8); shot("14_browser"); s = srv(); check("भुगतान का पन्ना ब्राउज़र में खुला", s["paid"] == 1 or bool(re.search("chrome|browser", sh("dumpsys activity activities | grep ResumedActivity"), re.I)), s)
urllib.request.urlopen("http://127.0.0.1:8792/pay").read(); main(); check("लौटते ही Pro चालू", seen("Pro चालू", 12)); shot("15_pro_chalu")
check("रसीद की पंक्ति", scroll_to("pay_FAKE")); scroll_to("WhatsApp"); shot("16_madad")
# 11 छोटा फ़ोन, बड़े अक्षर
sh("wm size 720x1280"); sh("wm density 320"); sh("settings put system font_scale 1.3"); time.sleep(4); W, HH = 720, 1280; sh(f"am force-stop {PKG}"); main(); shot("17_chhota")
other(); tap("PLAIN"); check("छोटे फ़ोन पर पैनल", panel()); shot("18_chhota_panel"); sh("input text 'chhota'"); tap("✓ सुधारो"); check("छोटे फ़ोन पर लगाएँ दिखता है", seen("✓ लगाएँ")); shot("19_chhota_jawab")
c = adb("logcat", "-d", "-b", "crash"); check("अपने-आप कोई crash नहीं", len(re.findall(rf"Process: {PKG}", c)) <= 1, c[-1500:])
say("कुल FAIL:", fails)
