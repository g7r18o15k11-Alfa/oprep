"""दो emulator (शिक्षक, छात्र) पर लाइव क्लास की परख: असली उँगली-दबाव, असली कड़ी।  emu_test.py <out> <apk> <host-ip>"""
import http.server, json, os, subprocess, sys, threading, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import class_server as cs
OUT, APK, IP = sys.argv[1:4]
PKG = 'in.alfaacademy.oprep.direct'
DEV = {'T': 'emulator-5554', 'S': 'emulator-5556'}
WHO = {7071: 'T', 7072: 'S'}  # किस port पर कौन पूछ रहा है (adb reverse)
state, events = {}, []
res = []


class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        u = WHO[self.server.server_port]
        print('WHO', u, flush=True)
        self.reply({'uid': u, 'name': 'राजेश सर' if u == 'T' else 'अनिता'})

    def do_POST(self):
        m = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        m['_t'] = time.time()
        events.append(m)
        if 'uid' in m:
            state.setdefault(m['uid'], {}).update(m)
        else:
            print('APP', m, flush=True)
        self.reply({})

    def reply(self, o):
        d = json.dumps(o).encode()
        self.send_response(200)
        self.send_header('Content-Length', str(len(d)))
        self.end_headers()
        self.wfile.write(d)

    def log_message(self, *a):
        pass


def adb(w, *a):
    return subprocess.run(['adb', '-s', DEV[w], *a], capture_output=True, timeout=120)


def shot(w, name):
    open(f'{OUT}/{name}.png', 'wb').write(adb(w, 'exec-out', 'screencap', '-p').stdout)


def wait(f, sec=30):
    t = time.time()
    while time.time() - t < sec:
        try:
            if f():
                return max(.01, round(time.time() - t, 2))
        except (KeyError, IndexError):
            pass
        time.sleep(.05)
    return None


def check(name, ok, info=''):
    res.append({'name': name, 'ok': bool(ok), 'info': info})
    print('PASS' if ok else 'FAIL', name, info, flush=True)


