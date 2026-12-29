"""नक़ली साइट (8080) पर ऐप के खोल की जाँच: python3 emu_test.py <out>"""
import http.server, re, subprocess, sys, threading, time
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
def has(t, sec=40):
    e = time.time() + sec
    while time.time() < e:
        if t in ui(): return True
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
ok("तीनों बटन दिखे", all(x in u for x in ("किताबें", "मेरी किताबें", "क्लास"))); ok("पन्ने को ऐप मिला", "APP-1.0.0" in u)
ok("मेरी किताबें", tap("मेरी किताबें") and has("MINE-PAGE")); ok("क्लास", tap("क्लास") and has("CLASS-PAGE")); ok("वापस दुकान", tap("किताबें") and has("SHOP-PAGE"))
ok("रीडर खुला", tap("GO-READ") and has("READER-PAGE")); u = ui(); shot("2_reader"); ok("रीडर में नीचे के बटन नहीं", 'content-desc="क्लास"' not in u)
back(); ok("वापस पर दुकान", has("SHOP-PAGE") and 'content-desc="क्लास"' in ui())
ok("ग़लत भुगतान माँग पर false", tap("GO-PAY") and has("PAID-false"))
tap("GO-LOGIN"); time.sleep(5); shot("3_login"); 
if "SHOP-PAGE" not in ui(): back()
ok("बिना Google खाते के लॉगिन पर ऐप नहीं गिरा", has("SHOP-PAGE", 15))
if "LOGIN-NONE" not in ui(): L.append("NOTE लॉगिन का जवाब नहीं दिखा")
n = adb("shell", "ls", "/sdcard/Download"); tap("GO-FILE"); time.sleep(3); ok("PDF बाहर नहीं गई", adb("shell", "ls", "/sdcard/Download") == n and PKG in top()); 
adb("shell", "am", "start", "-n", PKG + "/.MainActivity"); tap("किताबें"); has("SHOP-PAGE")
tap("GO-OUT"); time.sleep(4); shot("4_bahar"); ok("बाहर का लिंक ऐप के अंदर नहीं खुला", "Example Domain" not in ui() or PKG + ":id" not in ui())
adb("shell", "am", "start", "-n", PKG + "/.MainActivity"); time.sleep(2); ok("ऐप वहीं मिला", has("SHOP-PAGE"))
adb("shell", "settings", "put", "system", "accelerometer_rotation", "0"); adb("shell", "settings", "put", "system", "user_rotation", "1"); time.sleep(3); ok("फ़ोन घुमाने पर भी", has("SHOP-PAGE")); shot("5_aada"); adb("shell", "settings", "put", "system", "user_rotation", "0"); time.sleep(2)
s.shutdown(); s.server_close(); tap("क्लास"); ok("इंटरनेट न होने का पन्ना", has("इंटरनेट नहीं मिला")); shot("6_offline"); s = up(); time.sleep(1); ok("फिर कोशिश से खुला", tap("फिर कोशिश करें") and has("CLASS-PAGE") and "इंटरनेट नहीं मिला" not in ui())
tap("किताबें"); has("SHOP-PAGE"); back(); ok("एक बार वापस पर ऐप खुला", "SHOP-PAGE" in ui())
tap("क्लास"); has("CLASS-PAGE"); adb("shell", "svc", "wifi", "disable"); adb("shell", "svc", "data", "disable"); time.sleep(4); tap("मेरी किताबें"); ok("नेट बंद: सूचना", has("इंटरनेट नहीं मिला")); adb("shell", "svc", "wifi", "enable"); adb("shell", "svc", "data", "enable"); ok("नेट लौटते ही अपने-आप खुला", has("MINE-PAGE", 60))
c = adb("logcat", "-d", "-b", "crash"); ok("कोई क्रैश नहीं", PKG not in c); (out / "crash.txt").write_text(c)
L.append(f"कुल FAIL: {F[0]}"); (out / "log.txt").write_text("\n".join(L)); print(L[-1])
