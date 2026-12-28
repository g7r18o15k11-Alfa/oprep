// खंड H (निदेशक, 20 दिसं 2026): Direct APK के प्रो-ताले — ताले की जाँचें और ताले-पन्ना (गेम-रूप)।
// नियम (फ़्री-प्रो दस्तावेज़ v1.2 भाग 4.1/4.3/6/10): बंद चीज़ छिपे नहीं (🔒 दिखे); ताला केवल छात्र के छूने पर; कोई
// अपने-आप पॉपअप/नकली जल्दबाज़ी नहीं। भुगतान का एक ही पन्ना: screens/pay_screen.dart (Razorpay; UPI + कोड का रास्ता 25 दिसं 2026 को हटा)।
// Play build: ताले लगते ही नहीं (ProAccess.enforced = false); फिर भी यह पन्ना कभी खुले तो केवल जानकारी।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../content/models.dart';
import '../core/ai_teacher_api.dart' show AitApi;
import '../core/l10n.dart' show S;
import '../core/payment.dart';
import '../core/premium.dart';
import '../core/pro_access.dart';
import '../core/razorpay_checkout.dart';
import '../core/trial.dart';
import '../engine/study_pick.dart';
import '../screens/notes.dart' show NotesScreen;
import '../screens/oneliners.dart' show OneLinersScreen;
import '../screens/pay_screen.dart' show PayDesk, PayScreen;
import 'common.dart';
import 'gfx/game.dart';

export '../core/pro_access.dart' show ProAccess;

/// true = आगे जाने दो। ताले बंद (Play build / स्विच बंद) या प्रो चालू हो तो सीधे true; नहीं तो ताले-पन्ना, सफल अनलॉक पर true।
Future<bool> ensurePremium(BuildContext context, {String Function(String lang)? what}) async {
  if (ProAccess.unlocked) return true;
  final ok = await Navigator.push<bool>(context, MaterialPageRoute<bool>(builder: (_) => PremiumScreen(what: what)));
  return ok == true;
}

/// पढ़ाई का चुनाव (टॉपिक / पूरा भाग / पूरा विषय) खुला है?
bool pickOpen(StudyPick p) => switch (p.scope) {
      PickScope.topic => p.topic == null || ProAccess.topicOpen(p.topic!),
      PickScope.chapter => p.chapter == null ? ProAccess.subjectOpen(p.subject) : ProAccess.chapterOpen(p.chapter!),
      PickScope.subject => ProAccess.subjectOpen(p.subject),
    };

String Function(String) pickName(StudyPick p) => (lang) => switch (p.scope) {
      PickScope.topic => p.topic?.name(lang) ?? p.subject.name(lang),
      PickScope.chapter => p.chapter?.name(lang) ?? p.subject.name(lang),
      PickScope.subject => p.subject.name(lang),
    };

/// चुनाव बंद हो तो ताले-पन्ना; true = आगे जाओ
Future<bool> ensurePickOpen(BuildContext context, StudyPick p) async => pickOpen(p) || await ensurePremium(context, what: pickName(p));

/// page() का द्वार (main.dart में `pageGuard = proPageGuard`): बंद टॉपिक के नोट्स/वन-लाइनर की जगह ताले-पन्ना —
/// ऐप में कहीं से भी (पढ़ाई टैब, आज, खोज, अगला टॉपिक, दोस्त का भेजा नोट…) खुले, एक ही जाँच।
Widget? proPageGuard(Widget w) {
  if (ProAccess.unlocked) return null;
  if (w is NotesScreen) {
    final t = w.topic;
    return ProAccess.topicOpen(t) ? null : PremiumScreen(what: t.name, then: w);
  }
  if (w is OneLinersScreen) {
    final t = w.topic, c = w.chapter, s = w.subject;
    final open = t != null ? ProAccess.topicOpen(t) : (c != null ? ProAccess.chapterOpen(c) : ProAccess.subjectOpen(s));
    if (open) return null;
    return PremiumScreen(what: (l) => t?.name(l) ?? c?.name(l) ?? s.name(l), then: w);
  }
  return null;
}

/// सूची में बंद चीज़ का छोटा सुनहरा 🔒 PRO (छिपाना नहीं — भाग 4.1)
class ProLockTag extends StatelessWidget {
  const ProLockTag({super.key, this.size = 11});
  final double size;
  @override
  Widget build(BuildContext context) => OpTag('PRO', fg: G.gold1, icon: Icons.lock_rounded, size: size);
}

/// पढ़ाई के बटनों के ऊपर पतली सुनहरी पट्टी: "🔒 PRO में · पहले 2 टॉपिक मुफ़्त" — छूने पर ताले-पन्ना
class ProLockStrip extends StatelessWidget {
  const ProLockStrip({super.key, this.what});
  final String Function(String lang)? what;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return GameStrip(
      key: const ValueKey('prl_strip'),
      color: G.gold2,
      height: Plain.h(38),
      tilt: false,
      lead: const Icon(Icons.lock_rounded, size: 18, color: G.gold1),
      title: s.f('prl_strip', {'n': kFreeTopicsPerSubject}),
      trailing: const StripGo(color: G.gold2, label: 'PRO ▶'),
      onTap: () => ensurePremium(context, what: what),
    );
  }
}

