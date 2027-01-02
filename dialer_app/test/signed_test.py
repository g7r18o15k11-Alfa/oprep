"""साइन की हुई release APK की जाँच, बाहर से (ऐप में कोई जाँच-द्वार नहीं): लगे, खुले, डायलर बने, कॉल आए-जाए, मूल डायलर लौटे।"""
import re, subprocess, sys, time

APK, OUT = sys.argv[1:3]
PKG, A, B = 'in.alfaacademy.dialer', '9000000001', '9000000002'
log = open(f'{OUT}/log.txt', 'a')


def say(*a):
    s = ' '.join(str(x) for x in a)
    print(s, flush=True); log.write(s + '\n'); log.flush()


def adb(*a, t=60):
    try: r = subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=t); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: say('  (adb अटका:', ' '.join(a)[:90], ')'); return ''


def sh(c, t=60): return adb('shell', c, t=t)
def check(name, ok, extra=''): say('PASS' if ok else 'FAIL', name, extra); return ok
def shot(n): subprocess.run(f'adb exec-out screencap -p > {OUT}/{n}.png', shell=True, timeout=60)


def ns():
    for _ in range(2):
        if 'dumped' in sh('uiautomator dump ' + ('--windows ' if SDK >= 34 else '') + '/sdcard/u.xml', 25):
            x = adb('exec-out', 'cat', '/sdcard/u.xml')
            return [q for q in ((m[1] or m[2], tuple(int(m[i]) for i in (3, 4, 5, 6))) for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x) if m[1] or m[2]) if q[1][3] <= 2280 and q[1][3] - q[1][1] > 8]    # केवल पर्दे पर दिखने वाले
        time.sleep(1)
    return []


def texts(): return ' | '.join(t for t, _ in ns())


def tap(rx, tries=5, at=None):
    """at: कॉल के पर्दे पर घड़ी चलती है, पुराना uiautomator वहाँ अटके तो बटन की जगह (1080 x 2280)"""
    for _ in range(tries):
        for t, (a, b, c, d) in ns():
            if re.search(rx, t): sh(f'input tap {(a + c) // 2} {(b + d) // 2}'); time.sleep(1.5); return t
        if at: sh(f'input tap {at[0]} {at[1]}'); time.sleep(1.5); return 'जगह से'
        time.sleep(1)
    say('  (नहीं मिला:', rx, ')', texts()[:300]); return ''


def wait(f, s=15):
    t = time.time()
    while time.time() - t < s:
        if f(): return True
        time.sleep(.7)
    return bool(f())


def role(): return re.findall(r'[\w.]+', sh('cmd role get-role-holders android.app.role.DIALER')) if SDK >= 31 else re.findall(r'[\w.]+', sh('telecom get-default-dialer'))
def call(): return max([int(x) for x in re.findall(r'mCallState=(\d)', sh('dumpsys telephony.registry'))] or [0])    # 0 ख़ाली, 1 घंटी, 2 चालू
def top(): return sh("dumpsys activity activities | grep -m2 -E 'ResumedActivity'")
def alive(): return not re.search(r'FATAL EXCEPTION[\s\S]{0,200}' + re.escape(PKG), adb('logcat', '-d', '-s', 'AndroidRuntime:E'))


