"""असली Android emulator पर अकादमी ऐप: खोल का हर पुल (भंडार, PDF, फ़ाइल, SMS, कैमरा, अलर्ट) और पूरा रास्ता। छात्र और Google दोनों नकली।"""
import json, os, re, subprocess, sys, time, urllib.request
import websocket

PKG, OUT, PAGE = 'in.alfaacademy.academy', sys.argv[1], open(sys.argv[2], encoding='utf8').read()
log = open(f'{OUT}/log.txt', 'w')
ws = None


def say(*a):
    s = ' '.join(str(x) for x in a)
    print(s, flush=True); log.write(s + '\n'); log.flush()


def adb(*a, t=60):
    try: r = subprocess.run(['adb', *a], capture_output=True, text=True, errors='replace', timeout=t); return (r.stdout + r.stderr).strip()
    except subprocess.TimeoutExpired: say('  (adb अटका:', ' '.join(a)[:90], ')'); return ''


def sh(c): return adb('shell', c)
def shot(n): time.sleep(.8); subprocess.run(f'adb exec-out screencap -p > {OUT}/{n}.png', shell=True, timeout=60)
def check(n, ok, x=''): say('PASS' if ok else 'FAIL', n, '' if ok else str(x)[:600]); return ok
def top(): return sh("dumpsys activity activities | grep -m2 -E 'ResumedActivity'")
def clear():
    """दूसरे ऐप (जैसे emulator का लॉन्चर) का "isn't responding" डिब्बा सामने हो तो "Wait" दबाकर हटाना, वरना हर टैप और वापस बटन उसी में जाता है। हमारे ऐप का अटकना अंत में am_anr से पकड़ा जाता है"""
    for _ in range(3):
        sh('uiautomator dump /data/local/tmp/u.xml'); u = sh('cat /data/local/tmp/u.xml'); w = re.search(r"text=\"([^\"]*(?:isn.{1,6}t responding|keeps stopping))", u)
        if not w: return u
        m = next(filter(None, (re.search(r'text="' + b + r'"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', u) for b in ('Wait', 'Close app'))), None); say('  डिब्बा हटाया:', w[1])
        if not m: return u
        x = [int(v) for v in m.groups()]; sh(f'input tap {(x[0] + x[2]) // 2} {(x[1] + x[3]) // 2}'); time.sleep(2)
    return u


def back(): clear(); sh('input keyevent BACK'); time.sleep(1.2)
def till(f, n=10):
    """धीमी मशीन पर असर आने तक 10 सेकंड तक देखना"""
    for _ in range(n):
        if f(): return True
        time.sleep(1)
    return False


def web():
    """ऐप खोलकर उसके पन्ने से जुड़ना"""
    global ws
    sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2)
    for _ in range(40):
        try:
            adb('forward', 'tcp:9222', 'localabstract:webview_devtools_remote_' + sh(f'pidof {PKG}'))
            p = [q for q in json.load(urllib.request.urlopen('http://127.0.0.1:9222/json', timeout=5)) if 'index.html' in q.get('url', '')]
            if p:
                ws = websocket.create_connection(p[0]['webSocketDebuggerUrl'], timeout=90, suppress_origin=True)
                if js("typeof A !== 'undefined' && !!document.querySelector('.lgn,main')") is True: return True
        except Exception as e: last = e
        time.sleep(1.5)
    say('  नहीं जुड़ा', last); return False


def js(e):
    ws.send(json.dumps({'id': 1, 'method': 'Runtime.evaluate', 'params': {'expression': e, 'awaitPromise': True, 'returnByValue': True, 'userGesture': True}}))
    while True:
        m = json.loads(ws.recv())
        if m.get('id') == 1:
            r = m.get('result', {})
            return 'JS-ERR ' + json.dumps(r['exceptionDetails'], ensure_ascii=False)[:500] if 'exceptionDetails' in r else r.get('result', {}).get('value')


def why():
    """प्रक्रिया क्यों गई: Android का अपना लिखा कारण"""
    return sh(f'dumpsys activity exit-info {PKG} | head -40') + '\n' + sh('ls -la /data/tombstones; cat /proc/meminfo | head -3') + '\n' + sh("logcat -d -b all -t 6000 | grep -E 'am_kill|am_proc_died|am_crash|lmkd|lowmemory|Fatal signal|Killing|has died' | tail -25")


