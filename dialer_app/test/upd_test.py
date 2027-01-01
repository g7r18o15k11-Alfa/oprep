"""पुराने संस्करण के ऊपर अपडेट: नोट, शेड्यूल, पहचान, पसंदीदा, सेटिंग, फ़ॉर्म और फ़ोटो बचें; ऐप खोले बिना भी कॉल और शेड्यूल चलें।
उपयोग: upd_test.py <out> <old-debug.apk> <new-debug.apk>। दोनों एक ही चाबी के। सब नाम-नंबर नक़ली।"""
import os, sys
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'emu_test.py'), encoding='utf-8').read().split('\ndef locked():')[0])    # वही औज़ार: say, sh, emu, texts, tap, web, js
OLD, NEW = sys.argv[2:4]
NOTE = 'पहली पंक्ति\\nदूसरी पंक्ति, ₹500 और (कोष्ठक)'


def ver(): return re.search(r'versionCode=(\d+)', sh(f'dumpsys package {PKG}'))[1]
def dialer(): return PKG in sh('cmd role get-role-holders android.app.role.DIALER') or PKG in sh('telecom get-default-dialer')
def perms(): return set(re.findall(r'(android\.permission\.\w+): granted=true', sh(f'dumpsys package {PKG}')))
IDB = "new Promise((ok,no)=>{const r=indexedDB.open('alfa_dialer',1);r.onupgradeneeded=()=>r.result.createObjectStore('ph');r.onerror=()=>no(r.error);r.onsuccess=()=>{const d=r.result,t=d.transaction('ph','readwrite'),s=t.objectStore('ph');%s}})"


def ring():
    """घंटी, फिर पूरा पर्दा: होम दबाने के बाद कुछ सेकंड Android पर्दा खोलने नहीं देता, केवल सूचना दिखाता है"""
    emu('gsm', 'call', A); ok = wait(lambda: 'inbound' in gsm())
    for _ in range(6):
        screen()
        if 'CallActivity' in top(): break
        time.sleep(2)
    time.sleep(1); return ok


def snap():
    d = json.loads(js('Android.db()'))
    return {'note': sorted(d['note'], key=str), 'meta': sorted(d['meta'], key=str), 'sch': sorted((r for r in d['sch'] if r['num'] != D), key=str), 'done': sorted((r for r in d['done'] if r['num'] != D), key=str),
            'kv': js("Android.kvGet('leadst') + Android.kvGet('upd')"), 'store': js("Android.storeGet('upd')"), 'photo': js(IDB % "const g=s.get('ALFA-900');g.onsuccess=()=>ok(JSON.stringify(g.result||0))")}


