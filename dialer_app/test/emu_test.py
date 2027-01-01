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
    return w if SDK < 34 or any(t in ('कॉल काटें', 'End call') for t, _, _ in w) else nodes(ui())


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


def nt(tap=-1, i=1): m = re.search(r'data="([^"]*)"', sh(f'am broadcast -n {PKG}/.TestSt --es do nt --ei tap {tap} --ei id {i}')); time.sleep(1.2 if tap >= 0 else 0); return base64.b64decode(m[1]).decode() if m else ''
def muted(): return 'isMuted: true' in audio()
def ov(): return 'ALFA-call' in sh('dumpsys window windows')


def slide(label, dx, dy=0):
    """नाम वाली जगह से उँगली खिसकाना"""
    q = [b for t, d, b in ns() if t == label]
    if not q: say('  (खिसकाने को नहीं मिला:', label, ')'); return
    x, y = (q[0][0] + q[0][2]) // 2, (q[0][1] + q[0][3]) // 2
    sh(f'input swipe {x} {y} {x + dx} {max(5, y + dy)} 220'); time.sleep(1.5)


def press(*labels, i=0, at=None, ok=None):
    """सूचना का बटन: पहले पर्दे पर असली छूना, न दिखे (चलती घड़ी पर uiautomator अटके) तो उसी बटन का असली PendingIntent"""
    for t, d, (a, b, c, e) in nodes(ui()):
        if (t or d).lower() in [x.lower() for x in labels]: sh(f'input tap {(a + c) // 2} {(b + e) // 2}'); time.sleep(1.5); return 'छूकर'
    if at and ok:                                              # इसी emulator पर बटन की पक्की जगह (1080 चौड़ा)
        sh(f'input tap {at[0]} {at[1]}'); time.sleep(1.5)
        if wait(ok, 4): return 'उँगली से, जगह पर'
    nt(i); return 'बटन के रास्ते'


def popup():
    """नोट का बॉक्स उँगली से हटे, नोट बचे, कॉल के पर्दे से लौटे; चलती कॉल की सूचना टिकी रहे और उसके बटन चलें"""
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(1)
    sh('input keyevent HOME'); check('खिसकाने से पहले बॉक्स ऊपर', wait(ov)); time.sleep(1)
    slide('जाँच कुमार', 120); check('थोड़ा खिसकाने पर बॉक्स वहीं', ov() and 'खोलें' in texts() and 'नोट लिखें' not in texts())
    slide('जाँच कुमार', 700); shot('50_swiped'); check('दाएँ खिसकाने पर बॉक्स गया', not ov(), texts()[:200])
    n = nt(); check('चलती कॉल की सूचना टिकी, सरकने वाली नहीं', '#1 stay' in n and '#2 ' not in n, n); check('सूचना में स्पीकर और म्यूट', 'स्पीकर' in n and 'म्यूट' in n, n)
    if SDK >= 31: check('कॉल वाला ढंग (CallStyle)', 'CallStyle' in n, n)
    screen(); t = texts(); shot('51_restore'); check('कॉल के पर्दे पर "नोट और संदेश"', 'नोट और संदेश' in t and 'नोट लिखें' not in t and 'खोलें' not in t, t[:300])
    tap('रोकें'); wait(lambda: 'held' in gsm()); tap('फिर चालू करें'); wait(lambda: 'active' in gsm()); time.sleep(1); check('होल्ड से लौटने पर हटाया बॉक्स ख़ुद न लौटे', 'नोट लिखें' not in texts() and 'खोलें' not in texts())
    tap('नोट और संदेश'); time.sleep(1); t = texts(); shot('52_back'); check('बॉक्स लौटा, नोट बचा', 'नोट लिखें' in t and 'पहली पंक्ति' in t, t[:300])
    sh('input keyevent HOME'); wait(ov); time.sleep(1); tap('छोटा करें'); shot('53_pill'); check('छोटी पट्टी', 'खोलें' in texts() and 'नोट लिखें' not in texts())
    # सूचना के बटन, पर्दा खोले बिना
    sh('cmd statusbar expand-notifications'); time.sleep(2); shot('54_shade'); k = 1 if '{' in nt() and nt().split('{')[1].startswith(('काटें', 'Hang', 'End')) else 0
    w = press('म्यूट', i=k + 1, at=(900, 895) if SDK >= 34 else (940, 1090), ok=muted); check('सूचना से म्यूट', wait(muted) and 'म्यूट चालू' in nt(), w + ' ' + nt()); shot('55_muted'); check('म्यूट पर कॉल का पर्दा नहीं खुला', 'CallActivity' not in top(), top())
    a0 = audio(); w = press('स्पीकर', 'स्पीकर चालू', i=k); time.sleep(1); a1 = audio(); r = lambda x: (re.search(r'route: (\w+)', x) or [0, '?'])[1]; say('  स्पीकर', w, r(a0), r(a1), nt())
    check('सूचना में स्पीकर की असली हालत', ('स्पीकर चालू' in nt()) == (r(a1) == 'SPEAKER'), nt())
    if 'supportedRouteMask: SPEAKER,' in a0: say('INFO emulator में केवल स्पीकर है, बदलना फ़ोन पर देखना है')
    else: check('सूचना से स्पीकर बदला', r(a0) != r(a1), r(a0) + ' ' + r(a1))
    q = [b for t, d, b in nodes(ui()) if t == 'जाँच कुमार' and b[1] > 250]
    if q: sh(f'input tap {(q[-1][0] + q[-1][2]) // 2} {(q[-1][1] + q[-1][3]) // 2}'); time.sleep(3)
    else: sh('input tap 340 680' if SDK >= 34 else 'input tap 200 1090'); time.sleep(3)
    say('  सूचना छूकर' if 'CallActivity' in top() else '  सूचना का असली रास्ता'); 'CallActivity' in top() or nt(9); sh('cmd statusbar collapse'); time.sleep(2); t = texts(); shot('56_opened')
    check('सूचना छूने पर पूरा कॉल का पर्दा, नोट छोटी पट्टी में', 'CallActivity' in top() and 'नोट लिखें' not in t and all(x in t for x in ['कॉल काटें', 'आवाज़ बंद', 'खोलें', 'पिछला नोट']), top() + t[:300]); check('म्यूट वैसा ही रहा', muted())
    tap('कीपैड'); sh('input keyevent HOME'); time.sleep(7); nt(9); time.sleep(2); t = texts(); check('कीपैड खुला छोड़ा था: सूचना से सामान्य पर्दा', 'कीपैड छिपाएँ' not in t and 'खोलें' in t, t[:300]); tap('आवाज़ बंद')
    sh('input keyevent HOME'); wait(ov); time.sleep(1); slide('जाँच कुमार', 0, -200); shot('57_pill_up'); check('छोटी पट्टी ऊपर खिसकाने पर गई', not ov())
    sh('cmd statusbar expand-notifications'); time.sleep(2); w = press('काटें', 'Hang up', 'End call', i=0); check('सूचना से कॉल कटी', wait(idle), w + gsm()); sh('cmd statusbar collapse'); time.sleep(1); check('कटने के बाद हटाया बॉक्स नहीं लौटा, सूचना गई', not ov() and '#1' not in nt(), nt())
    # कॉल के बाद का बॉक्स भी खिसके; और उसकी सूचना से भी हटे
    for how in ['खिसकाकर', 'सूचना से']:
        emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); tap('कॉल काटें'); wait(idle); time.sleep(2); check('कॉल के बाद बॉक्स', ov()); n = nt()
        if how == 'खिसकाकर': slide('जाँच कुमार', -700)
        else: check('बॉक्स की सूचना में हटाने का रास्ता', '#2' in n and 'del' in n and 'हटाएँ' in n, n); nt(0, 2)
        check('कॉल के बाद बॉक्स गया: ' + how, wait(lambda: not ov())); time.sleep(1); check('बॉक्स की सूचना भी गई: ' + how, '#2 ' not in nt(), nt())
    # English में वही पर्दा और सूचना
    js("Android.kvSet('lang','en')"); sh('input keyevent HOME'); emu('gsm', 'call', A); wait(lambda: 'Answer' in texts()); time.sleep(1); shot('58_en_ring'); t = texts(); check('English: घंटी', 'Decline and message' in t, t[-200:]); screen(); tap('Answer'); wait(lambda: 'active' in gsm()); time.sleep(1); shot('59_en_call'); t = ' | '.join(a or b for a, b, _ in ns()); n = nt()
    check('English: चालू कॉल और सूचना', all(x in t for x in ['Mute', 'Speaker', 'Keypad', 'Hold', 'Add call', 'Video', 'End call', 'Open']) and 'Mute' in n and 'Speaker' in n, t[:300] + n); check('English पर्दे पर हिंदी नहीं', not re.search('[\u0900-\u097f]', re.sub('जाँच कुमार|कॉम्बो|[^|]*(पंक्ति|दिसंबर|जनवरी)[^|]*', '', t)), t[:400])
    tap('Open'); shot('59b_en_open'); t = texts(); check('English: खुला नोट', all(x in t for x in ['Write note', 'Shrink', 'Greeting', 'Fees', 'Address', 'Schedule']), t[:300])
    tap('End call'); wait(idle); time.sleep(1); shot('60_en_after'); tap('Dismiss'); js("Android.kvSet('lang','hi')")
    check('अकादमी ऐप न हो तो फ़ीस का बटन 0 लौटाए', js("Android.openFee('kx')") == 0); sh('input keyevent HOME')


