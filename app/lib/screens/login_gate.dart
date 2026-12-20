import 'package:material_ui/material_ui.dart';

import '../cloud/cloud_service.dart';
import '../widgets/common.dart';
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
    final e = await AppScope.read(context).cloud.signIn();
    if (!mounted) return;
    if (e != null && e != 'cl_cancelled') setState(() => err = e);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final c = st.cloud;
    final Widget body;
    if (st.adult == null) {
      // पहली स्क्रीन: "क्या आप 18+ हैं?" (स्व-घोषणा) — दोनों उत्तर आगे login पर जाते हैं; "नहीं" पर चैट/दोस्ती बंद (AppState.isMinor)
      body = _AgeView(onYes: () => st.answerAdult(true), onNo: () => st.answerAdult(false));
    } else if (!c.available) {
      body = _Msg(icon: Icons.cloud_off_rounded, text: s.t('lg_unavailable'));
    } else if (c.restoring || _resolving) {
      body = Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3, color: C.lime)),
        const SizedBox(height: 16),
        Text(s.t('lg_restoring'), textAlign: TextAlign.center, style: ts(16, w: FontWeight.w700, c: C.text, h: 1.4)),
      ]);
    } else if (c.status == CloudStatus.needsUsername && err == null) {
      body = const UsernameSheet(inline: true);
    } else {
      body = _LoginView(err: err, busy: c.busy, onLogin: _login);
    }
    return Scaffold(
      key: const ValueKey('login_gate'),
      backgroundColor: C.bg,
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
                    child: GestureDetector(
                      onTap: () => st.setLang(l),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: st.lang == l ? C.lime : Colors.transparent,
                          border: Border.all(color: st.lang == l ? C.lime : C.line),
                        ),
                        child: Text(l == 'hi' ? 'हिं' : 'EN', style: ts(13.5, w: FontWeight.w800, c: st.lang == l ? C.bg : C.muted)),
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
          decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(20)),
          alignment: Alignment.center,
          child: const Text('OP', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 30, fontWeight: FontWeight.w700, color: C.bg, decoration: TextDecoration.none)),
        ),
      ),
      const SizedBox(height: 16),
      Text(s.t('lg_age_q'), textAlign: TextAlign.center, style: h1),
      const SizedBox(height: 8),
      Text(s.t('lg_age_s'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45)),
      const SizedBox(height: 18),
      PrimaryButton(key: const ValueKey('lg_age_yes'), label: s.t('lg_age_yes'), icon: Icons.check_rounded, onPressed: onYes),
      const SizedBox(height: 10),
      PrimaryButton(key: const ValueKey('lg_age_no'), label: s.t('lg_age_no'), outline: true, onPressed: onNo),
    ]);
  }
}

class _Msg extends StatelessWidget {
  const _Msg({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 44, color: C.muted),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: ts(15.5, c: C.text, h: 1.45)),
      ]);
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
          decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(20)),
          alignment: Alignment.center,
          child: const Text('OP', style: TextStyle(fontFamily: 'SpaceGrotesk', fontSize: 30, fontWeight: FontWeight.w700, color: C.bg, decoration: TextDecoration.none)),
        ),
      ),
      const SizedBox(height: 14),
      Text(s.t('lg_title'), textAlign: TextAlign.center, style: h1),
      const SizedBox(height: 8),
      Text(s.t('lg_sub'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.45)),
      const SizedBox(height: 14),
      for (final k in const ['lg_p1', 'lg_p2', 'lg_p3'])
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.check_rounded, size: 17, color: C.notes),
            const SizedBox(width: 8),
            Expanded(child: Text(s.t(k), style: ts(14, c: C.text, h: 1.35))),
          ]),
        ),
      const SizedBox(height: 12),
      PrimaryButton(
        key: const ValueKey('google_login'),
        label: s.t(err != null && err != 'cl_offline' ? 'lg_retry' : 'lg_btn'),
        icon: Icons.login_rounded,
        onPressed: busy ? null : onLogin,
      ),
      if (err != null) ...[
        const SizedBox(height: 10),
        Text(s.t(err!), key: const ValueKey('lg_err'), textAlign: TextAlign.center, style: ts(13.5, w: FontWeight.w700, c: C.yellowText, h: 1.4)),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.t(err == 'cl_offline' ? 'lg_need_net' : 'lg_fail_hint'), key: const ValueKey('lg_hint'), textAlign: TextAlign.center, style: tiny)),
      ],
    ]);
  }
}
