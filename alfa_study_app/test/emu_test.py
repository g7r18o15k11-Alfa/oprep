"""नक़ली साइट (8080) पर ऐप के खोल की जाँच: python3 emu_test.py <out>"""
import http.server, json, re, subprocess, sys, threading, time, urllib.request
import websocket   # pip install websocket-client
from pathlib import Path
out = Path(sys.argv[1]); PKG = "in.alfaacademy.study"; hits, L, F = [], [], [0]
JS = """<script>
const say=(t)=>{document.getElementById('o').textContent=t};
function lg(){window.alfaLogin=(t)=>say(t?'LOGIN-TOKEN':'LOGIN-NONE');AlfaApp.login('1-x.apps.googleusercontent.com')}
function py(){window.alfaPaid=(y)=>say('PAID-'+y);AlfaApp.pay('{}')}
</script>"""
def body(p):
    if p.startswith("/read"): return "<p>READER-PAGE</p><div style='height:3000px'>x</div>"
    n = {"/books.html": "SHOP-PAGE", "/my-books.html": "MINE-PAGE", "/class.html": "CLASS-PAGE", "/book.html": "BOOK-PAGE"}.get(p.split("?")[0], "OTHER")
    B = "style='display:block;height:60px;font-size:22px'"
    return f"<h1>{n}</h1><p id=o>EMPTY</p><a {B} href='/read.html?b=1'>GO-READ</a><button {B} onclick='py()'>GO-PAY</button><button {B} onclick='lg()'>GO-LOGIN</button><a {B} href='/file.pdf'>GO-FILE</a><a {B} href='https://example.com/'>GO-OUT</a><p>APP-{{}}</p>".replace("{}", "<script>document.write(window.AlfaApp?AlfaApp.version():'no')</script>") + JS
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s, *a): pass
    def do_GET(s):
        hits.append(s.path); pdf = s.path == "/file.pdf"; b = b"%PDF-1.4" if pdf else ("<!doctype html><meta name=viewport content='width=device-width'><meta charset=utf-8>" + body(s.path)).encode()
        s.send_response(200); s.send_header("Content-Type", "application/pdf" if pdf else "text/html; charset=utf-8"); s.send_header("Cache-Control", "no-store"); s.send_header("Content-Length", str(len(b))); s.end_headers(); s.wfile.write(b)
class Srv(http.server.ThreadingHTTPServer): allow_reuse_address = True
def up(): s = Srv(("0.0.0.0", 8080), H); threading.Thread(target=s.serve_forever, daemon=True).start(); return s
def adb(*a): return subprocess.run(["adb", *a], capture_output=True, text=True, timeout=60).stdout
def ui():
    for _ in range(4):
        adb("shell", "rm", "-f", "/sdcard/u.xml"); adb("shell", "uiautomator", "dump", "/sdcard/u.xml"); x = adb("shell", "cat", "/sdcard/u.xml")
        if "<node" in x: return x
        time.sleep(1)
    return ""
def js(e):
    """पन्ने से सीधे पूछना: Android 15 पर uiautomator कभी-कभी WebView के अंदर नहीं देख पाता"""
    try:
        adb("forward", "tcp:9333", "localabstract:webview_devtools_remote_" + adb("shell", "pidof", PKG).split()[0])   # Google लॉगिन का अपना WebView नहीं
        t = [x for x in json.load(urllib.request.urlopen("http://127.0.0.1:9333/json", timeout=5)) if x["type"] == "page" and ":8080" in x["url"]][0]   # Razorpay का अपना छिपा पन्ना नहीं
        w = websocket.create_connection(t["webSocketDebuggerUrl"], timeout=5, suppress_origin=True); w.send(json.dumps({"id": 1, "method": "Runtime.evaluate", "params": {"expression": e, "returnByValue": True}}))
        while True:
            j = json.loads(w.recv())
            if j.get("id") == 1: w.close(); return j["result"]["result"].get("value")
    except Exception: return None
page = lambda: str(js("document.body.innerText") or "")
def ptap(t):
    """पन्ने के बटन पर असली उँगली: जगह पन्ने से, छूना adb से"""
    q = js("(()=>{const e=[...document.querySelectorAll('a,button')].find(x=>x.textContent==" + json.dumps(t) + ");if(!e)return null;const r=e.getBoundingClientRect(),d=devicePixelRatio;return [(r.x+20)*d,(r.y+20)*d]})()")
    b = re.search(r'class="android.webkit.WebView"[^>]*bounds="\[(\d+),(\d+)\]', ui()) or re.search(r'class="android.widget.FrameLayout"[^>]*bounds="\[(\d+),([1-9]\d*)\]', ui())
    if not q or not b: return False
    adb("shell", "input", "tap", str(int(q[0] + int(b[1]))), str(int(q[1] + int(b[2])))); time.sleep(1.2); return True
def off(sec=40):
    e = time.time() + sec
    while time.time() < e:
        if "इंटरनेट नहीं मिला" in ui(): return True
        time.sleep(.7)
    return False
