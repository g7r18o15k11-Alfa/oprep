"""परखने की अलग प्रति (ALFA फ़ोन परख), जैसी Boss के फ़ोन पर लगेगी: 1.2.3 पहले से लगी हो, उसका डेटा और डायलर न छुए; अनुमतियाँ असली बटनों से; कॉल पर कार्ड आए।
उपयोग: parakh_test.py <parakh.apk> <out> <old-debug.apk>। सब नंबर नक़ली।"""
import os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'signed_test.py'), encoding='utf-8').read().split('\ndef main():')[0])
OLDP, PKG, OLD = 'in.alfaacademy.dialer', 'in.alfaacademy.dialer.parakh', sys.argv[3]
SDK = int(sh('getprop ro.build.version.sdk') or 0)


def win(): x = sh('dumpsys window windows'); i = x.find('ALFA-ext'); return x[i:i + 500] if i >= 0 else ''
def scr(): return PKG in (sh('cmd role get-role-holders android.app.role.CALL_SCREENING') if SDK >= 31 else (lambda x: x[x.find('name=android.app.role.CALL_SCREENING'):][:200])(sh('dumpsys role')))


def main():
    old = role(); say('SDK', SDK, old); sh('settings put system screen_off_timeout 1800000'); sh('wm dismiss-keyguard'); adb('logcat', '-c'); say(adb('install', '-g', OLD, t=180))
    sh(f"am broadcast -n {OLDP}/.TestRx --es do note --es num {A} --es txt 'puraana-note'"); sh(f'am start -n {OLDP}/.MainActivity'); time.sleep(6); sh('input keyevent HOME')
    check('परख वाली प्रति 1.2.3 के साथ लगी', 'Success' in adb('install', APK, t=180)); check('दोनों ऐप फ़ोन में', all(re.search(r'package:' + re.escape(p) + r'\s', sh('pm list packages') + '\n') for p in (OLDP, PKG)))
    x = sh(f'dumpsys package {PKG}'); check('जाँच वाला दरवाज़ा नहीं', 'TestRx' not in x and 'DEBUGGABLE' not in x)
    sh(f'am start -W -n {PKG}/in.alfaacademy.dialer.MainActivity'); ok = wait(lambda: 'फ़ोन की अनुमतियाँ' in texts(), 60); shot('p1_open'); check('खुला, अनुमति का पन्ना आया', ok and 'कॉलर ID बनाएँ' in texts(), texts()[:300])
    tap('^अगला: कॉलर ID'); time.sleep(2); shot('p2_cid'); tap('^ALFA फ़ोन परख$'); tap('(?i)^set as default$'); check('कॉलर ID बना (असली बटन से)', wait(scr), texts()[:300]); check('डायलर वही पुराना रहा', role() == old, role())
    time.sleep(1); tap('^अगला: कॉन्टैक्ट', 2) or tap('^दें$')
    wait(lambda: 'फ़ोन की अनुमतियाँ' not in texts(), 12)     # पूछने वाला डिब्बा आने तक
    for _ in range(9):
        if 'फ़ोन की अनुमतियाँ' in texts(): break
        tap('(?i)^(allow|while using the app|allow all)$', 2)
    time.sleep(1); shot('p3_perm'); t = texts(); p = set(re.findall(r'(android\.permission\.\w+): granted=true', sh(f'dumpsys package {PKG}'))); check('अनुमतियाँ मिलीं, फ़ोन-स्थिति भी उसी में', {f'android.permission.{k}' for k in ('READ_CONTACTS', 'READ_CALL_LOG', 'CALL_PHONE', 'READ_PHONE_STATE')} <= p, p)
    'अगला: सूचना' in t and tap('^अगला: सूचना'); tap('(?i)^allow$', 2); time.sleep(1); got = 'allow' in sh(f'appops get {PKG} SYSTEM_ALERT_WINDOW').lower(); got or tap('^अगला: दूसरे ऐप'); time.sleep(3); shot('p4_overlay'); check('"दूसरे ऐप के ऊपर": कॉलर ID के साथ ही मिली, या उसकी सेटिंग खुली', got or 'settings' in top().lower(), (got, top())); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh('input keyevent HOME'); time.sleep(1)
    adb('emu', 'gsm', 'call', A); check('कॉल पर कार्ड आया, परख वाली प्रति का', wait(lambda: PKG in win()), win()[:300]); time.sleep(3); shot('p5_ring'); adb('emu', 'gsm', 'accept', A); time.sleep(4); shot('p6_talk'); tap('^नोट$') if SDK >= 34 else None; time.sleep(2); shot('p7_card'); adb('emu', 'gsm', 'cancel', A); time.sleep(6); shot('p8_after')
    x = sh(f'dumpsys package {OLDP}'); check('पुराना ऐप वैसा ही: 1.2.3', 'versionName=1.2.3' in x); n = sh(f'run-as {OLDP} ls databases'); check('पुराने ऐप का डेटा बचा', 'alfa.db' in n, n)
    check('कहीं नहीं गिरा', alive() and not re.search(r'FATAL EXCEPTION[\s\S]{0,200}' + re.escape(OLDP), adb('logcat', '-d', '-s', 'AndroidRuntime:E'))); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-300000:])


try: main()
except Exception: import traceback; say('FAIL जाँच रुकी', traceback.format_exc()[-900:]); shot('p99')
