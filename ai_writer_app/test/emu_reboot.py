"""फ़ोन बंद-चालू: अनुमति असली पन्ने से देकर, दो ढंग के reboot पर तैरता बटन लौटता है या नहीं, और न लौटे तो क्यों"""
import re, subprocess, sys, time
PKG, OUT = "in.alfaacademy.aiwriter", sys.argv[1]; log = open(f"{OUT}/log.txt", "w"); fails = 0
def say(*a): s = " ".join(map(str, a)); print(s, flush=True); log.write(s + "\n"); log.flush()
def adb(*a):
    try: return subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=60).stdout.strip()
    except subprocess.TimeoutExpired: return ""
def sh(c): return adb("shell", c)
def nodes(): sh("uiautomator dump /sdcard/u.xml"); return [(m[1], list(map(int, re.findall(r"\d+", m[2])))) for m in re.finditer(r'<node [^>]*?text="([^"]*)"[^>]*?bounds="([^"]*)"', adb("exec-out", "cat", "/sdcard/u.xml"))]
def tap(s):
    for _ in range(8):
        n = [x for x in nodes() if s in x[0]]
        if n: a, b, c, d = n[0][1]; sh(f"input tap {(a+c)//2} {(b+d)//2}"); time.sleep(1.5); return True
        time.sleep(1)
    say("  (नहीं मिला:", s, ")"); return False
def shot(n): subprocess.run(f"adb exec-out screencap -p > {OUT}/{n}.png", shell=True, timeout=60)
def rx(): return sh(f"am broadcast -n {PKG}/.TestRx")[-300:]
def up(): return "isForeground=true" in sh(f"dumpsys activity services {PKG}/.Bub")
say("Android", sh("getprop ro.build.version.release")); time.sleep(30); sh("settings put secure show_ime_with_hard_keyboard 1; wm dismiss-keyguard")
sh(f"am start -n {PKG}/.MainActivity"); time.sleep(4); tap("मेरी उम्र 18"); tap("शुरू करें"); sh(f"ime enable {PKG}/.WriterIme"); tap("तैरता बटन चालू करें"); time.sleep(2); shot("r1"); app0 = tap("AI Writer"); tap("Allow display over") or tap("Permit drawing"); time.sleep(1); shot("r2")
sh(f"am start -n {PKG}/.MainActivity"); time.sleep(4); say("शुरू में:", up(), rx(), sh(f"appops get {PKG} SYSTEM_ALERT_WINDOW")); shot("r3")
C = "com.google.android.youtube"; sh(f"appops set {C} SYSTEM_ALERT_WINDOW allow"); say("तुलना के लिए दूसरा ऐप:", sh(f"appops get {C} SYSTEM_ALERT_WINDOW")); say(sh("ls -la /data/system/appops*"), sh("su 0 ls -la /data/system | grep -i appops"))
for how in ("reboot", "svc power reboot"):
    time.sleep(20); sh(how); time.sleep(15)
    for _ in range(60):
        if sh("getprop sys.boot_completed") == "1": break
        time.sleep(4)
    ok = False
    for _ in range(25):
        time.sleep(4)
        if up(): ok = True; break
    say("तुलना वाला ऐप, reboot के बाद:", sh(f"appops get {C} SYSTEM_ALERT_WINDOW"), sh("su 0 ls -la /data/system | grep -i appops")); fails += not ok; say("PASS" if ok else "FAIL", how, "" if ok else (sh(f"appops get {PKG} SYSTEM_ALERT_WINDOW"), rx())); say(adb("logcat", "-d")[-0:].count("\n"), "\n".join(x[:260] for x in adb("logcat", "-d").split("\n") if ("aiwriter" in x or "appops" in x.lower()) and "\tat " not in x)[:3000]); shot("r_" + how.replace(" ", ""))
    if not ok: sh(f"am start -n {PKG}/.MainActivity"); time.sleep(4); say("  ऐप खोलने पर:", up(), rx())
say("कुल FAIL:", fails)
