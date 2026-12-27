#!/usr/bin/env python3
"""OPrep लाइव क्लास का छोटा सर्वर (केवल stdlib) — LiveKit के लिए टिकट, माइक की अनुमति और मिनटों की गिनती।

फ़ोन पर भरोसा नहीं: कौन शिक्षक है, किसका माइक खुलेगा और कितने मिनट बचे, यह सब यहीं तय होता है।
  POST /join {class, uid, name}        → {url, token, role, left}
  POST /mic  {class, uid, who, on}     → शिक्षक ही; who='*' = सबका बंद
  POST /end  {class, uid}              → शिक्षक ही; कमरा बंद
  GET  /state?class=…                  → {left, used, live}
मिनट तभी कटते हैं जब शिक्षक और कम से कम एक छात्र साथ हों (शिक्षक का नेट कटे तो नहीं)।
मुफ़्त मिनट ख़त्म = कमरा बंद। ख़रीदने वाले की क्लास बीच में नहीं कटती: GRACE तक चलती है और अगले रिचार्ज से घटती है।

⚠ नमूना: uid की पहचान (Firebase ID-token की जाँच) अभी नहीं जुड़ी, इसलिए इंटरनेट पर न चलाएँ।
"""
import base64, hashlib, hmac, json, os, sqlite3, sys, threading, time, urllib.error, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

KEY = os.environ.get('LK_KEY', 'devkey')
SECRET = os.environ.get('LK_SECRET', 'secret')
API = os.environ.get('LK_API', 'http://127.0.0.1:7880')
WS = os.environ.get('LK_WS', 'ws://10.0.2.2:7880')
GRACE = float(os.environ.get('GRACE', '600'))
TICK = float(os.environ.get('TICK', '5'))


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def jwt(claims, ttl=300):
    now = int(time.time())
    body = {'iss': KEY, 'nbf': now - 10, 'exp': now + ttl, **claims}
    head = b64(b'{"alg":"HS256","typ":"JWT"}') + '.' + b64(json.dumps(body, separators=(',', ':')).encode())
    return head + '.' + b64(hmac.new(SECRET.encode(), head.encode(), hashlib.sha256).digest())


def ticket(room, uid, name, teacher):
    """छात्र: सुनना हमेशा, बोलना शिक्षक की अनुमति पर, कैमरा/स्क्रीन कभी नहीं।"""
    v = {'roomJoin': True, 'room': room, 'canSubscribe': True, 'canPublishData': True, 'canPublish': teacher}
    if teacher:
        v['canPublishSources'] = ['microphone', 'camera']
    return jwt({'sub': uid, 'name': name, 'metadata': 'teacher' if teacher else 'student', 'video': v})


def lk(method, room, **body):
    tok = jwt({'video': {'roomAdmin': True, 'roomCreate': True, 'roomList': True, 'room': room}}, 60)
    req = urllib.request.Request(f'{API}/twirp/livekit.RoomService/{method}', json.dumps({'room': room, **body}).encode(),
                                 {'Authorization': 'Bearer ' + tok, 'Content-Type': 'application/json'})
    with urllib.request.urlopen(req, timeout=5) as r:
        return json.load(r)


class Book:
    """क्लास, मालिक और बचे सेकंड।"""

    def __init__(self, path=':memory:'):
        self.db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self.lock = threading.RLock()
        self.db.execute('CREATE TABLE IF NOT EXISTS cls(id TEXT PRIMARY KEY, owner TEXT, cap INT, live INT DEFAULT 0)')
        self.db.execute('CREATE TABLE IF NOT EXISTS bal(uid TEXT PRIMARY KEY, left REAL, used REAL DEFAULT 0, paid INT DEFAULT 0)')
        self.db.execute('CREATE TABLE IF NOT EXISTS out(id TEXT, uid TEXT, PRIMARY KEY(id,uid))')

    def one(self, q, *a):
        with self.lock:
            return self.db.execute(q, a).fetchone()

    def run(self, q, *a):
        with self.lock:
            return self.db.execute(q, a).rowcount

    def add_class(self, cid, owner, cap=30, trial=300):
        self.run('INSERT OR IGNORE INTO cls(id,owner,cap) VALUES(?,?,?)', cid, owner, cap)
        self.run('INSERT OR IGNORE INTO bal(uid,left) VALUES(?,?)', owner, trial)  # मुफ़्त 5 मिनट, खाते पर एक ही बार

    def owner(self, cid):
        r = self.one('SELECT owner FROM cls WHERE id=?', cid)
        return r and r[0]

    def cap(self, cid):
        return self.one('SELECT cap FROM cls WHERE id=?', cid)[0]

    def left(self, uid):
        r = self.one('SELECT left FROM bal WHERE uid=?', uid)
        return r[0] if r else 0.0

    def spend(self, uid, sec):
        """काटकर बताता है कि क्लास चलती रहे या नहीं"""
        self.run('UPDATE bal SET used=used+?, left=MAX(CASE paid WHEN 1 THEN ? ELSE 0 END, left-?) WHERE uid=?', sec, -GRACE, sec, uid)
        return self.runs(uid)

    def runs(self, uid):
        """चलती क्लास चलती रह सकती है? (नई क्लास के लिए left > 0 चाहिए)"""
        left, paid = self.one('SELECT left,paid FROM bal WHERE uid=?', uid)
        return left > (-GRACE if paid else 0)

    def is_out(self, cid, uid):
        return self.one('SELECT 1 FROM out WHERE id=? AND uid=?', cid, uid) is not None

    def recharge(self, uid, sec):
        self.run('INSERT OR IGNORE INTO bal(uid,left) VALUES(?,0)', uid)
        self.run('UPDATE bal SET left=left+?, paid=1 WHERE uid=?', sec, uid)


