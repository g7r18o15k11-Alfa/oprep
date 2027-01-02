"""मूल डायलर डिफ़ॉल्ट रहे और ALFA फ़ोन केवल ऊपर कार्ड दिखाए। emu_test.py इसे अपने औज़ारों के साथ चलाता है: emu_test.py out ext"""
import threading
ROLE, SCR = 'android.app.role.DIALER', 'android.app.role.CALL_SCREENING'
PS, CL_ = 'android.permission.READ_PHONE_STATE', 'android.permission.READ_CALL_LOG'


def b64(do):
    m = re.search(r'data="([^"]*)"', sh(f'am broadcast -n {PKG}/.TestSt --es do {do}'))
    return base64.b64decode(m[1]).decode() if m else ''


def holders(r): x = sh('dumpsys role') if SDK < 31 else sh(f'cmd role get-role-holders {r}'); return x if SDK >= 31 else ' '.join(re.findall(r'holders=(\S+)', x[x.find('name=' + r):][:200])) if 'name=' + r in x else ''
def ex(): return b64('ext')
def g(k): m = re.search(k + r'=(\[[^\]]*\]|\S*)', ex()); return m[1] if m else ''
def raw(): return [(t, d, tuple(map(int, b.split()))) for t, d, b in (x.split('\t') for x in b64('win').split('\n') if x)]
def own(): return [z for z in raw() if z[2][2] > z[2][0] and z[2][3] > z[2][1]]       # जो अभी पर्दे पर बैठा नहीं (चौड़ाई 0), उसकी जगह झूठी होती है
def tx(): return ' | '.join(t or d for t, d, _ in own() if t or d)
def mark(x): sh(f"log -t TAPMARK '{x}'")     # लॉग में छूने का ठीक समय
def took():
    """पिछला छूना किस खिड़की को मिला (Android का अपना लॉग)। घंटी की सूचना सिमटते समय Android (NotificationShade) पल भर पूरे पर्दे का छूना ख़ुद ले लेता है; वह हर ऐप के कार्ड से ऊपर है"""
    l = sh('logcat -b main,events -d -t 1500').split('\n'); k = max([n for n, x in enumerate(l) if 'TAPMARK' in x] or [0]); r = [x for x in l[k:] if 'input_interaction' in x]
    return re.sub(r'.*Interaction with: (\S+ )?', '', r[0])[:24] if r else ''
def hit(label):
    for n in range(4):
        for t, d, (a, b, c, e) in own():
            if label in (t, d):
                mark(f'{label} {(a + c) // 2} {(b + e) // 2}'); sh(f'input tap {(a + c) // 2} {(b + e) // 2}'); time.sleep(1.3)
                if n < 3 and 'NotificationShade' in took(): say('  (छूना Android की सूचना-पट्टी ने ले लिया, दोबारा:', label, ')'); break
                return True
        time.sleep(.8)
    say('  (नहीं मिला:', label, ')', tx()[:200]); return False
def box():
    """कार्ड की असली जगह: भीतर खिसकने वाले, कटे हुए बटन खिड़की के नीचे नहीं गिने जाते"""
    l = [b for _, _, b in own()]; f = [int(m[2]) for m in re.finditer(r'(?i)\bm?frame=\[\d+,(\d+)\]\[\d+,(\d+)\]', win_()) if int(m[2]) > 0]
    return (min(b[1] for b in l), min(max(b[3] for b in l), f[0] if f else 9999)) if l else (0, 0)
def win_(): x = sh('dumpsys window windows'); i = x.find('ALFA-ext}'); i = i if i >= 0 else x.find('ALFA-ext'); return x[i:i + 6000] if i >= 0 else ''
def fl_(): return win_().split('Requested w')[0]     # केवल अपनी खिड़की के झंडे
def up(): return 'ALFA-ext' in sh('dumpsys window windows')
def H(): m = re.findall(r'(\d+)x(\d+)', sh('wm size')); return int(m[-1][1])
def call(n): emu('gsm', 'call', n)
def end(n): emu('gsm', 'cancel', n)
def pick(n): emu('gsm', 'accept', n)
def wipe():
    for n in (A, B, D): end(n)
    wait(lambda: state() == 0, 6) or (rx('end'), sh('input keyevent 6'), wait(lambda: state() == 0, 6)); time.sleep(1)
    if up(): nt(0, 2); time.sleep(1)
    sh('input keyevent HOME'); time.sleep(.5)
