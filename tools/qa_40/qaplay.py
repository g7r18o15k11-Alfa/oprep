"""Play रूप: असली release का पहला खुलना (नेट बंद, फिर चालू) और परख-रूप का दौरा। qaplay.py <out> <release.apk> <profile.apk|-> <release,tour>"""
import sys
src = open("/tmp/qa/qa40.py", encoding="utf-8").read().split('\nsay("api"')[0].replace("in.alfaacademy.oprep.direct", "in.oprep.app")
exec(src)
say("api", adb("shell", "getprop", "ro.build.version.sdk"), "page", adb("shell", "getconf", "PAGE_SIZE"))
adb("root"); time.sleep(3); adb("wait-for-device")
adb("shell", "settings", "put", "global", "hide_error_dialogs", "1")


def fresh(tag, apk):
    adb("shell", "am", "force-stop", PKG)
    adb("logcat", "-c")
    say(tag, adb("shell", "am", "start", "-W", "-n", ACT, "--ez", "enable-impeller", "false").splitlines()[-4:])
    for i in range(1, 4):
        time.sleep(8)
        screen(f"{tag}_{i}")
    ns = [(t or d) for t, d, i, b in nodes() if (t or d)]
    say(tag, "दिखा:", ns[:25])
    if tapnode(r"I am 18|मैं 18", "उम्र", 2):
        time.sleep(4)
        screen(f"{tag}_age")
        say(tag, "दिखा:", [(t or d) for t, d, i, b in nodes() if (t or d)][:30])
    x = adb("logcat", "-d")
    open(f"{OUT}/logcat_{tag}.txt", "w", encoding="utf-8").write(x)
    say(tag, "pid", adb("shell", "pidof", PKG), "FATAL", x.count("FATAL EXCEPTION") + x.count("Fatal signal"), "crash", adb("logcat", "-d", "-b", "crash").count(PKG))


if "release" in PARTS:
    say("install:", adb("install", "--no-incremental", OLD, t=400).splitlines()[-1:])
    adb("shell", "cmd", "connectivity", "airplane-mode", "enable"); time.sleep(4)
    fresh("rel_offline", OLD)
    adb("shell", "cmd", "connectivity", "airplane-mode", "disable"); time.sleep(5)
    adb("shell", "pm", "clear", PKG)
    fresh("rel_online", OLD)
    fresh("rel_second", OLD)
if "tour" in PARTS:
    adb("uninstall", PKG)
    say("install:", adb("install", "--no-incremental", "-g", NEW, t=400).splitlines()[-1:])
    drive("onb", limit=300)
    adb("uninstall", PKG)
    say("install:", adb("install", "--no-incremental", "-g", NEW, t=400).splitlines()[-1:])
    drive("play", limit=2400)
say("crash buffer:", adb("logcat", "-d", "-b", "crash").count(PKG))
open(f"{OUT}/crash.txt", "w").write(adb("logcat", "-d", "-b", "crash"))
