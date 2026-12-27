import base64, json, unittest, urllib.error
import class_server as cs


class T(unittest.TestCase):
    def setUp(self):
        cs.BOOK = cs.Book()
        cs.BOOK.add_class('c', 'T', cap=2, trial=20)
        self.room, self.calls = [], []

        def lk(method, room, **b):
            self.calls.append((method, b))
            if method == 'ListParticipants':
                return {'participants': [{'identity': i} for i in self.room]}
            if method == 'DeleteRoom':
                self.room = []
            return {}
        cs.lk = lk

    def claims(self, r):
        p = r['token'].split('.')[1]
        return json.loads(base64.urlsafe_b64decode(p + '=' * (-len(p) % 4)))

    def code(self, path, **b):
        with self.assertRaises(cs.Bad) as e:
            cs.act(path, {'class': 'c', **b})
        return e.exception.args[1]

    def test_student_cannot_publish(self):
        self.room = ['T']
        v = self.claims(cs.act('/join', {'class': 'c', 'uid': 's1'}))['video']
        self.assertFalse(v['canPublish'])
        self.assertTrue(v['canSubscribe'])
        self.assertNotIn('roomAdmin', v)
        v = self.claims(cs.act('/join', {'class': 'c', 'uid': 'T'}))['video']
        self.assertEqual(v['canPublishSources'], ['microphone', 'camera'])

    def test_gates(self):
        self.assertEqual(self.code('/join', uid='s1'), 'wait_teacher')
        self.room = ['T', 's1', 's2']
        self.assertEqual(self.code('/join', uid='s3'), 'full')
        cs.act('/join', {'class': 'c', 'uid': 's2'})  # नेट टूटकर लौटा बच्चा "भर गया" न देखे
        self.assertEqual(self.code('/mic', uid='s1', who='s1', on=True), 'teacher_only')
        self.assertEqual(self.code('/end', uid='s1'), 'teacher_only')

    def test_mic(self):
        self.room = ['T', 's1', 's2']
        cs.act('/mic', {'class': 'c', 'uid': 'T', 'who': 's1', 'on': True})
        m, b = self.calls[-1]
        self.assertEqual((m, b['identity'], b['permission']['can_publish_sources']), ('UpdateParticipant', 's1', ['MICROPHONE']))
        self.assertEqual(cs.act('/mic', {'class': 'c', 'uid': 'T', 'who': '*', 'on': False}), {'ok': 2})
        self.assertFalse(self.calls[-1][1]['permission']['can_publish'])

    def test_minutes(self):
        self.room = ['T']
        cs.meter(cs.BOOK, once=True)
        self.assertEqual(cs.BOOK.left('T'), 20)  # अकेला शिक्षक: मिनट नहीं कटते
        self.room = ['T', 's1']
        for _ in range(4):
            cs.meter(cs.BOOK, once=True)
        self.assertEqual(cs.BOOK.left('T'), 0)
        self.assertEqual(self.room, [])  # कमरा बंद
        self.assertEqual(self.code('/join', uid='T'), 'no_minutes')
        cs.BOOK.add_class('c2', 'T')  # नया ग्रुप = दोबारा मुफ़्त मिनट नहीं
        self.assertEqual(cs.BOOK.left('T'), 0)

    def test_paid_class_not_cut_midway(self):
        cs.BOOK.recharge('T', -10)  # 20 → 10 सेकंड, अब ख़रीदार
        self.room = ['T', 's1']
        for _ in range(4):
            cs.meter(cs.BOOK, once=True)
        self.assertEqual(self.room, ['T', 's1'])  # शेष ख़त्म, क्लास चालू
        self.assertEqual(cs.BOOK.left('T'), -10)
        for u in ('s1', 'T'):
            cs.act('/join', {'class': 'c', 'uid': u})  # नेट टूटा, लौट सके
        self.room = []
        self.assertEqual(self.code('/join', uid='T'), 'no_minutes')  # नई क्लास नहीं
        self.room = ['T', 's1']
        cs.BOOK.recharge('T', 3600)
        self.assertEqual(cs.BOOK.left('T'), 3590)
        cs.BOOK.recharge('T', -3590 - cs.GRACE + 5)
        cs.meter(cs.BOOK, once=True)
        self.assertEqual(self.room, [])  # GRACE भी ख़त्म

    def test_kick(self):
        self.room = ['T', 's1', 's2']
        self.assertEqual(self.code('/kick', uid='s2', who='s1'), 'teacher_only')
        self.assertEqual(self.code('/kick', uid='T', who='T'), 'who')
        cs.act('/kick', {'class': 'c', 'uid': 'T', 'who': 's1'})
        self.assertEqual(self.code('/join', uid='s1'), 'removed')
        self.calls.clear()
        cs.meter(cs.BOOK, once=True)  # पुराने टिकट से लौटा
        self.assertIn(('RemoveParticipant', {'identity': 's1'}), self.calls)
        cs.act('/end', {'class': 'c', 'uid': 'T'})
        self.room = ['T']
        cs.act('/join', {'class': 'c', 'uid': 's1'})


if __name__ == '__main__':
    unittest.main()