def has(t, sec=40):
    e = time.time() + sec
    while time.time() < e:
        if t in page(): return True
        time.sleep(.7)
    return False
def tap(t):
    for m in re.finditer(r"<node [^>]*>", ui()):
        n = m[0]
        if f'text="{t}"' in n or f'content-desc="{t}"' in n:
            a, b, c, d = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups()); adb("shell", "input", "tap", str((a + c) // 2), str((b + d) // 2)); time.sleep(1.2); return True
    return False
def shot(n): (out / (n + ".png")).write_bytes(subprocess.run(["adb", "exec-out", "screencap", "-p"], capture_output=True, timeout=60).stdout)
def ok(n, c): F[0] += not c; L.append(("PASS " if c else "FAIL ") + n); print(L[-1], flush=True); (not c) and shot("fail_%02d" % len(L))
top = lambda: adb("shell", "dumpsys", "activity", "activities")
back = lambda: (adb("shell", "input", "keyevent", "4"), time.sleep(1.5))
s = up(); adb("logcat", "-c")
for _ in range(30):   # emulator का नेटवर्क उठने तक रुको
    if "1 received" in adb("shell", "ping", "-c", "1", "-W", "2", "10.0.2.2"): break
    time.sleep(2)
time.sleep(10); adb("shell", "am", "start", "-W", "-n", PKG + "/.MainActivity")
ok("दुकान खुली", has("SHOP-PAGE", 60)); u = ui(); shot("1_dukan")
ok("तीनों बटन दिखे", all(x in u for x in ("किताबें", "मेरी किताबें", "क्लास"))); ok("पन्ने को ऐप मिला", "APP-1.0.0" in page())
ok("मेरी किताबें", tap("मेरी किताबें") and has("MINE-PAGE")); ok("क्लास", tap("क्लास") and has("CLASS-PAGE")); ok("वापस दुकान", tap("किताबें") and has("SHOP-PAGE"))
ok("रीडर खुला", ptap("GO-READ") and has("READER-PAGE")); u = ui(); shot("2_reader"); ok("रीडर में नीचे के बटन नहीं", 'content-desc="क्लास"' not in u)
back(); ok("वापस पर दुकान", has("SHOP-PAGE") and 'content-desc="क्लास"' in ui())
ok("ग़लत भुगतान माँग पर false", ptap("GO-PAY") and has("PAID-false"))
ptap("GO-LOGIN"); time.sleep(5); shot("3_login"); 
if "SHOP-PAGE" not in page() or PKG not in ui(): back()
ok("बिना Google खाते के लॉगिन पर ऐप नहीं गिरा", has("SHOP-PAGE", 15))
if not has("LOGIN-NONE", 10): L.append("NOTE लॉगिन का जवाब नहीं दिखा")
n = adb("shell", "ls", "/sdcard/Download"); ptap("GO-FILE"); time.sleep(3); ok("PDF बाहर नहीं गई", adb("shell", "ls", "/sdcard/Download") == n and PKG in top()); 
adb("shell", "am", "start", "-n", PKG + "/.MainActivity"); tap("किताबें"); has("SHOP-PAGE")
ok("बाहर का लिंक छुआ", ptap("GO-OUT")); time.sleep(4); shot("4_bahar"); ok("बाहर का लिंक ऐप के अंदर नहीं खुला", "Example Domain" not in page())
adb("shell", "am", "start", "-n", PKG + "/.MainActivity"); time.sleep(2); ok("ऐप वहीं मिला", has("SHOP-PAGE") and PKG in ui())
adb("shell", "settings", "put", "system", "accelerometer_rotation", "0"); adb("shell", "settings", "put", "system", "user_rotation", "1"); time.sleep(3); ok("फ़ोन घुमाने पर भी", has("SHOP-PAGE")); shot("5_aada"); adb("shell", "settings", "put", "system", "user_rotation", "0"); time.sleep(2)
s.shutdown(); s.server_close(); tap("क्लास"); ok("इंटरनेट न होने का पन्ना", off()); shot("6_offline"); s = up(); time.sleep(1); ok("फिर कोशिश से खुला", tap("फिर कोशिश करें") and has("CLASS-PAGE") and "इंटरनेट नहीं मिला" not in ui())
tap("किताबें"); has("SHOP-PAGE"); back(); ok("एक बार वापस पर ऐप खुला", PKG in ui() and "SHOP-PAGE" in page())
tap("क्लास"); has("CLASS-PAGE"); adb("shell", "svc", "wifi", "disable"); adb("shell", "svc", "data", "disable"); time.sleep(4); tap("मेरी किताबें"); ok("नेट बंद: सूचना", off()); adb("shell", "svc", "wifi", "enable"); adb("shell", "svc", "data", "enable"); ok("नेट लौटते ही अपने-आप खुला", has("MINE-PAGE", 60) and not off(3))
c = adb("logcat", "-d", "-b", "crash"); ok("कोई क्रैश नहीं", PKG not in c); (out / "crash.txt").write_text(c)
L.append(f"कुल FAIL: {F[0]}"); (out / "log.txt").write_text("\n".join(L)); print(L[-1])
