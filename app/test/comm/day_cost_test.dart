// एक छात्र का पूरा दिन असली cloud-कोड से: सर्वर पर कितनी पढ़ाई (read) और लिखाई (write)।
// नापा: ऐप की हर query/listener/लिखाई। हाथ से जोड़ा: नियमों के अंदर के get()/exists() (सर्वर उन्हें भी read गिनता है)।
// चलाएँ: flutter test test/comm/day_cost_test.dart   → आख़िर में दोनों तरह के छात्र की गिनती छपती है
import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/cloud/chat_room.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/notify_service.dart';
import 'package:oprep/cloud/photo_service.dart';
import 'package:oprep/cloud/sync_logic.dart';
import 'package:oprep/cloud/together_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Firestore की तरह गिनती: query = हर दस्तावेज़ 1 (ख़ाली भी 1), listener = पहली बार सब, फिर केवल बदले हुए
class MeterStore implements DocStore {
  MeterStore(this.db);
  final MemoryDocStore db;
  final Map<String, int> r = {}, w = {};
  int ruleReads = 0;
  void _r(String path, int n) {
    final p = path.split('/');
    final k = p.length > 2 ? '${p[0]}/…/${p[2]}' : p[0];
    r[k] = (r[k] ?? 0) + n;
    // नियम: चैट/सदस्य = ग्रुप का दस्तावेज़; दोस्त की स्थिति/फ़ोटो = दोस्ती का दस्तावेज़
    if ((p[0] == 'groups' && p.length > 2) || ((p[0] == 'friendStatus' || p[0] == 'photo') && p.length == 2)) ruleReads++;
  }

  @override
  Future<Map<String, dynamic>?> get(String path) {
    _r(path, 1);
    return db.get(path);
  }

  @override
  Future<List<Doc>> query(Q q) async {
    final l = await db.query(q);
    _r(q.collection, max(1, l.length));
    return l;
  }

  @override
  Future<int> count(Q q) {
    _r(q.collection, 1);
    return db.count(q);
  }

  @override
  Stream<List<Doc>> watch(Q q) {
    Map<String, String>? prev;
    return db.watch(q).map((l) {
      final cur = {for (final d in l) d.id: '${d.data}'};
      final n = prev == null ? max(1, l.length) : cur.entries.where((e) => prev![e.key] != e.value).length;
      prev = cur;
      if (n > 0) _r(q.collection, n);
      return l;
    });
  }

  @override
  Stream<Map<String, dynamic>?> watchDoc(String path) {
    String? prev;
    return db.watchDoc(path).map((d) {
      if (prev != '$d') _r(path, 1);
      prev = '$d';
      return d;
    });
  }

  @override
  Future<void> commit(List<WriteOp> ops) {
    for (final o in ops) {
      final k = o.path.split('/').first;
      w[k] = (w[k] ?? 0) + 1;
      if (o.path.contains('/messages/')) ruleReads += 3; // ग्रुप + रोक + मेरी घड़ी
      if (k == 'ticker') ruleReads += 1;
    }
    return db.commit(ops);
  }

  @override
  String newId() => db.newId();
  int sum(Map<String, int> m) => m.values.fold(0, (a, b) => a + b);
}

