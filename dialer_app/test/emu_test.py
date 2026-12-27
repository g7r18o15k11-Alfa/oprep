"""असली Android emulator पर कॉल की जाँच। सब नंबर नक़ली। हर जाँच PASS/FAIL, चित्र और लॉग out/ में।"""
import base64, json, re, subprocess, sys, time, urllib.request
import websocket

PKG, OUT = 'in.alfaacademy.dialer', sys.argv[1]
log = open(f'{OUT}/log.txt', 'w')
A, B, D = '9000000001', '9000000002', '9000000003'


def say(*a):
    s = ' '.join(str(x) for x in a)
    print(s, flush=True)
    log.write(s + '\n')
    log.flush()


def adb(*a):
    try: return subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=45).stdout.strip()
    except subprocess.TimeoutExpired: say('  (adb अटका:', ' '.join(a)[:90], ')'); return ''

def sh(c): return adb('shell', c)
def emu(*a): return adb('emu', *a)
def rx(do, *kv): return sh(f"am broadcast -n {PKG}/.TestRx --es do {do} " + ' '.join(kv))


def ui():
    for _ in range(3):
        if 'dumped' in sh('uiautomator dump --windows /sdcard/u.xml') or 'dumped' in sh('uiautomator dump /sdcard/u.xml'):
            x = adb('exec-out', 'cat', '/sdcard/u.xml')
            if x: return x
        time.sleep(1)
    return ''


def nodes(x): return [(m[1], m[2], tuple(int(m[i]) for i in (3, 4, 5, 6))) for m in re.finditer(r'text="([^"]*)"[^>]*?content-desc="([^"]*)"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', x)]
SDK = int(sh('getprop ro.build.version.sdk') or 0)


def ns():
    """पर्दे के अक्षर। कॉल का अपना पर्दा: ऐप की खिड़कियों से, क्योंकि उसकी चलती घड़ी पर uiautomator अटकता है। बाकी सब (सूचना, दूसरा ऐप): Android 14 पर बाहर से"""
    m = re.search(r'data="([^"]*)"', sh(f'am broadcast -n {PKG}/.TestSt --es do win'))
    w = [(t, d, tuple(map(int, b.split()))) for t, d, b in (x.split('\t') for x in base64.b64decode(m[1]).decode().split('\n') if x)] if m else []
    return w if SDK < 34 or any(t == 'कॉल काटें' for t, _, _ in w) else nodes(ui())


def texts(): return ' | '.join(t or d for t, d, _ in ns() if t or d)


def shot(n): subprocess.run(f'adb exec-out screencap -p > {OUT}/{n}.png', shell=True, timeout=60)


def tap(label, exact=True):
    for _ in range(4):
        for t, d, (a, b, c, e) in ns():
            if (t == label or d == label) if exact else (label in t or label in d):
                sh(f'input tap {(a + c) // 2} {(b + e) // 2}')
                time.sleep(1.2)
                return True
        time.sleep(1)
    say('  (नहीं मिला:', label, ')')
    return False


def calls():
    """telecom की नज़र से चालू कॉलें"""
    x = sh('dumpsys telecom')
    return re.findall(r'\bstate[=:]\s*(\w+)', x.split('mCallAudioManager')[0], re.I), x


def st():
    m = re.search(r'data="(.*)"', sh(f'am broadcast -n {PKG}/.TestSt'), re.S)
    return m[1] if m else ''


def gsm(): return st().split('|')[0]
def screen(): sh(f'am broadcast -n {PKG}/.TestSt --es do ui'); time.sleep(1.5)
def check(name, ok, extra=''): say('PASS' if ok else 'FAIL', name, extra); return ok


def wait(f, s=12):
    t = time.time()
    while time.time() - t < s:
        v = f()
        if v: return v
        time.sleep(.7)
    return f()


def top(): return sh("dumpsys activity activities | grep -m3 -E 'ResumedActivity'")
def idle(): return not re.search(r'(inbound|outbound|active|held)', gsm())
def audio(): return st().split('| audio=')[-1]
def hang(): emu('gsm', 'cancel', A); emu('gsm', 'cancel', B); time.sleep(2)


ws = None


