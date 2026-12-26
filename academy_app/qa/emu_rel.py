"""release रूप (नकली config, जाँच-चाबी): लगे, खुले, और 25 बार ज़बरदस्ती बंद करके खोलने पर हर बार टिके"""
import re, subprocess, sys, time

PKG, OUT = 'in.alfaacademy.academy', sys.argv[1]
log = open(f'{OUT}/log.txt', 'w')


def say(*a): s = ' '.join(map(str, a)); print(s, flush=True); log.write(s + '\n'); log.flush()
def adb(*a):
    try: r = subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=60); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: return ''
def sh(c): return adb('shell', c)
def texts():
    for _ in range(4):
        if 'dumped' in sh('uiautomator dump /sdcard/u.xml'): return adb('exec-out', 'cat', '/sdcard/u.xml')
        time.sleep(1)
    return ''


bad = 0
for i in range(25):
    sh(f'am force-stop {PKG}'); adb('logcat', '-c'); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(3); p1 = sh(f'pidof {PKG}'); time.sleep(4 if i else 12); p2 = sh(f'pidof {PKG}')
    top = sh("dumpsys activity activities | grep -m1 ResumedActivity"); ok = p1 and p1 == p2 and PKG in top
    if not ok:
        bad += 1; say('  दौर', i + 1, p1, p2, top); say(sh(f"logcat -d | grep -iE '{PKG}|webview|lowmem|am_kill|FATAL|WINDOW DIED' | tail -40"))
    if i in (0, 24): t = texts(); say('PASS' if 'Google खाता चुनें' in t else 'FAIL', 'साइन-इन पन्ना दिखा, दौर', i + 1); subprocess.run(f'adb exec-out screencap -p > {OUT}/{i + 1}.png', shell=True)
say('PASS' if not bad else 'FAIL', '25 बार खुला और टिका; बिगड़े', bad)
