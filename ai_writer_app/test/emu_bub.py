"""असली Android emulator पर पूरी जाँच (नक़ली Google): तैरता बटन, Mic और अपनी चाबी वाला Writer। हर जाँच PASS/FAIL, चित्र out/ में। FLAG_SECURE वाले चाबी के पन्ने का चित्र काला आता है।"""
import json, re, subprocess, sys, time, urllib.parse, urllib.request
PKG, OUT = "in.alfaacademy.aiwriter", sys.argv[1]; IME = f"{PKG}/.WriterIme"; K1, K2 = "AIzaTESTniji000000000000000001", "AIzaTESTmuft000000000000000002"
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
                g = {k: a or b for k, a, b in re.findall(r"""([\w-]+)=(?:"([^"]*)"|'([^']*)')""", m[0])};       # पाठ में " हो तो uiautomator एकल उद्धरण लगाता है
                r.append((g.get("text", ""), g.get("content-desc", ""), list(map(int, re.findall(r"-?\d+", g.get("bounds", "0 0 0 0"))))))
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
def mpage():
    main()
    for _ in range(10):
        n = [x for w in ("माइक और चाबी तैयार", "अपनी चाबी डालें", "माइक और अपनी चाबी ›") for x in nodes() if w in x[0] and x[2][3] - x[2][1] > 20 and x[2][3] < HH - 60]
        if n: a, b, c, d = n[0][2]; sh(f"input tap {(a+c)//2} {(b+d)//2}"); break
        sh(f"input swipe {W//2} {int(HH*.7)} {W//2} {int(HH*.45)} 400"); time.sleep(.6)
    time.sleep(1.5)
def bub(t=8): n = [x for x in find("AI Writer बटन", t)]; return n[0][2] if n else None
def chuno(w):      # तैरता बटन → विकल्प
    if now() != OLD: sh(f"ime set {OLD}"); time.sleep(1.2)
    for k in range(2):      # कीबोर्ड उठते समय बटन खिसक रहा हो तो adb का पहला tap पुरानी जगह लग सकता है
        if tap("AI Writer बटन") and find(w, 3): return tap(w)
        say("  (विकल्प नहीं खुले, दोबारा)", k)
    return False