def part(f):
    say('---', f.__name__)
    try: f()
    except Exception: import traceback; say('FAIL', f.__name__, 'रुका', traceback.format_exc()[-700:]); shot('e99_' + f.__name__)
    wipe()


def ident():
    """नकली पहचान; पन्ना अपनी सूची दोबारा बनाए तो मिट जाती है, इसलिए ज़रूरत पर फिर"""
    js(f"nb('idxPut',JSON.stringify([{{num:'{A}',name:'जाँच कुमार',kind:'अभिभावक',info:'अभिभावक, नमूना',info_en:'Guardian of Namuna',card:'[]',card_en:'[]',photo:'',dob:'',batch:'कॉम्बो',batch_en:'Combo',hostel:'1'}}])).then(JSON.stringify)")
    sh('input keyevent HOME'); time.sleep(.5)


def ring_answer():
    h = H(); call(A); ok = wait(up); time.sleep(4); shot('e01_ring'); t = tx(); y = box(); say('  ', ex())
    check('घंटी: मूल डायलर के ऊपर पट्टी आई', ok and 'जाँच कुमार' in t and 'कॉल आ रही है' in t, t[:300]); check('पिछले नोट की झलक', 'पहली पंक्ति' in t, t[:300])
    check('पट्टी बीच की ख़ाली जगह में (ऊपर की सूचना और नीचे के बटन खुले)', .24 * h < y[0] and y[1] < .5 * h, (y, h)); check('घंटी के समय कीबोर्ड या फ़ोकस नहीं लेती', 'NOT_FOCUSABLE' in fl_(), fl_())
    nn = [(t or d, b) for t, d, b in nodes(ui()) if re.fullmatch(r'(?i)(answer|decline|answer call|decline call)', t or d)]; say('  मूल डायलर के बटन', nn)
    if nn: check('उठाएँ/काटें नहीं ढके', all(b[3] <= y[0] or b[1] >= y[1] for _, b in nn), (nn, y)); q = [b for l, b in nn if l.lower().startswith('answer')]; q and sh(f'input tap {(q[0][0] + q[0][2]) // 2} {(q[0][1] + q[0][3]) // 2}')
    if not wait(lambda: state() == 2, 4): pick(A)
    check('उठाने का पता चला', wait(lambda: g('st') == '2'), ex()); time.sleep(2); t = tx(); shot('e02_talk'); check('बात की घड़ी चल रही', re.search(r'\d\d:\d\d', t), t[:200])
    bt = [(t or d, b) for t, d, b in nodes(ui()) if re.fullmatch(r'(?i)(mute|speaker|keypad|hold|end call|hang up|add call)', t or d)]; say('  कॉल के बटन', bt, top()); y = box(); bt and check('म्यूट, स्पीकर, काटें पट्टी से नहीं ढके', all(b[3] <= y[0] or b[1] >= y[1] for _, b in bt), (bt, y))
    # पूरा कार्ड
    hit('नोट'); time.sleep(1); shot('e03_open'); t = tx(); y = box(); check('खुला कार्ड: गिनती, पिछला नोट, नया नोट, ज़रूरी बटन', all(x in t for x in ['बार बात', 'पहली पंक्ति', 'नया नोट', 'लीड', 'WhatsApp', 'याद दिलाएँ', 'SMS', 'पता भेजें', 'छोटा करें']), t[:600]); check('बैच और हॉस्टल भी', 'कॉम्बो' in t and 'हॉस्टल' in t, t[:300])
    check('कार्ड ऊपर के हिस्से में ही', y[1] < .415 * h, (y, h)); bt and check('खुले कार्ड से भी बटन नहीं ढके', all(b[1] >= y[1] for _, b in bt), (bt, y))
    # वहीं नोट लिखना
    hit('नया नोट'); check('कीबोर्ड खुला', wait(lambda: 'mInputShown=true' in sh('dumpsys input_method'), 8)); check('अब खिड़की लिखावट लेती है', 'NOT_FOCUSABLE' not in fl_(), fl_()); sh('input text somvar-ko-aayega'); check('लिखते ही सहेजा, पुराना नोट नीचे बचा', wait(lambda: re.search(r'note=\[\d+ \S+: somvar-ko-aayega\n.*पहली पंक्ति', ex(), re.S), 6), ex()[-300:]); shot('e04_type')
    sh('input keyevent BACK'); time.sleep(1.5); check('"वापस" से लिखना ख़त्म, कार्ड और कॉल वहीं', g('typing') == 'false' and up() and state() == 2 and 'NOT_FOCUSABLE' in fl_(), ex()); check('कीबोर्ड बंद', wait(lambda: 'mInputShown=true' not in sh('dumpsys input_method'), 5))
    hit('नया नोट'); time.sleep(1); [(sh(f'input text {k}'), time.sleep(.3)) for k in 'subah']; time.sleep(1); end(A); wait(lambda: state() == 0); time.sleep(2); shot('e04b_type_end'); check('लिखते-लिखते कॉल कटी: लिखना नहीं टूटा', g('typing') == 'true' and 'subah' in ex(), ex()); sh('input keyevent BACK'); time.sleep(2); shot('e05_after'); t = tx(); check('कॉल के बाद कार्ड टिका, कितनी देर बात हुई', wait(lambda: 'बात हुई' in tx(), 12), t[:300]); check('कॉल के बाद: हटाएँ', 'हटाएँ' in t, t[:500]); check('छात्र/अभिभावक की पहचान पर शीट वाला नाम', 'जाँच कुमार' in t)
    hit('हटाएँ'); check('हटाने पर गया', wait(lambda: not up()), ex()); check('सूचना भी गई', wait(lambda: '#2 ' not in nt(), 6), nt())