def locked():
    # खुले फ़ोन पर नोट दिख रहा हो और तभी फ़ोन लॉक हो
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(1); check('लॉक से पहले पट्टी में नोट की झलक', 'पिछला नोट' in texts()); tap('खोलें'); check('लॉक से पहले नोट खुला', 'पहली पंक्ति' in texts())
    sh('locksettings set-pin 1234'); sh('input keyevent SLEEP'); time.sleep(3); sh('input keyevent WAKEUP'); time.sleep(2); t = texts(); shot('14b_lock_mid_call'); check('बीच कॉल में लॉक हुआ: नोट और बैच छिपे, काटें दिखे', 'पहली पंक्ति' not in t and 'पिछला नोट' not in t and 'खोलें' not in t and 'कॉम्बो' not in t and 'कॉल काटें' in t, t[:300])
    tap('कॉल काटें'); wait(idle); sh('input keyevent WAKEUP'); sh('wm dismiss-keyguard'); time.sleep(1); sh('input text 1234'); sh('input keyevent ENTER'); time.sleep(2); sh('locksettings clear --old 1234'); time.sleep(1); 'हटाएँ' in texts() and tap('हटाएँ')
    # 3) लॉक स्क्रीन
    sh('locksettings set-pin 1234'); sh('input keyevent SLEEP'); time.sleep(3)
    emu('gsm', 'call', A); wait(lambda: 'उठाएँ' in texts()); time.sleep(3); shot('15_locked'); t = texts()
    check('लॉक पर कॉल का पर्दा', 'उठाएँ' in t and 'काटें' in t, t[:300] + top())
    check('लॉक पर नोट छिपा', 'पहली पंक्ति' not in t)
    check('लॉक पर बैच और हॉस्टल छिपे', 'कॉम्बो' not in t and 'हॉस्टल' not in t, t[:300])
    tap('उठाएँ'); check('लॉक पर उठी', wait(lambda: 'active' in gsm()), gsm()); time.sleep(1); shot('16_locked_active'); check('लॉक पर चालू कॉल: बैच छिपा', 'कॉम्बो' not in texts() and 'हॉस्टल' not in texts())
    check('लॉक पर कॉल के बटन', 'कॉल काटें' in texts(), texts()[:300]); check('लॉक पर चालू कॉल: नोट की पट्टी भी छिपी, लॉक खोलकर लिखने का बटन', 'पहली पंक्ति' not in texts() and 'पिछला नोट' not in texts() and 'NOPERM' not in texts() and 'लॉक खोलकर' in texts(), texts()[:300])
    sh('input keyevent SLEEP'); time.sleep(2); sh('input keyevent WAKEUP'); time.sleep(2); shot('16a_wake'); t = texts(); check('चलती कॉल में पर्दा बंद होकर जगा: नोट और बैच छिपे', 'पहली पंक्ति' not in t and 'पिछला नोट' not in t and 'कॉम्बो' not in t, t[:300])
    # लॉक स्क्रीन पर चलती कॉल की सूचना: बटन बिना लॉक खोले, छूने पर वही पर्दा
    sh('input keyevent HOME'); time.sleep(2); shot('16b_lock_note'); n = nt(); check('लॉक पर सूचना और बटन', '#1 stay' in n and 'स्पीकर' in n and 'म्यूट' in n, n); say('  लॉक स्क्रीन पर दिखा', ' | '.join(a or b for a, b, _ in nodes(ui()))[:300])
    k = 1 if n.split('{')[1].startswith(('काटें', 'Hang', 'End')) else 0; w = press('म्यूट', i=k + 1, at=(812, 698) if SDK >= 34 else (945, 925), ok=muted); check('लॉक पर सूचना से म्यूट', wait(muted), w); shot('16c_lock_muted'); check('लॉक खुला नहीं', 'mDreamingLockscreen=true' in sh('dumpsys window') or 'isKeyguardShowing=true' in sh('dumpsys window') or 'mShowingLockscreen=true' in sh('dumpsys window'))
    q = [b for t, d, b in nodes(ui()) if t == 'जाँच कुमार']
    if q: x, y = (q[-1][0] + q[-1][2]) // 2, (q[-1][1] + q[-1][3]) // 2; sh(f'input tap {x} {y}'); time.sleep(.3); sh(f'input tap {x} {y}'); time.sleep(3)
    else: z = 'input tap 270 675' if SDK >= 34 else 'input tap 250 925'; sh(z + '; ' + z); time.sleep(3)
    say('  सूचना छूकर' if 'CallActivity' in top() else '  सूचना का असली रास्ता'); 'CallActivity' in top() or nt(9); time.sleep(2); t = texts(); shot('16d_lock_open'); check('लॉक पर सूचना से वही कॉल का पर्दा', 'CallActivity' in top() and 'कॉल काटें' in t and muted(), top() + t[:200])
    tap('कॉल काटें'); check('लॉक पर कटी', wait(idle), gsm())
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
    check(name + ': पॉपअप बची कॉल का', a != b and 'खोलें' in t and 'नोट लिखें' not in t and ('जाँच कुमार' in t) == a and ('अनजान नंबर' in t) == b, g + ' | ' + t[:300])


