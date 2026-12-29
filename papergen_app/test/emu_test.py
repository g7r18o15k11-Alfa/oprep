"""एमुलेटर पर असली छपाई-जाँच (खोल का Java रास्ता): नमूना print-HTML से
(1) makePdf → PDF फ़ाइल (2) बनी PDF → प्रिंटर-स्क्रीन (3) खोलें (4) पुराना printHtml → Print-स्क्रीन। नतीजे out/ में।"""
import json, subprocess, sys, time, urllib.request
import websocket

PKG = 'in.alfaacademy.papergen'
OUT = sys.argv[1]
log = open(f'{OUT}/log.txt', 'w')
def P(*a):
    s = ' '.join(str(x) for x in a); print(s, flush=True); log.write(s + '\n'); log.flush()
def adb(*a):
    return subprocess.run(['adb', *a], capture_output=True, text=True).stdout.strip()
def shot(n):
    subprocess.run(f'adb exec-out screencap -p > {OUT}/{n}.png', shell=True)
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml'); adb('pull', '/sdcard/ui.xml', f'{OUT}/{n}.xml')
    try:
        x = open(f'{OUT}/{n}.xml', encoding='utf-8').read()
        import re; P(n, 'UI-text:', ' | '.join(t for t in re.findall(r'text="([^"]+)"', x)[:40]))
    except Exception as e: P(n, 'no ui dump', e)

pid = ''
for _ in range(30):
    pid = adb('shell', 'pidof', PKG)
    if pid: break
    time.sleep(2)
P('pid', pid, 'sdk', adb('shell', 'getprop', 'ro.build.version.sdk'), 'webview', adb('shell', 'dumpsys', 'webviewupdate').split('\n')[:3])
adb('forward', 'tcp:9222', f'localabstract:webview_devtools_remote_{pid}')
pages = []
for _ in range(30):
    try:
        pages = json.load(urllib.request.urlopen('http://127.0.0.1:9222/json'))
        if any('index.html' in p.get('url', '') for p in pages): break
    except Exception: pass
    time.sleep(2)
P('pages', [(p.get('url'), p.get('type')) for p in pages])
page = [p for p in pages if 'index.html' in p.get('url', '')][0]
ws = websocket.create_connection(page['webSocketDebuggerUrl'], timeout=300, suppress_origin=True)
mid = [0]
def ev(js):
    mid[0] += 1
    ws.send(json.dumps({'id': mid[0], 'method': 'Runtime.evaluate', 'params': {'expression': js, 'awaitPromise': True, 'returnByValue': True}}))
    while True:
        m = json.loads(ws.recv())
        if m.get('id') == mid[0]:
            r = m.get('result', {})
            if 'exceptionDetails' in r: return 'EXC ' + json.dumps(r['exceptionDetails'])[:500]
            return r.get('result', {}).get('value')

