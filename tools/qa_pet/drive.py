# परख 2: पुराना (1.1.0) और नया साथ-साथ
import re, subprocess, sys, threading, time
APK, PKG = sys.argv[1], "in.alfaacademy.physical"
def adb(*a, t=60):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: return "TIMEOUT"
sh = lambda c, t=60: adb("shell", c, t=t)
def say(*a): print(time.strftime("%H:%M:%S"), *a, flush=True)
adb("wait-for-device", t=300)
while sh("getprop sys.boot_completed") != "1": time.sleep(3)
time.sleep(10); sh("input keyevent 82"); sh("settings put global hide_error_dialogs 1")
say(adb("install", "-g", APK, t=400)); sh("cmd media_session volume --stream 3 --set 12"); say(sh("cmd media_session volume --stream 3 --get"))
stop = [False]
def gps():
    lat, i = 25.6, 0
    while not stop[0]:
        adb("emu", "geo", "fix", "87.9", f"{lat + i * 4.7 / 111195:.7f}"); i += 1; time.sleep(.95)
def audio():
    last = None
    while not stop[0]:
        pid = sh(f"pidof {PKG}"); out = []
        d = sh("dumpsys audio")
        for l in d.splitlines():
            m = re.search(r"AudioPlaybackConfiguration piid:(\d+).*?u/pid:(\d+)/(\d+).*?state:(\w+).*?usage=(\S+) content=(\S+)", l)
            if m and "started" == m[4]: out.append(("APP" if m[3] == pid else m[3], m[5], m[6]))
        if out != last: say("AUDIO", last := out)
        time.sleep(.25)
adb("logcat", "-c")
lc = subprocess.Popen(["adb", "logcat", "-v", "time"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
sh(f"am start -n {PKG}/com.alfaacademy.physical.MainActivity --ez enable-impeller false")
for f in (gps, audio): threading.Thread(target=f, daemon=True).start()
end = time.time() + 420
for l in lc.stdout:
    if re.search(r"flutter|MediaPlayer|TTS|TextToSpeech|FATAL|AndroidRuntime|MediaFocus", l) and not re.search(r"ApkAssets|ziparchive", l): say(l.strip()[:330])
    if "QA DONE" in l or "EXCEPTION CAUGHT" in l or time.time() > end: break
stop[0] = True; lc.kill()
