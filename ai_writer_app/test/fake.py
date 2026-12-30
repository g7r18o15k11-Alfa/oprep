"""emulator की जाँच के लिए नक़ली सर्वर (होस्ट पर 8792): वही रास्ते और जवाब, असली AI या पैसा नहीं। /set?k=v से हालत बदलती है।"""
import datetime as dt, json, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
DEMO = {"write": "सेवा में,\nश्रीमान प्रशिक्षक महोदय\n\nविषय: 2 दिन की छुट्टी के लिए आवेदन\n\nमहोदय,\nसविनय निवेदन है कि मेरे घर में शादी है, इसलिए मैं दो दिन कक्षा में नहीं आ पाऊँगा। कृपया मुझे 2 दिन की छुट्टी देने की कृपा करें।\n\nआपका आज्ञाकारी\n[नाम]",
        "formal": "महोदय, घर में शादी होने के कारण मैं दो दिन उपस्थित नहीं हो पाऊँगा। कृपया अवकाश स्वीकार करें।"}
S = {"demo": 0, "pool": "free", "left": 5, "err": "", "wait": 0, "paid": 0, "rs": 0, "last": None, "rids": 0}
day = lambda n: (dt.date.today() + dt.timedelta(days=n)).isoformat()


def me():
    return {"ok": True, "app_id": "ABCD2345", "pool": S["pool"], "till": day(29), "limit": {"pro": 20, "free": 5, "over": 0}[S["pool"]], "left": S["left"], "chars": 1500,
            "per_day": 20, "plans": [{"id": "w1", "rs": 50, "name": "7 दिन"}, {"id": "m1", "rs": 149, "name": "1 महीना"}]}


class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def out(self, c, j, t="application/json"):
        b = j.encode() if isinstance(j, str) else json.dumps(j, ensure_ascii=False).encode()
        self.send_response(c); self.send_header("Content-Type", t + "; charset=utf-8"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        u = urllib.parse.urlparse(self.path); q = dict(urllib.parse.parse_qsl(u.query, keep_blank_values=True))
        if u.path == "/set":
            for k, v in q.items(): S[k] = int(v) if v.isdigit() else v
            return self.out(200, S)
        if u.path == "/pay": S.update(paid=1, pool="pro", left=20); return self.out(200, "<h1>FAKE PAID</h1>", "text/html")
        self.out(200, S)
    def do_POST(self):
        b = json.loads(self.rfile.read(int(self.headers["Content-Length"]))); p = self.path.split("/")[-1]
        S["last"] = [p, b]
        if p == "write":
            time.sleep(S["wait"])
            if S["err"]: return self.out(402 if "over" in S["err"] else 503, {"error": S["err"], "me": me()})
            S["left"] -= 1
            return self.out(200, {"ok": True, "text": DEMO.get(b["task"], b["text"]) if S["demo"] else f"[{b['task']}] ठीक किया: {b['text']}", "me": me()})
        if p == "order": return self.out(200, {"ok": True, "link": "x", "url": "http://10.0.2.2:8792/pay", "rs": S["rs"] or (50 if b["plan"] == "w1" else 149)})
        j = me()
        if p == "status":
            j.update(now_paid=S["paid"] == 1, waiting=False, pays=[{"rs": 149, "name": "1 महीना", "at": day(0), "till": day(59), "pay": "pay_FAKE", "state": "paid"}] if S["paid"] else [])
            if S["paid"] == 1: S["paid"] = 2
        self.out(200, j)


ThreadingHTTPServer(("0.0.0.0", 8792), H).serve_forever()