P('bridge', ev("Object.keys(window.Android||{}).join(',') + ' | ' + Android.info()"))
shot('00_start')
# 0क) v2.8 समझाने वाली PPT: फ़ोन में रखी फ़ाइल की सूची, खोलना, भेजना, Download में प्रति, हटाना; बिना खाते के साफ़ कारण
ID, M5 = 'TESTTESTTESTTESTTESTTEST1', 'a' * 32
open('/tmp/Bio_Test.pptx', 'wb').write(b'PK' + b'x' * 5000); adb('push', '/tmp/Bio_Test.pptx', '/data/local/tmp/Bio_Test.pptx')
adb('shell', f"run-as {PKG} sh -c 'mkdir -p files/ppt/{ID}/{M5} && cp /data/local/tmp/Bio_Test.pptx files/ppt/{ID}/{M5}/Bio_Test.pptx'")
P('DECK list', ev('Android.deckList()'))
P('DECK save', ev(f"nb('deckDo','{ID}','save').then(r=>JSON.stringify(r))"), adb('shell', 'ls', '-laR', '/sdcard/Download/'))
P('DECK open', ev(f"nb('deckDo','{ID}','open').then(r=>JSON.stringify(r))")); time.sleep(4); shot('00d_deck_open')
adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(2)
P('DECK share', ev(f"nb('deckDo','{ID}','share').then(r=>JSON.stringify(r))")); time.sleep(5); shot('00e_deck_share')
adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(2); adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(2)
P('DECK text no-account', ev(f"nb('driveText','none@example.com','{ID}').then(r=>JSON.stringify(r))"))
P('DECK get no-account', ev(f"nb('deckGet','none@example.com','{ID}','Bio_Test.pptx','{'b'*32}','5002').then(r=>JSON.stringify(r))"))
P('DECK bad path', ev(f"nb('deckGet','none@example.com','{ID}','../x.pptx','{M5}','5002').then(r=>JSON.stringify(r))"), ev("nb('deckDo','../../shared_prefs','del').then(r=>JSON.stringify(r))"))
P('DECK kept', ev('Android.deckList()')); P('DECK del', ev(f"nb('deckDo','{ID}','del').then(r=>JSON.stringify(r))"), ev('Android.deckList()'))
P('DECK alive', adb('shell', 'pidof', PKG) == pid)
# 0) v2.5: थीम और भाषा का पुल, फिर ऐप बंद करके खोलने पर वही रूप
ev("Android.setLook('#1F1148','#151622','#0A0B11',true,'en'),1"); time.sleep(2); shot('00b_look_dark')
P('look-prefs', adb('shell', 'run-as', PKG, 'cat', f'/data/data/{PKG}/shared_prefs/look.xml'))
ev("Android.setLook('red','x',null,true,'en'),1"); time.sleep(1)
P('after-bad-look', adb('shell', 'pidof', PKG) == pid)
ev("Android.setLook('#004D40','#FFFFFF','#DDEAE8',false,'hi'),1"); time.sleep(2); shot('00c_look_light')
ev("Android.setLook('#1F1148','#151622','#0A0B11',true,'en'),1"); time.sleep(2)
# 1) makePdf
t0 = time.time()
r = ev("sample().then(h => nb('makePdf', h, 'ALFA - सिपाही - मध्यम - 100 प्रश्न - TEST')).then(r => JSON.stringify(r))")
P('MAKEPDF', round(time.time() - t0, 1), 's', r)
res = json.loads(r) if r and r.startswith('{') else {}
shot('01_after_makepdf')
P('downloads', adb('shell', 'ls', '-la', '/sdcard/Download/'), adb('shell', 'ls', '-laR', '/sdcard/Download/'))
if res.get('ok'):
    subprocess.run(f"adb exec-out run-as {PKG} cat '{res['file']}' > {OUT}/made.pdf", shell=True)
    # 2) बनी PDF → प्रिंटर
    ev(f"Android.pdfAction({json.dumps(res['file'])}, 'print'), 1")
    time.sleep(10); shot('02_pdf_print_dialog')
    adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(3)
    # 3) खोलें
    ev(f"Android.pdfAction({json.dumps(res['file'])}, 'open'), 1")
    time.sleep(6); shot('03_open')
    adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(2)
    adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(3)
    # 3b) शेयर
    ev(f"Android.pdfAction({json.dumps(res['file'])}, 'share'), 1")
    time.sleep(5); shot('03b_share')
    adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(2)
    adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(3)
# 4) पुराना रास्ता printHtml (v1.1–1.3)
ev("sample().then(h => { Android.printHtml(h, 'old-path-test'); return 1 })")
for k in (5, 12, 25):
    time.sleep(k if k == 5 else 7 if k == 12 else 13); shot(f'04_old_printHtml_{k}s')
adb('shell', 'input', 'keyevent', 'KEYCODE_BACK'); time.sleep(3)
# 5) छोटी HTML (केवल 1 पन्ना) makePdf
r2 = ev("nb('makePdf', '<html><body><h1>एक पन्ना</h1></body></html>', 'one-page').then(r => JSON.stringify(r))")
P('MAKEPDF-SMALL', r2)
P('RESULT', 'makePdf', res.get('ok'), res.get('kb'), 'small', r2)
# 6) बंद करके दोबारा: applyLook onCreate में
ws.close(); adb('shell', 'am', 'force-stop', PKG); time.sleep(2)
adb('shell', 'am', 'start', '-n', f'{PKG}/.MainActivity'); time.sleep(8); shot('05_relaunch_dark')
P('RELAUNCH pid', adb('shell', 'pidof', PKG) or 'नहीं चला')
subprocess.run(f'adb logcat -d > {OUT}/logcat.txt', shell=True)
P('FATAL', open(f'{OUT}/logcat.txt', encoding='utf-8', errors='replace').read().count('FATAL EXCEPTION'))