def missed():
    call(B); wait(up); time.sleep(1.5); t = tx(); shot('e06_unknown'); check('अनजान नंबर, पहली बार', 'अनजान नंबर' in t and 'पहली बार' in t, t[:300]); end(B); check('बिना उठाए कटी: पर्दे पर कुछ नहीं बचा', wait(lambda: not up(), 8), ex())


def out_drag_swipe():
    sh(f'am start -a android.intent.action.CALL -d tel:{B}'); check('जाने वाली कॉल पर भी पट्टी', wait(up), ex()); time.sleep(3); t = tx(); shot('e07_out'); say('  ', ex(), top()); check('जाने वाली कॉल: झूठी घड़ी नहीं', 'कॉल चालू' in t and g('in') == 'false', t[:200])
    bt = [(t or d, b) for t, d, b in nodes(ui()) if re.fullmatch(r'(?i)(mute|speaker|keypad|hold|end call|hang up|add call)', t or d)]; y = box(); say('  ', bt); check('मूल डायलर के बटन खुले', all(b[3] <= y[0] or b[1] >= y[1] for _, b in bt) and bool(bt), (bt, y))
    y0 = box()[0]; q = [b for t, d, b in own() if t == 'अनजान नंबर'][0]; x, m = (q[0] + q[2]) // 2, (q[1] + q[3]) // 2; sh(f'input swipe {x} {m} {x} {m - 320} 500'); time.sleep(1); y1 = box()[0]; shot('e08_drag'); check('ऊपर खींचने पर खिसकी, हटी नहीं', up() and 200 < y0 - y1 < 420, (y0, y1)); check('जगह याद रही', g('popY') != '', g('popY'))
    q = [b for t, d, b in own() if t == 'अनजान नंबर'][0]; m = (q[1] + q[3]) // 2; sh(f'input swipe {x} {m} {x + 750} {m} 220'); time.sleep(1.5); check('दाएँ खिसकाने पर हटी, कॉल चलती रही', not up() and state() == 2, ex())
    sh(f'am start -n {PKG}/.MainActivity'); check('ALFA फ़ोन खोलते ही लौटी', wait(up, 8), ex()); y2 = box()[0]; check('वहीं जहाँ छोड़ी थी', abs(y2 - y1) < 60, (y1, y2)); end(B); wait(lambda: state() == 0); rx('kv', '--es k popY', "--es v ''")


def finger():
    """उँगली दबी हो और उसी पल कॉल उठे (पट्टी का रूप बदले): छूना न खोए, न नीचे के डायलर पर गिरे"""
    for k in range(3):
        call(B); wait(up); time.sleep(2.5); q = [b for t, d, b in own() if 'नोट' in (t, d)]; check(f'दबाकर रखना {k + 1}: बटन मिला', bool(q), tx()[:200])
        if not q: wipe(); continue
        x, y = (q[0][0] + q[0][2]) // 2, (q[0][1] + q[0][3]) // 2; th = threading.Thread(target=sh, args=(f'input swipe {x} {y} {x} {y} 2600',)); th.start(); time.sleep(.9); pick(B); th.join(); time.sleep(1)
        check(f'दबाए रखते कॉल उठी {k + 1}: छूना नहीं खोया, कार्ड खुला', g('st') == '2' and g('mini') == 'false' and 'नया नोट' in tx() and 'कॉल आ रही है' not in tx(), ex() + tx()[:200]); k or shot('e08b_finger'); end(B); wait(lambda: state() == 0); time.sleep(1); hit('हटाएँ'); wait(lambda: not up(), 5); wipe()


