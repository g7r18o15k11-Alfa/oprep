"""असली ऐप की रिकॉर्डिंग (GitHub emulator)। rec.py <out> <apk>
ऐप "QA …" पंक्तियाँ छापता है: CMD, SHOT, SCREEN, KEY BACK, GPS warm/go, REC start/stop, DONE।"""
import math
import queue
import subprocess
import sys
import threading
import time

OUT, APK = sys.argv[1:3]
GPS = (sys.argv + ["rec_test"])[3] == "rec_test"
PKG = "in.alfaacademy.oprep.direct"
rep = open(f"{OUT}/result.txt", "w", encoding="utf-8")
T0 = time.time()


def say(*a):
    s = f"{time.time() - T0:8.2f} " + " ".join(str(x) for x in a)
    print(s, flush=True)
    rep.write(s + "\n")
    rep.flush()


def adb(*a, t=60):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "TIMEOUT"


def screen(n):
    with open(f"{OUT}/{n}.png", "wb") as f:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)


# ---- रास्ता: बंद घेरा (गाँव की सड़क जैसा), कुल 1640 मी; समय → दूरी नीचे की तालिका से
def loop():
    p = []
    for i in range(4001):
        a = 2 * math.pi * i / 4000 - math.pi / 2
        r = 1 + .16 * math.sin(2 * a + .6) + .10 * math.sin(3 * a + 1.9) + .05 * math.cos(5 * a)
        p.append((1.25 * r * math.cos(a), r * math.sin(a)))
    cum = [0]
    for (x0, y0), (x1, y1) in zip(p, p[1:]):
        cum.append(cum[-1] + math.hypot(x1 - x0, y1 - y0))
    k = 1640 / cum[-1]
    return [(x * k, y * k) for x, y in p], [c * k for c in cum]


PTS, CUM = loop()
# पहले 400 मी 39.3 से प्रति 200 (5:16, 40 अंक) → फिर 35.2 से (4:51, 50 अंक); बीच में कोई डगमग नहीं
PACE = [(0, 0), (39.3, 200), (78.6, 400)] + [(78.6 + 35.2 * k, 400 + 200 * k) for k in range(1, 9)]


def at(tab, x):
    for (a, b), (c, d) in zip(tab, tab[1:]):
        if x <= c:
            return b + (d - b) * (x - a) / (c - a)
    return tab[-1][1]


def pos(m):
    m = min(m, CUM[-1])
    lo, hi = 0, len(CUM) - 1
    while lo < hi:
        mid = (lo + hi) // 2
        lo, hi = (mid + 1, hi) if CUM[mid] < m else (lo, mid)
    x, y = PTS[lo]
    return 26.10 + (y - PTS[0][1]) / 111195, 87.95 + (x - PTS[0][0]) / (111195 * math.cos(math.radians(26.1)))


go = [None]


def gps():
    n = 0
    while True:
        m = 0 if go[0] is None else at(PACE, time.time() - go[0])
        la, lo = pos(m)
        adb("emu", "geo", "fix", f"{lo:.7f}", f"{la:.7f}", "50")
        n += 1
        time.sleep(max(0, .25 - (time.time() % .25)))


recproc = []


def rec_start():
    say("REC-T0")
    recproc.append(subprocess.Popen(["adb", "shell", "screenrecord --bit-rate 24000000 --time-limit 0 /sdcard/rec.mp4 || for i in 1 2 3 4; do screenrecord --bit-rate 24000000 --time-limit 180 /sdcard/rec_$i.mp4; done"]))


def rec_stop():
    adb("shell", "touch /sdcard/stop; pkill -INT screenrecord")
    time.sleep(1)
    adb("shell", "pkill -INT screenrecord")
    time.sleep(6)
    recproc[0].kill()


say("api", adb("shell", "getprop", "ro.build.version.sdk"), adb("shell", "wm", "size"), adb("shell", "wm", "density"))
adb("root"); time.sleep(3); adb("wait-for-device")
for k, v in [("global hide_error_dialogs", "1"), ("system show_touches", "1"), ("global sysui_demo_allowed", "1"), ("global heads_up_notifications_enabled", "0")]:
    adb("shell", f"settings put {k} {v}")
adb("shell", "svc wifi enable; svc data enable")
say("install", adb("install", "--no-incremental", "-g", APK, t=400).splitlines()[-1:])
D = "am broadcast -a com.android.systemui.demo -e command "
for x in ["enter", "clock -e hhmm 0545", "battery -e level 86 -e plugged false", "network -e wifi show -e level 4 -e fully true", "network -e mobile show -e datatype none -e level 4 -e fully true", "notifications -e visible false"]:
    adb("shell", D + x)
if GPS:
    threading.Thread(target=gps, daemon=True).start()
else:  # छोटी स्क्रीन = runner पर दुगने फ़्रेम
    adb("shell", "wm size 810x1800; wm density 315")
    time.sleep(4)
adb("logcat", "-G", "16M"); adb("logcat", "-c")
lc = subprocess.Popen(["adb", "logcat", "-v", "epoch"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
q = queue.Queue()
threading.Thread(target=lambda: [q.put(x) for x in lc.stdout] + [q.put(None)], daemon=True).start()
adb("shell", "am", "start", "-n", f"{PKG}/com.alfaacademy.oprep.MainActivity", "--ez", "enable-impeller", "false")
end = time.time() + 1500
with open(f"{OUT}/logcat.txt", "w", encoding="utf-8") as log:
    while time.time() < end:
        try:
            line = q.get(timeout=5)
        except queue.Empty:
            continue
        if line is None:
            break
        log.write(line)
        if "FATAL EXCEPTION" in line or "Fatal signal" in line:
            say("CRASH", line.strip()[:300])
        if "QA " not in line or "flutter" not in line:
            continue
        c = line.split("QA ", 1)[1].rstrip()
        say(c)
        if c == "GPS go":
            go[0] = time.time()
        elif c == "REC start":
            rec_start()
        elif c == "REC stop":
            rec_stop()
        elif c == "KEY BACK":
            adb("shell", "input", "keyevent", "4")
        elif c.startswith("CMD "):
            adb("shell", c[4:])
        elif c.startswith(("SHOT ", "SCREEN ")):
            threading.Thread(target=screen, args=(c.split(" ", 1)[1],)).start()
        elif c.startswith("DONE"):
            break
if not adb("shell", "ls /sdcard/rec*.mp4").startswith("/sdcard"):
    rec_stop()
time.sleep(3)
say(adb("shell", "ls -la /sdcard/rec*.mp4"))
for x in adb("shell", "ls /sdcard/rec*.mp4").split():
    say(adb("pull", x, OUT, t=300))
for x in adb("shell", f"find /sdcard/Music /sdcard/Android/data/{PKG} /data/data/{PKG} /data/media/0 -name 'say_*.wav' 2>/dev/null").split():
    adb("pull", x, OUT)
say("आवाज़ फ़ाइलें", subprocess.run(f"ls {OUT} | grep -c wav", shell=True, capture_output=True, text=True).stdout.strip())
screen("end")