def bolo(): chuno("2. Mic"); time.sleep(.8)                    # सीधा रास्ता (WRITE_SECURE_SETTINGS मिली हुई)
def suchi(w, soch=0):      # सूची वाला रास्ता, जैसा आम फ़ोन पर; soch = चुनने से पहले इतने सेकंड सोचना
    if not chuno(w): return False
    app("AI Writer"); time.sleep(soch); ok = tap("AI Writer", 8, nodes); time.sleep(.5); return ok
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
main(); app("मेरी उम्र 18", 20); tap("मेरी उम्र 18", src=nodes); tap("शुरू करें", src=nodes); check("मुख्य पन्ना: तीन कदम", app("कीबोर्ड चालू करें") and app("तैरता बटन चालू करें")); shot("00_mukhya")
sh(f"ime enable {IME}"); tap("तैरता बटन चालू करें", src=nodes); time.sleep(2.5); f = sh("dumpsys window displays | grep mCurrentFocus"); shot("00b_anumati"); check("Android की अनुमति वाला पन्ना खुला", "ettings" in f, f)
main(); scroll_to("तैरता बटन चालू करें"); check("अनुमति बिना बटन नहीं, रास्ता लिखा है", app("Allow restricted settings") and "bub=false" in rx(), (rx(), [x[0] for x in nodes() if x[0]][:12])); shot("00c_bina_anumati")
sh(f"appops set {PKG} SYSTEM_ALERT_WINDOW allow"); main(); check("अनुमति मिलते ही बटन आया", app("✓ तैरता बटन चालू है") and bub()); sh("input keyevent 3"); time.sleep(1.5); shot("00d_button_home")
rx(gem="http://10.0.2.2:8793/models/")
# सूची वाला रास्ता
other(); check("कीबोर्ड खुला हो तब भी बटन दिखता है", bub()); shot("00e_button_app"); tap("AI Writer बटन"); check("दो विकल्प: 1. Writer 2. Mic", find("1. Writer") and find("2. Mic")); time.sleep(.5); shot("00f_vikalp"); tap("विकल्प बंद करें"); check("विकल्प बंद हुए, बटन लौटा", bub() and not find("2. Mic", 1))
def khoj(): return sh("dumpsys input_method | grep -E 'mInputShown|mCurId|mCurMethodId|mSelectedMethodId'")
check("Mic चुनने पर कीबोर्ड की सूची", chuno("2. Mic") and app("AI Writer", 8)); shot("00g_suchi"); tap("AI Writer", 5, nodes); check("सूची से चुनते ही Mic वाला पैनल सामने", find("माइक की अनुमति नहीं", 10), khoj()); shot("01_anumati"); check("हमारा पैनल सामने हो तो बटन छिपा", not bub(1))
mpage(); tap("माइक की अनुमति दें", src=nodes); time.sleep(1); shot("02_android_poochhta"); tap("While using", 6, nodes) or tap("Allow", 4, lambda: [x for x in nodes() if x[0].lower() == "allow"]); check("अनुमति मिली", app("✓ माइक की अनुमति है")); sh(f"pm grant {PKG} android.permission.RECORD_AUDIO")
other(); suchi("2. Mic"); check("चाबी बिना साफ़ संदेश", find("निजी चाबी अभी नहीं डली")); shot("03_chabi_nahi"); check("चाबी बिना कुछ नहीं भेजा", srv()["ears"] == 0)
sh(f"ime set {OLD}"); mpage(); scroll_to("निजी चाबी सहेजें"); tap("निजी चाबी का बॉक्स", src=nodes); sh("input text 'AIzaTESTGALAT00000000000000000'"); time.sleep(1); KHULA = "mInputShown=true" in sh("dumpsys input_method") and bool(app("निजी चाबी का बॉक्स", 2)) and bool(app("निजी चाबी सहेजें", 2)); say("  कीबोर्ड:", re.findall(r"mInputShown=\w+", sh("dumpsys input_method"))[:1], [x for x in nodes() if "चाबी" in x[1]]); tap("निजी चाबी सहेजें", src=nodes); check("ग़लत चाबी नहीं सहेजी", app("नहीं मानी") and "own= " in rx())
main(); sh(f"am force-stop {PKG}"); mpage(); rx(gem="http://10.0.2.2:8793/models/"); scroll_to("निजी चाबी सहेजें"); rx(clip="कल क्लास है"); tap("निजी चाबी चिपकाएँ", src=nodes); check("कॉपी में चाबी न हो तो कुछ नहीं सहेजता", "own= " in rx())
sh(f"am start -n {PKG}/.ShotActivity"); time.sleep(2); shot("03b_chabi"); sh(f"input swipe {W//2} {int(HH*.75)} {W//2} {int(HH*.3)} 500"); time.sleep(1); shot("03c_chabi"); sh("input keyevent 4"); time.sleep(1); scroll_to("निजी चाबी सहेजें")
tap("निजी चाबी बनाएँ", src=nodes); time.sleep(4); f = sh("dumpsys window displays | grep mCurrentFocus"); check("चाबी बनाएँ: ब्राउज़र में Google का पन्ना", "chrome" in f and bool(re.search(r"START .*dat=https://aistudio\.google\.com", adb("logcat", "-d"))), f)
mpage(); scroll_to("निजी चाबी सहेजें"); rx(clip=f" {K1}"); tap("निजी चाबी चिपकाएँ", src=nodes); time.sleep(1); check("सही चाबी सहेजी, केवल आख़िरी 4 दिखे", app("…0001") and not [x for x in nodes() if K1 in x[0]])
check("कीबोर्ड खुला हो तब भी चाबी का बॉक्स और बटन दिखते हैं", KHULA)
if "own= " in rx(): rx(own=K1)       # यहाँ चूके तो भी आगे की जाँचें अर्थ रखें
r = rx(); check("चाबी फ़ोन में खुली नहीं पड़ी", f"own={K1}" in r and "khula=false" in r, r)
# 2 असली माइक (emulator में आवाज़ नहीं): कीबोर्ड से माइक खुलता है और चुप्पी पर कुछ नहीं जाता
def ready(): sh(f"ime enable {IME}"); rx(gem="http://10.0.2.2:8793/models/", pcm="bolo.pcm")
check("force-stop के बाद ऐप खोलते ही बटन लौटा", "bub=true" in rx(), rx()); rx(pcm="mic"); other(); suchi("2. Mic"); check("बटन से Mic चुनते ही सुनना शुरू", find("हो गया, लिखो")); time.sleep(5); shot("04_sun_raha"); tap("हो गया, लिखो"); check("चुप्पी: कुछ नहीं भेजा, माइक चला", find("साफ़ आवाज़ नहीं आई") and srv()["ears"] == 0, [x[0] for x in ime_nodes()]); shot("05_chuppi")
# 3 पूरा रास्ता: बोली → साफ़ पाठ → पिछला कीबोर्ड
ready(); tap("फिर बोलें"); check("बोली पर लकीरें और समय", [1 for _ in range(12) if re.search(r"\b0:0[2-9]", " ".join(x[0] for x in ime_nodes())) or time.sleep(.4)]); shot("06_bolte_hue"); time.sleep(2); t0 = time.time(); tap("हो गया, लिखो"); time.sleep(2.5); s = srv()
check("साफ़ पाठ बॉक्स में लगा", val("PLAIN") == "मीटिंग 5 बजे रखो।", val("PLAIN")); check("पिछला कीबोर्ड अपने-आप लौटा", now() == OLD, now()); shot("07_lag_gaya")
check("आवाज़ AAC, चाबी केवल header में", s["mime"] == "audio/aac" and s["bytes"] > 8000 and s["key"] == K1 and not s["url_key"], s); check("मेरे शब्द साथ गए", "OPrep" in s["words"] and "दरोगा" in s["words"] and "=" not in s["words"], s["words"])
r = rx(); check("ख़र्च जुड़ा", 0.2 < float(re.search(r"rs=([\d.]+)", r)[1]) < .3 and "n=1" in r, r)
subprocess.run(f"cp {OUT}/aayi.aac {OUT}/emu_aac_{API}.aac", shell=True)
suchi("2. Mic"); find("हो गया, लिखो"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(2.5); check("दूसरी बार बीच में खाली जगह", val("PLAIN") == "मीटिंग 5 बजे रखो। मीटिंग 5 बजे रखो।", val("PLAIN"))
# 3ख बटन से बार-बार, दोनों रास्ते; Writer अपनी चाबी से
bura = []
for k in range(6):
    other(); a = suchi("2. Mic", (0, 5, 12)[k % 3]) and find("हो गया, लिखो", 10); time.sleep(2.5); tap("हो गया, लिखो", 3); time.sleep(2.5); v = val("PLAIN")
    if not a or v != "मीटिंग 5 बजे रखो।" or now() != OLD: bura.append((k, bool(a), v, now(), khoj())); shot(f"m_{k}")
check("सूची से 6 में 6 बार Mic चला, लिखा और Gboard लौटा", not bura, bura); bura = []
for k in range(4):
    other(); sh(f"input text 'kal%sana{k}'"); time.sleep(.6); a = suchi("1. Writer", 4 * (k % 2)) and find("✓ सुधारो", 10); shot("23_writer") if k == 0 else 0; tap("✓ सुधारो", 2); b = find("[apni]", 8); tap("✓ लगाएँ", 2); time.sleep(.6); v = val("PLAIN")
    if not a or (v or "").lower() != f"[apni] kal ana{k}": bura.append((k, bool(a), bool(b), v, khoj())); shot(f"w_{k}")
s = srv(); check("सूची से 4 में 4 बार Writer अपनी चाबी से", not bura and s["writes"] == 4 and s["key"] == K1, (bura, s["writes"])); check("Writer में निजी चाबी दिखती है", find("🔒 निजी चाबी")); check("Writer का ख़र्च उसी हिसाब में", "n=12 " in rx(), rx())
srv(w_err=503); tap("✓ सुधारो"); check("Writer: Google व्यस्त", find("व्यस्त है")); shot("24_writer_vyast"); srv(w_err=0); tap("दोबारा कोशिश"); check("Writer: दोबारा चला", find("[apni] [apni]")); tap("पीछे"); r0 = float(re.search(r"rs=([\d.]+)", rx())[1]); rx(rs="100"); n = srv()["writes"]; tap("✓ सुधारो"); check("Writer भी उसी सीमा पर रुका", find("ख़र्च-सीमा पूरी") and srv()["writes"] == n); rx(rs=r0)
tap("पीछे"); tap("Mic"); check("ऊपर के टैब से Mic", find("हो गया, लिखो")); tap("Writer"); check("बोलते समय टैब से आवाज़ नहीं खोती", find("हो गया, लिखो")); tap("रद्द"); tap("Writer"); check("टैब से Writer लौटा", find("✓ सुधारो"))
other("SECRET"); suchi("1. Writer"); check("पासवर्ड बॉक्स में Writer बंद", find("पासवर्ड का बॉक्स"))
# कोई बॉक्स न चुना हो
sh(f"ime set {OLD}"); sh("input keyevent 3"); time.sleep(1.5); suchi("2. Mic"); time.sleep(2); shot("25_box_nahi"); sh(f"am start -f 0x10008000 -n {PKG}/.TestActivity"); time.sleep(2); tap("PLAIN", src=nodes); check("बॉक्स बाद में छुआ तो भी Mic सामने", find("हो गया, लिखो", 8), khoj()); tap("रद्द")
other(); chuno("2. Mic"); app("AI Writer"); sh("input keyevent 4"); time.sleep(1); check("सूची बंद की तो कुछ नहीं बदला", now() == OLD and bub()); tap("PLAIN", src=nodes); sh("input text 'x'"); time.sleep(.5); check("उसके बाद ऐप में लिखना चालू", "x" in (val("PLAIN") or ""), val("PLAIN"))
# खींचना, चिपकना, कीबोर्ड से ऊपर, हटाना
def khincho(x, y, ms=900): a, b, c, d = bub(); sh(f"input swipe {(a+c)//2} {(b+d)//2} {x} {y} {ms}"); time.sleep(1); return bub(3)
sh("input keyevent 3"); time.sleep(1); b1 = khincho(int(W*.3), int(HH*.3)); check("बाएँ किनारे पर चिपका", b1 and b1[0] < W * .06, b1); b2 = khincho(int(W*.7), int(HH*.85)); check("दाएँ नीचे चिपका", b2 and b2[2] > W * .94 and b2[1] > HH * .7, b2); shot("26_neeche")
other(); time.sleep(1); b3 = bub(); shot("27_kb_upar"); KB = [x for x in re.findall(r"mFrame=\[\d+,(\d+)\]|frame=\[\d+,(\d+)\]", sh("dumpsys window InputMethod"))][:2]; say("  कीबोर्ड:", KB, "बटन:", b3); tap("AI Writer बटन"); check("नीचे रखा बटन भी कीबोर्ड के साथ दिखता और खुलता है", find("2. Mic", 4) and b3); shot("28_neeche_vikalp"); tap("विकल्प बंद करें", 2)
sh("input keyevent 3"); time.sleep(1); a, b, c, d = bub(); sh(f"input motionevent DOWN {(a+c)//2} {(b+d)//2}"); [sh(f"input motionevent MOVE {W//2 + q} {HH - 260}") for q in (200, 60, 0)]; time.sleep(.5); shot("29_hatao"); check("खींचते समय ✕ दिखा", find("बटन हटाएँ", 3)); sh(f"input motionevent UP {W//2} {HH - 260}") ; time.sleep(1.5); check("✕ पर छोड़ने से बटन बंद", "bub=false" in rx() and not bub(1), rx())
main(); tap("तैरता बटन चालू करें", src=nodes); check("ऐप से फिर चालू", app("✓ तैरता बटन चालू है") and bub()); khincho(int(W*.8), int(HH*.35))
# Recent, गिरना, फ़ोन चालू होना, अपडेट
sh("input keyevent 3"); time.sleep(1); t = [x for x in sh("dumpsys activity recents").split("\n") if "Recent #" in x and PKG in x and "aiw.other" not in x]; vis = sh("dumpsys activity recents | grep -A60 'Visible recent tasks'"); check("बटन चालू हो तो ऐप Recent में नहीं", ("Visible recent" not in vis or not [x for x in vis.split("Visible recent tasks")[1].split("\n") if "Recent #" in x or "RecentTaskInfo" in x and PKG in x and "aiw.other" not in x]) or not t, t); sh("input keyevent KEYCODE_APP_SWITCH"); time.sleep(2); shot("30_recent")
for _ in range(3): sh(f"input swipe {W//2} {HH//2} {W//2} 20 250"); time.sleep(1)
sh("input keyevent 3"); time.sleep(1); check("Recent साफ़ करने के बाद भी बटन", bub() and "bub=true" in rx())
sh(f"am crash $(pidof {PKG})"); time.sleep(8); check("ऐप गिरे तो Android बटन लौटाता है", bub(25) and "bub=true" in rx()); rx(gem="http://10.0.2.2:8793/models/", pcm="bolo.pcm")
adb("install", "-r", "ai_writer_app/android/app/build/outputs/apk/debug/app-debug.apk"); time.sleep(6); check("ऐप अपडेट होने पर बटन लौटा", "bub=true" in rx() and bub()); rx(gem="http://10.0.2.2:8793/models/", pcm="bolo.pcm")
# अब सीधा रास्ता: PC से दी अनुमति
sh(f"ime set {OLD}"); sh(f"pm grant {PKG} android.permission.WRITE_SECURE_SETTINGS"); bura = []
for k in range(4):
    other(); chuno("2. Mic"); a = find("हो गया, लिखो", 10); time.sleep(2.5); tap("हो गया, लिखो", 3); time.sleep(2.5); v = val("PLAIN")
    if not a or v != "मीटिंग 5 बजे रखो।" or now() != OLD: bura.append((k, bool(a), v, now(), khoj())); shot(f"s_{k}")
check("PC वाली अनुमति पर सूची के बिना 4 में 4 बार", not bura, bura)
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
other(); bolo(); find("हो गया"); time.sleep(3); sh("input keyevent 4"); time.sleep(1.5); mic = sh("dumpsys audio | grep -c 'pack:in.alfaacademy.aiwriter.*active'"); tap("PLAIN", src=nodes); check("छिपते ही रुका, भेजा नहीं, पूछता है", find("भेजी नहीं गई") and srv()["ears"] == n); shot("17_chhipa"); tap("अब लिखो"); time.sleep(2.5); check("पूछकर वही लिखा", val("PLAIN") == "मीटिंग 5 बजे रखो।", val("PLAIN"))
other(); b = find("SECRET", src=nodes)[0][2]; sh(f"input tap {W//2} {b[3]+100}"); time.sleep(1.5); bolo(); find("हो गया"); time.sleep(3); tap("हो गया, लिखो"); time.sleep(3); shot("18_web"); check("वेब बॉक्स में लगा", app("मीटिंग 5 बजे रखो", 25))
# 11 अपने-आप रुकना, घुमाना
rx(hush="1", home="0"); other(); bolo(); check("चुप होते ही अपने-आप लिखा", find("लिख दिया:", 30)); rx(hush="0")
sh("settings put system accelerometer_rotation 0; settings put system user_rotation 1"); time.sleep(3); tap("PLAIN", src=nodes); time.sleep(1); shot("19_aada"); check("आड़े फ़ोन पर पैनल", find("वापस")); sh("settings put system user_rotation 0"); time.sleep(3); rx(home="1")
tap("PLAIN", src=nodes); tap("⌨ वापस"); time.sleep(1.5); check("वापस बटन", now() == OLD, now())
# 12 छोटा फ़ोन, बड़े अक्षर, डार्क
sh("wm size 720x1280; wm density 320; settings put system font_scale 1.3; cmd uimode night yes"); time.sleep(4); W, HH = 720, 1280; other(); bolo(); check("छोटे फ़ोन पर पूरा पैनल", (lambda n: n and n[0][2][3] <= HH)(find("हो गया, लिखो"))); shot("20_chhota"); time.sleep(2); srv(ear_err=503); tap("हो गया, लिखो"); find("व्यस्त"); shot("21_chhota_gadbad"); check("छोटे फ़ोन पर गड़बड़ के बटन दिखते हैं", (lambda n: n and n[0][2][3] <= HH)(find("फिर भेजें")))
srv(ear_err=0); main(); tap("ऐप के बारे में", src=nodes); check("ऐप के बारे में: संस्करण और ब्योरा", app("इस संस्करण में नया") and app("तैरता बटन") and app("संस्करण 0.5.0")); shot("22_baare"); tap("वापस", src=nodes); check("छोटे फ़ोन पर बटन और विकल्प", (sh(f"ime set {OLD}"), other(), tap("AI Writer बटन"))[2] and (lambda n: n and n[0][2][3] <= HH)(find("2. Mic"))); shot("31_chhota_vikalp"); tap("विकल्प बंद करें"); mpage()
check("बड़े अक्षरों में ढंग तक पहुँच", scroll_to("ढाई सेकंड")); tap("वापस", 1)
f = sh(f"run-as {PKG} find . -type f"); check("आवाज़ की कोई फ़ाइल नहीं बनी", not re.search(r"\.(aac|wav|m4a|mp3|3gp|pcm)", f), f); # AutoPasteSuggestionHelper = Gboard का अपना log: कॉपी किया कुछ भी वह ख़ुद लिखता है
L = [x[:300] for x in adb("logcat", "-d").split("\n") if "AIzaTEST" in x and not re.search("TestRx|Broadcast|input|adbd|shell|AutoPasteSuggestionHelper", x)]; check("log में चाबी नहीं", not L, L[:5])
c = adb("logcat", "-d", "-b", "crash"); check("अपने-आप कोई crash नहीं", len(re.findall(rf"Process: {PKG}", c)) <= 1, c[-1500:])
# सच में फ़ोन बंद करके चालू (सबसे अंत में)
sh("wm size reset; wm density reset; settings put system font_scale 1.0"); sh(f"ime set {OLD}"); YT = "com.google.android.youtube"; sh(f"appops set {YT} SYSTEM_ALERT_WINDOW allow"); sh("reboot"); time.sleep(15)
for _ in range(60):
    if sh("getprop sys.boot_completed") == "1": break
    time.sleep(4)
sh("wm dismiss-keyguard"); ok = False
for _ in range(30):
    time.sleep(4); d = sh(f"dumpsys activity services {PKG}/.Bub")
    if "isForeground=true" in d: ok = True; break
W, HH = map(int, re.findall(r"(\d+)x(\d+)", sh("wm size"))[-1]); time.sleep(5)
if API == 34 and not ok and "allow" not in sh(f"appops get {YT} SYSTEM_ALERT_WINDOW"): say("छोड़ा: Android 14 का यह emulator बंद-चालू पर हर ऐप की यह अनुमति भूलता है (YouTube की भी), इसलिए बटन लौटने की जाँच यहाँ नहीं हो सकती")
else: check("फ़ोन बंद-चालू करने पर, ऐप खोले बिना, बटन लौटा", ok and bub(20), (d[-300:], rx(), sh(f"appops get {PKG} SYSTEM_ALERT_WINDOW"), adb("logcat", "-d", "-s", "AppOps:V", "ActivityManager:W")[-1500:])); shot("32_reboot")
say("कुल FAIL:", fails)
