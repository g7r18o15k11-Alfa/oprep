"""drive.py <apk> <नाम>: music_test.dart के हर पड़ाव पर फ़ोन की अपनी audio-सूची से देखना कि संगीत का player सच में चल रहा है।"""
import re, subprocess, sys, threading, queue, time
APK, NAME = sys.argv[1:3]
PKG = "in.oprep.app"
def adb(*a, t=90):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: return "TIMEOUT"
def sh(c, t=90): return adb("shell", c, t=t)
def say(*a): print(time.strftime("%H:%M:%S"), *a, flush=True)
def players():
    """हमारे ऐप के सब player: (type, usage, content, state)"""
    pid = sh(f"pidof {PKG}").split(); out = []
    for l in sh("dumpsys audio").splitlines():
        m = re.search(r"AudioPlaybackConfiguration piid:(\d+).*?type:(\S+).*?u/pid:\d+/(\d+).*?state:(\w+).*?usage=(\S+) content=(\S+)", l)
        if m and m[3] in pid: out.append((m[1], m[2].split(".")[-1], m[5], m[6], m[4]))
    return out
def music(ps): return [p for p in ps if p[1] == "AudioTrack" and p[2] == "USAGE_GAME" and p[3] == "CONTENT_TYPE_MUSIC"]
def frames():
    """audio_flinger में ऐप के track की पंक्तियाँ (सर्वर तक पहुँचे frame बढ़ें = आवाज़ सच में बह रही है)"""
    pid = sh(f"pidof {PKG}").split()
    return [re.sub(r"\s+", " ", l.strip()) for l in sh("dumpsys media.audio_flinger").splitlines() if pid and re.search(rf"\b{pid[0]}\b", l) and re.search(r"\b22050\b", l)]
def main():
    adb("wait-for-device", t=300)
    for _ in range(100):
        if sh("getprop sys.boot_completed") == "1": break
        time.sleep(3)
    adb("root"); time.sleep(4); adb("wait-for-device"); time.sleep(12)
    sh("input keyevent 82"); sh("settings put global hide_error_dialogs 1"); sh("dmesg -n 1")
    say("install", adb("install", "-g", APK, t=400)); say("sdk", sh("getprop ro.build.version.sdk"))
    sh("cmd media_session volume --stream 3 --set 12"); sh("rm -f /data/local/tmp/qa_ack")
    adb("logcat", "-c")
    lc = subprocess.Popen(["adb", "logcat", "-v", "time"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    q = queue.Queue(); threading.Thread(target=lambda: [q.put(x) for x in lc.stdout] + [q.put(None)], daemon=True).start()
    launch = f"am start -n {PKG}/com.alfaacademy.oprep.MainActivity --ez enable-impeller false"
    say(sh(launch)); end = time.time() + 1500; rows = []; blocked = 0; done = False
    while time.time() < end and not done:
        try: l = q.get(timeout=5)
        except queue.Empty: continue
        if l is None: break
        if "FATAL EXCEPTION" in l or "Fatal signal" in l: say("CRASH", l.strip()[:200]); blocked += 1
        m = re.search(r"flutter.*?: QA (.*)", l)
        if not m: continue
        x = m[1].strip(); say(x)
        if x.startswith("BLOCKED"): blocked += 1
        if x.startswith("DONE"): done = True
        m = re.match(r"MARK (\d+) (\S+) want=(\w+) btn=(\w+) playing=(\w+) held=(\w+)(?: act=(\w+))?", x)
        if not m: continue
        n, name, want, btn, playing, held, act = m.groups()
        if act == "home": sh("input keyevent 3"); time.sleep(4)
        ps = players(); on = any(p[4] == "started" for p in music(ps)); f1 = frames(); time.sleep(1.2); f2 = frames()
        say("   players", ps); say("   flinger", f1, "->", f2)
        ok = on == (want == "on") and (btn in ("none", want) or act == "home")
        rows.append((n, name, want, "on" if on else "off", btn, held, "OK" if ok else "FAIL")); say("  ", rows[-1])
        if act == "home": sh(launch); time.sleep(2)
        sh(f"echo {n} > /data/local/tmp/qa_ack; chmod 644 /data/local/tmp/qa_ack")
    lc.kill()
    print(f"\n===== नतीजा {NAME} (sdk {sh('getprop ro.build.version.sdk')}): पड़ाव | चाहिए | फ़ोन में सच | बटन | रोक | नतीजा", flush=True)
    for r in rows: print(" | ".join(r), flush=True)
    print(f"RESULT {NAME} marks={len(rows)} fail={sum(r[6] == 'FAIL' for r in rows)} blocked={blocked} done={done}", flush=True)
main()