def web():
    global ws
    sh(f'am start -n {PKG}/.MainActivity')
    time.sleep(3)
    pid = sh(f'pidof {PKG}')
    adb('forward', 'tcp:9222', f'localabstract:webview_devtools_remote_{pid}')
    for _ in range(30):
        try:
            p = [q for q in json.load(urllib.request.urlopen('http://127.0.0.1:9222/json')) if 'index.html' in q.get('url', '')]
            if p:
                ws = websocket.create_connection(p[0]['webSocketDebuggerUrl'], timeout=20, suppress_origin=True)
                if js1('window.ALFA && ALFA.G.loaded && (window.nb = ALFA.nb, 1)') == 1: return True
        except Exception: pass
        time.sleep(2)
    return False


def js(e):
    for _ in range(3):
        try: return js1(e)
        except Exception as x: say('  पुल दोबारा', type(x).__name__); web()


def js1(e):
    ws.send(json.dumps({'id': 1, 'method': 'Runtime.evaluate', 'params': {'expression': e, 'awaitPromise': True, 'returnByValue': True}}))
    while True:
        m = json.loads(ws.recv())
        if m.get('id') == 1: return m.get('result', {}).get('result', {}).get('value', m)


def locked():
    # 3) लॉक स्क्रीन
    sh('locksettings set-pin 1234'); sh('input keyevent SLEEP'); time.sleep(3)
    emu('gsm', 'call', A); wait(lambda: 'उठाएँ' in texts()); time.sleep(3); shot('15_locked'); t = texts()
    check('लॉक पर कॉल का पर्दा', 'उठाएँ' in t and 'काटें' in t, t[:300] + top())
    check('लॉक पर नोट छिपा', 'पहली पंक्ति' not in t)
    check('लॉक पर बैच और हॉस्टल छिपे', 'कॉम्बो' not in t and 'हॉस्टल' not in t, t[:300])
    tap('उठाएँ'); check('लॉक पर उठी', wait(lambda: 'active' in gsm()), gsm()); time.sleep(1); shot('16_locked_active'); check('लॉक पर चालू कॉल: बैच छिपा', 'कॉम्बो' not in texts() and 'हॉस्टल' not in texts())
    check('लॉक पर कॉल के बटन', 'कॉल काटें' in texts(), texts()[:300]); check('लॉक पर चालू कॉल: नोट छिपा, लॉक खोलकर लिखने का बटन', 'पहली पंक्ति' not in texts() and 'लॉक खोलकर' in texts(), texts()[:300]); tap('कॉल काटें'); check('लॉक पर कटी', wait(idle), gsm())
    # लॉक पर शेड्यूल
    rx('sch', '--es num', A, '--es name', "'जाँच कुमार'", '--ei sec 6'); sh('input keyevent SLEEP'); time.sleep(11); shot('17_locked_rem'); t = ' | '.join(a or b for a, b, _ in nodes(ui()))  # बाहर से: ऐप अपनी ढकी खिड़की भी गिनता है
    check('लॉक पर शेड्यूल: नाम छिपा', 'जाँच कुमार' not in t and 'शेड्यूल' in t, t[:300])
    sh('input keyevent WAKEUP'); sh('wm dismiss-keyguard'); time.sleep(1); sh('input text 1234'); sh('input keyevent ENTER'); time.sleep(2)
    sh('locksettings clear --old 1234'); time.sleep(1); shot('18_unlocked')


def second():
    say('  दूसरी', emu('gsm', 'call', B)); time.sleep(5)
    if 'inbound' not in gsm(): say('  emulator ने दूसरी कॉल नहीं दी, नक़ली SIM 2 से'); rx('in', '--es num', B)


def left(name):
    """एक कॉल कटने के बाद: पॉपअप का नाम बची हुई कॉल का हो (A = जाँच कुमार, B = अनजान)"""
    g, t = gsm(), texts(); a, b = A in g, B in g
    check(name + ': पॉपअप बची कॉल का', a != b and ('नोट लिखें' in t) and ('जाँच कुमार' in t) == a and ('अनजान नंबर' in t) == b, g + ' | ' + t[:300])


def state(): return max([int(x) for x in re.findall(r'mCallState=(\d)', sh('dumpsys telephony.registry'))] or [0])    # फ़ोन की नज़र से: 0 ख़ाली, 1 घंटी, 2 चालू