def state(): return max([int(x) for x in re.findall(r'mCallState=(\d)', sh('dumpsys telephony.registry'))] or [0])    # फ़ोन की नज़र से: 0 ख़ाली, 1 घंटी, 2 चालू


E_, F_ = '9000000007', '9000000008'
CP = 'content://com.android.contacts'


def rows(where):
    """कॉन्टैक्ट की हर पंक्ति, हर खाना: {_id: पूरी पंक्ति}"""
    c = ':'.join(['_id', 'raw_contact_id', 'mimetype'] + [f'data{i}' for i in range(1, 15)])
    x = sh(f'content query --uri {CP}/data --projection {c} --where "{where}"')
    return {m[1]: m[2] for m in re.finditer(r'(?ms)^Row: \d+ _id=(\d+), (.*?)(?=^Row: \d+ _id=|\Z)', x)}


def ins(raw, mime, **v): sh(f"content insert --uri {CP}/data --bind raw_contact_id:i:{raw} --bind mimetype:s:{mime} " + ' '.join(f"--bind '{k}:{'i' if isinstance(x, int) else 's'}:{x}'" for k, x in v.items()))
def rawid(acc): return (re.findall(r'_id=(\d+)', sh(f"content query --uri {CP}/raw_contacts --projection _id --where \"account_name='{acc}' AND deleted=0\"")) or ['0'])[-1]
def finger(w):
    """बटन पर असली उँगली"""
    q = js("JSON.stringify((()=>{const e=[...document.querySelectorAll('.sheet button')].find(b=>/%s/.test(b.innerText)).getBoundingClientRect(),d=devicePixelRatio;return [(e.x+e.width/2)*d,(e.y+e.height/2)*d]})())" % w)
    m = re.search(r'class="android.webkit.WebView"[^>]*?bounds="\[(\d+),(\d+)\]', ui()); x, y = json.loads(q); sh(f'input tap {int(x)} {int(y) + (int(m[2]) if m else 0)}')


def cidof(num): return one(CP + '/data', 'contact_id', f"data1='{num}'")
def one(uri, col, where=''): return (re.findall(col + r'=(.*)', sh(f"content query --uri {uri} --projection {col}" + (f' --where "{where}"' if where else ''))) or [''])[0]
def edit(num, change):
    """असली पन्ने से: एडिट खोलो, खाने बदलो, सहेजें का बटन दबाओ"""
    r = js("(async()=>{ALFA.set({st:[],setup:0,toast:''});await ALFA.D.reload('phone');await ALFA.K.edit(ALFA.D.who('%s'));const t=ALFA.S.st[0];%s;ALFA.set({});await new Promise(r=>setTimeout(r,500));[...document.querySelectorAll('.sheet button')].filter(b=>/सहेजें$/.test(b.innerText.trim())).pop().click();for(let i=0;i<60&&ALFA.S.st[0]&&ALFA.S.st[0].n==='edit';i++)await new Promise(r=>setTimeout(r,150));return ALFA.S.toast+'|'+ALFA.S.st.map(z=>z.n)})()" % (num, change))
    time.sleep(1.5); return str(r)