def over(x, y):
    """उस जगह छूने लायक खिड़कियाँ, सबसे ऊपर वाली पहले"""
    r = []
    for l in sh('dumpsys input').split('\n'):
        n = re.search(r"\d+: name='([^']*)'", l); z = re.search(r'touchableRegion=((?:\[-?\d+,-?\d+\]\[-?\d+,-?\d+\],? ?\|?)+)', l)
        if n and z and any(int(a) <= x < int(c) and int(b) <= y < int(d) for a, b, c, d in re.findall(r'\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]', z[1])): r.append(n[1][-48:] + (' (न छूने लायक)' if 'NOT_TOUCHABLE' in l else ''))
    return r[:6]


def early():
    """कॉल उठते ही पहला छूना, बार-बार। कार्ड को मिला छूना हर बार चले; जो छूना Android की सूचना-पट्टी ले ले, वह अलग गिना जाए और दूसरा छूना चले"""
    sysm = real = 0
    for k in range(30):
        call(B); wait(up); pick(B); wait(lambda: g('st') == '2'); k % 3 and time.sleep(k % 3 * .3); q = []; wait(lambda: q.extend(b for t, d, b in own() if 'नोट' in (t, d)) or q, 4)
        if not q: real += 1; say('  ', k, 'बटन नहीं मिला', tx()); wipe(); continue
        b = q[0]; x, y = (b[0] + b[2]) // 2, (b[1] + b[3]) // 2; mark(f'early {k}'); sh(f'input tap {x} {y}')
        if not wait(lambda: g('mini') == 'false', 2):
            w = took(); sh(f'input tap {x} {y}'); two = wait(lambda: g('mini') == 'false', 2); ours = 'NotificationShade' not in w or not two; sysm += not ours; real += ours; say('   चूक', k, b, 'छूना मिला:', w, '| दूसरा छूना चला:', two)
        end(B); wait(lambda: state() == 0); time.sleep(.6); hit('हटाएँ') if up() else 0; wait(lambda: not up(), 5)
    say('   30 में से Android ने लिए', sysm, ', कार्ड की चूक', real); check('कॉल उठते ही कार्ड को मिला हर छूना चला', real == 0, (sysm, real))


def lead():
    call(B); wait(up); pick(B); wait(lambda: g('st') == '2'); hit('नोट'); hit('लीड'); time.sleep(3); shot('e09_lead'); check('लीड का फ़ॉर्म खुला, नंबर भरा', js("(t=>t&&t.n+t.f.num)(ALFA.S.st[0])") == 'lead' + B, js('JSON.stringify(ALFA.S.st.map(x=>x.n))')); check('फ़ॉर्म पर कार्ड नहीं चढ़ा', not up() or g('away') == 'true', ex())
    js("(ALFA.S.st[0].f.name='नमूना राहुल',ALFA.S.st[0].f.who=['कॉम्बो'],ALFA.S.st[0].f.aim='सिपाही',ALFA.set({}),1)"); time.sleep(.5); js("([...document.querySelectorAll('.sheet button')].find(b=>/लीड सहेजें/.test(b.innerText)).click(),1)"); check('सहेजते ही कार्ड नए नाम के साथ लौटा', wait(lambda: up() and 'नमूना राहुल' in tx(), 8), tx()[:300]); shot('e10_lead_back'); check('शीट को कुछ नहीं गया (खाता नहीं)', js('ALFA.D.linked()') is False)
    hit('नोट'); time.sleep(1); t = tx(); shot('e11_lead_card'); check('कार्ड पर लीड की ज़रूरत', 'सिपाही' in t and 'कॉम्बो' in t, t[:400]); end(B); wait(lambda: state() == 0); time.sleep(3); t = tx(); shot('e12_lead_after'); check('कॉल के बाद पहचान वाले बटन', all(x in t for x in ['यह कौन है', 'नया छात्र', 'अभिभावक', 'सप्लायर', 'निजी']), t[:600])


