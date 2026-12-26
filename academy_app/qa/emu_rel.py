"""release रूप (नकली config, जाँच-चाबी): लगे, खुले, और 40 बार ज़बरदस्ती बंद करके खोलने पर हर बार टिके"""
import re, subprocess, sys, time

PKG, OUT = 'in.alfaacademy.academy', sys.argv[1]
log = open(f'{OUT}/log.txt', 'w')


def say(*a): s = ' '.join(map(str, a)); print(s, flush=True); log.write(s + '\n'); log.flush()
def adb(*a):
    try: r = subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=60); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: return ''
def sh(c): return adb('shell', c)
def crashes(): return sh('logcat -d -b crash | tail -60') + '\n' + sh('ls -la /data/tombstones | tail -12') + '\n' + sh("for f in $(ls -t /data/tombstones/* | grep -v pb | head -2); do head -45 $f; done")


def loop(pkg, act, n):
    """n बार ज़बरदस्ती बंद करके खोलना; कितनी बार अपने-आप बंद हुआ"""
    bad = 0
    for i in range(n):
        sh(f'am force-stop {pkg}'); adb('logcat', '-c'); sh('rm -f /data/tombstones/*'); sh(f'am start -n {act}'); time.sleep(3); p1 = sh(f'pidof {pkg}'); time.sleep(4 if i else 10); p2 = sh(f'pidof {pkg}')
        if not (p1 and p1 == p2): bad += 1; say('  दौर', i + 1, repr(p1), repr(p2)); say(crashes()[:9000] if bad < 3 else '')
        if pkg == PKG and i in (0, n - 1): subprocess.run(f'adb exec-out screencap -p > {OUT}/{i + 1}.png', shell=True)
    say('  ', pkg, n, 'बार, अपने-आप बंद:', bad); return bad


adb('root'); time.sleep(3); adb('wait-for-device'); say(open('/proc/cpuinfo').read().split('model name')[1].split('\n')[0])
a = loop(PKG, f'{PKG}/.MainActivity', 40)
# तुलना: वही फ़ोन, हमारा कोड नहीं (Google का अपना WebView-ऐप और सादा सेटिंग ऐप)
b = loop('com.android.settings', 'com.android.settings/.Settings', 40); c = loop('com.android.chrome', 'com.android.chrome/com.google.android.apps.chrome.Main', 40)
say('PASS' if not a else 'FAIL', '40 बार खुला और टिका; बंद', a, '| तुलना: सेटिंग', b, 'Chrome', c)