def crashed():
    """केवल हमारे ऐप के क्रैश; दूसरे ऐप (जैसे Android 11 का फ़ाइल-चयन) गिरे तो लॉग में लिखना। ऐप के क्रैश में Android हमेशा "Process: नाम" लिखता है; बिना नाम वाला shell का औज़ार (uiautomator) है"""
    a = re.findall(r'FATAL EXCEPTION[\s\S]*?(?=FATAL EXCEPTION|$)', adb('logcat', '-d', '-s', 'AndroidRuntime:E')); ours = [c for c in a if f'Process: {PKG}' in c]
    for c in a:
        if c not in ours: say('  दूसरे ऐप का क्रैश:', c[:400].replace('\n', ' | '))
    return ours


def play_died():
    """हमारी प्रक्रिया केवल इसलिए गई कि emulator की Google Play services ख़ुद मरी (WebView उसके अक्षर वाले हिस्से से जुड़ा रहता है)? Android का सबसे ताज़ा कारण ही देखना; हमारा क्रैश हो तो नहीं"""
    for b in sh(f'dumpsys activity exit-info {PKG}').split('ApplicationExitInfo #')[1:]:
        if re.search(rf'process={re.escape(PKG)} ', b): return 'DEPENDENCY DIED' in b and 'com.google.android.gms' in b and not crashed()
    return False