/// "24 जनवरी" (आख़िरी मुफ़्त दिन)
String trialDate(S s) => '${Trial.instance.lastDay.day} ${s.t('mo_${Trial.instance.lastDay.month}')}';

/// पहला महीना: "सब कुछ फ़्री · 24 दिन बाकी" — असली तारीख़ के साथ; आख़िरी 7 दिन नारंगी, आख़िरी 2 दिन लाल; ख़त्म होने के बाद
/// 3 दिन "प्रगति सुरक्षित है", फिर ग़ायब। स्विच बंद / Play / PRO = कुछ नहीं (शून्य ऊँचाई)। अपने-आप कोई पॉपअप नहीं।
class TrialStrip extends StatelessWidget {
  const TrialStrip({super.key, this.padding = EdgeInsets.zero, this.slim = false});

  /// "आज" पन्ने पर एक ही पतली पंक्ति (तारीख़ PRO पन्ने पर)
  final bool slim;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Trial.instance,
        builder: (context, _) {
          final tr = Trial.instance;
          if (ProAccess.enforced && Premium.instance.needNet) {
            final s = AppScope.of(context).s;
            return Padding(
              padding: padding,
              child: GameStrip(
                key: const ValueKey('pro_net'),
                color: G.orange,
                height: Plain.h(48),
                tilt: false,
                titleLines: 2,
                lead: Icon(Icons.wifi_rounded, size: 20, color: G.lift(G.orange, .4)),
                title: s.t('pro_net'),
                sub: s.t('pro_net_s'),
                trailing: StripGo(color: G.gold2, label: s.t('tri_net_go')),
                onTap: () => Premium.instance.refresh?.call(),
              ),
            );
          }
          if (!tr.on || !ProAccess.enforced || ProAccess.paid || tr.daysLeft < -Trial.endedNoticeDays) return const SizedBox.shrink();
          final s = AppScope.of(context).s;
          final left = tr.daysLeft, over = left < 0;
          if (tr.needNet) {
            return Padding(
              padding: padding,
              child: GameStrip(
                key: const ValueKey('trial_net'),
                color: G.orange,
                height: Plain.h(48),
                tilt: false,
                titleLines: 2,
                lead: Icon(Icons.wifi_rounded, size: 20, color: G.lift(G.orange, .4)),
                title: s.t('tri_net'),
                sub: s.t('tri_net_s'),
                trailing: StripGo(color: G.gold2, label: s.t('tri_net_go')),
                onTap: () => tr.sync(null, force: true),
              ),
            );
          }
          final color = over ? G.gold2 : (left <= 1 ? G.red : (left <= 7 ? G.orange : G.green));
          return Padding(
            padding: padding,
            child: GameStrip(
              key: const ValueKey('trial_strip'),
              color: color,
              height: slim ? 34 : 48,
              tilt: false,
              titleLines: slim ? 1 : 2,
              lead: Icon(over ? Icons.verified_user_rounded : Icons.lock_open_rounded, size: 20, color: G.lift(color, .4)),
              title: over ? s.t('tri_over') : (left == 0 ? s.t('tri_last') : s.f('tri_left', {'n': left})),
              sub: slim ? null : over ? s.t('tri_over_s') : s.f('tri_until', {'d': trialDate(s)}),
              trailing: const StripGo(color: G.gold2, label: 'PRO ▶'),
              onTap: () => Navigator.push(context, MaterialPageRoute<bool>(builder: (_) => const PremiumScreen())),
            ),
          );
        },
      );
}

/// टॉपिक-सूची की पंक्ति पर: बंद हो तो 🔒 PRO
bool topicShowsLock(Topic t) => !ProAccess.topicOpen(t);

// ---------------------------------------------------------------------------------------------- ताले-पन्ना

/// ताले, साइड पैनल और फ़्री-महीने की पट्टी से खुलने वाला पन्ना = एक मानक भुगतान पन्ना ([PayScreen])। Play में केवल जानकारी।
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key, this.what, this.then, this.rzp});

  /// किस चीज़ पर ताला (टॉपिक/भाग/खेल का नाम) — null = सामान्य
  final String Function(String lang)? what;

  /// सफल अनलॉक पर यह पन्ना खुले (नहीं तो pop(true))
  final Widget? then;

  /// Razorpay बहाव (टेस्ट नक़ली रिले/checkout देते हैं; null = असली)
  final RazorpayPay? rzp;
  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen> {
  PayDesk? _desk;

  @override
  void dispose() {
    _desk?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: const ValueKey('pro_lock_screen'),
        child: PayScreen(
          desk: _desk ??= openPayDesk(context, rzp: widget.rzp),
          what: widget.what,
          onPro: () => widget.then != null ? Navigator.pushReplacement(context, page(widget.then!)) : Navigator.pop(context, true),
        ),
      );
}

PayDesk openPayDesk(BuildContext context, {RazorpayPay? rzp, AitApi? ait}) {
  final prefs = AppScope.read(context).store.prefs, id = Premium.instance.appId;
  return PayDesk(
    pay: rzp ?? RazorpayPay(prefs: prefs, appId: id, checkout: openRazorpayCheckout, apply: Premium.instance.apply),
    ait: ait ?? AitApi(prefs: prefs, appId: id),
  );
}