BOOK = Book(os.environ.get('CLASS_DB', ':memory:'))


def people(cid):
    try:
        return lk('ListParticipants', cid).get('participants', [])
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return []
        raise


def meter(book=BOOK, once=False):
    last = time.monotonic()
    while True:
        if not once:
            time.sleep(TICK)
        now = time.monotonic()
        step, last = (TICK if once else now - last), now
        for cid, owner in book.db.execute('SELECT id,owner FROM cls').fetchall():
            try:
                ids = [p['identity'] for p in people(cid)]
                for i in ids:  # निकाला बच्चा पुराने टिकट से लौटे तो फिर बाहर
                    if book.is_out(cid, i):
                        lk('RemoveParticipant', cid, identity=i)
                live = owner in ids and len(ids) > 1
                book.run('UPDATE cls SET live=? WHERE id=?', int(live), cid)
                if live and not book.spend(owner, step):
                    lk('DeleteRoom', cid)
            except Exception as e:  # एक क्लास की गड़बड़ बाकी की गिनती न रोके
                print('meter', cid, e, file=sys.stderr)
        if once:
            return


class Bad(Exception):
    pass


def act(path, b):
    cid, uid = str(b.get('class', '')), str(b.get('uid', ''))
    owner = BOOK.owner(cid)
    if not owner or not uid:
        raise Bad(404, 'class')
    teacher = uid == owner
    if path == '/join':
        if BOOK.is_out(cid, uid):
            raise Bad(403, 'removed')
        ids = [p['identity'] for p in people(cid)] if not teacher or BOOK.left(owner) <= 0 else []
        # शेष ख़त्म होने पर नई क्लास नहीं; पर चलती क्लास में नेट टूटकर लौटने वाला आ सके
        if BOOK.left(owner) <= 0 and not (ids and BOOK.runs(owner)):
            raise Bad(402, 'no_minutes')
        if not teacher:
            if owner not in ids:
                raise Bad(409, 'wait_teacher')
            if uid not in ids and len(ids) - 1 >= BOOK.cap(cid):
                raise Bad(409, 'full')
        return {'url': WS, 'token': ticket(cid, uid, str(b.get('name', ''))[:40], teacher),
                'role': 'teacher' if teacher else 'student', 'teacher': owner, 'left': BOOK.left(owner)}
    if not teacher:
        raise Bad(403, 'teacher_only')
    if path == '/mic':
        on, who = b.get('on') is True, b.get('who')
        targets = [p['identity'] for p in people(cid) if p['identity'] != owner and who in ('*', p['identity'])]
        for t in targets:
            lk('UpdateParticipant', cid, identity=t, permission={'can_subscribe': True, 'can_publish_data': True, 'can_publish': on,
                                                                'can_publish_sources': ['MICROPHONE'] if on else []})
        return {'ok': len(targets)}
    if path == '/kick':
        who = str(b.get('who', ''))
        if not who or who == owner:
            raise Bad(400, 'who')
        BOOK.run('INSERT OR IGNORE INTO out VALUES(?,?)', cid, who)
        lk('RemoveParticipant', cid, identity=who)
        return {'ok': 1}
    if path == '/end':
        BOOK.run('DELETE FROM out WHERE id=?', cid)  # केवल आज की क्लास से बाहर; हमेशा के लिए ग्रुप से हटाना अलग है
        lk('DeleteRoom', cid)
        return {'ok': 1}
    raise Bad(404, 'path')


class H(BaseHTTPRequestHandler):
    def out(self, code, o):
        d = json.dumps(o, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Content-Length', str(len(d)))
        self.end_headers()
        self.wfile.write(d)

    def do_POST(self):
        try:
            n = int(self.headers.get('Content-Length') or 0)
            if n > 4096:
                raise Bad(413, 'big')
            b = json.loads(self.rfile.read(n) or b'{}')
            if not isinstance(b, dict):
                raise Bad(400, 'json')
            self.out(200, act(urlparse(self.path).path, b))
        except Bad as e:
            self.out(e.args[0], {'err': e.args[1]})
        except ValueError:
            self.out(400, {'err': 'json'})
        except (urllib.error.URLError, OSError):
            self.out(502, {'err': 'media'})

    def do_GET(self):
        cid = parse_qs(urlparse(self.path).query).get('class', [''])[0]
        r = BOOK.one('SELECT b.left,b.used,c.live FROM cls c JOIN bal b ON b.uid=c.owner WHERE c.id=?', cid)
        self.out(200, dict(zip(('left', 'used', 'live'), r))) if r else self.out(404, {'err': 'class'})

    def log_message(self, *a):
        pass


if __name__ == '__main__':
    # नमूना-क्लास: class_server.py <port> <class> <teacher-uid> <मुफ़्त सेकंड>
    port, cid, who, trial = int(sys.argv[1]), sys.argv[2], sys.argv[3], float(sys.argv[4])
    BOOK.add_class(cid, who, trial=trial)
    threading.Thread(target=meter, daemon=True).start()
    ThreadingHTTPServer(('0.0.0.0', port), H).serve_forever()
