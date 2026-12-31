import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/flavor.dart';
import '../cloud/cloud_service.dart';
import '../core/pro_access.dart';
import '../core/trial.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import 'cloud_ui.dart' show UsernameSheet;

/// v0.5.2 (निदेशक, 19 दिसं): ऐप खुलते ही सबसे पहले Google (Gmail) login — **अनिवार्य**, "छोड़ें" का कोई रास्ता नहीं।
/// बिना login ऐप की कोई सुविधा नहीं। login के बाद उस खाते की सारी जानकारी और प्रगति (प्रोफ़ाइल, परीक्षा, सेटिंग, सिक्के, पढ़ाई,
/// उत्तर, खेल…) इस फ़ोन पर बहाल होती है — चाहे पहले Play वाले बिल्ड पर हो या सीधे APK पर।
/// पहले से login किया खाता ऑफ़लाइन भी चलता रहता है (गेट तभी दिखता है जब login है ही नहीं)।
/// OPrepApp के `builder` में पूरे Navigator की जगह लगता है ([CloudService.gateOpen] बंद हो तो) — इसलिए अंदर के पन्ने खुले हों
/// तब भी (जैसे logout पर) बीच में कोई पन्ना नहीं बचता।
class LoginGate extends StatefulWidget {
  const LoginGate({super.key});
  @override
  State<LoginGate> createState() => LoginGateState();
}

class LoginGateState extends State<LoginGate> {
  String? err;
  bool _resolving = false;

  @override
  void initState() {
    super.initState();
    // ऐप पहले से Google में login है पर इस फ़ोन में खाते की जानकारी नहीं (डेटा मिटा/नया इंस्टॉल): खाता खोजकर बहाल करें
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = AppScope.read(context).cloud;
      if (c.available && c.status == CloudStatus.needsUsername && c.username == null && c.uid != null) _resolve();
    });
  }

  Future<void> _resolve() async {
    setState(() {
      err = null;
      _resolving = true;
    });
    final e = await AppScope.read(context).cloud.resolveAccount();
    if (mounted) {
      setState(() {
        err = e;
        _resolving = false;
      });
    }
  }

  Future<void> _login() async {
    setState(() => err = null);
    // गेट पर जो भाषा दिख रही है वही छात्र की चुनी भाषा (खाते की पुरानी भाषा इसे न बदले)
    final st = AppScope.read(context);
    st.setLang(st.lang);
    final e = await st.cloud.signIn();
    if (!mounted) return;
    if (e != null && e != 'cl_cancelled') setState(() => err = e);
  }

  /// इस फ़ोन में दूसरे खाते की पढ़ाई रखी है: उसी खाते से लॉगिन
  Future<void> _sameAccount() async {
    final c = AppScope.read(context).cloud;
    await c.auth?.signOut();
    if (mounted) await _login();
  }

  /// Play, खाते की जन्मतिथि 18 से कम: पढ़ाई खाते में सहेजकर बाहर, ताकि दूसरे खाते से login हो सके
  Future<void> _otherAccount() async {
    setState(() => err = null);
    final st = AppScope.read(context);
    final e = await st.cloud.signOut(wipe: true);
    if (e == null) st.askAdultAgain(); // नया छात्र अपनी आयु ख़ुद बताए
    if (mounted) setState(() => err = e);
  }

  Future<void> _dropHeld() async {
    setState(() {
      err = null;
      _resolving = true;
    });
    final e = await AppScope.read(context).cloud.dropHeld();
    if (mounted) {
      setState(() {
        err = e;
        _resolving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.cloud;
    final Widget body;
    if (!Flavor.isDirect && st.isMinor) {
      // Play वाला रूप केवल 18+ (निदेशक, 28 दिसं 2026): यहीं रुकता है, login भी नहीं
      body = _AgeStopView(byDob: st.profile.ageOn(st.now) != null, signedIn: c.uid != null, busy: c.busy, onAgain: st.askAdultAgain, err: err, onOther: _otherAccount);
    } else if (st.adult == null) {
      // पहली स्क्रीन: "क्या आप 18+ हैं?" (स्व-घोषणा) — दोनों उत्तर आगे login पर जाते हैं; "नहीं" पर चैट/दोस्ती बंद (AppState.isMinor)
      body = _AgeView(onYes: () => st.answerAdult(true), onNo: () => st.answerAdult(false));
    } else if (!c.available) {
      // Firebase ही शुरू न हुआ (बिल्ड में google-services.json नहीं — CI इसे रोकता है): दोबारा दबाने से कुछ नहीं बदलता, इसलिए साफ़ संदेश
      body = _Msg(key: const ValueKey('lg_unavailable'), icon: Icons.cloud_off_rounded, text: s.t('lg_unavailable'));
    } else if (c.restoring || _resolving) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: C.lime)),
        const SizedBox(height: 16),
        Text(s.t('lg_restoring'), textAlign: TextAlign.center, style: ts(16, w: FontWeight.w700, c: C.text, h: 1.4)),
      ]);
    } else if (err == 'lg_held') {
      body = _HeldView(safe: c.heldSafe, busy: c.busy, onSame: _sameAccount, onDrop: _dropHeld);
    } else if (c.movedAway) {
      body = _MovedView(err: err, busy: c.busy, onLogin: _login);
    } else if (c.status == CloudStatus.needsUsername && err == null) {
      body = const UsernameSheet(inline: true);
    } else {
      body = _LoginView(err: err, busy: c.busy, onLogin: _login);
    }
    return Scaffold(
      key: const ValueKey('login_gate'),
      backgroundColor: C.page,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final l in const ['hi', 'en'])
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: OpGesture(
                      onTap: () => st.setLang(l),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: st.lang == l ? C.lime : Colors.transparent,
                          border: Border.all(color: st.lang == l ? C.lime : C.line),
                        ),
                        child: Text(l == 'hi' ? 'हिंदी' : 'English', style: ts(13.5, w: FontWeight.w800, c: st.lang == l ? C.onAccent : C.muted.pg)),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(22, 8, 22, 24), child: body))),
        ]),
      ),
    );
  }
}

