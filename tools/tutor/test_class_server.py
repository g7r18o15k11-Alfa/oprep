import base64, json, unittest, urllib.error
import class_server as cs

DEV, DAY = 'd' * 32, 86400


class T(unittest.TestCase):
    def setUp(self):
        cs.OPEN, cs.BOOK = True, cs.Book()
        self.t = 1_800_000_000.0
        cs.now = lambda: self.t
        self.rooms, self.calls, self.down, self.tracks = {}, [], False, {}
        for c, o in (('c', 'T'), ('c2', 'T')):
            cs.BOOK.add_class(c, o)
        cs.BOOK.run("INSERT INTO host VALUES('T','c')")
        cs.SAID.clear()

        def lk(method, room, **b):
            if self.down:
                raise OSError('down')
            self.calls.append((method, b))
            if method == 'ListRooms':
                return {'rooms': [{'name': n} for n, v in self.rooms.items() if v]}
            if method == 'ListParticipants':
                return {'participants': [{'identity': i, 'tracks': self.tracks.get(i, [])} for i in self.rooms.get(room, [])]}
            if method == 'DeleteRoom':
                self.rooms[room] = []
            return {}
        cs.lk = lk

    def buy(self, sec=20, seats=2, days=30, ref='r1', uid='T'):
        return cs.BOOK.recharge(uid, ref, sec, seats, days)

    def act(self, path, uid, **b):
        return cs.act(path, {'class': 'c', 'uid': uid, 'dev': DEV, **b})

    def err(self, path, uid, **b):
        with self.assertRaises(cs.Bad) as e:
            self.act(path, uid, **b)
        return e.exception.args[1]

    def tick(self, n=1):
        for _ in range(n):
            self.t += cs.TICK
            cs.meter(cs.BOOK, once=True)

    def claims(self, r):
        p = r['token'].split('.')[1]
        return json.loads(base64.urlsafe_b64decode(p + '=' * (-len(p) % 4)))

    # ---- अनुमति
    def test_ticket(self):
        self.buy()
        self.rooms['c'] = ['T']
        c = self.claims(self.act('/join', 's1'))
        self.assertFalse(c['video']['canPublish'])
        self.assertNotIn('roomAdmin', c['video'])
        self.assertLessEqual(c['exp'] - self.t, 60)
        self.assertEqual(self.claims(self.act('/join', 'T'))['video']['canPublishSources'], ['microphone', 'camera'])

    def test_gates(self):
        self.buy()
        self.assertEqual(self.err('/join', 's1'), 'wait_teacher')
        self.rooms['c'] = ['T', 's1', 's2']
        self.assertEqual(self.err('/join', 's3'), 'full')
        self.act('/join', 's2')  # नेट टूटकर लौटा बच्चा "भर गया" न देखे
        for p in ('/mic', '/end', '/kick'):
            self.assertEqual(self.err(p, 's1', who='s1', on=True), 'teacher_only')

    def test_login_needed(self):
        cs.OPEN = False
        self.assertEqual(self.err('/join', 'T'), 'auth_off')  # भेजे हुए uid पर कभी भरोसा नहीं
        cs.FB_KEY, cs.FB_PROJECT, old = 'k', 'p', cs.fetch
        seen = []

        def fetch(url, body=None, token=None):
            seen.append(url)
            if 'lookup' in url:
                if body['idToken'] != 'ok':
                    raise urllib.error.HTTPError(url, 400, '', {}, None)
                return {'users': [{'localId': 'x'}]}
            if url.endswith('/members/x'):
                raise urllib.error.HTTPError(url, 403, '', {}, None)
            return {'fields': {'owner': {'stringValue': 'T'}}}
        cs.fetch = fetch
        try:
            self.assertEqual(self.err('/join', 'T', idt='bad'), 'login')
            self.assertEqual(self.err('/join', 'T', idt='ok'), 'not_member')
            n = len(seen)
            self.assertEqual(self.err('/join', 'T', idt='ok', **{'class': '../users/T'}), 'class')
            self.assertEqual(len(seen), n + 1)  # केवल login की जाँच, टेढ़ा पता Firestore तक नहीं
        finally:
            cs.fetch, cs.FB_KEY, cs.FB_PROJECT = old, '', ''

    def test_mic(self):
        self.buy()
        self.rooms['c'] = ['T', 's1', 's2']
        self.act('/mic', 'T', who='s1', on=True)
        m, b = self.calls[-1]
        self.assertEqual((m, b['identity'], b['permission']['can_publish_sources']), ('UpdateParticipant', 's1', ['MICROPHONE']))
        self.assertEqual(self.act('/mic', 'T', who='*', on=False), {'ok': 2})
        self.assertFalse(self.calls[-1][1]['permission']['can_publish'])

    def test_kick(self):
        self.buy()
        self.rooms['c'] = ['T', 's1', 's2']
        self.act('/kick', 'T', who='s1')
        self.assertEqual(self.err('/join', 's1'), 'removed')
        self.calls.clear()
        self.tick()  # पुराने टिकट से लौटा
        self.assertIn(('RemoveParticipant', {'identity': 's1'}), self.calls)
        self.act('/end', 'T')
        self.rooms['c'] = ['T']
        self.act('/join', 's1')

    # ---- परख
    def test_nothing_free_without_trial(self):
        self.assertEqual(self.err('/join', 'T'), 'no_minutes')

    def test_trial_once_per_phone_and_account(self):
        self.act('/trial', 'T')
        self.assertEqual(self.err('/trial', 'T'), 'trial_used')
        self.assertEqual(self.err('/trial', 'T', dev='e' * 32), 'trial_used')  # वही खाता, नया फ़ोन
        self.assertEqual(self.err('/trial', 'U'), 'trial_used')  # नया खाता, वही फ़ोन
        self.assertEqual(self.err('/trial', 'V', dev=''), 'dev')
        self.buy(uid='P')
        self.assertEqual(self.err('/trial', 'P', dev='p' * 32), 'trial_used')

    def test_trial_total_15_minutes(self):
        self.act('/trial', 'T')
        total = 0
        for h in range(0, 24 * 6, 4):  # हर 4 घंटे पर कोशिश, 6 दिन तक
            self.t = 1_800_000_000.0 + h * 3600
            if cs.BOOK.left('T') <= 0:
                self.assertEqual(self.err('/join', 'T'), 'no_minutes')
                continue
            self.act('/join', 'T')
            self.rooms['c'] = ['T', 's1']
            while len(self.rooms['c']) > 1:
                self.tick()
                total += cs.TICK
        self.assertLessEqual(total, 900)
        self.assertGreaterEqual(total, 895)

    def test_trial_three_kids_ever(self):
        self.act('/trial', 'T')
        for s in ('s1', 's2', 's3'):
            self.rooms['c'] = ['T']
            self.act('/join', s)
        self.assertEqual(self.err('/join', 's4'), 'seats_used')
        self.act('/join', 's1')

    def test_trial_pool_stops_only_trials(self):
        self.act('/trial', 'T')
        cs.BOOK.add_class('p', 'P')
        self.buy(uid='P', sec=3600)
        cs.BOOK.run('INSERT INTO pool VALUES(?,?)', int(self.t // DAY), cs.TRIAL_POOL)
        self.assertEqual(self.err('/join', 'T'), 'trial_closed')
        self.act('/join', 'P', **{'class': 'p'})
        self.rooms.update(c=['T', 's1'], p=['P', 's1'])
        self.tick()
        self.assertEqual((self.rooms['c'], self.rooms['p']), ([], ['P', 's1']))

    # ---- पैसा
    def test_minutes_only_with_students(self):
        self.buy()
        self.rooms['c'] = ['T']
        self.tick()
        self.assertEqual(cs.BOOK.left('T'), 20)
        self.rooms['c'] = ['T', 's1']
        self.tick()
        self.assertEqual(cs.BOOK.left('T'), 15)

    def test_grace_is_debt(self):
        self.buy(sec=10)
        self.rooms['c'] = ['T', 's1']
        self.tick(4)
        self.assertEqual((self.rooms['c'], cs.BOOK.left('T')), (['T', 's1'], -10))
        for u in ('s1', 'T'):
            self.act('/join', u)  # नेट टूटा, लौट सके
        self.rooms['c'] = []
        self.assertEqual(self.err('/join', 'T'), 'no_minutes')  # बंद-चालू से दूसरी मोहलत नहीं
        self.buy(sec=3600, ref='r2')
        self.assertEqual(cs.BOOK.left('T'), 3590)
        cs.BOOK.run('UPDATE acct SET left=?', 5 - cs.GRACE)
        self.rooms['c'] = ['T', 's1']
        self.tick()
        self.assertEqual(self.rooms['c'], [])

    def test_class_cannot_outlive_pack(self):
        self.buy(sec=99999, days=1)
        self.rooms['c'] = ['T', 's1']
        self.t += DAY + cs.GRACE + 1
        self.tick()
        self.assertEqual(self.rooms['c'], [])

    def test_payment_counted_once_and_refund(self):
        self.assertTrue(self.buy(sec=100))
        self.assertFalse(self.buy(sec=100))
        self.assertEqual(cs.BOOK.left('T'), 100)
        self.rooms['c'] = ['T', 's1']
        self.tick(4)
        cs.BOOK.revoke('r1')
        cs.BOOK.revoke('r1')
        self.rooms['c'] = []
        self.assertEqual(self.err('/join', 'T'), 'no_minutes')
        self.buy(sec=100, ref='r2')
        self.assertEqual(cs.BOOK.left('T'), 80)  # इस्तेमाल किए 20 वसूल

    def test_seats(self):
        self.buy(sec=3600, seats=10)
        for i in range(12):  # 10 सीट + महीने में 2 बदलाव
            self.rooms['c'] = ['T']
            self.act('/join', f's{i}')
        self.assertEqual(self.err('/join', 'sX'), 'seats_used')
        self.buy(sec=60, seats=10, days=1, ref='r2')  # छोटा पैक लेकर गिनती नई नहीं होती
        self.assertEqual(self.err('/join', 'sX'), 'seats_used')
        self.assertGreater(cs.BOOK.one('SELECT until FROM acct')[0], self.t + 29 * DAY)
        self.t += 31 * DAY
        self.buy(sec=3600, seats=10, ref='r3')
        self.act('/join', 'sX')

    def test_expired_day_packs_do_not_rotate_kids(self):
        got = 0
        for d in range(10):
            self.buy(sec=3600, seats=10, days=1, ref=f'd{d}')
            for i in range(12):
                self.rooms['c'] = ['T']
                try:
                    self.act('/join', f'{d}-{i}')
                    got += 1
                except cs.Bad:
                    pass
            self.t += 1.1 * DAY
        self.assertEqual(got, 12)

    def test_refund_of_small_pack_keeps_big_one(self):
        self.buy(sec=3000, seats=30, ref='big')
        self.buy(sec=600, seats=10, days=1, ref='small')
        cs.BOOK.revoke('small')
        self.assertEqual(cs.BOOK.paid('T'), (3000, 30, True))
        self.buy(sec=600, seats=10, days=1, ref='s2')
        cs.BOOK.revoke('big')
        self.assertEqual(cs.BOOK.paid('T'), (600, 10, True))
        self.t += 2 * DAY
        self.assertFalse(cs.BOOK.paid('T')[2])

    # ---- गिनती से बचना
    def test_teacher_peeking_is_billed(self):
        self.buy(sec=7200)
        for i in range(720):  # एक घंटा; शिक्षक हर छठी गिनती पर ही दिखे
            self.rooms['c'] = ['s1'] + (['T'] if i % 6 == 0 else [])
            self.tick()
        self.assertEqual(cs.BOOK.left('T'), 3600)

    def test_month_pack_is_30_hours(self):
        self.buy(sec=30 * 3600, seats=10)
        run = 0
        for _ in range(40):  # 40 दिन तक रोज़ 2 घंटे की कोशिश
            try:
                self.act('/join', 'T')
            except cs.Bad:
                break
            for _ in range(1440):
                self.rooms['c'] = ['T', 's1']
                self.tick()
                if not self.rooms['c']:
                    break
                run += cs.TICK
            self.rooms['c'] = []
            self.tick()
            self.t += DAY / 2
        self.assertLessEqual(run, 30 * 3600 + cs.GRACE)
        self.assertGreaterEqual(run, 30 * 3600 - 10)

    def test_heavy_video_closes_class(self):
        self.buy(sec=3600)
        self.rooms['c'] = ['T', 's1']
        self.tracks['T'] = [{'type': 'VIDEO', 'width': 960, 'height': 540}]
        self.tick()
        self.assertEqual(self.rooms['c'], ['T', 's1'])
        self.tracks['T'] = [{'type': 'VIDEO', 'width': 1920, 'height': 1080}]
        self.tick()
        self.assertEqual(self.rooms['c'], [])

    def test_long_absence_not_billed(self):
        self.buy(sec=7200)
        self.rooms['c'] = ['T', 's1']
        self.tick()
        self.rooms['c'] = ['s1']
        self.tick(60)
        self.assertEqual(cs.BOOK.left('T'), 7200 - 5 - cs.AWAY)

    def test_media_api_outage_is_owed(self):
        self.buy(sec=7200)
        self.rooms['c'] = ['T', 's1']
        self.tick()
        self.down = True
        self.tick(40)
        self.down = False
        self.tick()
        self.assertEqual(cs.BOOK.left('T'), 7200 - 5 - 205)

    def test_end_means_end(self):
        self.buy(sec=7200)
        self.act('/join', 'T')
        self.assertEqual([m for m, _ in self.calls].count('CreateRoom'), 1)
        self.rooms['c'] = ['T', 's1']
        self.tick()
        self.act('/end', 'T')
        self.rooms['c'] = ['s1', 's2']  # पुराने टिकट से लौटे
        left = cs.BOOK.left('T')
        self.tick()
        self.assertEqual((self.rooms['c'], cs.BOOK.left('T')), ([], left))

    def test_say_reaches_only_teacher(self):
        self.buy()
        self.rooms['c'] = ['T', 's1', 's2']
        self.assertFalse(self.claims(self.act('/join', 's1'))['video']['canPublishData'])
        self.act('/say', 's1', t='hand', ok=True)
        m, b = self.calls[-1]
        self.assertEqual((m, b['destination_identities']), ('SendData', ['T']))
        self.assertEqual(json.loads(base64.b64decode(b['data'])), {'t': 'hand', 'ok': True, 'who': 's1'})
        self.assertEqual(self.err('/say', 's1', t='hand'), 'slow')
        self.assertEqual(self.err('/say', 's2', t='chat'), 'what')
        self.assertEqual(self.err('/say', 's9', t='hand'), 'not_in_class')

    def test_cheap_hours_not_upgraded(self):
        self.buy(sec=3000, seats=10)
        self.buy(sec=60, seats=30, days=1, ref='r2')
        self.assertEqual(cs.BOOK.left('T'), 1060)

    def test_one_class_one_phone(self):
        self.buy(sec=3600)
        self.act('/join', 'T')
        self.rooms['c'] = ['T']
        self.assertEqual(self.err('/join', 'T', **{'class': 'c2'}), 'other_class')
        self.rooms['c'] = []
        self.act('/join', 'T', **{'class': 'c2'})  # दोनों के टिकट लेकर एक साथ घुसे
        self.rooms.update(c=['T', 's1'], c2=['T', 's2'])
        self.tick()
        self.assertEqual((self.rooms['c'], self.rooms['c2']), ([], ['T', 's2']))
        self.rooms['c2'] = []
        self.act('/join', 'T', dev='e' * 32)
        self.act('/join', 'T', dev='f' * 32)
        self.assertEqual(self.err('/join', 'T'), 'other_phone')
        self.t += 31 * DAY
        self.buy(ref='r2')
        self.act('/join', 'T')

    def test_no_student_call_without_teacher(self):
        self.buy(sec=3600)
        self.act('/join', 'T')
        self.rooms['c'] = ['s1', 's2']
        self.tick()
        self.t += 31
        self.calls.clear()
        self.tick()
        self.assertEqual([b['permission']['can_publish'] for m, b in self.calls if m == 'UpdateParticipant'], [False, False])
        self.t += cs.GRACE
        self.tick()
        self.assertEqual(self.rooms['c'], [])


if __name__ == '__main__':
    unittest.main()