def locked_():
    ident()
    sh('locksettings set-pin 1234'); sh('input keyevent SLEEP'); time.sleep(3); call(A); wait(lambda: g('st') == '1'); time.sleep(3); shot('e13_lock'); t = tx(); check('लॉक पर केवल नाम वाली पट्टी', 'जाँच कुमार' in t and 'पहली पंक्ति' not in t and 'somvar' not in t and 'कॉम्बो' not in t and 'बार बात' not in t, t[:300]); w = win_(); check('लॉक स्क्रीन पर सच में दिखी', re.search(r'isVisible=true|mHasSurface=true', w) and 'SHOW_WHEN_LOCKED' in w, w[-500:])
    pick(A); wait(lambda: g('st') == '2'); time.sleep(1); hit('नोट'); time.sleep(2); shot('e14_bouncer'); check('लॉक खोले बिना कार्ड नहीं खुला', g('mini') == 'true', ex()); sh('input text 1234'); sh('input keyevent ENTER'); check('लॉक खुलते ही कार्ड खुला', wait(lambda: g('mini') == 'false', 8), ex()); time.sleep(1); shot('e15_unlocked'); check('अब नोट दिखा', 'पहली पंक्ति' in tx(), tx()[:400])
    sh('input keyevent SLEEP'); time.sleep(2); sh('input keyevent WAKEUP'); time.sleep(2); shot('e16_relock'); t = tx(); check('खुला कार्ड, फिर फ़ोन लॉक हुआ: नोट छिपा', 'पहली पंक्ति' not in t, t[:300]); end(A); wait(lambda: state() == 0); time.sleep(1); shot('e17_lock_after'); w = win_(); check('कॉल के बाद लॉक स्क्रीन पर कार्ड नहीं', 'SHOW_WHEN_LOCKED' not in w, w[:400])
    sh('input keyevent WAKEUP'); sh('wm dismiss-keyguard'); time.sleep(1); sh('input text 1234'); sh('input keyevent ENTER'); time.sleep(2); sh('locksettings clear --old 1234'); time.sleep(1); shot('e18_unlock_after')


def only_state():
    sh(f'cmd role remove-role-holder {SCR} {PKG}'); time.sleep(1); call(A); check('केवल फ़ोन की स्थिति से (कॉलर ID नहीं): पट्टी आई', wait(lambda: up() and 'जाँच कुमार' in tx(), 10), tx() + ex()); pick(A); check('उठाने का पता', wait(lambda: g('st') == '2'), ex()); end(A); check('कटने का पता', wait(lambda: g('st') == '0', 6), ex()); sh(f'cmd role add-role-holder {SCR} {PKG}')


def only_screen():
    sh(f'pm revoke {PKG} {PS}'); sh(f'pm revoke {PKG} {CL_}'); time.sleep(2); say('  ', SCR, holders(SCR)); call(A); check('केवल कॉलर ID से (फ़ोन-स्थिति की अनुमति नहीं): पट्टी आई', wait(lambda: up() and 'जाँच कुमार' in tx(), 10), tx() + ex()); pick(A); check('उठाने का पता (आवाज़ की स्थिति से)', wait(lambda: g('st') == '2', 8), ex()); end(A); check('कटने का पता', wait(lambda: g('st') == '0', 10), ex()); wipe()
    call(B); wait(up, 8); end(B); ok = wait(lambda: not up(), 55); check('अनुमति कम हो तब भी छूटी कॉल की पट्टी अटकती नहीं', ok, ex()); sh(f'pm grant {PKG} {PS}'); sh(f'pm grant {PKG} {CL_}'); web(); js("(ALFA.set({setup:0,st:[]}),1)"); ident()


def quiet():
    rx('kv', '--es k cls', '--es v 1'); call(B); wait(lambda: g('st') == '1', 8); time.sleep(2); check('क्लास मोड: घंटी चुप वाली कॉल पर पट्टी नहीं', not up() and g('st') == '1', ex()); pick(B); check('उठाते ही पट्टी', wait(up, 8), ex()); end(B); wait(lambda: state() == 0); wipe(); rx('kv', '--es k cls', '--es v 0')
    call('112'); time.sleep(4); check('आपातकालीन नंबर पर कुछ नहीं', not up(), ex()); end('112'); time.sleep(2)
    sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW deny'); call(A); time.sleep(4); check('"दूसरे ऐप के ऊपर" न हो तो चुप, कॉल पर असर नहीं', not up() and state() == 1, ex()); end(A); time.sleep(2); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow')


def call2(n):
    """बातचीत के बीच दूसरी कॉल; emulator कभी-कभी नहीं देता, तब नक़ली SIM 2 से (emu_test जैसा ही)"""
    call(n)
    if not wait(lambda: n in g('num') + g('other'), 6): say('  emulator ने दूसरी कॉल नहीं दी, नक़ली SIM 2 से'); end(n); rx('in', '--es num', n); time.sleep(4)