def people():
    """सबसे बड़ा जोखिम: सहेजने पर वे खाने न मिटें जो ऐप नहीं दिखाता। दो खातों वाला नकली कॉन्टैक्ट, हर तरह की पंक्ति"""
    P = 'vnd.android.cursor.item/'
    for t, n in (('com.google', 'parakh@example.com'), ('com.whatsapp', 'parakhwa')): sh(f"content insert --uri {CP}/raw_contacts --bind account_type:s:{t} --bind account_name:s:{n}")
    g, w = rawid('parakh@example.com'), rawid('parakhwa')
    for t, a in (('दुकानदार', 0), ('My Contacts', 1)): sh(f"content insert --uri {CP}/groups --bind 'title:s:{t}' --bind account_type:s:com.google --bind account_name:s:parakh@example.com --bind auto_add:i:{a} --bind group_visible:i:1")
    gid = {t: one(CP + '/groups', '_id', f"title='{t}' AND account_name='parakh@example.com'") for t in ('दुकानदार', 'My Contacts')}
    ins(g, P + 'name', data2='सलीम', data3='अंसारी', data4='श्री', data5='नमूना', data7='saleem')
    ins(g, P + 'phone_v2', data1=E_, data2=2); ins(g, P + 'phone_v2', data1='06456222333', data2=4); ins(g, P + 'phone_v2', data1='9000000117', data2=0, data3='गोदाम')
    ins(g, P + 'email_v2', data1='saleem@example.com', data2=2, data4='Saleem Office')
    ins(g, P + 'postal-address_v2', data2=1, data4='स्टेशन रोड', data5='PO 12', data6='लाइन मोहल्ला', data7='किशनगंज', data8='बिहार', data9='855107', data10='India')
    ins(g, P + 'organization', data1='नमूना स्टोर', data2=1, data4='मालिक', data6='पुराना काम', data9='दुकान 7')
    ins(g, P + 'contact_event', data1='--05-03', data2=3); ins(g, P + 'im', data1='saleem.im', data2=3, data5=3); ins(g, P + 'sip_address', data1='saleem@sip.example.com', data2=3)
    ins(g, P + 'website', data1='example.com/dukan', data2=5); ins(g, P + 'relation', data1='नमूना बेगम', data2=14); ins(g, P + 'note', data1='पुराना नोट'); ins(g, P + 'nickname', data1='सलीम भाई', data2=1)
    ins(g, P + 'group_membership', data1=int(gid['दुकानदार'] or 0)); ins(g, P + 'group_membership', data1=int(gid['My Contacts'] or 0)); ins(g, P + 'vnd.example.custom', data1='दूसरे ऐप की पंक्ति', data3='xyz')
    ins(w, P + 'name', data2='सलीम', data3='अंसारी', data4='श्री', data5='नमूना'); ins(w, P + 'phone_v2', data1=E_, data2=2); ins(w, P + 'vnd.com.whatsapp.profile', data1=E_ + '@s.whatsapp.net', data3='Message')
    time.sleep(3); cid = one(CP + '/raw_contacts', 'contact_id', f'_id={g}'); W = f'raw_contact_id IN ({g},{w})'; a = rows(W); say('  पंक्तियाँ', len(a), 'जुड़े', cid == one(CP + '/raw_contacts', 'contact_id', f'_id={w}'))
    check('नकली कॉन्टैक्ट बना: 20 पंक्तियाँ, दो खाते', len(a) == 20 and cid, json.dumps(a, ensure_ascii=False)[:300])
    r = json.loads(js(f"nb('contactGet','{cid}').then(r=>JSON.stringify(Object.assign({{}},r.v||r,{{photo:''}})))")); say('  पढ़ा', json.dumps(r, ensure_ascii=False)[:1800])
    check('पूरा पढ़ा गया', r.get('raw') == int(g) and [len(r[k]) for k in ('name', 'phone', 'email', 'addr', 'org', 'date', 'web', 'rel', 'note', 'nick')] == [1, 3, 1, 1, 1, 1, 1, 1, 1, 1] and [x['n'] for x in r['G']] == ['दुकानदार'], str(r)[:200])

    def only(name, res, b, want, new=0):
        """केवल want वाली mimetype बदलें; बाकी हर पंक्ति, हर खाना वही"""
        ch = [k for k in a if b.get(k) != a[k]]; bad = [a[k][:160] + ' >> ' + str(b.get(k))[:160] for k in ch if not re.search(want, a[k])]; more = [b[k] for k in b if k not in a]
        return check(name, 'सहेजा' in res and not bad and ch and len(more) == new, f'{res} बदलीं {len(ch)} नई {len(more)} {bad} {more}'[:900])
    res = edit(E_, "t.dirty=1"); b = rows(W); check('बिना बदले सहेजें: एक भी खाना नहीं बदला', a == b, res + str([k for k in a if a.get(k) != b.get(k)]))
    res = edit(E_, "t.R.email[0].v='naya@example.com'"); b = rows(W); only('ईमेल बदला, बाकी सब वही', res, b, 'email_v2'); check('ईमेल के साथ वाला नाम भी बचा', any('naya@example.com' in x and 'Saleem Office' in x for x in b.values())); a = b
    res = edit(E_, "t.full='श्री सलीम नमूना खान'"); b = rows(W); only('नाम बदला, बाकी सब वही', res, b, r'item/name'); n = one(CP + '/contacts', 'display_name', f'_id={cid}'); check('फ़ोन में नया नाम ऊपर, WhatsApp वाला नहीं', 'खान' in n, n); k2 = [one(CP + '/raw_contacts', 'contact_id', f'_id={z}') for z in (g, w)]; check('नाम बदलने पर कॉन्टैक्ट दो में नहीं टूटा', k2 == [cid, cid], str(k2) + cid); check('उच्चारण वाला खाना बचा', any('saleem,' in x and 'खान' in x for x in b.values())); a = b
    res = edit(E_, "t.R.addr[0].city='पूर्णिया';t.R.org[0].title='मैनेजर'"); b = rows(W); only('पता और पद बदले, बाकी सब वही', res, b, 'postal|organization')
    check('पते का देश, डाकघर, मोहल्ला और दुकान नंबर बचे', any(all(z in x for z in ('PO 12', 'लाइन मोहल्ला', 'India', 'पूर्णिया', '855107')) for x in b.values()) and any(all(z in x for z in ('पुराना काम', 'दुकान 7', 'मैनेजर')) for x in b.values()), str([x for x in b.values() if 'postal' in x or 'organ' in x])[:500]); a = b
    res = edit(E_, "t.R.date[0].y='1990';t.R.phone.push({k:'phone',ids:[],v:'9000000118',t:3,l:''});t.gr=[];t.gNew=['नया ग्रुप'];t.star=1;t.ring='sil'"); b = rows(W); only('साल, नया नंबर, ग्रुप, पसंदीदा, रिंगटोन', res, b, 'contact_event|group_membership', 2)
    check('"My Contacts" वाली सदस्यता बची', any('group_membership' in x and f"data1={gid['My Contacts']}," in x for x in b.values())); check('पसंदीदा और रिंगटोन फ़ोन में', one(CP + '/contacts', 'starred', f'_id={cid}') == '1' and one(CP + '/contacts', 'custom_ringtone', f'_id={cid}') == ''); a = b
    # तस्वीर
    pic = "(()=>{const c=document.createElement('canvas');c.width=c.height=720;const g=c.getContext('2d');g.fillStyle='#e07a2f';g.fillRect(0,0,720,720);g.fillStyle='#fff';g.beginPath();g.arc(360,290,140,0,7);g.fill();g.beginPath();g.arc(360,720,250,0,7);g.fill();return c.toDataURL('image/jpeg',.86)})()"
    res = edit(E_, f"t.np={pic}"); b = rows(W); ch = [k for k in a if b.get(k) != a[k]]; check('तस्वीर लगी, बाकी एक भी खाना नहीं बदला', not ch and sum('item/photo' in x for x in b.values()) == 1, res + str(ch))
    js("ALFA.D.reload('phone').then(()=>1)"); time.sleep(2); js(f"(ALFA.go('s',{{p:ALFA.D.who('{E_}'),num:'{E_}'}}),1)"); time.sleep(2); shot('60_photo'); ph = str(js(f"nb('photoBig','{cid}').then(r=>new Promise(k=>{{const i=new Image();i.onload=()=>k(i.width+'x'+i.height);i.onerror=()=>k('x');i.src=r.v}}))")); check('तस्वीर साफ़ (720) वापस पढ़ी, पन्ने पर दिखी', ph == '720x720' and js("!!document.querySelector('.sheet .av img')") is True, ph)
    sh('input keyevent HOME'); emu('gsm', 'call', E_); wait(lambda: 'inbound' in gsm()); time.sleep(1); screen(); time.sleep(1.5); shot('61_call_photo'); check('कॉल के पर्दे पर नया नाम', 'खान' in texts(), texts()[:200]); emu('gsm', 'cancel', E_); time.sleep(3)
    web(); js("ALFA.D.reload('phone','calls','db').then(()=>1)")
    js(f"ALFA.K.edit(ALFA.D.who('{E_}')).then(()=>1)"); time.sleep(1.5); shot('62_edit'); js("(document.querySelector('.ed').scrollTop=99999,1)"); time.sleep(1); shot('63_edit2')
    res = edit(E_, "t.np=''"); b2 = rows(W); check('तस्वीर हटी, बाकी वही', not any('item/photo' in x for x in b2.values()) and all(b2.get(k) == a[k] for k in a), res)
    # बीच में कहीं और से बदला: आधा-अधूरा न लिखे
    js(f"(ALFA.set({{st:[]}}),ALFA.K.edit(ALFA.D.who('{E_}')).then(()=>1))"); eid = [k for k, x in b2.items() if 'email_v2' in x][0]; sh(f'content delete --uri {CP}/data --where "_id={eid}"'); c0 = rows(W)
    m = str(js("(async()=>{const t=ALFA.S.st[0];t.R.email[0].v='z@example.com';t.R.note[0].v='आधा';t.dirty=1;ALFA.set({});await new Promise(r=>setTimeout(r,300));[...document.querySelectorAll('.sheet button')].pop().click();await new Promise(r=>setTimeout(r,2500));return ALFA.S.toast+'|'+ALFA.S.st.map(z=>z.n)})()")); check('बीच में बदला कॉन्टैक्ट: कुछ भी आधा नहीं लिखा', 'इसी बीच' in m and rows(W) == c0, m); js("(ALFA.set({st:[]}),1)")
    # नया कॉन्टैक्ट सारे खानों के साथ, फिर हटाना
    js("(ALFA.G.info,Android.kvSet('acc',JSON.stringify('|')),1)")
    res = edit(F_, "t.full='नया नमूना';t.R.email.push({k:'email',ids:[],v:'n@example.com',t:1,l:''});t.R.date.push({k:'date',ids:[],v:'',d:9,m:12,y:'',t:3,l:''});t.R.addr.push({k:'addr',ids:[],v:'गांधी चौक',city:'अररिया',st:'बिहार',pin:'854311',t:1,l:''})")
    n = cidof(F_); b = rows(f'contact_id={n or 0}'); check('नया कॉन्टैक्ट, सारे खाने', 'सहेजा' in res and any('--12-09' in x for x in b.values()) and any('854311' in x for x in b.values()) and any('n@example.com' in x for x in b.values()) and any('नया नमूना' in x for x in b.values()), res + str(b)[:500])
    js(f"nb('contactDel','{n}').then(()=>1)"); time.sleep(1); check('कॉन्टैक्ट हटा, दूसरा बचा', not cidof(F_) and cidof(E_) == cid)


