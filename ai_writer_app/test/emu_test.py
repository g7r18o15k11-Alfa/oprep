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
        if API >= 30 and "dumped" in sh("uiautomator dump --windows /sdcard/u.xml") or "dumped" in sh("uiautomator dump /sdcard/u.xml"):
            x = adb("exec-out", "cat", "/sdcard/u.xml"); r = []
            for m in re.finditer(r"<node [^>]*>", x):
                g = dict(re.findall(r'([\w-]+)="([^"]*)"', m[0])); b = list(map(int, re.findall(r"-?\d+", g.get("bounds", "0 0 0 0"))))
                r.append((g.get("text", ""), g.get("content-desc", ""), b, g))
            return r + (ime_nodes() if API < 30 else [])
        time.sleep(1)
    return ime_nodes() if API < 30 else []
def ime_nodes():
    m = re.search(r'data="(.*)"', sh(f"am broadcast -n {PKG}/.TestRx --es dump 1"), re.S); r = []
    for x in (m[1] if m else "").split("|"):
        p = x.rsplit("~", 2)
        if len(p) == 3: r.append((p[0], p[1], list(map(int, p[2].split(","))), {"text": p[0]}))
    return r
def seen(s, t=10):
    e = time.time() + t
    while True:
        n = sorted((x for x in nodes() if s in x[0] or s in x[1]), key=lambda x: s not in x[:2])   # पूरा नाम मिले तो पहले वही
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
def stop(): sh("input keyevent 3"); sh(f"am force-stop {PKG}"); time.sleep(3); sh(f"ime set {IME}"); time.sleep(1)
def panel(): return bool(seen("लिखो", 6))
def scroll_to(s):
    for _ in range(9):
        n = [x for x in nodes() if s in x[0]]
        if n and n[0][2][3] - n[0][2][1] > 20: return True
        sh(f"input swipe {W//2} {int(HH*.72)} {W//2} {int(HH*.42)} 500"); time.sleep(.8)
    return False


