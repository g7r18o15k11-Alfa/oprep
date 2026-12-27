"""mindmap_test.dart वाला APK चलाना और हर "QA SHOT" पर दो तस्वीरें लेना: फ़ोन की स्क्रीन (adb) और ऐप के अंदर वाली।
चलाना: drive.py <नतीजे का फ़ोल्डर> <apk> <सीमा सेकंड> [am start के और विकल्प]"""
import queue
import subprocess
import sys
import threading
import time

OUT, APK, LIMIT = sys.argv[1], sys.argv[2], int(sys.argv[3])
PKG = "in.alfaacademy.oprep.direct"


def adb(*a, t=60):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "TIMEOUT"


def screen(name):
    with open(f"{OUT}/{name}.screen.png", "wb") as f:
        try:
            subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)
        except subprocess.TimeoutExpired:
            print("screencap TIMEOUT", flush=True)


print("install", adb("install", "-g", APK, t=400), flush=True)
adb("logcat", "-c")
lc = subprocess.Popen(["adb", "logcat", "-v", "time"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
q = queue.Queue()
threading.Thread(target=lambda: [q.put(x) for x in lc.stdout] + [q.put(None)], daemon=True).start()
print(adb("shell", "am", "start", "-W", "-n", f"{PKG}/com.alfaacademy.oprep.MainActivity", *sys.argv[4:]), flush=True)
end = time.time() + LIMIT
last = time.time()
with open(f"{OUT}/logcat.txt", "w", encoding="utf-8") as log:
    while time.time() < end:
        try:
            line = q.get(timeout=5)
        except queue.Empty:
            line = ""
        if line is None:
            print("logcat बंद हो गया", flush=True)
            break
        log.write(line)
        if "QA " in line and "flutter" in line:
            print(line.rstrip(), flush=True)
            last = time.time()
        if "FATAL" in line or "Fatal signal" in line:
            print(line.rstrip()[:300], flush=True)
        if "QA SHOT " in line:
            name, path = line.split("QA SHOT ", 1)[1].split()[:2]
            screen(name)
            if path.startswith("/"):
                adb("pull", f"{path}/{name}.png", f"{OUT}/{name}.app.png")
        if "QA KEY BACK" in line:
            adb("shell", "input", "keyevent", "4")
        if "QA TAP " in line:
            adb("shell", "input", "tap", *line.split("QA TAP ", 1)[1].split()[:2])
        if "QA DENSITY " in line:
            adb("shell", "wm", "density", line.split("QA DENSITY ", 1)[1].split()[0])
        if "QA DONE" in line:
            break
        if time.time() - last > 200:
            print("200 सेकंड से कोई ख़बर नहीं; pid:", adb("shell", "pidof", PKG), flush=True)
            screen("stuck")
            break
lc.kill()