def simonly():
    """केवल SIM में रखा नाम: उसमें लिख नहीं सकते, इसलिए अपनी जुड़ी हुई पंक्ति बने, SIM वाली न छुए, नाम दो न दिखें"""
    G_ = '9000000006'; P = 'vnd.android.cursor.item/'
    sh(f'content insert --uri {CP}/raw_contacts --bind account_type:s:com.android.sim --bind account_name:s:SIM1'); r = rawid('SIM1'); ins(r, P + 'name', data2='सिम', data3='वाला'); ins(r, P + 'phone_v2', data1=G_, data2=2); time.sleep(2); a = rows(f'raw_contact_id={r}')
    js("(Android.kvSet('acc',JSON.stringify('|')),1)"); res = edit(G_, "t.R.email.push({k:'email',ids:[],v:'sim@example.com',t:1,l:''})"); time.sleep(1)
    c = one(CP + '/raw_contacts', 'contact_id', f'_id={r}'); n = json.loads(js("nb('contacts').then(r=>JSON.stringify(r.v.filter(c=>c.nums.some(n=>n.endsWith('%s')))))" % G_))
    check('केवल SIM वाला कॉन्टैक्ट: जुड़ी नई पंक्ति, SIM वाली वैसी ही, नाम एक ही', 'सहेजा' in res and rows(f'raw_contact_id={r}') == a and any('sim@example.com' in x for x in rows(f'contact_id={c}').values()) and len(n) == 1 and n[0]['name'] == 'सिम वाला', res + str(n))