class _AgeView extends StatelessWidget {
  const _AgeView({required this.onYes, required this.onNo});
  final VoidCallback onYes, onNo;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: const ShapeDecoration(shape: ChamferShape(cut: 14), color: C.lime),
          alignment: Alignment.center,
          child: const Text('OP', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 30, fontWeight: FontWeight.w700, color: C.onAccent, decoration: TextDecoration.none)),
        ),
      ),
      const SizedBox(height: 16),
      Text(s.t('lg_age_q'), textAlign: TextAlign.center, style: h1.pg),
      const SizedBox(height: 8),
      Text(s.t(Flavor.isDirect ? 'lg_age_s' : 'lg_age_s_p'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45).pg),
      const SizedBox(height: 18),
      PrimaryBtn(s.t('lg_age_yes'), key: const ValueKey('lg_age_yes'), icon: Icons.check_rounded, color: Plain.on ? Plain.green : C.lime, onPressed: onYes),
      const SizedBox(height: 10),
      OpBtn(key: const ValueKey('lg_age_no'), label: s.t('lg_age_no'), kind: OpBtnKind.dark, height: 44, onTap: onNo),
    ]);
  }
}

/// 18 से कम (Play): ऐप यहीं रुकता है। उत्तर ग़लती से दबा हो तो सवाल फिर से; खाते की जन्मतिथि से रुका हो तो दूसरा खाता
class _AgeStopView extends StatelessWidget {
  const _AgeStopView({required this.byDob, required this.signedIn, required this.busy, required this.err, required this.onAgain, required this.onOther});
  final bool byDob, signedIn, busy;
  final String? err;
  final VoidCallback onAgain, onOther;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(key: const ValueKey('lg_age_stop'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Icon(Icons.lock_clock_rounded, size: 52, color: C.muted.pg),
      const SizedBox(height: 14),
      Text(s.t('lg_stop_t'), textAlign: TextAlign.center, style: h1.pg),
      const SizedBox(height: 8),
      Text(s.t(byDob && signedIn ? 'lg_stop_dob' : 'lg_stop_s'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45).pg),
      const SizedBox(height: 18),
      if (err != null)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.t(err!), textAlign: TextAlign.center, style: ts(14, w: FontWeight.w700, c: C.red.pg, h: 1.4))),
      if (!byDob || !signedIn)
        OpBtn(key: const ValueKey('lg_age_again'), label: s.t('lg_stop_again'), kind: OpBtnKind.dark, height: 44, onTap: onAgain)
      else
        OpBtn(key: const ValueKey('lg_age_other'), label: s.t('lg_stop_other'), kind: OpBtnKind.dark, height: 44, onTap: busy ? null : onOther),
    ]);
  }
}

