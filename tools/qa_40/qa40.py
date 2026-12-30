"""0.6.4 की जाँच चलाना: पुराना (seed) → ऊपर से 40 → हिस्से। चलाना: qa64.py <out> <old.apk> <new.apk> <हिस्से,…>
ऐप "QA …" पंक्तियाँ छापता है; यहाँ उनके हिसाब से तस्वीर, बैक, कॉल, GPS। कोई APK बाहर नहीं जाता।"""
import base64
import gzip
import json
import queue
import re
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET

OUT, OLD, NEW, PARTS = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(",")
PKG = "in.alfaacademy.oprep.direct"
ACT = f"{PKG}/com.alfaacademy.oprep.MainActivity"
rep = open(f"{OUT}/result.txt", "w", encoding="utf-8")


def say(*a):
    s = " ".join(str(x) for x in a)
    print(s, flush=True)
    rep.write(s + "\n")
    rep.flush()


def adb(*a, t=60):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "TIMEOUT"


def screen(name):
    try:
        with open(f"{OUT}/{name}.png", "wb") as f:
            subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)
    except subprocess.TimeoutExpired:
        say("screencap TIMEOUT", name)


def uitap(words):
    for _ in range(4):
        adb("shell", "uiautomator", "dump", "/sdcard/u.xml", t=40)
        x = adb("shell", "cat", "/sdcard/u.xml")
        ns = re.findall(r'text="([^"]+)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)
        for w in words:
            for n in ns:
                if n[0].strip().lower() == w.lower():
                    adb("shell", "input", "tap", str((int(n[1]) + int(n[3])) // 2), str((int(n[2]) + int(n[4])) // 2))
                    return say("uitap", n[0])
        say("uitap नहीं मिला:", [n[0] for n in ns][:12])
        time.sleep(2)


def nodes():
    adb("shell", "uiautomator", "dump", "/sdcard/u.xml", t=40)
    x = adb("shell", "cat", "/sdcard/u.xml")
    r = []
    for n in re.findall(r"<node [^>]*>", x):
        g = lambda k: (re.search(k + r'="([^"]*)"', n) or [None, ""])[1]
        b = [int(v) for v in re.findall(r"\d+", g("bounds"))]
        if len(b) == 4:
            r.append((g("text"), g("content-desc"), g("resource-id"), b))
    return r


def tapnode(pat, what, tries=5):
    ns = []
    for _ in range(tries):
        ns = nodes()
        for t, d, i, b in ns:
            if re.search(pat, f"{t}|{d}|{i}", re.I):
                adb("shell", "input", "tap", str((b[0] + b[2]) // 2), str((b[1] + b[3]) // 2))
                say("दबाया", what, t or d or i)
                return True
        time.sleep(2)
    say("नहीं मिला", what, [(t or d or i.split("/")[-1]) for t, d, i, _ in ns if t or d or i][:25])
    return False


def pickphoto(name):
    """फ़ोन के अपने फ़ोटो-चयन में पहली फ़ोटो"""
    screen(name)
    if tapnode(r"^\|?(photo|image|media).*(taken|\d)|Photo taken|icon_thumbnail", "फ़ोटो"):
        time.sleep(2)
        screen(name + "_2")
        if any(re.search(r"^(done|add|select)", t, re.I) for t, *_ in nodes()):
            tapnode(r"^(done|add|select)", "जोड़ें", 2)


def camera(name):
    screen(name)
    tapnode(r"^(next|allow|while using the app|got it|ok|continue)\|", "कैमरे की शुरुआती खिड़की", 1)
    time.sleep(2)
    if tapnode(r"shutter", "शटर", 3):
        time.sleep(5)
        screen(name + "_2")
        tapnode(r"done|\bok\b|confirm", "ठीक", 3)


running = threading.Event()


def run_gps():
    lat = 25.6
    while running.is_set():
        adb("emu", "geo", "fix", "85.1", f"{lat:.7f}")
        lat += 4.6 / 111320
        time.sleep(1)


def prefs(name):
    adb("root")
    time.sleep(2)
    adb("wait-for-device")
    x = adb("shell", "cat", f"/data/data/{PKG}/shared_prefs/FlutterSharedPreferences.xml")
    i = x.find("<?xml")
    d = {}
    try:
        for e in ET.fromstring(x[i:].encode("utf-8")):
            d[e.get("name")] = e.text if e.tag == "string" else e.get("value")
    except ET.ParseError as e:
        say("prefs नहीं पढ़े", e, x[:200])
    json.dump(d, open(f"{OUT}/prefs_{name}.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    say("prefs", name, len(d), "चाबी")
    return d



def drive(mode, tag="-", limit=900, shots=True, stop_on=None):
    """एक बार ऐप चलाकर QA DONE तक; लौटाता है (पूरा हुआ, SNAP)"""
    say(f"\n===== {mode} {tag}")
    adb("shell", "am", "force-stop", PKG)
    adb("shell", "setprop", "debug.qa.mode", mode)
    adb("shell", "setprop", "debug.qa.tag", tag)
    adb("logcat", "-c")
    lc = subprocess.Popen(["adb", "logcat", "-v", "time"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    q = queue.Queue()
    threading.Thread(target=lambda: [q.put(x) for x in lc.stdout] + [q.put(None)], daemon=True).start()
    adb("shell", "am", "start", "-n", ACT, "--ez", "enable-impeller", "false")
    end, last, snap, done = time.time() + limit, time.time(), "", False
    with open(f"{OUT}/logcat_{mode}{tag}.txt", "w", encoding="utf-8") as log:
        while time.time() < end:
            try:
                line = q.get(timeout=5)
            except queue.Empty:
                line = ""
            if line is None:
                say("logcat बंद")
                break
            log.write(line)
            if "FATAL EXCEPTION" in line or "Fatal signal" in line or f"ANR in {PKG}" in line:
                say("CRASH", line.strip()[:300])
            if "QA " not in line or "flutter" not in line:
                if time.time() - last > 260:
                    say("260 सेकंड से ख़बर नहीं; pid", adb("shell", "pidof", PKG), "ऊपर:", adb("shell", "dumpsys activity activities | grep -m1 topResumed"))
                    screen(f"stuck_{mode}{tag}")
                    break
                continue
            last = time.time()
            c = line.split("QA ", 1)[1].rstrip()
            if c.startswith("SNAP"):
                snap += "" if c == "SNAPEND" else c[5:]
                continue
            if not c.startswith("SHOT"):
                say(c)
            if c.startswith("SHOT "):
                screen(c[5:].strip())
            elif c == "KEY BACK":
                adb("shell", "input", "keyevent", "4")
            elif c.startswith("CMD "):
                adb("shell", c[4:])
            elif c.startswith("EMU "):
                say(adb("emu", *c[4:].split()))
            elif c == "FRONT":
                adb("shell", "am", "start", "-n", ACT)
            elif c.startswith("SCREEN "):
                screen(c[7:])
            elif c.startswith("SAVE "):
                n, sh = c[5:].split(" ", 1)
                x = adb("shell", sh)
                open(f"{OUT}/{n}.txt", "w", encoding="utf-8").write(x)
                if "audio" in sh:
                    pid = adb("shell", "pidof", PKG)
                    say("  आवाज़:", [l.strip()[:150] for l in x.splitlines() if "AudioPlaybackConfiguration" in l and f"/{pid}" in l] or "कोई नहीं")
            elif c.startswith("PICKPHOTO "):
                pickphoto(c[10:].strip())
            elif c.startswith("CAMERA "):
                camera(c[7:].strip())
            elif c == "PULLREPORT":
                adb("root")
                for x in adb("shell", f"find /data/data/{PKG}/cache -name 'ALFA_Physical*'").split():
                    say("रिपोर्ट फ़ाइल", x, adb("shell", "stat", "-c", "%s", x))
                    adb("pull", x, OUT)
            elif c.startswith("UITAP "):
                uitap(c[6:].split("|"))
            elif c == "RUN start":
                running.set()
                threading.Thread(target=run_gps, daemon=True).start()
            elif c == "RUN stop":
                running.clear()
            elif c.startswith("PREFS "):
                time.sleep(2)
            elif c.startswith("KILLREADY"):
                done = True
                break
            elif c.startswith("DONE"):
                done = True
                break
    running.clear()
    lc.kill()
    if not done:
        say("FAIL पूरा नहीं चला:", mode, tag)
    adb("shell", "am", "force-stop", PKG)
    return done, json.loads(gzip.decompress(base64.b64decode(snap))) if snap else None


def lost(a, b, path=""):
    """a (पहले) की हर बात जो b (बाद) में नहीं या बदली"""
    if isinstance(a, str) and a[:1] in "{[" and isinstance(b, str):
        try:
            a, b = json.loads(a), json.loads(b)
        except ValueError:
            pass
    if isinstance(a, dict) and isinstance(b, dict):
        for k, v in a.items():
            if k not in b:
                yield f"{path}/{k}: ग़ायब (पहले {str(v)[:80]})"
            else:
                yield from lost(v, b[k], f"{path}/{k}")
    elif isinstance(a, list) and isinstance(b, list):
        if a != b:
            miss = [x for x in a if x not in b]
            yield f"{path}: सूची {len(a)}→{len(b)}, छूटे {len(miss)} {str(miss)[:120]}"
    elif a != b:
        yield f"{path}: {str(a)[:80]} → {str(b)[:80]}"


def ver():
    d = adb("shell", "dumpsys", "package", PKG)
    say("version", re.findall(r"version(?:Code|Name)=\S+", d)[:2])


say("api", adb("shell", "getprop", "ro.build.version.sdk"), adb("shell", "wm", "size"), adb("shell", "wm", "density"))
adb("root")
time.sleep(3)
adb("wait-for-device")
adb("shell", "settings", "put", "global", "hide_error_dialogs", "1")
say("पुराना install:", adb("install", "--no-incremental", "-g", OLD, t=400).splitlines()[-1:])
ver()
ok, before = drive("seed")
pb = prefs("before")
up = adb("install", "--no-incremental", "-r", "-g", NEW, t=400)
say("ऊपर से 40:", up.splitlines())
ver()
if "versionCode=40" not in adb("shell", "dumpsys", "package", PKG):
    sys.exit("FAIL अपडेट इंस्टॉल नहीं हुआ")
if "check" in PARTS:
    ok, after = drive("check")
    pa = prefs("after")
    json.dump({"before": before, "after": after}, open(f"{OUT}/snap.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if before and after:
        d = list(lost(before, after))
        say("==> ऐप की गिनती में फ़र्क:", len(d))
        for x in d:
            say("   ", x)
    d = list(lost(pb, pa))
    say("==> फ़ोन में सहेजी बातों में फ़र्क:", len(d))
    for x in d[:80]:
        say("   ", x)
    drive("kill1")
    drive("kill2")
    say("वही APK दोबारा ऊपर से:", adb("install", "--no-incremental", "-r", "-g", NEW, t=400).splitlines()[-1:])
    drive("kill2", "again")
if "looks" in PARTS:
    drive("looks", "n_", limit=2700)
if "exams" in PARTS:
    drive("exams", "a_", limit=1700)
if "exams2" in PARTS:
    drive("exams", "b_", limit=1900)
if "mocks" in PARTS:
    drive("mocks", limit=1500)
if "phys" in PARTS:
    adb("push", "/tmp/qa/kood.jpg", "/sdcard/Pictures/kood.jpg")
    adb("shell", "content", "call", "--uri", "content://media", "--method", "scan_volume", "--arg", "external_primary")
    drive("phys", limit=1500)
if "rec" in PARTS:
    drive("rec", limit=900)
if "events" in PARTS:
    drive("events", limit=1500)
if "screens" in PARTS:
    drive("screens", "n_", limit=1700)
if "events" in PARTS or "rec" in PARTS:
    adb("pull", "/sdcard/Movies/OPrep", OUT, t=120)
if "fresh" in PARTS:
    # डेटा साफ़, नेट बंद: बिल्कुल पहली बार
    adb("shell", "pm", "clear", PKG)
    adb("shell", "cmd", "connectivity", "airplane-mode", "enable")
    time.sleep(4)
    drive("fresh", limit=240)
    adb("shell", "cmd", "connectivity", "airplane-mode", "disable")
if "small" in PARTS:
    adb("shell", "wm", "size", "720x1280")
    adb("shell", "wm", "density", "320")
    adb("shell", "settings", "put", "system", "font_scale", "1.3")
    drive("looks", "s_", limit=2700)
say("crash buffer:", adb("logcat", "-d", "-b", "crash").count(PKG))
open(f"{OUT}/crash.txt", "w").write(adb("logcat", "-d", "-b", "crash"))
