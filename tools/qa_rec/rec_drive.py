"""rec_drive.py <out> <apk> <job>: rec_test.dart के परिदृश्य चलाना, consent/कॉल/kill जैसे काम, बनी MP4 की जाँच।"""
import json, os, queue, re, subprocess, sys, threading, time
OUT, APK, JOB = sys.argv[1:4]
PKG = "in.alfaacademy.oprep.direct"
logf = open(f"{OUT}/result.txt", "w", encoding="utf-8")
def say(*a):
    s = time.strftime("%H:%M:%S ") + " ".join(str(x) for x in a)
    print(s, flush=True); logf.write(s + "\n"); logf.flush()
def adb(*a, t=60):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "TIMEOUT"
def sh(c, t=60): return adb("shell", c, t=t)
def shot(n):
    with open(f"{OUT}/{n}.png", "wb") as f:
        try: subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)
        except subprocess.TimeoutExpired: say("screencap TIMEOUT")
def nodes():
    sh("uiautomator dump /sdcard/u.xml"); x = sh("cat /sdcard/u.xml")
    return [(m[0], (int(m[1])+int(m[3]))//2, (int(m[2])+int(m[4]))//2) for m in re.findall(r'text="([^"]+)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)]
def consent(n):
    for i in range(12):
        ns = nodes()
        if i == 0 or not ns: say("consent:", [x[0][:60] for x in ns])
        for w in ("Start now", "Start recording", "Start", "Share screen", "Next"):
            h = [x for x in ns if x[0].strip() == w]
            if h:
                shot(f"{n}_consent"); sh(f"input tap {h[0][1]} {h[0][2]}"); say("tap", w); return
        time.sleep(2)
    say("FAIL consent नहीं मिला"); shot(f"{n}_consent_missing")
def launch(): return sh(f"am start -n {PKG}/com.alfaacademy.oprep.MainActivity --ez enable-impeller false")
def videos(): return sorted(x for x in sh("ls /sdcard/Movies/OPrep 2>/dev/null").split() if x.endswith(".mp4"))
def boot():
    adb("wait-for-device", t=300)
    for _ in range(100):
        if sh("getprop sys.boot_completed") == "1": break
        time.sleep(3)
    adb("root"); time.sleep(3); adb("wait-for-device"); time.sleep(15)
    sh("input keyevent 82"); sh("settings put global window_animation_scale 0"); sh("settings put global hide_error_dialogs 1")
def act(name, what):
    if what == "consent": consent(name)
    elif what == "call":
        say("call", adb("emu", "gsm", "call", "5551234")); time.sleep(8); shot(f"{name}_ringing")
        sh("input keyevent 5"); time.sleep(4); say("सामने:", sh("dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity'")); shot(f"{name}_incall")
        if PKG in sh("dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity'"):
            say("कॉल खिड़की सामने नहीं आई; डायलर खोलते हैं"); sh("am start -a android.intent.action.DIAL")
        time.sleep(30); adb("emu", "gsm", "cancel", "5551234"); time.sleep(3); launch()
    elif what == "home": sh("input keyevent 3"); time.sleep(40); launch()
    elif what == "kill": say("kill", sh(f"kill -9 $(pidof {PKG})")); return True
    elif what == "power": adb("shell", "echo b > /proc/sysrq-trigger", t=15); say("बिजली गई (sysrq b)"); time.sleep(10); boot(); return True
    elif what == "swipe":
        sh("input keyevent 3"); time.sleep(3)
        t = re.findall(r"taskId=(\d+): " + re.escape(PKG), sh("am stack list")); say("task", t)
        for x in t: say(sh(f"am stack remove {x}"))
        time.sleep(20); say("service:", sh(f"dumpsys activity services {PKG} | grep -c RecordService")); return True
    elif what == "lock":
        sh("input keyevent 26"); time.sleep(20); sh("input keyevent 224"); sh("input keyevent 82"); time.sleep(2); launch()
    elif what == "space":
        free = int(sh("df -k /data | tail -1").split()[3]); n = (free - 290 * 1024); say("free MB", free // 1024)
        say(sh(f"fallocate -l {n}K /data/local/tmp/fill; df -h /data | tail -1"))
def heap(name, stop):
    """हर मिनट याद का नाप; बढ़ती दिखे तो एक बार heap"""
    done = False
    while not stop.wait(60):
        m = sh(f"dumpsys meminfo {PKG}"); j = re.search(r"Java Heap:\s+(\d+)", m); t = re.search(r"TOTAL PSS:\s+(\d+)", m)
        if not j: continue
        q = sh(f"top -b -n1 -H -p $(pidof {PKG}) -o %CPU,CMD | tail -n +6 | head -6").replace("\n", " | ")
        say("MEM", name, "java KB", j[1], "total KB", t and t[1], "CPU", q[:220])
        if int(j[1]) > 45000 and not done:
            done = True
            say("HEAP", sh(f"am dumpheap {PKG} /data/local/tmp/h.hprof", t=200)); time.sleep(20)
            adb("pull", "/data/local/tmp/h.hprof", f"{OUT}/{name}.hprof", t=300)
def run(name, scenario, limit):
    say("=====", name, scenario)
    sh(f"am force-stop {PKG}"); sh(f"echo '{scenario}' > /data/local/tmp/qa_scenario; chmod 644 /data/local/tmp/qa_scenario")
    before = videos(); adb("logcat", "-c")
    lc = subprocess.Popen(["adb", "logcat", "-v", "time"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    q = queue.Queue(); threading.Thread(target=lambda: [q.put(x) for x in lc.stdout] + [q.put(None)], daemon=True).start()
    launch(); hs = threading.Event(); threading.Thread(target=heap, args=(name, hs), daemon=True).start() if JOB != 'events' else None
    end = time.time() + limit; stop = live = False
    with open(f"{OUT}/{name}.logcat", "w", encoding="utf-8") as lf:
        while time.time() < end and not stop:
            try: line = q.get(timeout=5)
            except queue.Empty: continue
            if line is None: break
            lf.write(line)
            if "FATAL" in line or "Fatal signal" in line: say("CRASH", line.strip()[:200])
            m = re.search(r"flutter.*?: QA (.*)", line)
            if not m: continue
            x = m[1].strip()
            live = live or x == f"SCENARIO [{', '.join(scenario.split())}]"
            if not live: continue  # पिछली परख की बची पंक्तियाँ
            say(name, x)
            if x.startswith("SHOT "): shot(f"{name}_{x[5:]}")
            if x.startswith("DO "): stop = bool(act(name, x[3:]))
            if x == "DONE": stop = True
        else:
            if not stop: say("FAIL समय सीमा", name); shot(f"{name}_timeout")
    lc.kill(); hs.set()
    new = [v for v in videos() if v not in before]
    say(name, "नई फ़ाइलें", new); return new
def ff(*a): return subprocess.run(a, capture_output=True, text=True, errors="replace")
def check(name, vs, sync=True):
    for v in vs:
        p = f"/tmp/{v}"; adb("pull", f"/sdcard/Movies/OPrep/{v}", p, t=900)
        j = json.loads(ff("ffprobe", "-v", "error", "-show_format", "-show_streams", "-of", "json", p).stdout or "{}")
        if not j.get("streams"): say("FAIL फ़ाइल नहीं खुली", v); continue
        say(name, v, "MB", int(j["format"]["size"]) // 1_000_000, "sec", j["format"]["duration"], [(s["codec_name"], s.get("width"), s.get("height"), s["duration"], s.get("nb_frames")) for s in j["streams"]])
        e = ff("ffmpeg", "-v", "error", "-i", p, "-fps_mode", "passthrough", "-f", "null", "-")
        bad = [x for x in e.stderr.splitlines() if x.strip() and "monotonically" not in x and "Last message repeated" not in x]  # बराबर dts केवल null muxer की शिकायत है
        say("OK पूरा decode" if e.returncode == 0 and not bad else "FAIL decode " + " ".join(bad)[:300])
        d = float(j["format"]["duration"])
        for i, at in enumerate((3, d / 2, max(0, d - 2))): ff("ffmpeg", "-y", "-v", "error", "-ss", str(at), "-i", p, "-frames:v", "1", "-vf", "scale=360:-2", f"{OUT}/{name}_{v}_{i}.jpg")
        if sync:
            r = ff(sys.executable, os.path.join(os.path.dirname(__file__), "sync.py"), p, f"{OUT}/{name}_{v}.sync.csv"); say("SYNC", r.stdout.strip(), r.stderr.strip()[-300:])
        if os.path.getsize(p) < 90_000_000: subprocess.run(["cp", p, OUT])
        os.remove(p)
boot()
if JOB in ("mid", "midslow"): # Android 11 के emulator का kernel हर टुकड़े पर serial console पर चेतावनी छापता है; उसे चुप करें
    say("root", adb("root")); time.sleep(5); adb("wait-for-device"); sh("dmesg -n 1"); say("printk", sh("cat /proc/sys/kernel/printk"))
say("install", adb("install", "-g", APK, t=400)); say("sdk", sh("getprop ro.build.version.sdk"))
sh(f"appops set {PKG} SYSTEM_ALERT_WINDOW deny"); sh("cmd media_session volume --stream 3 --set 12")
if JOB == "long60": check("long60", run("long60", "long 60 events", 5400))
if JOB in ("barrier", "noguard"):
    sh("touch /data/local/tmp/qa_barrier; chmod 644 /data/local/tmp/qa_barrier")
    if JOB == "noguard": sh("touch /data/local/tmp/qa_noguard; chmod 644 /data/local/tmp/qa_noguard")
    check(JOB, run(JOB, "long 6 events", 1500))
    say("LOG", ff("grep", "-h", "OPrepRec", f"{OUT}/{JOB}.logcat").stdout[-3000:])
if JOB in ("flood", "slowaac"):
    sh(f"touch /data/local/tmp/qa_{JOB}; chmod 644 /data/local/tmp/qa_{JOB}")
    check(JOB, run(JOB, "long 5", 1200))
    say("LOG", ff("grep", "-h", "OPrepRec", f"{OUT}/{JOB}.logcat").stdout[-3000:])
if JOB in ("mid", "midslow"):
    if JOB == "midslow": sh("touch /data/local/tmp/qa_slowaac; chmod 644 /data/local/tmp/qa_slowaac")
    check(JOB, run(JOB, "long 16 events", 2400))
    say("LOG", ff("grep", "-h", "OPrepRec", f"{OUT}/{JOB}.logcat").stdout[-3000:], "PAT", ff("grep", "-c", "x86/PAT", f"{OUT}/{JOB}.logcat").stdout)
if JOB == "long60": say("LOG", ff("grep", "-h", "OPrepRec", f"{OUT}/{JOB}.logcat").stdout[-3000:])
if JOB == "leak": check("leak", run("leak", "long 32 events", 2900))
if JOB == "leaknocam": check("leaknocam", run("leaknocam", "long 32 events nocam", 2900))
if JOB == "split": check("split", run("split", "long 3", 900), sync=False)
if JOB == "events":
    check("short", run("short", "short", 700))
    for w in ("kill", "swipe", "power"):
        a = run(w, f"cut {w}", 600); b = run(w + "2", "recover", 300)
        say(w, "OK वीडियो बचा" if a or b else "FAIL वीडियो नहीं मिला"); check(w, a + b)
    check("lock", run("lock", "cut lock", 600))
    check("space", run("space", "cut space", 600)); sh("rm -f /data/local/tmp/fill")
