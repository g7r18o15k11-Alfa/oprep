#!/usr/bin/env python3
"""OPrep लाइव क्लास का छोटा सर्वर (केवल stdlib): टिकट, माइक की अनुमति, मिनट, परख और धोखे के ताले।

फ़ोन पर भरोसा नहीं: कौन है, शिक्षक है या नहीं, किसका माइक, कितने मिनट, यह सब यहीं तय होता है।
हर अनुरोध में idt = Firebase ID-token; uid उसी से निकलता है, भेजे हुए uid से नहीं।
  POST /trial {idt, dev}               → 3 दिन की परख; एक फ़ोन और एक खाते पर जीवन में एक बार
  POST /join  {idt, class, name, dev}  → {url, token, role, left}
  POST /mic   {idt, class, who, on}    → शिक्षक ही; who='*' = सबका
  POST /kick  {idt, class, who}        → शिक्षक ही; आज की क्लास से बाहर
  POST /end   {idt, class}             → शिक्षक ही
  POST /state {idt}                    → अपना शेष
मिनट तभी कटते हैं जब शिक्षक और कम से कम एक छात्र साथ हों।
ख़रीदार की क्लास बीच में नहीं कटती: GRACE तक उधार, जो अगले रिचार्ज से घटता है।
रिचार्ज (recharge/revoke) का कोई HTTP रास्ता नहीं; भुगतान की पुष्टि करने वाला सर्वर-कोड ही बुलाए।
"""
import base64, hashlib, hmac, json, os, re, sqlite3, sys, threading, time, urllib.error, urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

KEY = os.environ.get('LK_KEY', 'devkey')
SECRET = os.environ.get('LK_SECRET', 'secret')
API = os.environ.get('LK_API', 'http://127.0.0.1:7880')
WS = os.environ.get('LK_WS', 'ws://10.0.2.2:7880')
GRACE = float(os.environ.get('GRACE', '600'))
TICK = float(os.environ.get('TICK', '5'))
TRIAL_DAYS, TRIAL_SEC, TRIAL_KIDS = 3, 300.0, 3
TRIAL_POOL = float(os.environ.get('TRIAL_POOL_MIN', '1500')) * 60  # पूरे ऐप की परख का रोज़ का जोड़ (बच्चा-मिनट)
FB_KEY, FB_PROJECT = os.environ.get('FB_KEY', ''), os.environ.get('FB_PROJECT', '')
OPEN = os.environ.get('CLASS_OPEN') == '1'  # केवल emulator की परख: uid पर भरोसा
now = time.time  # केवल सर्वर की घड़ी; फ़ोन की तारीख़ कहीं नहीं पढ़ी जाती


def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()


def jwt(claims, ttl=60):
    t = int(time.time())
    body = {'iss': KEY, 'nbf': t - 10, 'exp': t + ttl, **claims}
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


class Bad(Exception):
    pass