API = int(sh("getprop ro.build.version.sdk"))
W, HH = map(int, re.findall(r"(\d+)x(\d+)", sh("wm size"))[-1])
sh(f"am broadcast -n {PKG}/.TestRx --es base http://10.0.2.2:8792/w/v1"); sh("settings put secure show_ime_with_hard_keyboard 1")
say("Android", sh("getprop ro.build.version.release"), W, HH)
# emulator का अपना Launcher अटके तो उसकी चेतावनी हमारे पन्ने को ढक देती है; वह छिपाएँ। हमारा ऐप अटके तो अंत की जाँच पकड़ती है।
sh("settings put global hide_error_dialogs 1"); sh("am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS")
# 1 शर्तें
main(); g = seen("शुरू करें", 20); time.sleep(1); shot("01_shart")
check("शर्त माने बिना बटन बंद", g and [x for x in g if x[0] == "शुरू करें"][0][3].get("enabled") == "false")
tap("मेरी उम्र 18"); tap("शुरू करें", last=True); check("मुख्य पन्ना और मुफ़्त गिनती", seen("5/5 बाकी")); shot("02_mukhya")
tap(", ऐप के बारे में"); ab = nodes(); pv = re.search(r"versionCode=(\d+)[\s\S]*?versionName=(\S+)", sh(f"dumpsys package {PKG}"))
check("ऐप के बारे में: संस्करण और build असली", any(x[0] == pv[2] for x in ab) and any(f"बिल्ड {pv[1]}" in x[0] and "2026" in x[0] for x in ab) and any("इस संस्करण में नया" in x[0] for x in ab), pv.groups()); shot("02a_baare")
check("फीचर की सूची अंत तक", scroll_to("पासवर्ड वाले बॉक्स")); shot("02b_baare_ant"); sh("input keyevent 4"); check("Back पर मुख्य पन्ना", seen("5/5 बाकी"))
check("चालू करने का बटन", seen("कीबोर्ड चालू करें"))
sh(f"ime enable {IME}"); sh(f"ime set {IME}"); main(); check("चालू होने पर निशान", seen("कीबोर्ड चालू है"))
# 1b लिखने का बॉक्स: सहेजें तभी जागे जब कुछ बदला हो; "साफ़ करें" ग़लती से दबे तो पाठ लौटे
def on(s): n = seen(s, 4); return bool(n) and n[0][3].get("enabled") == "true"
scroll_to("मदद"); shot("02b_neeche"); check("बिना बदले सहेजें बंद", seen("सहेजें") and not on("सहेजें"))
tap("आपका परिचय", last=True); sh("input text 'naam:%sRavi'"); time.sleep(1); shot("02c_box_likhte"); sh("input keyevent 4"); time.sleep(1); scroll_to("मदद")
check("लिखने पर सहेजें चालू", on("सहेजें")); tap("साफ़ करें", last=True); check("साफ़ हुआ", not seen("naam: Ravi", 1)); tap("मिटा पाठ लौटाएँ"); check("मिटा पाठ लौटा", seen("naam: Ravi", 4))
scroll_to("मदद"); tap("सहेजें"); time.sleep(1); check("सहेजने पर बटन फिर बंद", not on("सहेजें")); shot("02d_saheja")
# 2 दूसरे ऐप के बॉक्स में
other(); tap("PLAIN"); check("दूसरे ऐप में पैनल खुला", panel()); sh("input text 'me%skal%snahi%saunga'"); time.sleep(1); shot("03_panel"); check("लिखते ही पैनल में वही पाठ दिखा", not seen("पहले बॉक्स में बात लिखें", 1))
tap("सुधारो"); check("जवाब दिखा", seen("[fix] ठीक किया")); shot("04_jawab"); tap("लगाएँ")
check("बॉक्स में लग गया", val("PLAIN") == "[fix] ठीक किया: me kal nahi aunga", val("PLAIN")); check("गिनती घटी", seen("4/5"))
tap("पहले जैसा"); check("पुराना पाठ वापस", val("PLAIN") == "me kal nahi aunga", val("PLAIN"))
tap("Hinglish"); tap("बेहतर करो"); check("भाषा गई", srv()["last"][1].get("lang") == "hing"); seen("[rewrite]"); tap("पीछे")
tap("औपचारिक"); seen("[formal]"); a1 = srv()["last"][1].get("about"); tap("पीछे"); tap("बेहतर करो"); seen("[rewrite]"); a2 = srv()["last"][1].get("about"); tap("पीछे")
check("मेरी जानकारी केवल तीन कामों में जाती है", "Ravi" in (a1 or "") and not a2, (a1, a2))
# 3 चुना हुआ हिस्सा ही
sh("input keyevent --longpress 59"); sh("input keycombination 113 29"); time.sleep(1)
# 4 रद्द, सर्वर बंद, सीमा
srv(wait=25); t0 = time.time(); tap("सुधारो"); check("काम चल रहा दिखा", seen("लिख रहा है", 6)); check("रद्द का बटन समय पर दबा", tap("रद्द करें", 6) and time.time() - t0 < 24, time.time() - t0); check("रद्द पर बटन लौटे", seen("सुधारो", 4)); time.sleep(max(0, 27 - time.time() + t0)); check("रद्द के बाद पुराना जवाब नहीं आया", not seen("[fix]", 1) and seen("सुधारो", 2)); srv(wait=0)
srv(err="ai_down"); tap("सुधारो"); check("गड़बड़ पर साफ़ संदेश", seen("गिनती नहीं कटी")); shot("05_gadbad"); tap("पीछे")
srv(err="trial_over"); tap("सुधारो"); check("मुफ़्त पूरा: Pro का रास्ता", seen("Pro देखें")); shot("06_poora"); srv(err="")
# 5 पासवर्ड
other(); tap("SECRET"); check("पासवर्ड बॉक्स में कुछ नहीं पढ़ता", seen("पासवर्ड का बॉक्स")); shot("07_password")
# 6 वेब का बॉक्स
b = seen("SECRET")[0][2]; sh(f"input tap {W//2} {b[3]+100}"); time.sleep(2); sh("input text 'web%stest'"); time.sleep(1); tap("सुधारो"); seen("[fix]"); check("वेब बॉक्स का पाठ पढ़ा", srv()["last"][1].get("text") == "web test", srv()["last"]); tap("लगाएँ"); time.sleep(1); shot("08_web")
tap("सुधारो"); seen("[fix] ठीक किया: [fix]", 6); check("वेब बॉक्स में लगा", srv()["last"][1].get("text") == "[fix] ठीक किया: web test", srv()["last"])
# 7 Recent से हटाना + बैटरी सेवर: निदेशक की 7 दिसं वाली शिकायत
sh("dumpsys battery unplug"); sh("settings put global low_power 1"); main(); sh("input keyevent KEYCODE_APP_SWITCH"); time.sleep(2.5); shot("09_recent")
def bacha(): return [x for x in sh("dumpsys activity recents").split("\n") if "Recent #" in x and PKG in x and "aiw.other" not in x]
for i in range(5):  # emulator पर स्वाइप कभी-कभी कार्ड नहीं पकड़ता, इसलिए Recent खोलकर फिर; नतीजे की शर्त वही
    if i > 1: sh("am force-stop com.google.android.apps.nexuslauncher"); time.sleep(2)  # Launcher ख़ुद अटका हो तो नया
    if i: sh("input keyevent 3"); time.sleep(1); sh("input keyevent KEYCODE_APP_SWITCH"); time.sleep(2.5)
    for _ in range(3): sh(f"input swipe {W//2} {HH//2} {W//2} 20 {(180, 700, 1200, 400, 900)[i]}"); time.sleep(1.5)
    if not bacha(): break
