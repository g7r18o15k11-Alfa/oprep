"""release रूप (नकली config, जाँच-चाबी): लगे, खुले, और 40 बार ज़बरदस्ती बंद करके खोलने पर हर बार टिके"""
import re, subprocess, sys, time

PKG, OUT = 'in.alfaacademy.academy', sys.argv[1]
log = open(f'{OUT}/log.txt', 'w')


def say(*a): s = ' '.join(map(str, a)); print(s, flush=True); log.write(s + '\n'); log.flush()
def adb(*a):
    try: r = subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=60); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: return ''
def sh(c): return adb('shell', c)
def crashes(): return sh(f'dumpsys activity exit-info {PKG} | head -30') + '\n' + sh("logcat -d | grep -E 'ALFA|chromium|Killing|died|lowmemory|lmkd|has died|am_kill' | tail -25") + '\n' + sh('logcat -d -b crash | tail -60') + '\n' + sh('ls -la /data/tombstones | tail -12') + '\n' + sh("for f in $(ls -t /data/tombstones/* | grep -v pb | head -2); do head -45 $f; done")


def loop(pkg, act, n):
    """n बार ज़बरदस्ती बंद करके खोलना; कितनी बार अपने-आप बंद हुआ"""
    bad = 0
    for i in range(n):
        sh(f'am force-stop {pkg}'); adb('logcat', '-c'); sh('rm -f /data/tombstones/*'); sh(f'am start -n {act}'); time.sleep(3); p1 = sh(f'pidof {pkg}'); time.sleep(4 if i else 10); p2 = sh(f'pidof {pkg}')
        if not (p1 and p1 == p2): bad += 1; say('  दौर', i + 1, repr(p1), repr(p2)); say(crashes()[:9000] if bad < 3 else '')
        if pkg == PKG and i in (0, n - 1): subprocess.run(f'adb exec-out screencap -p > {OUT}/{i + 1}.png', shell=True)
    say('  ', pkg, n, 'बार, अपने-आप बंद:', bad); return bad


adb('root'); time.sleep(3); adb('wait-for-device'); say(open('/proc/cpuinfo').read().split('model name')[1].split('\n')[0])
# पन्ना चलाने वाली प्रक्रिया मारकर देखना: ऐप बंद न हो, पन्ना फिर खुले
sh(f'am start -n {PKG}/.MainActivity'); time.sleep(12); g = 0
for i in range(3):
    p1 = sh(f'pidof {PKG}'); adb('logcat', '-c'); ps = sh("ps -A -o PID,NAME | grep -i sandboxed_process | grep -i webview"); say('  पन्ने की प्रक्रिया', ps)
    for l in ps.splitlines(): sh('kill -9 ' + l.split()[0])
    time.sleep(9); p2 = sh(f'pidof {PKG}'); again = sh("ps -A -o NAME | grep -i sandboxed_process | grep -ic webview"); lg = sh('logcat -d -s ALFA | tail -2'); ok = bool(ps and p1 and p1 == p2 and again != '0'); g += ok; say('  मारा', i + 1, p1, p2, again, lg[-120:]); time.sleep(55 if i == 1 else 1)
    if not ok: say(crashes()[:5000])
subprocess.run(f'adb exec-out screencap -p > {OUT}/again.png', shell=True); say('PASS' if g == 3 else 'FAIL', 'पन्ने की प्रक्रिया 3 बार मारी, ऐप बचा और पन्ना लौटा:', g)
a = loop(PKG, f'{PKG}/.MainActivity', 80)
# तुलना: वही फ़ोन, हमारा कोड नहीं (Google का अपना WebView-ऐप और सादा सेटिंग ऐप)
b = loop('com.android.settings', 'com.android.settings/.Settings', 25); c = 0
say('PASS' if not a else 'FAIL', '80 बार खुला और टिका; बंद', a, '| तुलना: सेटिंग (25)', b)