def logdel():
    """कॉल-लॉग से हटाना: एक, फिर एक नंबर की सारी; नोट, शेड्यूल, कॉन्टैक्ट बचें"""
    # ऐप की अपनी नज़र से गिनो (Android 11 पर shell को कॉल-लॉग नहीं दिखता)
    def log(): return {c['i']: c['n'] for c in json.loads(js("nb('calls',5000,'0').then(r=>JSON.stringify(r.v))"))}
    mine = lambda x: [k for k, n in x.items() if n.endswith(E_)]
    for i in range(3): rx('log', f'--es num {E_} --ei type {i + 1} --ei ago {60 * i + 5}')
    rx('log', f'--es num +91{E_} --ei ago 17280000'); rx('log', '--es num 9000000033 --ei ago 400'); time.sleep(2)
    js(f"(Android.noteSet('{E_}','बचने वाला नोट'),Android.schSet('{E_}','x',String(Date.now()+9e8)),1)"); js("ALFA.D.reload('phone','calls','db').then(()=>1)"); l0 = log()
    js("(ALFA.set({st:[],setup:0,tab:'r',toast:''}),1)"); time.sleep(1)
    q = js(f"JSON.stringify((()=>{{const e=[...document.querySelectorAll('.sw')].find(e=>e._a.num.endsWith('{E_}')),r=e.getBoundingClientRect(),d=devicePixelRatio;return [(r.x+r.width/2)*d,(r.y+r.height/2)*d]}})())"); m = re.search(r'class="android.webkit.WebView"[^>]*?bounds="\[(\d+),(\d+)\]', ui()); x, y = json.loads(q); y += int(m[2]) if m else 63
    sh(f'input swipe {int(x)} {int(y)} {int(x)} {int(y)} 800'); time.sleep(1.2); shot('64_hold'); check('असली उँगली से दबाकर रखा: सूची में हटाना है', js("ALFA.S.st.map(z=>z.n).join()") == 'hm' and 'कॉल-लॉग से हटाएँ' in str(js("document.querySelector('.sheet').innerText")).replace('\n', ' '))
    i = json.loads(js(f"JSON.stringify(ALFA.G.calls.filter(c=>c.n.endsWith('{E_}')).map(c=>c.i))"))
    js(f"(ALFA.K.delOpen(ALFA.D.who('{E_}'),'{E_}',[{i[0]}]),1)"); time.sleep(1); shot('65_del'); finger('यह एक कॉल'); time.sleep(2.5); l1 = log(); check('एक कॉल हटी, बाकी वही', len(mine(l0)) >= 4 and l1 == {k: v for k, v in l0.items() if k != i[0]}, f'{len(l0)} {len(l1)}')
    js(f"(ALFA.K.delOpen(ALFA.D.who('{E_}'),'{E_}',[]),1)"); time.sleep(1); finger('सारी कॉल'); time.sleep(2.5); check('उस नंबर की सारी हटीं (200 दिन पुरानी और +91 वाली भी), बाकी नंबर वही', (l2 := log()) == {k: v for k, v in l1.items() if k not in mine(l1)} and l2, f'{len(l1)} {len(mine(l1))} {len(l2)}')
    d = json.loads(js('Android.db()')); check('नोट, शेड्यूल और कॉन्टैक्ट बचे', any(r['txt'] == 'बचने वाला नोट' for r in d['note']) and any(r['num'] == E_ for r in d['sch']) and cidof(E_)); js(f"(Android.noteSet('{E_}',''),Android.schDel('{E_}'),ALFA.set({{st:[]}}),1)")