for x in bacha():  # उँगली का इशारा न लगे तो वही काम system से: task हटाना ठीक वही है जो Launcher स्वाइप पर करता है
    say("  स्वाइप नहीं लगा, task system से हटाया"); sh("am stack remove " + re.search(r"#(\d+) ", x.split("Task{")[-1])[1]); time.sleep(2)
t = bacha(); say("  Recent से हटाने की कोशिश", i + 1); check("Recent से ऐप हट गया", not t, t); shot("09_recent_khali")
sh("am start -a android.settings.SETTINGS"); time.sleep(2); other(); tap("PLAIN"); check("Recent से हटाने और बैटरी सेवर पर भी पैनल", panel()); shot("10_recent_baad")
pid = sh(f"pidof {PKG}"); sh(f"am crash {pid}"); time.sleep(4); t0 = time.time(); new = sh(f"pidof {PKG}"); sh("input keyevent 4"); other(); tap("PLAIN"); p1 = panel(); shot("10b_girne_baad")
if not p1: other(); tap("PLAIN"); p1 = seen("लिखो", 25)
say("  गिरने के बाद: pid", pid, new, sh(f"pidof {PKG}"), "पैनल", bool(p1), round(time.time() - t0), "सेकंड"); check("ऐप गिरने के बाद Android ने फिर चलाया", p1 and sh(f"pidof {PKG}") != pid)
check("कीबोर्ड वही चुना हुआ", IME in sh("settings get secure default_input_method")); sh("settings put global low_power 0"); sh("dumpsys battery reset")
# 8 वापस बटन
time.sleep(3); other(); tap("PLAIN"); tap("वापस"); time.sleep(2); check("वापस दबाने पर पिछला कीबोर्ड या सूची", IME not in sh("settings get secure default_input_method") or seen("Gboard", 5)); shot("11_wapas"); sh("input keyevent 4"); sh(f"ime set {IME}")
# 9 चुने पाठ वाला मेन्यू
sh("input keyevent 3"); sh(f"am force-stop {PKG}"); check("force-stop के बाद भी सूची में चालू", IME in sh("ime list -s")); sh(f"ime set {IME}"); sh(f"am start -n {PKG}/.TestActivity --es pick namaste"); time.sleep(3); tap("English में"); check("चुने पाठ पर जवाब", seen("[tr_en] ठीक किया: namaste")); shot("12_chuna"); tap("लगाएँ"); check("चुने पाठ की जगह नया", val("PLAIN") == "[tr_en] ठीक किया: namaste", val("PLAIN"))
sh(f"am start -n {PKG}/.TextActivity -a android.intent.action.SEND -t text/plain --es android.intent.extra.TEXT sandesh"); time.sleep(2); tap("जवाब दो"); check("शेयर किए पाठ पर केवल कॉपी", seen("कॉपी करें") and not seen("लगाएँ", 1)); sh("input keyevent 4")
# 10 भुगतान
main("--ez pay true"); check("दाम वाला हिस्सा", scroll_to("₹149")); shot("13_pro")
srv(rs=199); tap("₹149"); check("दाम बदला हो तो पन्ना नहीं खुलता", srv()["paid"] == 0); srv(rs=0); time.sleep(4)
scroll_to("₹149"); tap("₹149"); time.sleep(8); shot("14_browser"); s = srv(); check("भुगतान का पन्ना ब्राउज़र में खुला", s["paid"] == 1 or bool(re.search("chrome|browser", sh("dumpsys activity activities | grep ResumedActivity"), re.I)), s)
urllib.request.urlopen("http://127.0.0.1:8792/pay").read(); main(); check("लौटते ही Pro चालू", seen("✓ Pro चालू", 12)); shot("15_pro_chalu")
check("रसीद की पंक्ति", scroll_to("pay_FAKE")); scroll_to("WhatsApp"); shot("16_madad")
# पन्ने के चित्र: असली स्क्रीन, नमूने का पाठ
srv(demo=1, pool="free", left=5, paid=0); sh("input keyevent 3"); sh("am force-stop com.android.chrome"); stop(); main(); time.sleep(3); shot("d_home")
def uncha(): n = [x for x in nodes() if x[1] == "आज़माने का बॉक्स" and "EditText" in x[3].get("class", "")]; return n[0][2][3] - n[0][2][1] if n else 0
h0 = uncha(); tap("आज़माने का बॉक्स"); time.sleep(1); h1 = uncha(); check("कीबोर्ड खुलने पर भी पूरा बॉक्स दिखता है", h0 > 0 and h1 >= h0, (h0, h1))
sh("input text 'sir%sghar%sme%sshadi%shai%s2%sdin%ski%schutti%schahiye'"); time.sleep(2); shot("d_panel"); tap("लिखो"); seen("लगाएँ"); time.sleep(1); shot("d_jawab")
sh("input keyevent 4"); main("--ez pay true"); time.sleep(3); shot("d_pro")
stop(); sh(f"am start -n {PKG}/.TestActivity --es pick 'sir ghar me shadi hai 2 din nahi aa paunga'"); time.sleep(3); tap("औपचारिक"); seen("लगाएँ"); time.sleep(1); shot("d_chuna"); sh(f"ime set {IME}"); srv(demo=0)
# 10b आड़ा फ़ोन
sh("settings put system accelerometer_rotation 0"); sh("settings put system user_rotation 1"); time.sleep(3); stop(); other(); tap("PLAIN"); check("आड़े फ़ोन पर पैनल", panel() and seen("वापस")); check("आड़े फ़ोन पर सारे काम दिखते हैं", seen("हैशटैग", 3)); shot("16b_aada"); sh("input text 'aada'"); tap("सुधारो"); check("आड़े फ़ोन पर लगाएँ दिखता है", seen("लगाएँ")); shot("16c_aada_jawab"); sh("settings put system user_rotation 0"); time.sleep(3)
# 11 छोटा फ़ोन, बड़े अक्षर
sh("wm size 720x1280"); sh("wm density 320"); sh("settings put system font_scale 1.3"); time.sleep(4); W, HH = 720, 1280; stop(); main(); shot("17_chhota"); tap(", ऐप के बारे में"); check("छोटे फ़ोन पर ऐप के बारे में", seen("ऐप में क्या-क्या", 5) or scroll_to("ऐप में क्या-क्या")); shot("17b_chhota_baare"); sh("input keyevent 4")
other(); tap("PLAIN"); check("छोटे फ़ोन पर पैनल", panel()); shot("18_chhota_panel"); sh("input text 'chhota'"); tap("सुधारो"); check("छोटे फ़ोन पर लगाएँ दिखता है", seen("लगाएँ")); shot("19_chhota_jawab")
c = adb("logcat", "-d", "-b", "crash"); check("अपने-आप कोई crash नहीं", len(re.findall(rf"Process: {PKG}", c)) <= 1, c[-1500:])
a = [x for x in adb("logcat", "-d", "-s", "ActivityManager:E").split("\n") if f"ANR in {PKG}" in x]; check("ऐप कहीं अटका नहीं", not a, a)
say("कुल FAIL:", fails)