def tap(w, key):
    a = state[w]['at'][key]
    adb(w, 'shell', 'input', 'tap', str((a[0] + a[2]) // 2), str((a[1] + a[3]) // 2))


def focus(w):
    out = adb(w, 'shell', 'dumpsys', 'window').stdout.decode('utf-8', 'replace')
    return next((x.strip() for x in out.splitlines() if 'mCurrentFocus' in x), '')


def calm(w):
    """emulator boot के काम से फ़ारिग हो जाए, तभी परख शुरू। System UI अटका हो तो ऐप दिखता नहीं और दबाव खो जाता है।
    (हमारा ऐप अटके तो वह अंत में log से पकड़ा जाता है।)"""
    good, t = 0, time.time()
    while time.time() - t < 180:
        f, load = focus(w), float((adb(w, 'shell', 'cat', '/proc/loadavg').stdout.split() or [b'99'])[0])
        good = good + 1 if load < 4 and 'null' not in f and 'Not Responding' not in f and f else 0
        if good >= 3:
            break
        time.sleep(3)
    print(w, 'calm', good >= 3, round(time.time() - t), load, f, flush=True)


def start(w):
    state.pop(w, None)
    adb(w, 'shell', 'am', 'force-stop', PKG)
    r = adb(w, 'shell', 'am', 'start', '-W', '-n', PKG + '/com.alfaacademy.oprep.MainActivity', '--ez', 'enable-impeller', 'false')
    print(w, r.stdout[-300:], r.stderr[-300:], flush=True)
    ok = wait(lambda: state[w].get('live') and state[w].get('at'), 150)
    print(w, 'live', ok, flush=True)
    if ok is not None and wait(lambda: PKG in focus(w), 30) is None:
        print(w, 'सामने कौन:', focus(w), flush=True)
        ok = None
    if ok is None:
        shot(w, f'x_{w}_नहीं_जुड़ा')
        raise RuntimeError(f'{w} नहीं जुड़ा')
    return ok


def audio(sec, who='S'):
    a = dict(state[who]); time.sleep(sec); b = dict(state[who])
    d = b['_t'] - a['_t']
    pk, lost = b['packets'] - a['packets'], b['lost'] - a['lost']
    return {'kbps': round((b['bytes'] - a['bytes']) * 8 / d / 1000, 1), 'pkts': pk, 'loss%': round(100 * lost / max(1, pk + lost), 1),
            'energy': round(b['energy'] - a['energy'], 5)}


voice = [None]


def speaker(on):
    """emulator का माइक मशीन की आवाज़ नहीं पकड़ता, इसलिए एक और बच्चा असली आवाज़ की फ़ाइल बोलता है"""
    if voice[0]:
        voice[0].terminate()
        voice[0].wait()
    voice[0] = subprocess.Popen(['/tmp/lkcli', 'room', 'join', '--url', f'ws://{IP}:7880', '--api-key', 'devkey', '--api-secret', 'secret',
                                 '--identity', 'X', '--publish', '/tmp/sp.ogg', 'demo'], stdout=open(f'{OUT}/speaker.log', 'a'), stderr=subprocess.STDOUT) if on else None
    time.sleep(6)


def main():
    for p in WHO:
        threading.Thread(target=http.server.ThreadingHTTPServer(('0.0.0.0', p), H).serve_forever, daemon=True).start()
    cs.WS = f'ws://{IP}:7880'
    cs.OPEN = True
    cs.BOOK.add_class('demo', 'T')
    cs.BOOK.recharge('T', 'demo', 100000, 30, 30)
    cs.TICK = 2
    threading.Thread(target=cs.meter, daemon=True).start()
    threading.Thread(target=cs.ThreadingHTTPServer(('0.0.0.0', 7070), cs.H).serve_forever, daemon=True).start()
    for w in DEV:
        r = adb(w, 'install', '-r', '-g', APK)
        adb(w, 'logcat', '-G', '8M')
        rv = adb(w, 'reverse', 'tcp:7071', 'tcp:' + str(next(p for p, u in WHO.items() if u == w)))
        if rv.returncode:
            raise RuntimeError(f'adb reverse {w}: {rv.stderr}')
        print(w, r.stdout[-200:], r.stderr[-200:], flush=True)
    for w in DEV:
        calm(w)
    check('शिक्षक जुड़ा', start('T') is not None)
    check('छात्र जुड़ा', start('S') is not None)
    time.sleep(12)  # नया emulator boot के बाद एक बार activity फिर बनाता है; उसके थमने पर ही नापो
    wait(lambda: state['S'].get('live'), 30)
    check('छात्र का माइक पहले से बंद और अनुमति नहीं', state['S']['mic'] is False and state['S']['allowed'] is False)
    speaker(True)
    a = audio(20)
    check('आवाज़ छात्र तक', a['pkts'] > 200, a)
    check('आवाज़ में सच में ध्वनि', a['energy'] > 0, a)
    lat = []
    for i in range(1, 4):
        tap('T', 'next')
        wait(lambda: state['T']['page'] == i, 10)
        tt = max((e['_t'] for e in events if e.get('uid') == 'T' and e.get('page') == i and 'change' in e), default=0)
        ok = wait(lambda: state['S']['page'] == i, 10)
        ts = min((e['_t'] for e in events if e.get('uid') == 'S' and e.get('page') == i and 'change' in e and e['_t'] >= tt - 2), default=0)
        lat.append(round((ts - tt) * 1000) if ok is not None else None)
        time.sleep(1.2)
    check('पन्ना साथ पलटा (3 बार)', None not in lat, {'अंतर ms': lat})
    tap('T', 'pen'); wait(lambda: 'ink_area' in state['T']['at'], 10)
    x0, y0, x1, y1 = state['T']['at']['ink_area']
    for f in (.30, .45):
        y = str(int(y0 + (y1 - y0) * f))
        adb('T', 'shell', 'input', 'swipe', str(int(x0 + (x1 - x0) * .1)), y, str(int(x0 + (x1 - x0) * .7)), y, '900')
    wait(lambda: state['T']['lines'] == 2, 10); time.sleep(2.5)
    same = state['T']['pts'] == state['S']['pts'] and len(state['T']['pts']) > 8
    check('कलम की रेखा हूबहू', same, {'बिंदु': len(state['S']['pts']) // 2})
    shot('T', '1_शिक्षक_नोट'); shot('S', '1_छात्र_नोट')
    tap('T', 'rough'); check('रफ़ पन्ना खुला', wait(lambda: state['S']['rough'], 10))
    time.sleep(1.5)
    adb('T', 'shell', 'input', 'swipe', str(int(x0 + (x1 - x0) * .2)), str(int(y0 + (y1 - y0) * .2)), str(int(x0 + (x1 - x0) * .8)), str(int(y0 + (y1 - y0) * .5)), '900')
    time.sleep(2.5)
    check('रफ़ पर लिखा दिखा', state['S']['pts'] == state['T']['pts'] and state['S']['lines'] == 1)
    shot('T', '2_शिक्षक_रफ़'); shot('S', '2_छात्र_रफ़')
    tap('S', 'mic'); time.sleep(2)
    check('बिना अनुमति माइक नहीं खुला', state['S']['mic'] is False)
    tap('S', 'hand'); check('हाथ उठा', wait(lambda: state['T']['hands'] == 1, 10))
    cs.act('/mic', {'class': 'demo', 'uid': 'T', 'who': 'S', 'on': True})
    check('शिक्षक ने माइक खोला', wait(lambda: state['S']['allowed'], 10))
    time.sleep(1.2); tap('S', 'mic'); wait(lambda: state['S']['mic'], 10); time.sleep(3)
    b = audio(8, 'T'); check('बच्चे की आवाज़ शिक्षक तक', b['pkts'] > 80 and b['energy'] > 0, b)
    tap('T', 'people'); wait(lambda: 'mute_all' in state['T']['at'], 10); shot('T', '3_शिक्षक_बच्चे'); time.sleep(1.2)
    tap('T', 'mute_all'); check('सबका माइक बंद', wait(lambda: state['S']['allowed'] is False and state['S']['mic'] is False, 10))
    adb('T', 'shell', 'input', 'keyevent', '4')
    # देर से / दोबारा आया बच्चा
    check('बच्चा दोबारा जुड़ा', start('S') is not None)
    check('दोबारा आने पर वही पन्ना और रेखा', wait(lambda: state['S']['rough'] and state['S']['pts'] == state['T']['pts'], 15))
    tap('T', 'pen'); time.sleep(1.2)  # कलम बंद, अब उँगली से सरके
    # चेहरा: चौथाई → आधा → पूरा → छिपा; हर बार आकार बच्चे तक और वीडियो सच में चले
    if state['T']['rough']:
        tap('T', 'rough'); wait(lambda: not state['S']['rough'], 10)
    for f in ('quarter', 'half', 'full'):
        time.sleep(1.3); tap('T', 'face')
        ok = wait(lambda: state['S']['face'] == f and state['S']['fps'] > 0, 25)
        time.sleep(6)
        v0 = dict(state['S']); time.sleep(8); v1 = dict(state['S'])
        check('चेहरा ' + f, ok is not None and v1['fps'] > 0, {'fps': v1['fps'], 'चौड़ाई': v1['w'], 'kbps': round((v1['vbytes'] - v0['vbytes']) * 8 / (v1['_t'] - v0['_t']) / 1000)})
        if f == 'half':
            a = state['T']['at']['ink_area']; x = str((a[0] + a[2]) // 2); c = state['T']['at']['face'][1]
            adb('T', 'shell', 'input', 'swipe', x, str(c - 260), x, str(c - 620), '700')
            time.sleep(2.5)
            check('आधी स्क्रीन पर नोट साथ सरका', state['T']['top'] > 0 and state['S']['top'] == state['T']['top'], state['S']['top'])
        shot('T', f'5_शिक्षक_{f}'); shot('S', f'5_छात्र_{f}')
    time.sleep(1.3); tap('T', 'face')
    check('चेहरा छिपा, कैमरा बंद', wait(lambda: state['S']['face'] == 'hidden' and state['S']['fps'] == 0, 15) is not None)
    # कमज़ोर नेट यहाँ नहीं परखा जाता: `adb emu network` wifi पर असर नहीं करता (400 ms देरी माँगने पर भी पन्ना 50 ms में पहुँचा)।
    # वह असली फ़ोन और 4G पर ही नापना है।
    time.sleep(4)
    cs.BOOK.run('UPDATE acct SET left=? WHERE uid=?', 5 - cs.GRACE, 'T')
    check('मिनट ख़त्म = क्लास अपने-आप बंद', wait(lambda: state['S']['ended'] and state['T']['ended'], 40))
    shot('S', '4_क्लास_पूरी')


try:
    main()
except Exception as e:
    check('परख बीच में रुकी', False, repr(e))
finally:
    if voice[0]:
        voice[0].terminate()
    for w in DEV:
        open(f'{OUT}/log_{w}.txt', 'wb').write(adb(w, 'logcat', '-b', 'all', '-d', 'wm_relaunch_activity:V', 'wm_relaunch_resume_activity:V', 'wm_destroy_activity:V', 'flutter:V', 'AndroidRuntime:V', 'ActivityManager:I', 'ActivityTaskManager:I', 'DEBUG:V', 'libc:V', 'FirebaseInitProvider:V', '*:S').stdout)
        check(f'ऐप अटका नहीं ({w})', f'ANR in {PKG}' not in open(f'{OUT}/log_{w}.txt', encoding='utf-8', errors='replace').read())
    json.dump({'res': res, 'events': events[-400:]}, open(f'{OUT}/result.json', 'w'), ensure_ascii=False)
    print(sum(r['ok'] for r in res), '/', len(res))
    sys.stdout.flush()
os._exit(0 if res and all(r['ok'] for r in res) else 1)