def main():
    adb('root'); time.sleep(3); adb('wait-for-device')
    sh('settings put global auto_time 0; settings put global auto_time_zone 0; settings put system screen_off_timeout 1800000; setprop persist.sys.timezone Asia/Kolkata; wm dismiss-keyguard')
    sh('date 010805502027.00; am broadcast -a android.intent.action.TIME_SET'); say('sdk', sh('getprop ro.build.version.sdk'), sh('date'))
    adb('logcat', '-c'); sh('settings put global hide_error_dialogs 1')   # emulator के अपने लॉन्चर का "isn't responding" डिब्बा वापस बटन न खाए
    check('ऐप खुला, साइन-इन पन्ना', web()); shot('01_login')
    i = json.loads(js('Android.info()')); say('info', i); check('खोल की जानकारी', i.get('bridge') == 1 and i.get('version'), i)
    check('इंटरनेट की ख़बर', js('Android.isOnline()') is True)
    # भंडार: हिंदी, 3 MB, हटाना, कुंजियाँ
    check('भंडार: लिखा वही पढ़ा', js("(()=>{const s='छात्र ₹ '.repeat(3e5);Android.storePut('zz_1',s);const r=Android.storeGet('zz_1')===s&&Android.storeKeys('zz_')==='zz_1';Android.storePut('zz_1',null);return r&&Android.storeGet('zz_1')==null&&!Android.storeKeys('zz_')})()") is True)
    if int(i['sdk']) >= 33: sh(f'pm grant {PKG} android.permission.POST_NOTIFICATIONS')
    js(PAGE); r = js('emuStart(1)'); check('नकली Google से मिलान, छात्र, फ़ीस', r == '||', r); shot('02_home')
    for t in ['att', 'stu', 'money', 'log']:
        r = js(f"(()=>{{S.stack=[];S.tab='{t}';draw(2);return document.querySelector('main').innerText.length}})()"); say('  पन्ना', t, r)
        shot('03_' + t)
    # काग़ज़: PDF और तस्वीर, असली WebView से
    names = js("(async()=>{const o={};for(const t of Object.keys(OUT)){S.stack=[];try{const k=t==='rcpt'?D.pays[0].no:D.pays[0].key;const d=OUT[t]?OUT[t]({t,k}):null;if(!d)continue;o[t]=[(await papers([[d[0],d[1]]],'जाँच',true)||[])[0],(await papers([[d[0],d[1]]],'जाँच',false)||[])[0]]}catch(e){o[t]=String(e)}}return JSON.stringify(o)})()")
    say('  काग़ज़', names, '| OUT', js('Object.keys(OUT).join()'))
    files = json.loads(names) if str(names).startswith('{') else {}
    for t, v in files.items():
        ok = isinstance(v, list) and all(v)
        check('काग़ज़ बना: ' + t, ok, v)
        if ok:
            for p in v: adb('pull', p, f'{OUT}/{t}{p[p.rfind("."):]}')
    v = [x for x in files.values() if isinstance(x, list) and all(x)]
    if v:
        r = json.loads(js(f"Promise.all([N.ask('saveFile',{json.dumps(v[0][0])}),N.ask('saveFile',{json.dumps(v[0][1])})]).then(JSON.stringify)"))
        check('फ़ोन में सहेजा: Download और Pictures', all(x.get('ok') for x in r) or int(i['sdk']) < 29, r); say('  ', r, sh('ls -la "/sdcard/Download/ALFA अकादमी" "/sdcard/Pictures/ALFA अकादमी"'))
        r = js(f"N.ask('shareFiles',{json.dumps(json.dumps(v[0]))},'','संदेश','').then(JSON.stringify)"); time.sleep(3); t = top(); check('भेजने का डिब्बा खुला', '"ok":true' in str(r) and PKG + '/.MainActivity' not in t, [r, t]); shot('04_share'); back()
        js(f"Android.printFile({json.dumps(v[0][0])})"); time.sleep(5); t = top(); check('छापने का पन्ना खुला', 'printspooler' in t, t); shot('05_print'); back(); time.sleep(1)
        r = js("N.ask('shareFiles','[\"/data/data/x\"]','','','').then(JSON.stringify)"); check('बाहर की फ़ाइल नहीं जाती', 'NOFILE' in str(r), r)
    if PKG not in top(): sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2)
    # SMS: पहले बिना अनुमति, फिर अनुमति के साथ असली भेजना (emulator का नकली नेटवर्क)
    r = js("N.ask('sendSms','9000000001','x').then(JSON.stringify)"); check('अनुमति बिना SMS नहीं', 'PERM' in str(r), r)
    sh(f'pm grant {PKG} android.permission.SEND_SMS'); g = js('JSON.stringify({G:F.G,D:F.D})'); sh(f'am force-stop {PKG}'); time.sleep(1)
    if not web(): return
    js('window.EMUG=' + g + ';1'); js(PAGE); r = js('emuStart(0)'); check('बंद-चालू पर डेटा वही, मिलान साफ़', r == '||' and js('D.pays.length') and js('D.S.length') == 14, [r, js('D.pays.length'), js('D.S.length')])
    if i.get('sms'): r = js("N.ask('sendSms','9000000001','रवि जी, ₹1,200 फ़ीस बाकी है। '.repeat(4)).then(JSON.stringify)"); check('लंबा हिंदी SMS गया', '"ok":true' in str(r), r)
    else:   # अनुमति के बिना वाली APK: SMS ऐप लिखे संदेश के साथ खुले
        check('APK में SMS भेजने की अनुमति नहीं', 'SEND_SMS' not in sh(f'dumpsys package {PKG}'))
        r = js("N.ask('smsOpen','9000000001','रवि जी, ₹1,200 फ़ीस बाकी है। ALFA ACADEMY').then(JSON.stringify)"); till(lambda: PKG + '/.MainActivity' not in top()); time.sleep(4); t = top(); check('SMS ऐप खुला', '"ok":true' in str(r) and 'messaging' in t, [r, t]); shot('05_sms')
        sh('uiautomator dump /data/local/tmp/u.xml'); u = sh('cat /data/local/tmp/u.xml'); say('  SMS ऐप में लिखा दिखा:', 'फ़ीस बाकी है' in u, '| नंबर:', bool(re.search(r'90000\s*00001', u)))
        sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2); check('SMS ऐप से लौटने पर ऐप वही', js("S.tab") is not None and PKG in top())
        # बकाया की फ़ाइल: फ़ोन का असली फ़ाइल-चयन, और .xls इसी WebView में पढ़ी जाए
        here = os.path.dirname(os.path.abspath(__file__)); subprocess.run(['adb', 'push', here + '/due_fake.xls', '/sdcard/Download/due_fake.xls'], timeout=60)
        sh('am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Download/due_fake.xls'); sh('content call --uri content://media --method scan_volume --arg external_primary'); time.sleep(3)
        js("S.stack = []; A.opening(); A.dueFile(); 1"); till(lambda: PKG + '/.MainActivity' not in top()); time.sleep(3); t = top(); check('फ़ाइल चुनने का पन्ना खुला', PKG + '/.MainActivity' not in t, t); shot('06_file')
        # Android 11 का फ़ाइल-चयन कभी-कभी कोई टैप नहीं लेता: न चुने तो उसे बंद करके दोबारा खोलना, आख़िरी बार कीबोर्ड से। फ़ाइल सच में पढ़ी गई या नहीं, यह नीचे की जाँच ही तय करती है
        for n in range(4):
            if PKG + '/.MainActivity' in top(): say('  फ़ाइल-चयन दोबारा खोला', n); js("S.stack = []; A.opening(); A.dueFile(); 1"); till(lambda: PKG + '/.MainActivity' not in top()); time.sleep(3)
            m = re.search(r'text="due_fake\.xls"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', clear())
            if not m: time.sleep(2); continue
            x = [int(v) for v in m.groups()]; X, Y = (x[0] + x[2]) // 2, (x[1] + x[3]) // 2
            sh(f'input tap {X} {Y}'); time.sleep(4)
            if 'PickActivity' in top(): sh(f'input swipe {X} {Y} {X} {Y} 90'); time.sleep(4)
            if 'PickActivity' in top() and n == 3:
                for _ in range(12):
                    sh('input keyevent 61'); time.sleep(.4); sh('uiautomator dump /data/local/tmp/u.xml')
                    f = re.search(r'<node[^>]*focused="true".*', sh('cat /data/local/tmp/u.xml'))
                    if f and 'due_fake.xls' in f[0][:3000]: break
                sh('input keyevent 66'); time.sleep(4)
            shot('06_tap'); say('  चुनने के बाद ऊपर:', top().strip()[-120:], x)
            if 'PickActivity' not in top(): break
            if n < 3:
                for _ in range(3):
                    if 'PickActivity' in top(): sh('input keyevent 4'); time.sleep(1.5)
                if PKG not in top(): sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2)
        till(lambda: PKG + '/.MainActivity' in top()); time.sleep(3)
        if PKG + '/.MainActivity' not in top(): sh('input keyevent 4'); time.sleep(1); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2)
        r = js("(() => { const o = tops(); return o && o.m ? o.m.n + '|' + o.m.total : (o && o.t) + '|' + S.toast; })()"); check('चुनी हुई .xls फ़ोन में पढ़ी गई', '8|10550' in str(r), [bool(m), r, js("(() => { const e = dueRead.e; return e.isConnected + ' ' + e.files.length + ' ' + dueRead.err + ' ' + navigator.userAgent.match(/Chrome.[0-9]+/); })()")]); shot('07_due'); js("S.stack = []; draw(1); 1")
        js("Android.call('9000000001')"); till(lambda: PKG + '/.MainActivity' not in top()); time.sleep(3); t = top(); check('कॉल: फ़ोन का डायलर खुला, ख़ुद कॉल नहीं लगी', 'dialer' in t and 'CALL_PHONE' not in sh(f'dumpsys package {PKG}') and 'mCallState=0' in sh('dumpsys telephony.registry | grep -m1 mCallState='), t); shot('05_dial')
        sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2)
    # कैमरा
    sh(f'pm grant {PKG} android.permission.CAMERA'); js("A.scan();1"); time.sleep(6); r = js("(()=>{const v=document.querySelector('video');return v?v.videoWidth+'x'+v.readyState:'नहीं'})()"); check('कैमरा चला', re.match(r'[1-9]\d+x[34]', str(r)), r); shot('06_scan'); back()
    check('वापस बटन से स्कैन बंद', till(lambda: js("!document.querySelector('video')") is True))
    # अलर्ट
    sh(f'pm grant {PKG} android.permission.POST_NOTIFICATIONS'); js("Android.setAlerts(JSON.stringify([{id:'t1',at:Date.now()-1000,title:'ALFA अकादमी',text:'जाँच की सूचना'}]))"); time.sleep(2)
    r = sh(f'dumpsys jobscheduler | grep -c {PKG}'); check('अलर्ट का काम तय हुआ', re.match(r'[1-9]', r or ''), r)
    # OCR (Play services का मॉडल न हो तो ऐप को साफ़ जवाब मिले)
    r = js("(()=>{const c=document.createElement('canvas');c.width=700;c.height=300;const g=c.getContext('2d');g.fillStyle='#fff';g.fillRect(0,0,700,300);g.fillStyle='#000';g.font='48px sans-serif';g.fillText('Paid to Sharma Stores',20,80);g.fillText('Rs 2345',20,180);return Promise.race([N.ask('ocr',c.toDataURL('image/jpeg').split(',')[1]),new Promise(r=>setTimeout(()=>r({late:1}),60000))]).then(JSON.stringify)})()")
    say('  OCR', r); check('OCR से जवाब आया', '"ok"' in str(r), r)
    js("Android.beep(true);Android.keepOn(true);Android.keepOn(false);Android.setBars('#1b1430',false);1")
    # बिना नेट, बाहर जाना-लौटना, ज़बरदस्ती बंद
    g = js('JSON.stringify({G:F.G,D:F.D})'); js("F.online=false;1"); js("(async()=>{S.stack=[];await A.take('STUKEY1002');S.f.amt='321';await A.takeOk();commit();return 1})()"); time.sleep(.5); sh(f'am force-stop {PKG}'); time.sleep(1); check('ज़बरदस्ती बंद के बाद खुला', web())
    check('बिना नेट ली फ़ीस बची', js("D.pays.filter(p=>p.amt===321).length") == 1, js("D.pays.length")); shot('07_after')
    js('window.EMUG=' + g + ';1'); js(PAGE); r = js('emuStart(0)'); check('नेट लौटने पर शीट में एक बार', r == '||' and js("F.G['फ़ीस'].filter(x=>String(x[4])==='321').length") == 1, r)
    js("S.stack=[];S.tab='home';draw(2);1"); back(); till(lambda: PKG not in top()); t = top(); ok = check('वापस बटन से ऐप पीछे गया, बंद नहीं', PKG not in t and sh(f'pidof {PKG}'), t)
    if not ok: say(why()[:6000]); web()
    # यही 25 बार: पीछे जाना और लौटना, प्रक्रिया वही रहे
    p0, bad = sh(f'pidof {PKG}'), 0
    for i in range(25):
        sh('input keyevent BACK'); time.sleep(2); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(1.5); p1 = sh(f'pidof {PKG}')
        if p1 != p0: bad += 1; say('  प्रक्रिया बदली', i, p0, p1); say(why()[:6000]); p0 = p1
    check('25 बार पीछे जाकर लौटा, प्रक्रिया वही', not bad, bad)
    if bad: web()
    # ALFA फ़ोन से "फ़ीस जोड़ें": बाहर से आया intent (खुला ऐप, पीछे गया ऐप, पूरी तरह बंद ऐप)
    fee = lambda k: sh(f"am start -W -a {PKG}.FEE -p {PKG}" + (f" --es key '{k}'" if k else ''))
    at = "(()=>{const t=tops();return (t&&t.t)+'|'+(t&&t.k)+'|'+S.tab+'|'+D.pays.length})()"
    js("S.stack=[];S.tab='home';draw(2);1"); n = js('D.pays.length'); o = fee('STUKEY1002'); check('FEE, ऐप खुला: सही छात्र का फ़ीस पन्ना', till(lambda: js(at) == f'take|STUKEY1002|home|{n}'), [js(at), o]); shot('10_fee')
    js("S.stack=[];draw();1"); sh('input keyevent HOME'); time.sleep(2); fee('STUKEY1003'); check('FEE, ऐप पीछे था', till(lambda: js(at) == f'take|STUKEY1003|home|{n}') and PKG in top(), js(at))
    js("S.stack=[];draw();1"); fee('NAHIN'); check('FEE, अनजान key: छात्र-सूची', till(lambda: js(at) == f'undefined|undefined|stu|{n}'), js(at))
    js("S.stack=[];S.tab='home';draw();1"); fee(''); check('FEE, key के बिना: छात्र-सूची', till(lambda: js(at) == f'undefined|undefined|stu|{n}'), js(at))
    js("S.stack=[];S.tab='home';draw();commit();1"); time.sleep(1); sh(f'am force-stop {PKG}'); time.sleep(1); fee('STUKEY1002'); check('FEE, ऐप बंद था: खुलते ही फ़ीस पन्ना, कुछ दर्ज नहीं', web() and till(lambda: str(js(at)).startswith('take|STUKEY1002|') and str(js(at)).endswith(f'|{n}')), js(at)); shot('11_fee_cold')
    js("S.stack=[];draw();1"); sh('input keyevent HOME'); time.sleep(1); sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2); check('FEE एक ही बार: सादा खोलने पर दोबारा नहीं', str(js(at)).startswith('undefined|'), js(at))
    sh(f'am start -n {PKG}/.MainActivity'); time.sleep(2); js("S.dark=S.dark?0:1;draw(2);1"); shot('08_theme')
    sh('settings put system font_scale 1.3'); time.sleep(2); shot('09_bigfont'); sh('settings put system font_scale 1.0')
    c = crashed(); check('कोई क्रैश नहीं', not c, c); c = [l for l in adb('logcat', '-d', '-b', 'events', '-s', 'am_anr').splitlines() if PKG in l]; check('हमारा ऐप कभी अटका नहीं', not c, c)


def run():
    try: main()
    except websocket.WebSocketConnectionClosedException:
        if not play_died(): raise
        # यह ऐप की गड़बड़ी नहीं: डेटा साफ़ करके सारी जाँचें शुरू से, केवल एक बार
        say('  Play services के मरने से प्रक्रिया गई, सारी जाँचें दोबारा'); say(why()[:3000]); sh(f'pm clear {PKG}'); time.sleep(5); main()


try: run()
except Exception as e: import traceback; say('FAIL रुका', traceback.format_exc()); say(crashed()[:2]); say(why()[:6000]); say(sh(f"logcat -d -t 4000 | grep -iE '{PKG}|lowmemory|am_kill|am_crash|chromium' | grep -v gralloc | tail -60")); shot('99_stop')