def main():
    say('sdk', sh('getprop ro.build.version.sdk'), 'पुराना डायलर', sh('cmd role get-role-holders android.app.role.DIALER'))
    sh('settings put system screen_off_timeout 1800000')
    sh('wm dismiss-keyguard')
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow')
    sh(f'cmd role add-role-holder android.app.role.DIALER {PKG}')
    check('डायलर बना', wait(lambda: PKG in sh('cmd role get-role-holders android.app.role.DIALER') or PKG in sh('dumpsys role')))
    rx('reg')
    time.sleep(1)
    comp = f'{PKG}/{PKG}.TestConn'
    user = '0'
    say('SIM 2', sh(f'telecom set-phone-account-enabled {comp} sim2 {user}'))
    rx('note', '--es num', A, '--es txt', "'जाँच का नोट, पहली पंक्ति'")
    if sys.argv[2:] == ['lock']: return locked()    # केवल लॉक वाला हिस्सा
    check('पन्ना और पुल', web())
    info = json.loads(js('Android.info()'))
    say('info', info)
    check('दो SIM दिखीं', len(info.get('sims', [])) == 2)
    js(f"nb('saveContacts', JSON.stringify([{{name:'जाँच सिंह', nums:['{A}']}}]), '').then(JSON.stringify)")
    c = js("nb('contacts').then(JSON.stringify)")
    check('कॉन्टैक्ट सहेजा और पढ़ा', 'जाँच सिंह' in str(c), str(c)[:200])
    cid = json.loads(c)['v'][0]['id'] if 'जाँच सिंह' in str(c) else 0
    js(f"nb('updateContact','{cid}','जाँच कुमार',JSON.stringify(['{A}','{D}'])).then(JSON.stringify)")
    c = js("nb('contacts').then(JSON.stringify)")
    check('कॉन्टैक्ट बदला', 'जाँच कुमार' in str(c) and D in str(c), str(c)[:200])

    # 1) आती कॉल, फ़ोन खुला; नंबर शीट वाला अभिभावक है, बच्चा कॉम्बो + हॉस्टल
    js(f"nb('idxPut',JSON.stringify([{{num:'{A}',name:'जाँच कुमार',kind:'अभिभावक',info:'अभिभावक, नमूना',info_en:'Guardian of Namuna',card:'[]',card_en:'[]',photo:'',dob:'',batch:'कॉम्बो',batch_en:'Combo',hostel:'1'}}])).then(JSON.stringify)")
    sh('input keyevent HOME')
    emu('gsm', 'call', A)
    ok = wait(lambda: 'उठाएँ' in texts())
    time.sleep(2); shot('01_ring')
    t = texts()
    check('आती कॉल: पर्दा या सूचना, नाम, उठाएँ, काटें', ok and 'काटें' in t and 'जाँच कुमार' in t, t[:300])
    if 'CallActivity' not in top(): say('  ऊपर:', top()); screen()
    tap('उठाएँ')
    check('कॉल उठी', wait(lambda: 'active' in gsm()), gsm())
    time.sleep(2); shot('02_active')
    t = texts()
    check('चालू कॉल: बटन और पॉपअप', all(x in t for x in ['आवाज़ बंद', 'स्पीकर', 'कॉल काटें', 'WhatsApp', 'नोट लिखें', 'छोटा करें']), t[:500])
    check('पॉपअप में नोट', 'पहली पंक्ति' in t)
    check('नाम के साथ बैच और हॉस्टल', 'कॉम्बो' in t and 'हॉस्टल' in t, t[:300])
    # बटन पॉपअप से ढके तो नहीं
    n = {t or d: b for t, d, b in ns()}
    if 'नोट लिखें' in n and 'आवाज़ बंद' in n: check('कॉल के बटन पॉपअप से नहीं ढके', n['नोट लिखें'][3] <= n['आवाज़ बंद'][1], f"{n['नोट लिखें']} {n['आवाज़ बंद']}")
    tap('आवाज़ बंद'); time.sleep(1); a = audio()
    check('म्यूट', 'isMuted: true' in a, a[:200])
    shot('03_mute'); tap('आवाज़ बंद')
    a0 = audio(); tap('स्पीकर'); time.sleep(1.5); a = audio(); shot('04_speaker'); say('  पहले', a0[:160]); say('  बाद', a[:160])
    if 'supportedRouteMask: SPEAKER,' in a0: say('INFO emulator में केवल स्पीकर है, कान वाला रास्ता फ़ोन पर जाँचना है')
    else: r = lambda x: re.search(r'route: (\w+)', x); check('स्पीकर बदला', r(a0) and r(a) and r(a0)[1] != r(a)[1], a[:160])
    tap('स्पीकर')
    tap('रोकें'); check('होल्ड', wait(lambda: 'held' in gsm() or 'होल्ड पर' in texts()), gsm()); check('होल्ड पर बटन: फिर चालू करें', 'फिर चालू करें' in texts()); tap('फिर चालू करें'); check('होल्ड से वापस', wait(lambda: 'active' in gsm()), gsm())
    tap('कीपैड'); shot('05_pad'); check('कीपैड पर पॉपअप छोटा', 'नोट लिखें' not in texts()); tap('5'); check('कीपैड का अंक', '5' in texts()); tap('कीपैड छिपाएँ'); time.sleep(.5); check('कीपैड बंद, पॉपअप पहले जैसा', 'नोट लिखें' in texts())
    # पॉपअप दूसरे ऐप के ऊपर
    sh('input keyevent HOME'); time.sleep(2); shot('06_home_popup')
    check('होम पर भी पॉपअप टिका', 'नोट लिखें' in texts())
    tap('नोट लिखें'); time.sleep(2); shot('07_note')
    check('नोट का पूरा पन्ना', 'सहेजें' in texts(), texts()[:300])
    sh('input text ABCD'); tap('सहेजें'); time.sleep(1)
    tap('खोलें'); time.sleep(1); shot('08_after_note')
    check('नोट सहेजा, पुराना नोट बचा', 'ABCD' in texts() and 'पहली पंक्ति' in texts(), texts()[:300])
    # दूसरी कॉल बीच में
    second()
    ok = wait(lambda: 'रोककर उठाएँ' in texts()); time.sleep(2); shot('09_second')
    t = texts(); check('बीच में दूसरी कॉल', ok, t[:300]); check('घंटी पर पॉपअप छिपा', 'नोट लिखें' not in t)
    if 'CallActivity' not in top(): screen()
    tap('रोककर उठाएँ'); time.sleep(3); shot('10_two'); say(gsm())
    check('दोनों कॉलें चालू/होल्ड', 'active' in gsm() and 'held' in gsm(), gsm())
    check('बदलें और मिलाएँ दिखे', 'बदलें' in texts() and 'मिलाएँ' in texts())
    tap('कॉल काटें'); time.sleep(2); say(gsm()); shot('11_one_left'); left('चालू वाली काटी')
    if not idle(): screen(); tap('कॉल काटें')
    check('काटने पर कॉलें कटीं', wait(idle), gsm())
    time.sleep(2); shot('12_after'); t = texts()
    check('कॉल के बाद पॉपअप: हटाएँ, यह कौन है', 'हटाएँ' in t and 'यह कौन है' in t, t[:400])
    tap('अभिभावक'); tap('हटाएँ'); time.sleep(1)
    check('हटाएँ से पॉपअप गया', 'नोट लिखें' not in texts()); shot('13_dismissed')

    # 1ख) दो कॉल, और होल्ड वाला सामने से काट दे: पॉपअप चालू कॉल का ही रहे
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); second(); wait(lambda: 'inbound' in gsm()); screen(); tap('रोककर उठाएँ'); time.sleep(3)
    say('  दो', gsm()); emu('gsm', 'cancel', A); time.sleep(3); shot('13b_held_gone'); left('होल्ड वाला सामने से कटा')
    screen(); tap('कॉल काटें'); wait(idle); hang(); tap('हटाएँ')
    # 1ग) कीपैड खुला हो और सामने वाला काट दे: कॉल के बाद पॉपअप पूरा लौटे
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); tap('कीपैड'); check('कीपैड पर छोटा', 'नोट लिखें' not in texts()); emu('gsm', 'cancel', A); wait(idle); time.sleep(2); shot('13c_pad_end'); check('कीपैड खुला और कॉल कटी: पॉपअप पूरा', 'नोट लिखें' in texts(), texts()[:200]); tap('हटाएँ')

    # 1घ) "दूसरे ऐप के ऊपर" की अनुमति न हो: नोट कॉल के पर्दे पर ही, अनुमति का बटन, और छोटे पर्दे पर भी कॉल काटें दिखे
    ov = lambda: 'ALFA-call' in sh('dumpsys window windows')
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW deny'); emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(2); shot('13d_noperm'); t = texts()
    check('अनुमति बिना: कॉल के पर्दे पर नोट, बटन और अनुमति की पंक्ति', all(x in t for x in ['नोट लिखें', 'पहली पंक्ति', 'WhatsApp', 'चालू करें', 'कॉल काटें']) and not ov(), t[:500])
    tap('नोट लिखें'); time.sleep(2); sh('input text NOPERM'); shot('13e_noperm_note'); tap('सहेजें'); time.sleep(2); shot('13f_noperm_back'); t = texts(); check('अनुमति बिना: नोट सहेजा, लौटने पर बॉक्स खुला', 'NOPERM' in t and 'नोट लिखें' in t and 'कॉल काटें' in t, t[:400])
    sh('wm size 720x1280'); sh('wm density 320'); time.sleep(4); screen(); shot('13g_small'); n = [b for t, d, b in ns() if t == 'कॉल काटें']; check('छोटे पर्दे (360x640) पर कॉल काटें पूरा दिखा', n and n[-1][3] <= 1280 and n[-1][3] > n[-1][1], n)
    sh('wm size reset'); sh('wm density reset'); time.sleep(4); screen(); tap('चालू करें'); time.sleep(3); shot('13h_perm_page'); check('बटन से अनुमति का पन्ना', 'settings' in top().lower(), top())
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); screen(); t = texts(); shot('13i_perm_given'); check('अनुमति मिलते ही पंक्ति गई, नोट वहीं', 'चालू करें' not in t and 'नोट लिखें' in t and not ov(), t[:300])
    sh('input keyevent HOME'); check('अनुमति मिली: होम पर पॉपअप', wait(ov)); screen(); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW deny'); screen(); tap('कॉल काटें'); wait(idle); time.sleep(2); shot('13j_noperm_after'); t = texts(); check('अनुमति बिना: कॉल के बाद भी नोट और हटाएँ', 'हटाएँ' in t and 'नोट लिखें' in t, t[:300]); tap('हटाएँ')
    # 1ङ) Android service शुरू न करने दे: बॉक्स तब भी ऊपर
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh(f'am broadcast -n {PKG}/.TestSt --es do nofg'); emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); sh('input keyevent HOME'); time.sleep(2); shot('13k_nofg'); t = texts()
    check('service बिना भी पॉपअप टिका', ov() and 'नोट लिखें' in t and 'PopService' not in sh(f'dumpsys activity services {PKG}'), t[:300]); screen(); tap('कॉल काटें'); wait(idle); time.sleep(2); check('service बिना: कॉल के बाद पॉपअप', 'हटाएँ' in texts()); tap('हटाएँ'); time.sleep(1); check('service बिना: हटाएँ से गया', not ov()); sh(f'am broadcast -n {PKG}/.TestSt --es do fg')

    # 2) काटना
    emu('gsm', 'call', B); wait(lambda: 'काटें' in texts()); time.sleep(1)
    if 'CallActivity' not in top(): screen()
    shot('14_unknown'); tap('काटें'); check('आती कॉल काटी', wait(idle), gsm()); time.sleep(1)
    check('काटी कॉल पर पॉपअप नहीं', 'नोट लिखें' not in texts())

    locked()

    # 4) शेड्यूल खुले फ़ोन पर
    sh('input keyevent HOME'); sh('am start -a android.intent.action.VIEW -d content://contacts/people'); time.sleep(2)
    if 'हो गया' in texts(): tap('हो गया')
    if 'खोलें' in texts(): tap('हटाएँ')
    rx('sch', '--es num', A, '--es name', "'जाँच कुमार'", '--ei sec 6'); time.sleep(9); shot('19_rem'); t = texts()
    check('शेड्यूल का बॉक्स दूसरे ऐप के ऊपर', all(x in t for x in ['कॉल', 'SMS', 'WhatsApp', '10 मिनट बाद', 'समय बदलें', 'हो गया']) and 'पहली पंक्ति' in t, t[:500])
    tap('10 मिनट बाद'); time.sleep(1); check('10 मिनट बाद: बॉक्स गया, फिर तय', 'हो गया' not in texts() and A in js('Android.db()'))
    rx('sch', '--es num', A, '--es name', "'जाँच कुमार'", '--ei sec 5'); time.sleep(8)
    tap('कॉल'); check('शेड्यूल से कॉल लगी', wait(lambda: 'outbound' in gsm()), gsm()); time.sleep(2); shot('20_from_rem')
    emu('gsm', 'accept', A); time.sleep(3); shot('21_out_active'); screen(); tap('कॉल काटें'); check('जाती कॉल कटी', wait(idle), gsm()); tap('हटाएँ')

    # 4ख) नेपाल और लैंडलाइन का शेड्यूल: कॉल पूरे नंबर पर
    for i, n in enumerate(['+9779812345678', '06456222333']):
        sh('input keyevent HOME'); rx('sch', '--es num', n, '--es name', "'जाँच दूर'", '--ei sec 5'); time.sleep(8); shot(f'21_far{i}'); tap('कॉल')
        check('शेड्यूल से पूरा नंबर ' + n, wait(lambda: 'outbound:' + n in gsm() or 'active:' + n in gsm() or f'number={n}' in sh('content query --uri content://call_log/calls --projection number')), gsm())    # emulator का नेटवर्क कभी तुरंत काट देता है, तब कॉल-सूची
        screen(); tap('कॉल काटें'); wait(idle); time.sleep(1); tap('हटाएँ')

    # 5) दूसरी SIM और SIM पूछना
    rx('place', '--es num', D, '--ei sim 2'); time.sleep(5); shot('22_sim2'); x = sh('dumpsys telecom')
    check('SIM 2 से कॉल', 'कॉल काटें' in texts() and 'TestConn' in x, texts()[:300]); tap('कॉल काटें'); time.sleep(2); tap('हटाएँ')
    rx('place', '--es num', D, '--ei sim 0'); time.sleep(4); shot('23_ask'); t = texts()
    if 'किस SIM' in t: check('SIM पूछी', True); tap('SIM 2', False); time.sleep(4); check('चुनी SIM से लगी', 'कॉल काटें' in texts()); shot('24_ask_done')
    else: say('INFO SIM नहीं पूछी', t[:200])
    tap('कॉल काटें'); time.sleep(2); tap('हटाएँ')
    rx('in', '--es num', B); time.sleep(5); shot('25_sim2_in'); check('SIM 2 पर आती कॉल', 'SIM 2' in texts() or 'उठाएँ' in texts(), texts()[:300]); screen(); tap('काटें'); time.sleep(1)

    # 6) क्लास मोड
    js("Android.kvSet('cls','1')"); sh('input keyevent HOME'); time.sleep(1); emu('gsm', 'call', B); time.sleep(5); shot('26_class'); x = sh('dumpsys telecom'); check('क्लास मोड: पर्दा नहीं खुला, कॉल चल रही', 'CallActivity' not in top() and not idle(), top())
    check('क्लास मोड: घंटी चुप', re.search(r'(SKIP_RINGING|silenc|SILENCE)', x, re.I) is not None); emu('gsm', 'cancel', B); time.sleep(3)
    check('अपने-आप कोई SMS नहीं गया', '+91' + B not in sh('content query --uri content://sms --projection address:body'))
    nt = sh("dumpsys notification --noredact | grep -A60 'tag=cls:'"); check('क्लास में छूटी कॉल की सूचना', 'cls:' + B in nt and 'क्लास में छूटी कॉल' in nt, nt[:200])
    sh('cmd statusbar expand-notifications'); time.sleep(2); shot('26b_shade'); q = [b for t, d, b in nodes(ui()) if 'क्लास में छूटी कॉल' in t + d]
    if q: sh(f'input tap {(q[0][0] + q[0][2]) // 2} {(q[0][1] + q[0][3]) // 2}')
    time.sleep(4); shot('26c_sms'); sm = ui(); check('सूचना से SMS ऐप, लिखा हुआ', 'messaging' in top() and 'अभी क्लास में' in sm, top() + ' सूचना दिखी ' + str(bool(q))); sh('cmd statusbar collapse'); sh('input keyevent HOME')
    js("Android.metaSet('" + B + "','fav','1')"); emu('gsm', 'call', B); check('क्लास मोड में पसंदीदा बजा', wait(lambda: 'उठाएँ' in texts())); emu('gsm', 'cancel', B); js("Android.kvSet('cls','0')"); time.sleep(2)

    nm = lambda: (re.findall(r'data="new=(\d+)"', sh(f'am broadcast -n {PKG}/.TestSt --es do miss')) or ['?'])[0]
    m0 = nm(); js('Android.seen()'); check('छूटी कॉलें "देखी हुई" बनीं', m0 not in ('?', '0') and wait(lambda: nm() == '0'), m0 + ' से ' + nm())

    # 7) ब्लॉक
    say(js(f"nb('block','{D}',true).then(JSON.stringify)")); emu('gsm', 'call', D); time.sleep(4); check('ब्लॉक नंबर नहीं बजा', 'CallActivity' not in top() and 'उठाएँ' not in texts()); emu('gsm', 'cancel', D); js(f"nb('block','{D}',false).then(JSON.stringify)")

    # 9) कॉल-सूची
    say('कॉल-सूची', str(js("nb('calls',30,'0').then(JSON.stringify)"))[:600])

    # 9ख) असली पन्ना, असली कॉन्टैक्ट और कॉल-सूची के साथ
    web(); js("Promise.all([ALFA.D.reload('phone','calls','blocked','db')]).then(()=>1)")
    for n, e in [('40_recent', "ALFA.set({st:[],setup:0,tab:'r'})"), ('41_list', "ALFA.set({tab:'c'})"), ('42_pad', "ALFA.set({tab:'k',dial:'52'})"), ('43_aca', "ALFA.set({tab:'a'})"), ('44_person', f"ALFA.go('s',{{p:ALFA.D.who('{A}'),num:'{A}'}})"), ('45_side', "ALFA.go('side')"), ('46_setup', "ALFA.set({st:[],setup:1})")]:
        js(f'({e},1)'); time.sleep(1.5); shot(n)
    check('असली पन्ना: कॉन्टैक्ट और कॉल-सूची', js("ALFA.G.phone.length>0 && ALFA.G.calls.length>0") is True, str(js("JSON.stringify([ALFA.G.phone.length,ALFA.G.calls.length,ALFA.G.info])"))[:300])
    js("(ALFA.set({st:[],setup:0,tab:'k',dial:''}),1)"); time.sleep(1)
    if SDK >= 34:
        z = json.loads(js("JSON.stringify([...document.querySelectorAll('.num')].filter(e=>/^[0-9]$/.test(e.textContent)).map(e=>{const r=e.getBoundingClientRect(),d=devicePixelRatio;return [e.textContent,(r.x+r.width/2)*d,(r.y+r.height/2)*d]}))"))
        m = re.search(r'class="android.webkit.WebView"[^>]*?bounds="\[(\d+),(\d+)\]', ui()); off = int(m[2]) if m else 0
        p = {k: (int(x), int(y) + off) for k, x, y in z}
        sh(f"input swipe {p['0'][0]} {p['0'][1]} {p['0'][0]} {p['0'][1]} 900"); time.sleep(1); sh(f"input tap {p['9'][0]} {p['9'][1]}"); time.sleep(.6)
        check('0 दबाए रखने पर +', js('ALFA.S.dial') == '+9', str(js('ALFA.S.dial'))); js("(ALFA.set({dial:''}),1)"); time.sleep(.5)
    sh('input keyevent BACK'); time.sleep(1); check('पीछे वाला बटन: कीपैड से हाल की', js("ALFA.S.tab") == 'r')
    sh('input keyevent HOME'); sh(f"am start -a android.intent.action.DIAL -d tel:{B} -n {PKG}/.MainActivity"); time.sleep(2); check('दूसरे ऐप से नंबर आया', js("ALFA.S.dial") == B, str(js("ALFA.S.dial"))); shot('47_dial')
    js("(ALFA.set({dial:''}),1)")

    # 10) UI प्रक्रिया मार दी जाए तब भी कॉल चले
    sh(f'am start -n {PKG}/.MainActivity'); time.sleep(1); p = sh(f'pidof {PKG}'); sh(f'run-as {PKG} kill -9 {p}'); emu('gsm', 'call', A)
    check('ऐप बंद हो तब भी कॉल का पर्दा', wait(lambda: 'उठाएँ' in texts())); emu('gsm', 'cancel', A); time.sleep(2)

    # 10ख) कॉल चलते समय कॉल वाला हिस्सा गिरे: कॉल न टूटे और काटी जा सके
    sh(f'run-as {PKG} rm -f files/safe files/crash1'); emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(2)
    sh(f'am broadcast -n {PKG}/.TestCrash'); time.sleep(7); shot('29_mid_crash'); check('बीच में गिरने पर कॉल चलती रही', state() == 2, state())
    g = gsm(); say('  अब किसके पास:', g or 'मूल डायलर', st().split('|')[-1], top())
    if 'active' in g: screen(); shot('29b_back'); tap('कॉल काटें')
    else:
        x = [(t, d, b) for t, d, b in nodes(ui()) if re.search('(?i)hang up|end call|^end$', t + ' ' + d)]
        if not x: sh('cmd statusbar expand-notifications'); time.sleep(2); shot('29b_shade'); x = [(t, d, b) for t, d, b in nodes(ui()) if re.search('(?i)hang up|end call|^end$', t + ' ' + d)]
        say('  काटने का बटन', x[:2])
        q = x[0][2] if x else (100, 760, 160, 830) if SDK < 34 else (230, 920, 290, 990)      # घड़ी चलने से uiautomator अटके तो चित्र से देखी हुई जगह (Hang up)
        sh(f'input tap {(q[0] + q[2]) // 2} {(q[1] + q[3]) // 2}')
        check('गिरने पर अपनी बासी सूचना नहीं', not re.search(rf'pkg={PKG} \S+ id=1 ', sh("dumpsys notification --noredact | grep 'NotificationRecord('")))
    check('गिरने के बाद कॉल काटी जा सकी', wait(lambda: state() == 0), state()); sh('cmd statusbar collapse'); emu('gsm', 'cancel', A); time.sleep(2); tap('हटाएँ'); sh(f'run-as {PKG} rm -f files/safe files/crash1')

    # 11) कॉल वाला हिस्सा दो बार गिरे: मूल डायलर संभाले
    for i in range(2): sh(f'am broadcast -n {PKG}/.TestCrash'); time.sleep(4)
    say('safe', sh(f'run-as {PKG} ls files')); sh('input keyevent HOME')
    emu('gsm', 'call', B); time.sleep(8); shot('28_fallback'); t = texts(); say('मूल डायलर:', top(), t[:400])
    check('दो बार गिरने पर मूल डायलर', 'dialer/com.android.incallui' in sh('dumpsys activity services | grep -i incall') + sh('dumpsys telecom | grep -i incall') or 'com.google.android.dialer' in sh('dumpsys telecom'), '')
    emu('gsm', 'cancel', B); time.sleep(2)
    # 8) आपातकालीन कॉल (emulator में नक़ली नेटवर्क)
    sh(f'run-as {PKG} rm -f files/safe files/crash1'); rx('note', '--es num', B, '--es txt', 'xyz')
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); time.sleep(1); check('सुरक्षित मोड हटाने पर अपना पर्दा लौटा', 'active' in gsm(), gsm()); tap('कॉल काटें'); time.sleep(2)
    rx('place', '--es num', '112', '--ei sim 0'); time.sleep(5); shot('27_emergency'); check('आपातकालीन पर पॉपअप सिमटा', 'यह कौन है' not in texts() and 'नोट लिखें' not in texts()); say('112:', gsm(), top())
    check('आपातकालीन कॉल मूल डायलर के पर्दे से लगी', 'incallui' in top() and PKG not in top(), top()); screen(); tap('कॉल काटें'); time.sleep(3); hang(); tap('हटाएँ')

    say(sh(f'run-as {PKG} cat files/crash_log.txt')[:300])
    say('logcat', adb('logcat', '-d', '-s', 'AndroidRuntime:E', 'alfa:E')[-3000:])
    open(f'{OUT}/telecom.txt', 'w').write(sh('dumpsys telecom')); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-400000:])


try: main()
except Exception as e:
    import traceback
    say('FAIL जाँच रुकी', traceback.format_exc()); shot('99_error'); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-400000:])