class Book:
    """खाते, परख, सीटें और बचे सेकंड।"""

    def __init__(self, path=':memory:'):
        self.db = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self.lock = threading.RLock()
        self.db.executescript("""
          CREATE TABLE IF NOT EXISTS cls(id TEXT PRIMARY KEY, owner TEXT, live INT DEFAULT 0, gone REAL DEFAULT 0);
          CREATE TABLE IF NOT EXISTS acct(uid TEXT PRIMARY KEY, left REAL DEFAULT 0, used REAL DEFAULT 0, cap INT DEFAULT 0, until REAL DEFAULT 0, since REAL DEFAULT 0);
          CREATE TABLE IF NOT EXISTS pay(ref TEXT PRIMARY KEY, uid TEXT, sec REAL, back INT DEFAULT 0);
          CREATE TABLE IF NOT EXISTS trial(dev TEXT PRIMARY KEY, uid TEXT UNIQUE, start REAL);
          CREATE TABLE IF NOT EXISTS tuse(uid TEXT, day INT, sec REAL, PRIMARY KEY(uid, day));
          CREATE TABLE IF NOT EXISTS pool(day INT PRIMARY KEY, sec REAL);
          CREATE TABLE IF NOT EXISTS kid(owner TEXT, uid TEXT, PRIMARY KEY(owner, uid));
          CREATE TABLE IF NOT EXISTS phone(uid TEXT, dev TEXT, at REAL);
          CREATE TABLE IF NOT EXISTS out(id TEXT, uid TEXT, PRIMARY KEY(id, uid));
        """)

    def one(self, q, *a):
        with self.lock:
            return self.db.execute(q, a).fetchone()

    def run(self, q, *a):
        with self.lock:
            return self.db.execute(q, a).rowcount

    def add_class(self, cid, owner):
        self.run('INSERT OR IGNORE INTO cls(id,owner) VALUES(?,?)', cid, owner)

    def owner(self, cid):
        r = self.one('SELECT owner FROM cls WHERE id=?', cid)
        return r and r[0]

    # ---- पैसा
    def recharge(self, uid, ref, sec, seats, days):
        """एक भुगतान एक ही बार गिना जाए। उधार (ऋण शेष) अपने-आप कटता है।"""
        with self.lock:
            if not self.run('INSERT OR IGNORE INTO pay(ref,uid,sec) VALUES(?,?,?)', ref, uid, sec):
                return False
            self.run('INSERT OR IGNORE INTO acct(uid) VALUES(?)', uid)
            left, cap, until, since = self.one('SELECT left,cap,until,since FROM acct WHERE uid=?', uid)
            t = now()
            if until < t:  # पुराने पैक के बचे मिनट समय के साथ ख़त्म; उधार नहीं
                left = min(left, 0.0)
            elif left > 0 and cap != seats:  # 10 सीट वाले सस्ते घंटे 30 सीट के न बन जाएँ
                left = left * cap / seats
            if until < t or t - since > 30 * 86400:  # सीट-बदली की गिनती छोटा पैक ख़रीदकर नई नहीं होती
                self.run('DELETE FROM kid WHERE owner=?', uid)
                since = t
            self.run('UPDATE acct SET left=?, cap=?, until=?, since=? WHERE uid=?', left + sec, seats, max(until, t + days * 86400), since, uid)
            return True

    def revoke(self, ref):
        """पैसा लौटा: वही मिनट वापस; इस्तेमाल हो चुके हों तो खाता उधार में, अगला रिचार्ज पहले उसे भरे।"""
        with self.lock:
            if self.run('UPDATE pay SET back=1 WHERE ref=? AND back=0', ref):
                uid, sec = self.one('SELECT uid,sec FROM pay WHERE ref=?', ref)
                self.run('UPDATE acct SET left=left-?, until=0 WHERE uid=?', sec, uid)

    def paid(self, uid):
        """(शेष, सीटें, चालू) या None, जब कभी ख़रीदा ही न हो"""
        r = self.one('SELECT left,cap,until FROM acct WHERE uid=?', uid)
        return r and (r[0], r[1], r[2] > now())

    # ---- परख
    def start_trial(self, uid, dev):
        if self.paid(uid) or not self.run('INSERT OR IGNORE INTO trial VALUES(?,?,?)', dev, uid, now()):
            raise Bad(409, 'trial_used')

    def trial_day(self, uid):
        """परख का दिन 0..2, वरना None। दिन शुरू होने के पल से 24-24 घंटे, इसलिए आधी रात का फ़ायदा नहीं।"""
        r = self.one('SELECT start FROM trial WHERE uid=?', uid)
        d = int((now() - r[0]) // 86400) if r else -1
        return d if 0 <= d < TRIAL_DAYS else None

    def pool_open(self):
        r = self.one('SELECT sec FROM pool WHERE day=?', int(now() // 86400))
        return not r or r[0] < TRIAL_POOL

    # ---- शेष
    def left(self, uid):
        p = self.paid(uid)
        if p:
            return p[0] if p[2] else min(p[0], 0.0)
        d = self.trial_day(uid)
        if d is None:
            return 0.0
        r = self.one('SELECT sec FROM tuse WHERE uid=? AND day=?', uid, d)
        return max(0.0, TRIAL_SEC - (r[0] if r else 0.0))

    def runs(self, uid):
        """चलती क्लास चलती रहे? (नई क्लास के लिए left > 0 चाहिए)"""
        p = self.paid(uid)
        if p:
            return p[0] > -GRACE and now() < self.one('SELECT until FROM acct WHERE uid=?', uid)[0] + GRACE
        return self.left(uid) > 0 and self.pool_open()

    def spend(self, uid, sec, kids):
        if self.paid(uid):
            self.run('UPDATE acct SET used=used+?, left=left-? WHERE uid=?', sec, sec, uid)
        else:
            d = self.trial_day(uid)
            if d is None:
                return False
            self.run('INSERT INTO tuse VALUES(?,?,?) ON CONFLICT DO UPDATE SET sec=sec+excluded.sec', uid, d, sec)
            self.run('INSERT INTO pool VALUES(?,?) ON CONFLICT DO UPDATE SET sec=sec+excluded.sec', int(now() // 86400), sec * kids)
        return self.runs(uid)

    # ---- सीटें और फ़ोन
    def seats(self, uid):
        """(एक साथ कितने, इस पैक में कुल कितने अलग बच्चे)"""
        p = self.paid(uid)
        return (p[1], p[1] + -(-p[1] // 5)) if p else (TRIAL_KIDS, TRIAL_KIDS)

    def seat(self, owner, uid):
        with self.lock:
            if self.one('SELECT 1 FROM kid WHERE owner=? AND uid=?', owner, uid):
                return
            if self.one('SELECT COUNT(*) FROM kid WHERE owner=?', owner)[0] >= self.seats(owner)[1]:
                raise Bad(409, 'seats_used')
            self.run('INSERT INTO kid VALUES(?,?)', owner, uid)

    def phone(self, uid, dev):
        """शिक्षक का खाता एक फ़ोन पर; 30 दिन में 2 बार फ़ोन बदल सकता है"""
        with self.lock:
            r = self.one('SELECT dev FROM phone WHERE uid=? ORDER BY rowid DESC LIMIT 1', uid)
            if r and r[0] == dev:
                return
            if self.one('SELECT COUNT(*) FROM phone WHERE uid=? AND at>?', uid, now() - 30 * 86400)[0] >= 3:
                raise Bad(403, 'other_phone')
            self.run('INSERT INTO phone VALUES(?,?,?)', uid, dev, now())

    def is_out(self, cid, uid):
        return self.one('SELECT 1 FROM out WHERE id=? AND uid=?', cid, uid) is not None


BOOK = Book(os.environ.get('CLASS_DB', ':memory:'))


def people(cid):
    try:
        return lk('ListParticipants', cid).get('participants', [])
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return []
        raise


def mic(cid, who, on):
    lk('UpdateParticipant', cid, identity=who, permission={'can_subscribe': True, 'can_publish_data': True, 'can_publish': on,
                                                           'can_publish_sources': ['MICROPHONE'] if on else []})


def meter(book=None, once=False):
    last = time.monotonic()
    while True:
        if not once:
            time.sleep(TICK)
        book = book or BOOK
        t = time.monotonic()
        step, last = (TICK if once else t - last), t
        for cid, owner, gone in book.db.execute('SELECT id,owner,gone FROM cls').fetchall():
            try:
                ids = [p['identity'] for p in people(cid)]
                for i in ids:  # निकाला बच्चा पुराने टिकट से लौटे तो फिर बाहर
                    if book.is_out(cid, i):
                        lk('RemoveParticipant', cid, identity=i)
                here = owner in ids
                live = here and len(ids) > 1
                book.run('UPDATE cls SET live=? WHERE id=?', int(live), cid)
                if ids and not here:  # शिक्षक के बिना बच्चों की मुफ़्त आपसी कॉल नहीं
                    if not gone:
                        book.run('UPDATE cls SET gone=? WHERE id=?', now(), cid)
                    elif now() - gone > GRACE:
                        lk('DeleteRoom', cid)
                    elif now() - gone > 30:
                        for i in ids:
                            mic(cid, i, False)
                elif gone:
                    book.run('UPDATE cls SET gone=0 WHERE id=?', cid)
                if live and not book.spend(owner, step, len(ids) - 1):
                    lk('DeleteRoom', cid)
            except Exception as e:  # एक क्लास की गड़बड़ बाकी की गिनती न रोके
                print('meter', cid, e, file=sys.stderr)
        if once:
            return


def fetch(url, body=None, token=None):
    h = {'Content-Type': 'application/json', **({'Authorization': 'Bearer ' + token} if token else {})}
    with urllib.request.urlopen(urllib.request.Request(url, body and json.dumps(body).encode(), h), timeout=8) as r:
        return json.load(r)


def whoami(b):
    """ID-token Google से ही जँचवाओ: दूसरे project का, नकली या पुराना token यहीं रुके।"""
    if OPEN:
        return str(b.get('uid', ''))
    if not FB_KEY or not FB_PROJECT:
        raise Bad(503, 'auth_off')
    try:
        return fetch('https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' + FB_KEY, {'idToken': str(b.get('idt', ''))})['users'][0]['localId']
    except (urllib.error.HTTPError, KeyError, IndexError):
        raise Bad(401, 'login')


def know(cid, uid, b):
    """क्लास = Firestore का ग्रुप। उसी व्यक्ति के token से पढ़ो, ताकि Firestore के अपने नियम ही सदस्यता तय करें।"""
    if not re.fullmatch(r'[A-Za-z0-9]{1,40}', cid):
        raise Bad(404, 'class')
    if not OPEN:
        base = f'https://firestore.googleapis.com/v1/projects/{FB_PROJECT}/databases/(default)/documents/batches/{cid}'
        try:
            owner = fetch(base, token=b['idt'])['fields']['owner']['stringValue']
            if uid != owner:
                fetch(f'{base}/members/{uid}', token=b['idt'])
        except (urllib.error.HTTPError, KeyError):
            raise Bad(403, 'not_member')
        BOOK.add_class(cid, owner)


def act(path, b):
    uid = whoami(b)
    if not uid:
        raise Bad(401, 'login')
    if path in ('/trial', '/state'):
        if path == '/trial':
            dev = str(b.get('dev', ''))
            if len(dev) < 16:
                raise Bad(400, 'dev')
            BOOK.start_trial(uid, dev)
        return {'left': BOOK.left(uid), 'trial': BOOK.trial_day(uid) if not BOOK.paid(uid) else None}
    cid = str(b.get('class', ''))
    if path == '/join':
        know(cid, uid, b)
    owner = BOOK.owner(cid)
    if not owner:
        raise Bad(404, 'class')
    teacher = uid == owner
    if path == '/join':
        return join(cid, uid, owner, b)
    if not teacher:
        raise Bad(403, 'teacher_only')
    if path == '/mic':
        on, who = b.get('on') is True, b.get('who')
        targets = [p['identity'] for p in people(cid) if p['identity'] != owner and who in ('*', p['identity'])]
        for t in targets:
            mic(cid, t, on)
        return {'ok': len(targets)}
    if path == '/kick':
        who = str(b.get('who', ''))
        if not who or who == owner:
            raise Bad(400, 'who')
        BOOK.run('INSERT OR IGNORE INTO out VALUES(?,?)', cid, who)
        lk('RemoveParticipant', cid, identity=who)
        return {'ok': 1}
    if path == '/end':
        BOOK.run('DELETE FROM out WHERE id=?', cid)  # केवल आज की क्लास से बाहर; ग्रुप से हटाना अलग है
        lk('DeleteRoom', cid)
        return {'ok': 1}
    raise Bad(404, 'path')


def join(cid, uid, owner, b):
    if BOOK.is_out(cid, uid):
        raise Bad(403, 'removed')
    ids = [p['identity'] for p in people(cid)]
    # शेष ख़त्म होने पर नई क्लास नहीं; पर चलती क्लास में नेट टूटकर लौटने वाला आ सके
    if BOOK.left(owner) <= 0 and not (ids and BOOK.runs(owner)):
        raise Bad(402, 'no_minutes')
    if not BOOK.paid(owner) and not BOOK.pool_open():
        raise Bad(503, 'trial_closed')
    if uid == owner:
        dev = str(b.get('dev', ''))
        if len(dev) < 16:
            raise Bad(400, 'dev')
        for (other,) in BOOK.db.execute('SELECT id FROM cls WHERE owner=? AND id<>?', (owner, cid)).fetchall():
            if owner in [p['identity'] for p in people(other)]:
                raise Bad(409, 'other_class')
        BOOK.phone(uid, dev)
    else:
        if owner not in ids:
            raise Bad(409, 'wait_teacher')
        if uid not in ids and len([i for i in ids if i != owner]) >= BOOK.seats(owner)[0]:
            raise Bad(409, 'full')
        BOOK.seat(owner, uid)
    return {'url': WS, 'token': ticket(cid, uid, str(b.get('name', ''))[:40], uid == owner),
            'role': 'teacher' if uid == owner else 'student', 'teacher': owner, 'left': BOOK.left(owner)}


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

    def log_message(self, *a):
        pass


if __name__ == '__main__':
    port = int(sys.argv[1])
    threading.Thread(target=meter, daemon=True).start()
    ThreadingHTTPServer(('127.0.0.1', port), H).serve_forever()  # बाहर केवल HTTPS tunnel से