def two_calls():
    rx('reg'); time.sleep(1); sh(f'telecom set-phone-account-enabled {PKG}/{PKG}.TestConn sim2 0')
    call(A); wait(up); pick(A); wait(lambda: g('st') == '2'); time.sleep(1); call2(B); time.sleep(1); say('  ', ex()); check('बीच में दूसरी कॉल: कार्ड पहली का ही', g('num').endswith(A) and g('other').endswith(B), ex()); hit('नोट'); time.sleep(1); shot('e19_two'); t = tx(); check('दूसरी कॉल का बटन', 'दूसरी कॉल' in t, t[:500]); q = next((t for t, d, b in own() if t.startswith('दूसरी कॉल')), ''); q and hit(q); check('छूने पर कार्ड दूसरी का', g('num').endswith(B), ex()); end(B); rx('end'); time.sleep(3); check('एक कटी, दूसरी चालू: कार्ड बना रहा', up() and g('st') == '2', ex()); nt(0, 2); check('कार्ड हटाया', wait(lambda: not up(), 6)); call2(D); check('हटाने के बाद नई कॉल अपना कार्ड लाए', wait(up, 8) and g('num').endswith(D), ex()); end(D); rx('end'); time.sleep(1); end(A); check('दोनों कटीं', wait(lambda: g('st') == '0', 8), ex())


def own_dialer():
    sh(f'cmd role add-role-holder {ROLE} {PKG}'); wait(lambda: PKG in holders(ROLE)); call(A); wait(lambda: 'inbound' in gsm()); time.sleep(3); check('ALFA फ़ोन ख़ुद डायलर हो: नया कार्ड नहीं, पुराना ढंग', not up(), ex()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); sh('input keyevent HOME'); time.sleep(2); check('पुरानी पट्टी ही', ov() and not up(), ex()); end(A); wait(idle); time.sleep(2); tap('खोलें'); time.sleep(1); shot('e20_own_after'); tap('हटाएँ')
    call(B); wait(lambda: 'inbound' in gsm()); screen(); tap('उठाएँ'); wait(lambda: 'active' in gsm()); end(B); wait(idle); sh('input keyevent HOME'); time.sleep(2); tap('खोलें'); time.sleep(1); t = texts(); shot('e21_own_lead'); check('पुराने ढंग के कार्ड में भी लीड, हटाएँ पर्दे पर', 'लीड' in t and 'नया छात्र' in t and 'हटाएँ' in t, t[:500]); q = {a or b: z for a, b, z in ns()}; check('कार्ड पर्दे से बाहर नहीं', q.get('हटाएँ', (0, 0, 0, 9999))[3] < H() * .9, str(q.get('हटाएँ'))); tap('हटाएँ')


def ext():
    say('sdk', SDK, 'डायलर', holders(ROLE)); sh('settings put system screen_off_timeout 1800000'); sh('wm dismiss-keyguard'); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh('settings put secure show_ime_with_hard_keyboard 1')
    sh(f'cmd role add-role-holder {SCR} {PKG}'); check('कॉलर ID की भूमिका मिली, डायलर वही पुराना', wait(lambda: PKG in holders(SCR)) and PKG not in holders(ROLE), holders(ROLE))
    rx('note', '--es num', A, '--es txt', "'जाँच का नोट, पहली पंक्ति'"); rx('log', '--es num', A, '--ei type 1', '--ei ago 90000'); rx('log', '--es num', A, '--ei type 2', '--ei ago 900000')
    check('पन्ना और पुल', web()); js("(ALFA.set({setup:0,st:[]}),1)"); i = json.loads(js('Android.info()')); say('info', i); check('ऐप को दोनों अनुमतियाँ दिखीं', i.get('cid') and i.get('phone') and not i.get('role'), i); shot('e00_main')
    ident()
    sh('input keyevent HOME'); time.sleep(1)
    for f in (ring_answer, missed, out_drag_swipe, two_calls, finger, early, lead, locked_, only_state, only_screen, quiet, own_dialer): part(f)
    x = adb('logcat', '-d', '-s', 'AndroidRuntime:E'); check('ऐप कहीं नहीं गिरा', PKG not in x, x[-900:]); say(adb('logcat', '-d', '-s', 'alfa:E')[-2500:]); open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-500000:])
