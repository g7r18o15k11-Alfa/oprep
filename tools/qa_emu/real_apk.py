"""असली arm APK (0.6.0 → 0.6.1) emulator पर: इंस्टॉल, ऐप खुलना, ऊपर से अपडेट, डेटा बचना, crash।
दोनों APK एक ही अस्थायी key से sign हैं (असली key यहाँ नहीं आती)।"""
import re
import subprocess
import sys
import time

OUT, OLD, NEW = sys.argv[1:4]
PKG = "in.alfaacademy.oprep.direct"
log = open(f"{OUT}/real.log", "w", encoding="utf-8")


def say(*a):
    s = " ".join(str(x) for x in a)
    print(s, flush=True)
    log.write(s + "\n")
    log.flush()


def adb(*a, t=300):
    try:
        r = subprocess.run(["adb", *a], capture_output=True, text=True, errors="replace", timeout=t)
        return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired:
        return "TIMEOUT"


def shot(n):
    with open(f"{OUT}/{n}.png", "wb") as f:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f, timeout=60)
    adb("shell", "uiautomator", "dump", "/sdcard/u.xml", t=60)
    x = adb("shell", "cat", "/sdcard/u.xml", t=60)
    nodes = re.findall(r'(?:text|content-desc)="([^"]+)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)
    say(n, "UI:", " | ".join(k[0].replace("&#10;", " ") for k in nodes[:25]))
    return nodes


def tap(nodes, *words):
    for w in words:
        for n in nodes:
            if w in n[0]:
                x, y = (int(n[1]) + int(n[3])) // 2, (int(n[2]) + int(n[4])) // 2
                adb("shell", "input", "tap", str(x), str(y))
                say("tap", n[0][:40], x, y)
                return True
    say("tap: नहीं मिला", words)
    return False


def launch(n):
    t0 = time.time()
    say(n, adb("shell", "am", "start", "-W", "-n", f"{PKG}/com.alfaacademy.oprep.MainActivity"))
    time.sleep(45)
    say(n, "pid", adb("shell", "pidof", PKG), "sec", round(time.time() - t0))
    return shot(n)


def version():
    d = adb("shell", "dumpsys", "package", PKG)
    say("version", re.findall(r"version(?:Code|Name)=\S+", d)[:2], re.findall(r"(?:firstInstallTime|lastUpdateTime|primaryCpuAbi)=.*", d)[:3])


say("api", adb("shell", "getprop", "ro.build.version.sdk"), "abi", adb("shell", "getprop", "ro.product.cpu.abilist"))
adb("logcat", "-c")
say("install 0.6.0:", adb("install", "--abi", "arm64-v8a", OLD, t=600))
version()
ns = launch("a1_old_open")
if tap(ns, "हाँ", "Yes", "18+"):
    time.sleep(6)
ns = shot("a2_old_after_age")
adb("shell", "am", "force-stop", PKG)
say("install -r 0.6.1:", adb("install", "-r", "--abi", "arm64-v8a", NEW, t=600))
version()
ns = launch("b1_new_open")
say("आयु का सवाल दोबारा पूछा:", any("18+" in n[0] for n in ns))
adb("shell", "am", "force-stop", PKG)
ns = launch("b2_new_reopen")
with open(f"{OUT}/crash.txt", "w", encoding="utf-8") as f:
    f.write(adb("logcat", "-d", "-b", "crash"))
with open(f"{OUT}/logcat.txt", "w", encoding="utf-8") as f:
    f.write(adb("logcat", "-d"))
c = open(f"{OUT}/crash.txt", encoding="utf-8").read()
say("crash lines for app:", c.count(PKG))
# नए सिरे से 0.6.1 (पुराना ऐप न हो)
say("uninstall", adb("uninstall", PKG))
say("fresh install 0.6.1:", adb("install", NEW, t=600))
ns = launch("c1_fresh_open")
tap(ns, "हिं")
time.sleep(4)
shot("c2_fresh_hindi")
