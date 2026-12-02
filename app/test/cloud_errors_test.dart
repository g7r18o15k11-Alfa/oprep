// v0.3.2 (निदेशक): "सवाल भेजें" पर "इंटरनेट नहीं" दिखता था जबकि इंटरनेट चल रहा था — असल कारण सर्वर का
// permission-denied (नए नियम सर्वर पर नहीं लगे)। अब: नेटवर्क = 'cl_offline'; अनुमति = साफ़ "नियम" संदेश; बाकी = code के साथ।
import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/cloud/cloud_service.dart';
import 'package:oprep/cloud/coinloot_logic.dart';
import 'package:oprep/cloud/coinloot_service.dart';
import 'package:oprep/cloud/doc_store.dart';
import 'package:oprep/cloud/qa_service.dart';
import 'package:oprep/content/repo.dart';
import 'package:oprep/core/app_state.dart';
import 'package:oprep/core/l10n.dart';
import 'package:oprep/core/profile.dart';
import 'package:oprep/core/storage.dart';
import 'package:oprep/engine/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Clock clock;
  late MemoryDocStore db;

  Future<AppState> make() async {
    SharedPreferences.setMockInitialValues({});
    clock = Clock(DateTime.utc(2026, 12, 2, 4, 30));
    db = MemoryDocStore(now: clock.now);
    final st = await AppState.create(repo: ContentRepo(const AssetContentSource()), clock: clock, cloud: CloudService(store: db, auth: MemoryAuth(nextUid: 'u_me')));
    st.profile = Profile()
      ..dob = '2005-06-15'
      ..exams = ['sipahi'];
    st.currentExam = 'sipahi';
    for (var i = 0; i < 120; i++) {
      st.progress.qa['q$i'] = QStat(1, i < 90 ? 1 : 0, i < 90);
    }
    st.coins.earn('quiz', 600, popup: false);
    expect(await st.cloud.signIn(), isNull);
    expect(await st.cloud.createAccount('aarav_kne'), isNull);
    return st;
  }

  void fail(String code, [Set<String> paths = const {}]) {
    db.failCode = code;
    db.failPaths
      ..clear()
      ..addAll(paths);
  }

  test('cloudErrorKey: नेटवर्क / अनुमति / बाकी', () {
    expect(cloudErrorKey(const CloudError('unavailable')), 'cl_offline');
    expect(cloudErrorKey(const CloudError('deadline-exceeded')), 'cl_offline');
    expect(cloudErrorKey(const CloudError('permission-denied')), 'cl_rules');
    expect(cloudErrorKey(const CloudError('failed-precondition')), 'cl_failed_code:failed-precondition');
    const hi = S('hi'), en = S('en');
    expect(hi.t('cl_rules'), 'सर्वर ने अनुमति नहीं दी — ऐप के नए नियम सर्वर पर लगने बाकी हैं');
    expect(en.t('cl_rules'), "Server refused — the app's new server rules are not active yet");
    expect(hi.t('cl_failed_code:other'), contains('(other)'));
    expect(hi.t('cl_rules'), isNot(contains('इंटरनेट')));
  });

  group('सवाल-जवाब', () {
    test('पूछना: qaUser पर permission-denied → नियम-संदेश (इंटरनेट नहीं, यह नहीं)', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      fail('permission-denied', {'qaUser/'});
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है भाई?'), ('cl_rules', 0));
      expect(await qa.ensureUser(), 'cl_rules');
    });
    test('पूछना: नेटवर्क नहीं → cl_offline; फिर ठीक → भेजा', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      fail('unavailable');
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है भाई?'), ('cl_offline', 0));
      db.failCode = null;
      expect(await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है भाई?'), isNull);
    });
    test('पूछना: qa/ लिखते समय permission-denied → नियम-संदेश; दूसरा code → code के साथ', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      expect(await qa.ensureUser(), isNull);
      fail('permission-denied', {'qa/'});
      expect((await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है भाई?'))!.$1, 'cl_rules');
      fail('resource-exhausted', {'qa/'});
      expect((await qa.ask(exam: 'sipahi', subj: 'polity', text: 'अनुच्छेद 21 क्या है भाई?'))!.$1, 'cl_failed_code:resource-exhausted');
    });
    test('जवाब और वोट: नियम/नेटवर्क अलग-अलग; सूची पढ़ना भी', () async {
      final st = await make();
      final qa = QaService.of(st.cloud);
      db.docs['qa/Q1'] = {'uid': 'u_other', 'name': 'o', 'exam': 'sipahi', 'subj': 'polity', 'text': 'प्रश्न?', 'img': false, 'at': clock.now(), 'ans': 0, 'ok': false, 'reports': 0, 'hidden': false};
      final q = QaQuestion.from('Q1', db.docs['qa/Q1']!);
      fail('permission-denied', {'qaUser/'});
      expect(await qa.answer(q, 'जीवन का अधिकार'), ('cl_rules', 0));
      fail('unavailable');
      expect(await qa.answer(q, 'जीवन का अधिकार'), ('cl_offline', 0));
      db.docs['qa/Q1/ans/u_x'] = {'uid': 'u_x', 'name': 'x', 'text': 'अनुच्छेद 21', 'at': clock.now(), 'votes': 0, 'ok': false, 'byAsker': false, 'reports': 0, 'hidden': false};
      fail('permission-denied', {'qaUser/'});
      expect(await qa.vote(q, QaAnswer.from('u_x', db.docs['qa/Q1/ans/u_x']!)), 'cl_rules');
      fail('permission-denied', {'qa'});
      expect(await qa.list(exam: 'sipahi', refresh: true), isNull);
      expect(qa.lastListError, 'cl_rules');
      fail('unavailable');
      expect(await qa.list(exam: 'sipahi', refresh: true), isNull);
      expect(qa.lastListError, 'cl_offline');
      // रिपोर्ट
      fail('permission-denied', {'qa/Q1'});
      expect(await qa.report(q: q, why: 'spam'), 'cl_rules');
    });
  });

  group('Coin Loot', () {
    test('बनाना: नियम न लगे → नियम-संदेश (सिक्के नहीं कटे); नेटवर्क → cl_offline', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      final b0 = st.coins.balance;
      fail('permission-denied', {'loot'});
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 20, nq: 10, subj: 'polity', sname: 'राजव्यवस्था'), 'cl_rules');
      fail('unavailable');
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 20, nq: 10, subj: 'polity', sname: 'राजव्यवस्था'), 'cl_offline');
      expect(st.coins.balance, b0);
      db.failCode = null;
      expect(await svc.create(mode: LootMode.qa, size: 2, entry: 20, nq: 10, subj: 'polity', sname: 'राजव्यवस्था'), isNull);
      await svc.close();
    });
    test('कोड से जुड़ना: नेटवर्क → cl_offline; अनुमति → इनकार-संदेश (इंटरनेट नहीं)', () async {
      final st = await make();
      final svc = CoinLootService.of(st.cloud)..autoDrive = false;
      db.docs['lootCodes/ABC234'] = {'rid': 'R1', 'host': 'u_h', 'exp': clock.now().add(const Duration(hours: 1))};
      db.docs['loot/R1'] = {
        'host': 'u_h', 'code': 'ABC234', 'mode': 'qa', 'size': 2, 'entry': 20, 'nq': 10, 'exam': 'sipahi', 'subj': 'polity', 'sname': 'x', 'players': ['u_h'], 'pot': 20,
        'state': 'lobby', 'createdAt': clock.now(), 'exp': clock.now().add(const Duration(hours: 1)),
      };
      fail('unavailable', {'loot/'});
      expect(await svc.joinByCode('ABC234'), 'cl_offline');
      fail('permission-denied', {'loot/'});
      final denied = await svc.joinByCode('ABC234');
      expect(denied, isNot('cl_offline'));
      expect(denied, isNotNull);
    });
  });

  group('ग्रुप / मित्र / चैट (CloudService._safe)', () {
    test('नेटवर्क = cl_offline; अनुमति = cl_denied (सीमा या नियम), कभी "इंटरनेट नहीं" नहीं; बाकी code', () async {
      final st = await make();
      fail('unavailable');
      expect(await st.cloud.createGroup('पढ़ाकू'), 'cl_offline');
      fail('permission-denied', {'groups'});
      expect(await st.cloud.createGroup('पढ़ाकू'), 'cl_denied');
      fail('permission-denied', {'usernames'});
      expect(await st.cloud.requestFriend('someone'), 'cl_denied');
      fail('internal', {'usernames'});
      expect(await st.cloud.requestFriend('someone'), 'cl_failed_code:internal');
      expect(const S('hi').t('cl_denied'), contains('नियम'));
    });
  });
}