class _Msg extends StatelessWidget {
  const _Msg({super.key, required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 44, color: C.muted.pg),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: ts(15.5, c: C.text, h: 1.45).pg),
      ]);
}

/// गेट की विफलता का संकेत-पाठ (दूसरी पंक्ति): हर कारण पर छात्र क्या करे। "छोड़ें" नहीं (login अनिवार्य), पर हर हाल में
/// बटन फिर से दबाया जा सकता है — कोई अंतहीन चक्र/ख़ाली पन्ना नहीं (login_gate_test)
String loginHintKey(String err) => switch (err) {
      'cl_offline' => 'lg_need_net',
      'lg_err_config' => 'lg_err_config_h',
      'lg_err_gms' => 'lg_err_gms_h',
      'lg_err_account' => 'lg_err_account_h',
      _ => 'lg_fail_hint',
    };

/// "यह फ़ोन → वह फ़ोन" का छोटा चित्र: पुराना धुँधला, चालू चमकता
class _TwoPhones extends StatelessWidget {
  const _TwoPhones();
  // चालू फ़ोन: सफ़ेद थीम में हरा
  static Color get _on => Plain.on ? Plain.green : C.lime.pg;
  Widget _phone(bool on) => Container(
        width: 50,
        height: 82,
        decoration: ShapeDecoration(
          shape: ChamferShape(cut: 9, side: BorderSide(color: on ? _on : C.line, width: on ? 2 : 1.4)),
          color: on ? _on.withValues(alpha: .14) : C.card,
        ),
        alignment: Alignment.center,
        child: Icon(on ? Icons.check_circle_rounded : Icons.lock_outline_rounded, size: on ? 26 : 22, color: on ? _on : C.muted),
      );

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _phone(false),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Icon(Icons.arrow_forward_rounded, size: 28, color: C.muted.pg)),
          _phone(true),
        ]),
      );
}

Widget _tick(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.check_rounded, size: 17, color: C.notes.pg),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: ts(14, c: C.text, h: 1.35).pg)),
      ]),
    );

/// निदेशक, 27 दिसं 2026: "एक फ़ोन में लॉगिन होते ही दूसरे से लॉगआउट"। क्यों बाहर हुए, कुछ नहीं मिटा, और यहाँ कैसे चलाएँ
class _MovedView extends StatelessWidget {
  const _MovedView({required this.err, required this.busy, required this.onLogin});
  final String? err;
  final bool busy;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(key: const ValueKey('lg_moved'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _TwoPhones(),
      const SizedBox(height: 18),
      Text(s.t('mv_t'), textAlign: TextAlign.center, style: h1.pg),
      const SizedBox(height: 8),
      Text(s.t('mv_s'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45).pg),
      const SizedBox(height: 16),
      _tick(s.t('mv_p1')),
      if (ProAccess.enforced) _tick(s.t('mv_p2')),
      _tick(s.t('mv_p3')),
      const SizedBox(height: 12),
      PrimaryButton(key: const ValueKey('google_login'), label: s.t('mv_btn'), icon: Icons.login_rounded, onPressed: busy ? null : onLogin),
      const SizedBox(height: 10),
      if (err != null) ...[
        Text(s.t(err == 'cl_offline' ? 'lg_err_offline' : err!), key: const ValueKey('lg_err'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: C.yellowText, h: 1.4).pg),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t(loginHintKey(err!)), key: const ValueKey('lg_hint'), textAlign: TextAlign.center, style: tiny.pg)),
      ] else
        Text(s.t('mv_safe'), textAlign: TextAlign.center, style: tiny.pg),
    ]);
  }
}