Future<(int, int, int)> day(WidgetTester t, {required bool social}) async {
  late (int, int, int) out;
  await t.runAsync(() async {
    SharedPreferences.setMockInitialValues({});
    NotifyService.foreground = () => true;
    final clock = Clock(DateTime(2026, 12, 23, 7));
    final db = MemoryDocStore(now: clock.now);
    final m = MeterStore(db);
    final st = await AppState.create(
      repo: ContentRepo(const AssetContentSource(), decoder: syncDecoder, memoryEntries: 50),
      clock: clock,
      cloud: CloudService(store: m, auth: MemoryAuth(nextUid: 'u_me', nextEmail: 'a@example.com')),
    );
    st.onboarded = true;
    st.profile = Profile()
      ..name = 'A'
      ..dob = '2004-01-01'
      ..gender = 'M'
      ..exams = ['sipahi'];
    st.currentExam = 'sipahi';
    await st.cloud.signIn();
    await st.cloud.createAccount('aarav_kne', district: 'Patna');
    final c = st.cloud;
    final week = weekKeyIST(st.now);
    for (var i = 0; i < 100; i++) {
      db.docs['boards/sipahi_$week/entries/x$i'] = {'username': 'x$i', 'coins': 9000 - i, 'studyMin': 9, 'level': 2, 'at': st.now};
    }
    for (var i = 0; i < 6; i++) {
      db.docs['ticker/x${i}_fr'] = {'uid': 'x$i', 'a': 'x$i', 'k': 'fr', 'exam': 'sipahi', 'at': st.now};
    }
    if (social) {
      for (var i = 0; i < 10; i++) {
        db.docs['friends/u_me/list/f$i'] = {'status': 'ok', 'username': 'f$i', 'at': st.now};
        db.docs['users/f$i'] = {'username': 'f$i', 'level': 2, 'exams': ['sipahi']};
        db.docs['friendStatus/f$i'] = {'studying': true, 'todayMin': 20, 'day': '2026-12-23', 'lastActive': st.now};
      }
      for (final g in ['g1', 'g2']) {
        db.docs['groups/$g'] = {'name': g, 'host': 'f0', 'exam': 'sipahi', 'members': ['u_me', for (var i = 0; i < 7; i++) 'f$i'], 'topic': '', 'code': 'ABC234'};
        db.docs['groups/$g/members/u_me'] = {'lastMessageAt': DateTime(2020)};
        for (var i = 0; i < 60; i++) {
          db.docs['groups/$g/messages/o$i'] = {'uid': 'f1', 'name': 'f1', 'text': 'पुराना $i', 'at': st.now.subtract(Duration(minutes: 600 - i))};
        }
      }
    }
    m.r.clear();
    m.w.clear();
    m.ruleReads = 0;
    Future<void> beat() => Future<void>.delayed(const Duration(milliseconds: 2));

    // दिन: 3 बार ऐप खुला, हर बार 40 मिनट; उनमें 30 मिनट पढ़ाई (कुल 2 घंटे ऐप, 1.5 घंटे पढ़ाई)
    for (var ses = 0; ses < 3; ses++) {
      NotifyService.of(st).stop();
      NotifyService.of(st).start();
      await c.syncNow(force: true);
      await c.board(exam: 'sipahi', top: CloudBudget.homeTopN, ttl: CloudBudget.homeBoardTtl);
      await beat();
      StreamSubscription<Object?>? chat;
      for (var k = 0; k < 80; k++) {
        final study = k < 60;
        if (k == 0) st.tracker.enter('mcq');
        if (k == 60) st.tracker.exit('mcq');
        if (study) st.tracker.touch();
        if (study && k % 6 == 0) st.coins.earn('quiz', 12, popup: false);
        clock.advance(const Duration(seconds: 30));
        // दूसरों की गतिविधि: "अभी क्या हो रहा" में हर 3 मिनट कुछ नया; दोनों ग्रुप में मिलाकर दिन भर 42 संदेश ऐप खुले रहते
        if (k % 6 == 0) await db.commit([WriteOp.merge('ticker/x${k ~/ 6 % 6}_fr', {'at': clock.now()})]);
        if (social && k % 6 == 3) {
          await db.commit([WriteOp.set('groups/${k % 12 == 3 ? 'g1' : 'g2'}/messages/n$ses$k', {'uid': 'f2', 'name': 'f2', 'text': 'नया', 'at': clock.now()})]);
        }
        st.tracker.tick();
        await c.tick();
        if (social && k == 62) {
          // कम्युनिटी टैब: दोस्त + उनकी स्थिति, बोर्ड, "अभी N"
          await c.studyingNow();
          final f = await c.friends();
          await TogetherService.of(c).statuses(f);
          for (final x in f) {
            await PhotoService.of(c).photoOf(x.uid);
          }
          await c.board(exam: 'sipahi');
          await c.loadGroups();
        }
        if (social && k == 64) {
          final g = c.groups.firstWhere((g) => g.id == (ses.isEven ? 'g1' : 'g2'));
          await c.members(g);
          chat = c.messages(g).listen((_) {});
        }
        if (social && k >= 65 && k < 69) {
          final g = c.groups.firstWhere((g) => g.id == (ses.isEven ? 'g1' : 'g2'));
          expect(await c.sendTo(ChatRoom.group(g), 'संदेश $k'), isNull);
        }
        await beat();
      }
      await chat?.cancel();
      await c.onPause();
      clock.advance(const Duration(hours: 4));
    }
    NotifyService.of(st).stop();
    out = (m.sum(m.r), m.ruleReads, m.sum(m.w));
    // ignore: avoid_print
    print('${social ? 'चैट/दोस्त वाला' : 'केवल पढ़ने वाला'}: read ${out.$1} + नियम ${out.$2} = ${out.$1 + out.$2} · write ${out.$3}\n  read ${m.r}\n  write ${m.w}');
  });
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('दिन का सर्वर-ख़र्च', (t) async {
    final study = await day(t, social: false);
    final social = await day(t, social: true);
    // बजट: कोई नया बदलाव चुपचाप ख़र्च न बढ़ाए (28 दिसं 2026 को 155 और 672 read, 72 और 99 write)
    expect(study.$1 + study.$2, inInclusiveRange(1, 190));
    expect(social.$1 + social.$2, inInclusiveRange(1, 760));
    expect(study.$3, lessThan(90));
    expect(social.$3, lessThan(120));
  });
}