def main():
    if sys.argv[2:] == ['ext']:             # मूल डायलर डिफ़ॉल्ट, ALFA फ़ोन केवल कार्ड दिखाए (dialer-ext.yml)
        import os; exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'ext_test.py'), encoding='utf-8').read(), 'ext_test.py', 'exec'), globals()); return ext()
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
    js(f"nb('contactGet','{cid}').then(r=>nb('contactPut',JSON.stringify({{cid:r.v.cid,raw:r.v.raw,acc:r.v.acc,set:[{{k:'name',ids:r.v.name[0].ids,giv:'जाँच कुमार',fam:'',mid:'',pre:'',suf:''}},{{k:'phone',ids:[],v:'{D}',t:2,l:''}}]}}))).then(JSON.stringify)")
    c = js("nb('contacts').then(JSON.stringify)")
    check('कॉन्टैक्ट बदला', 'जाँच कुमार' in str(c) and D in str(c), str(c)[:200])

    if sys.argv[2:] == ['contact']:          # केवल कॉन्टैक्ट का एडिट, तस्वीर और कॉल-लॉग से हटाना (dialer-contact.yml)
        js("(ALFA.set({setup:0,st:[]}),1)")
        for f in (people, simonly, logdel):
            try: f()
            except Exception: import traceback; say('FAIL', f.__name__, 'रुका', traceback.format_exc()[-900:]); shot('69_' + f.__name__)
        x = adb('logcat', '-d', '-s', 'AndroidRuntime:E'); check('कहीं नहीं गिरा', PKG not in x, x[-600:]); return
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
    check('कॉल उठते ही नोट छोटी पट्टी में, पिछले नोट की झलक', 'खोलें' in t and 'पहली पंक्ति' in t and 'नोट लिखें' not in t and 'छोटा करें' not in t, t[:400])
    check('नाम, बैच और हॉस्टल बीच में बड़े', 'जाँच कुमार' in t and 'कॉम्बो' in t and 'हॉस्टल' in t, t[:300])
    sh('input keyevent HOME'); time.sleep(3.5); shot('02b_strip_home'); t = texts(); check('दूसरे ऐप के ऊपर भी छोटी पट्टी: नाम, झलक, खोलें', 'जाँच कुमार' in t and 'खोलें' in t and 'पहली पंक्ति' in t and 'नोट लिखें' not in t, t[:300]); screen()
    tap('खोलें'); time.sleep(3); shot('02c_open'); t = texts()
    check('चालू कॉल: बटन और पॉपअप', all(x in t for x in ['आवाज़ बंद', 'स्पीकर', 'कॉल काटें', 'WhatsApp', 'नोट लिखें', 'छोटा करें']), t[:500])
    check('पॉपअप में नोट', 'पहली पंक्ति' in t)
    check('खुले बॉक्स में नाम के साथ बैच और हॉस्टल', 'कॉम्बो' in t and 'हॉस्टल' in t, t[:300])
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
    t = texts(); check('बीच में दूसरी कॉल', ok, t[:300]); check('घंटी पर पॉपअप छिपा', 'नोट लिखें' not in t and 'खोलें' not in t)
    if 'CallActivity' not in top(): screen()
    tap('रोककर उठाएँ'); time.sleep(3); shot('10_two'); say(gsm())
    check('दोनों कॉलें चालू/होल्ड', 'active' in gsm() and 'held' in gsm(), gsm())
    check('बदलें और मिलाएँ दिखे', 'बदलें' in texts() and 'मिलाएँ' in texts())
    tap('कॉल काटें'); time.sleep(2); say(gsm()); shot('11_one_left'); left('चालू वाली काटी')
    if not idle(): screen(); tap('कॉल काटें')
    check('काटने पर कॉलें कटीं', wait(idle), gsm())
    time.sleep(2); shot('12_after'); t = texts()
    check('दूसरी कॉल का नोट भी छोटी पट्टी में, कॉल के बाद भी; हटाने का बटन पट्टी पर', 'खोलें' in t and 'हटाएँ' in t and 'यह कौन है' not in t, t[:400]); tap('खोलें'); shot('12b_after_open'); t = texts()
    check('कॉल के बाद पॉपअप: हटाएँ, यह कौन है', 'हटाएँ' in t and 'यह कौन है' in t, t[:400])
    tap('अभिभावक'); tap('हटाएँ'); time.sleep(1)
    check('हटाएँ से पॉपअप गया', 'नोट लिखें' not in texts() and 'खोलें' not in texts()); shot('13_dismissed')

    # 1ख) दो कॉल, और होल्ड वाला सामने से काट दे: पॉपअप चालू कॉल का ही रहे
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); second(); wait(lambda: 'inbound' in gsm()); screen(); tap('रोककर उठाएँ'); time.sleep(3)
    say('  दो', gsm()); emu('gsm', 'cancel', A); time.sleep(3); shot('13b_held_gone'); left('होल्ड वाला सामने से कटा')
    screen(); tap('कॉल काटें'); wait(idle); hang(); tap('हटाएँ')
    # 1ग) कीपैड खुला हो और सामने वाला काट दे: कॉल के बाद पॉपअप पूरा लौटे
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); tap('खोलें'); tap('कीपैड'); check('कीपैड पर छोटा', 'नोट लिखें' not in texts()); emu('gsm', 'cancel', A); wait(idle); time.sleep(2); shot('13c_pad_end'); check('कीपैड खुला और कॉल कटी: पॉपअप पूरा', 'नोट लिखें' in texts(), texts()[:200]); tap('हटाएँ')

    # 1घ) "दूसरे ऐप के ऊपर" की अनुमति न हो: नोट कॉल के पर्दे पर ही, अनुमति का बटन, और छोटे पर्दे पर भी कॉल काटें दिखे
    ov = lambda: 'ALFA-call' in sh('dumpsys window windows')
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW deny'); emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(2); shot('13d0_noperm_strip'); check('अनुमति बिना भी नोट छोटी पट्टी में', 'खोलें' in texts() and 'नोट लिखें' not in texts()); tap('खोलें'); time.sleep(1); shot('13d_noperm'); t = texts()
    check('अनुमति बिना: कॉल के पर्दे पर नोट, बटन और अनुमति की पंक्ति', all(x in t for x in ['नोट लिखें', 'पहली पंक्ति', 'WhatsApp', 'चालू करें', 'कॉल काटें']) and not ov(), t[:500])
    tap('नोट लिखें'); time.sleep(2); sh('input text NOPERM'); shot('13e_noperm_note'); tap('सहेजें'); time.sleep(2); shot('13f_noperm_back'); t = texts(); check('अनुमति बिना: नोट सहेजा, लौटने पर बॉक्स खुला', 'NOPERM' in t and 'नोट लिखें' in t and 'कॉल काटें' in t, t[:400])
    sh('wm size 720x1280'); sh('wm density 320'); time.sleep(4); screen(); shot('13g_small'); n = [b for t, d, b in ns() if t == 'कॉल काटें']; check('छोटे पर्दे (360x640) पर कॉल काटें पूरा दिखा', n and n[-1][3] <= 1280 and n[-1][3] > n[-1][1], n)
    sh('wm size reset'); sh('wm density reset'); time.sleep(4); screen(); tap('चालू करें'); time.sleep(3); shot('13h_perm_page'); check('बटन से अनुमति का पन्ना', 'settings' in top().lower(), top())
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); screen(); t = texts(); shot('13i_perm_given'); check('अनुमति मिलते ही पंक्ति गई, नोट वहीं', 'चालू करें' not in t and 'नोट लिखें' in t and not ov(), t[:300])
    sh('input keyevent HOME'); check('अनुमति मिली: होम पर पॉपअप', wait(ov)); screen(); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW deny'); screen(); tap('कॉल काटें'); wait(idle); time.sleep(2); shot('13j_noperm_after'); t = texts(); check('अनुमति बिना: कॉल के बाद भी नोट और हटाएँ', 'हटाएँ' in t and 'नोट लिखें' in t, t[:300]); tap('हटाएँ')
    look = js("Android.kvGet('look')") or '0,1,1'; js("Android.kvSet('look','5,0,1')"); sh('input keyevent HOME')      # हल्का रूप भी आँख से देखने के लिए
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(1); shot('13j1_light'); tap('खोलें'); shot('13j1b_light_open'); tap('छोटा करें'); tap('कॉल काटें'); wait(idle); time.sleep(2); shot('13j2_noperm_small'); t = texts(); check('अनुमति बिना, कॉल के बाद: छोटी पट्टी', 'खोलें' in t and 'हटाएँ' in t and 'नोट लिखें' not in t, t[:300])
    tap('खोलें'); shot('13j3_light_after'); check('अनुमति बिना, कॉल के बाद: छूने पर खुला', 'नोट लिखें' in texts()); js(f"Android.kvSet('look','{look}')"); tap('हटाएँ'); time.sleep(1); check('अनुमति बिना: हटाते ही पर्दा बंद', 'CallActivity' not in top(), top())
    # 1ङ) Android service शुरू न करने दे: बॉक्स तब भी ऊपर
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh(f'am broadcast -n {PKG}/.TestSt --es do nofg'); emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); sh('input keyevent HOME'); time.sleep(2); shot('13k_nofg'); t = texts()
    check('service बिना भी पॉपअप टिका', ov() and 'खोलें' in t and 'PopService' not in sh(f'dumpsys activity services {PKG}'), t[:300]); screen(); tap('कॉल काटें'); wait(idle); time.sleep(2); check('service बिना: कॉल के बाद पॉपअप', 'हटाएँ' in texts()); tap('हटाएँ'); time.sleep(1); check('service बिना: हटाएँ से गया', not ov()); sh(f'am broadcast -n {PKG}/.TestSt --es do fg')

    # 1च) नोट का बॉक्स और चलती कॉल की सूचना
    popup()

    # 2) काटना
    emu('gsm', 'call', B); wait(lambda: 'काटें' in texts()); time.sleep(1)
    if 'CallActivity' not in top(): screen()
    shot('14_unknown'); tap('काटें'); check('आती कॉल काटी', wait(idle), gsm()); time.sleep(1)
    check('काटी कॉल पर पॉपअप नहीं', 'खोलें' not in texts() and 'नोट लिखें' not in texts())

    locked()

    # 4) शेड्यूल खुले फ़ोन पर
    sh('input keyevent HOME'); sh('am start -a android.intent.action.VIEW -d content://contacts/people'); time.sleep(2)
    if 'हो गया' in texts(): tap('हो गया')
    if 'खोलें' in texts(): tap('हटाएँ')
    rx('sch', '--es num', A, '--es name', "'जाँच कुमार'", '--ei sec 6'); time.sleep(9); shot('19_rem'); t = texts()
    check('शेड्यूल का बॉक्स दूसरे ऐप के ऊपर', all(x in t for x in ['कॉल', 'SMS', 'WhatsApp', '10 मिनट बाद', 'समय बदलें', 'हो गया']) and 'पहली पंक्ति' in t, t[:500])
    tap('10 मिनट बाद'); time.sleep(1); check('10 मिनट बाद: बॉक्स गया, फिर तय', 'हो गया' not in texts() and A in js('Android.db()'))
    rx('sch', '--es num', A, '--es name', "'जाँच कुमार'", '--ei sec 5'); time.sleep(8)
    tap('कॉल'); check('शेड्यूल से कॉल लगी', wait(lambda: 'outbound' in gsm()), gsm()); time.sleep(2); shot('20_from_rem'); t = texts(); check('कॉल लगाते समय भी नोट छोटा', 'खोलें' in t and 'नोट लिखें' not in t and 'कॉल काटें' in t, t[:300])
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
        if not x and SDK >= 34 and not wait(lambda: state() == 0, 5): sh('input tap 160 890'); shot('29c_hang2')      # Google का डायलर emulator में ख़ुद नया हुआ: लाल बटन अब बाईं ओर, बिना लिखावट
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
    emu('gsm', 'call', A); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); check('सुरक्षित मोड हटाने पर अपना पर्दा लौटा', wait(lambda: 'active' in gsm()), gsm()); tap('कॉल काटें'); time.sleep(2)
    rx('place', '--es num', '112', '--ei sim 0'); time.sleep(5); shot('27_emergency'); check('आपातकालीन पर पॉपअप सिमटा', 'यह कौन है' not in texts() and 'नोट लिखें' not in texts()); say('112:', gsm(), top())
    check('आपातकालीन कॉल मूल डायलर के पर्दे से लगी', re.search('incallui|InCallActivity', top()) and PKG not in top(), top()); screen(); tap('कॉल काटें'); time.sleep(3); hang(); tap('हटाएँ')

    say(sh(f'run-as {PKG} cat files/crash_log.txt')[:300])
    say('logcat', adb('logcat', '-d', '-s', 'AndroidRuntime:E', 'alfa:E')[-3000:])
    open(f'{OUT}/telecom.txt', 'w').write(sh('dumpsys telecom')); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-400000:])


try: main()
except Exception as e:
    import traceback
    say('FAIL जाँच रुकी', traceback.format_exc()); shot('99_error'); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-400000:])