/// इस फ़ोन में पिछले खाते की पढ़ाई रखी है और छात्र ने दूसरा Google खाता चुना: बिना पूछे न मिलाना, न मिटाना
class _HeldView extends StatelessWidget {
  const _HeldView({required this.safe, required this.busy, required this.onSame, required this.onDrop});
  final bool safe, busy;
  final VoidCallback onSame, onDrop;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Column(key: const ValueKey('lg_held'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Icon(Icons.manage_accounts_rounded, size: 52, color: Plain.on ? Plain.red : (Duo.golden ? C.gold.pg : C.lime)),
      const SizedBox(height: 12),
      Text(s.t('hd_t'), textAlign: TextAlign.center, style: h1.pg),
      const SizedBox(height: 8),
      Text(s.t(safe ? 'hd_s' : 'hd_s_bad'), textAlign: TextAlign.center, style: ts(14.5, c: safe ? C.muted : C.yellowText, h: 1.45).pg),
      const SizedBox(height: 18),
      PrimaryButton(key: const ValueKey('hd_same'), label: s.t('hd_same'), icon: Icons.login_rounded, onPressed: busy ? null : onSame),
      const SizedBox(height: 10),
      OpBtn(key: const ValueKey('hd_drop'), label: s.t('hd_drop'), kind: OpBtnKind.dark, height: 44, onTap: busy ? null : onDrop),
    ]);
  }
}

class _LoginView extends StatelessWidget {
  const _LoginView({required this.err, required this.busy, required this.onLogin});
  final String? err;
  final bool busy;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: const ShapeDecoration(shape: ChamferShape(cut: 14), color: C.lime),
          alignment: Alignment.center,
          child: const Text('OP', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 30, fontWeight: FontWeight.w700, color: C.onAccent, decoration: TextDecoration.none)),
        ),
      ),
      const SizedBox(height: 14),
      Text(s.t('lg_title'), textAlign: TextAlign.center, style: h1.pg),
      const SizedBox(height: 8),
      Text(s.t('lg_sub'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45).pg),
      const SizedBox(height: 14),
      for (final k in ['lg_p1', if (Flavor.isDirect) 'lg_p2', 'lg_p4', 'lg_p3', if (ProAccess.enforced && Trial.instance.on) 'tri_lg'])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.check_rounded, size: 17, color: C.notes.pg),
            const SizedBox(width: 8),
            Expanded(child: Text(s.f(k, {'n': kTrialDays}), style: ts(14, c: C.text, h: 1.35).pg)),
          ]),
        ),
      const SizedBox(height: 12),
      PrimaryButton(
        key: const ValueKey('google_login'),
        label: s.t(err != null && err != 'cl_offline' ? 'lg_retry' : 'lg_btn'),
        icon: Icons.login_rounded,
        onPressed: busy ? null : onLogin,
      ),
      const SizedBox(height: 8),
      // Play की UGC नीति: चैट/सवाल-जवाब से पहले शर्तें मानना साफ़ दिखे
      Text(s.t('lg_accept'), key: const ValueKey('lg_accept'), textAlign: TextAlign.center, style: tiny.pg),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final (k, t, u) in [('lg_terms', 'lg_n_terms', termsUrl), ('lg_priv', 'lg_n_priv', privacyUrl)])
          TextButton(
            key: ValueKey(k),
            onPressed: () => openLink(context, u),
            child: Text(s.t(t), style: ts(13, w: FontWeight.w800, c: C.gold).pg.copyWith(decoration: TextDecoration.underline)),
          ),
      ]),
      if (err != null) ...[
        const SizedBox(height: 10),
        Text(s.t(err == 'cl_offline' ? 'lg_err_offline' : err!), key: const ValueKey('lg_err'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: C.yellowText, h: 1.4).pg),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t(loginHintKey(err!)), key: const ValueKey('lg_hint'), textAlign: TextAlign.center, style: tiny.pg)),
      ],
    ]);
  }
}