def main():
    sh('settings put system screen_off_timeout 1800000'); sh('wm dismiss-keyguard')
    adb('install', '-r', '-g', OLD); sh(f'appops set {PKG} SYSTEM_ALERT_WINDOW allow'); sh(f'cmd role add-role-holder android.app.role.DIALER {PKG}')
    check('पुराना संस्करण लगा, डायलर बना', ver() == '7' and wait(dialer), ver()); check('पुराना पन्ना खुला', web())
    day = "String(Date.now()+864e5)"
    js(f"Android.noteSet('{A}', '{NOTE}'); Android.noteSet('{B}', 'केवल नोट'); Android.schSet('{A}', 'जाँच कुमार', {day}); Android.schSet('{B}', 'नमूना देवी', String(Date.now()+2*864e5)); "
       f"Android.metaSet('{A}','kind','अभिभावक'); Android.metaSet('{A}','fav','1'); Android.metaSet('{B}','kind','निजी'); Android.metaSet('{B}','name','नमूना देवी'); Android.doneSet('{B}', true); "
       f"Android.kvSet('leadst', JSON.stringify({{'{D}':{{step:1}}}})); Android.kvSet('upd','सेटिंग'); ALFA.D.linkPut('', 'जाँच ग्रुप', 't.me/nakli_x'); ALFA.D.linkDel(ALFA.D.links().find(z=>z.n==='Facebook').id); ALFA.D.linkPut(ALFA.D.links().find(z=>z.n==='Instagram').id, 'नया Insta', 'https://instagram.com/alfaacademykne'); String(Android.storePut('upd', 'बिना भेजा फ़ॉर्म'))")
    js(IDB % "s.put({src:'data:image/jpeg;base64,AAAA',up:0,at:1},'ALFA-900');t.oncomplete=()=>ok(1)")
    js(f"Android.idxPut('0', JSON.stringify([{{num:'{A}',name:'जाँच कुमार',kind:'अभिभावक',info:'अभिभावक, नमूना',info_en:'Guardian of Namuna',card:'[]',card_en:'[]',photo:'',dob:''}}]))"); time.sleep(2)
    a = snap(); say('पहले', json.dumps(a, ensure_ascii=False)); check('पुराने में नमूना भरा', len(a['note']) == 2 and len(a['sch']) == 2 and len(a['meta']) == 2 and 'AAAA' in a['photo'] and a['store'] == 'बिना भेजा फ़ॉर्म')
    p0 = perms(); js(f"Android.schSet('{D}', 'अपडेट याद', String(Date.now()+150e3))"); due = time.time() + 150; sh('input keyevent HOME'); time.sleep(1)

    r = subprocess.run(['adb', 'install', '-r', NEW], capture_output=True, text=True, timeout=180); check('ऊपर से अपडेट लगा', 'Success' in r.stdout + r.stderr and ver() == '8', (r.stdout + r.stderr)[-200:] + ver())
    time.sleep(5); check('अपडेट के बाद भी डायलर वही', dialer()); check('ज़रूरी अनुमतियाँ बनी रहीं', {f'android.permission.{k}' for k in ('READ_CONTACTS', 'WRITE_CONTACTS', 'READ_CALL_LOG', 'CALL_PHONE')} <= perms(), p0 - perms())
    # ऐप खोले बिना कॉल: पुराना डेटाबेस कॉल वाला हिस्सा ही पहले खोलेगा
    ok = ring(); shot('u1_ring'); t = texts(); check('ऐप खोले बिना कॉल: नाम और पुराना नोट', ok and 'जाँच कुमार' in t and 'पहली पंक्ति' in t, t[:300])
    tap('उठाएँ'); wait(lambda: 'active' in gsm()); time.sleep(1); shot('u2_active'); t = texts(); check('चालू कॉल में नोट की पट्टी', 'खोलें' in t and 'पहली पंक्ति' in t, t[:300]); tap('कॉल काटें'); wait(idle); time.sleep(1); tap('हटाएँ')
    time.sleep(max(0, due - time.time()) + 6); shot('u3_due'); t = texts(); check('अपडेट से पहले का शेड्यूल समय पर बजा (ऐप खोले बिना)', time.time() > due and 'अपडेट याद' in t, t[:300]); tap('हो गया')

    check('नया पन्ना खुला', web()); lg = str(js("nb('calls',5,'0').then(async r=>{const i=r.v[0].i,q=await nb('callsDel',JSON.stringify([i]),''),z=await nb('calls',5,'0');return JSON.stringify([q,z.v.some(c=>c.i===i)])})")); shot('u4_log'); check('कॉल-लॉग से हटाना बिना नई अनुमति पूछे चला', '"v":1' in lg and 'false' in lg, lg + str('android.permission.WRITE_CALL_LOG' in perms())); time.sleep(3); shot('u4_new'); b = snap(); say('बाद में', json.dumps(b, ensure_ascii=False))
    g = str(js("JSON.stringify(ALFA.D.linkGroups().map(g=>[g.k,g.l.map(z=>z.n)]))")); check('पुराने संस्करण के अपने लिंक: जोड़ा, बदला, हटाया, तीनों बचे', json.loads(g)[-1] == ['own', ['जाँच ग्रुप']] and 'नया Insta' in g and 'Facebook' not in g, g)
    for k, n in (('note', 'नोट'), ('sch', 'शेड्यूल'), ('meta', 'पहचान, नाम, पसंदीदा'), ('done', 'आज हो चुकी'), ('kv', 'सेटिंग और पूछताछ के पुराने कदम'), ('store', 'बिना भेजा फ़ॉर्म'), ('photo', 'बिना भेजी फ़ोटो')): check('हूबहू बचा: ' + n, a[k] == b[k])
    js(f"Android.idxPut('0', JSON.stringify([{{num:'{A}',name:'जाँच कुमार',kind:'अभिभावक',info:'अभिभावक, नमूना',info_en:'x',card:'[]',card_en:'[]',photo:'',dob:'',batch:'कॉम्बो',batch_en:'Combo',hostel:'1'}}]))"); time.sleep(2)
    sh('input keyevent HOME'); ring(); shot('u5_batch'); t = texts(); check('पुराने डेटाबेस में नए खाने चले: बैच, हॉस्टल', 'कॉम्बो' in t and 'हॉस्टल' in t, t[:300]); hang()
    x = adb('logcat', '-d', '-s', 'AndroidRuntime:E'); check('कहीं नहीं गिरा', PKG not in x, x[-600:])


try: main()
except Exception:
    import traceback
    say('FAIL जाँच रुकी', traceback.format_exc()); shot('99_error')
open(f'{OUT}/logcat.txt', 'w').write(adb('logcat', '-d')[-300000:])