def main():
    old = role(); say('SDK', SDK, 'पुराना डायलर', old)
    sh('settings put system screen_off_timeout 1800000'); sh('wm dismiss-keyguard'); adb('logcat', '-c')
    check('APK लगी', 'Success' in adb('install', APK, t=180))
    x = sh(f'dumpsys package {PKG}'); say(*re.findall(r'versionName=\S+|versionCode=\d+|flags=\[[^\]]*\]', x)[:4])
    check('release बिल्ड, debug नहीं', 'DEBUGGABLE' not in x and 'TestRx' not in x); check('SMS, सूचना पढ़ने और accessibility की अनुमति नहीं', not re.search(r'_SMS|NOTIFICATION_LISTENER|ACCESSIBILITY', x))
    sh(f'am start -W -n {PKG}/.MainActivity'); wait(lambda: 'फ़ोन की अनुमतियाँ' in texts(), 60); t = texts(); shot('01_open')
    check('ऐप खुला, पहला पन्ना आया', 'फ़ोन की अनुमतियाँ' in t, t[:200])

    # डायलर बनाना: वही रास्ता जो फ़ोन पर होगा
    check('डायलर बनाने का बटन कहीं नहीं', 'डायलर बनाएँ' not in t, t[:300])
    sh(f'cmd role add-role-holder android.app.role.DIALER {PKG}'); sh(f'am force-stop {PKG}'); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(4); shot('02_role')      # पुराने संस्करण में डायलर बनाया हुआ हो, वह हालत
    check('डायलर बना', wait(lambda: PKG in role()), role())
    tap('^अगला: कॉन्टैक्ट', 2) or tap('^दें$')
    for i in range(9):
        t = texts()
        if 'फ़ोन की अनुमतियाँ' in t: break
        tap('(?i)^(allow|while using the app)$', 2)
    shot('03_perm'); p = sh(f'dumpsys package {PKG}')
    need = ['READ_CONTACTS', 'WRITE_CONTACTS', 'READ_CALL_LOG', 'CALL_PHONE']
    miss = [k for k in need if not re.search(rf'permission\.{k}: granted=true', p)]
    check('अनुमतियाँ बटन से मिलीं', not miss, miss)
    if SDK >= 33:
        tap('^अगला: सूचना', 2) or tap('^दें$'); tap('(?i)^allow$', 3); check('सूचना की अनुमति', bool(re.search(r'POST_NOTIFICATIONS: granted=true', sh(f'dumpsys package {PKG}'))))
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh('input keyevent HOME'); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(3); shot('04_steps')

    # आती कॉल
    sh('input keyevent HOME'); sh('input keyevent SLEEP'); time.sleep(2); adb('emu', 'gsm', 'call', A); check('कॉल आई', wait(lambda: call() == 1)); time.sleep(3)
    shot('05_ring')
    check('बंद पर्दे पर कॉल का पूरा पर्दा खुला', f'{PKG}/.CallActivity' in top(), top()); tap('^उठाएँ$', at=(794, 2005))
    check('कॉल उठी', wait(lambda: call() == 2)); time.sleep(3); shot('06_active'); check('अपना कॉल का पर्दा', f'{PKG}/.CallActivity' in top(), top())
    tap('^कॉल काटें$', at=(540, 2016)); check('कॉल कटी', wait(lambda: call() == 0)); time.sleep(2); shot('07_after'); tap('^हटाएँ$', 3)

    # जाती कॉल: दूसरे ऐप से नंबर, अपने कीपैड का बटन
    sh(f'am start -a android.intent.action.DIAL -d tel:{B} -n {PKG}/.MainActivity'); time.sleep(3); shot('08_dial'); say('  बटन', tap('^(SIM 1 से )?कॉल( करें)?$'))
    check('कॉल लगी', wait(lambda: call() == 2)); time.sleep(2); adb('emu', 'gsm', 'accept', B); time.sleep(3); shot('09_out')
    check('जाती कॉल अपने पर्दे पर', f'{PKG}/.CallActivity' in top(), top()); tap('^कॉल काटें$', at=(540, 2016)); check('जाती कॉल कटी', wait(lambda: call() == 0)); time.sleep(2); tap('^हटाएँ$', 3)

    # पुराने डायलर पर लौटना: ऐप के बटन से
    sh(f'am force-stop {PKG}'); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(5); tap('साइड पैनल खोलें'); any(tap('फ़ोन की अनुमतियाँ', 1) or sh('input swipe 400 1800 400 500 300; sleep 1') for _ in range(4)); time.sleep(1); shot('10_setup'); tap('^(खोलें|डिफ़ॉल्ट ऐप का पन्ना खोलें)$', 2) or sh('am start -a android.settings.MANAGE_DEFAULT_APPS_SETTINGS'); time.sleep(3); shot('11_defaults')
    tap('(?i)^phone app$'); time.sleep(2); shot('12_choose'); tap('^Phone$'); time.sleep(2); shot('13_back')
    check('मूल डायलर लौटा', wait(lambda: PKG not in role() and bool(role())), role())
    sh('input keyevent HOME'); adb('emu', 'gsm', 'call', A); wait(lambda: call() == 1); time.sleep(4); shot('14_old_ring'); t = texts()
    check('लौटने के बाद कॉल मूल डायलर में', call() == 1 and 'काटें और संदेश' not in t and PKG not in top(), t[:300]); adb('emu', 'gsm', 'cancel', A); time.sleep(2)

    sh(f'am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:{PKG}'); time.sleep(5); shot('15_icon'); sh('input keyevent HOME'); time.sleep(1)
    # हटाकर देखना: डायलर बनाकर सीधे uninstall
    sh(f'cmd role add-role-holder android.app.role.DIALER {PKG}'); wait(lambda: PKG in role()); adb('uninstall', PKG); time.sleep(2)
    check('ऐप हटाने पर मूल डायलर अपने-आप', wait(lambda: PKG not in role() and bool(role())), role())
    check('कहीं नहीं गिरा', alive())


SDK = int(sh('getprop ro.build.version.sdk') or 0)
try: main()
except Exception:
    import traceback
    say('FAIL जाँच रुकी', traceback.format_exc()); shot('99_error')
open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-300000:])
