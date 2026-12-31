// v0.3.4 रिकॉर्डिंग का पूरा रास्ता (निदेशक: "app viral tab hoga jab user share karne ko utawle hon")।
//  खेल: start-screen का "रिकॉर्ड करें" / पहले 3 खेलों पर popup (+ बड़ी उपलब्धि के बाद वाला खेल) → (पहली बार समझाने वाला
//  पन्ना) → customise sheet (सब पहले से चुना) → Android की अनुमति → intro (2 s) → खेल → outro (3.6 s) → अपने-आप रुककर
//  सहेजना → शेयर-स्क्रीन (WhatsApp / Instagram / YouTube Shorts / और ऐप्स, कैप्शन copy)।
//  ऐप-वीडियो ("वीडियो बनाएँ"): वही sheet (ऐप वाला रूप) → intro → कहीं भी घूमें (खिसकाने लायक controller, स्पर्श-घेरे)
//  → "बंद करें" → CTA outro → शेयर-स्क्रीन। promo सिर्फ़ allowlist वाले खाते पर।
import 'package:oprep_style/plain.dart';
import '../cloud/photo_service.dart' show PhotoPolicy;
import '../core/safe_notifier.dart';
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_arcade/oprep_arcade.dart' show ArcadePlayInfo, ArcadePlaySummary, ArcadeRecordHooks;
import 'package:share_plus/share_plus.dart' show XFile;

import '../core/app_state.dart';
import '../core/promo.dart';
import '../core/record_prefs.dart';
import '../core/recorder.dart';
import '../engine/mission.dart' show lootShare, weekLootSteps;
import '../widgets/common.dart';
import '../widgets/rec_visuals.dart';
import '../widgets/record_layer.dart' show FaceCam;
import '../widgets/share_card.dart' show shareFiles;
import 'package:oprep_style/oprep_style.dart' show Duo, SlantBorder;

// ============================================================ सहेजी हुई पसंद + popup-गिनती

const _storeKey = 'oprep_rec_v2';

class RecordStore {
  RecordStore(this.st) {
    final j = st.store.read(_storeKey);
    prefs = RecordPrefs.fromJson((j?['p'] as Map?)?.cast<String, dynamic>());
    gate = PopupGate.fromJson((j?['g'] as Map?)?.cast<String, dynamic>());
    // v0.3.3 में समझाने वाला पन्ना देख चुके = फिर पूरा नहीं
    seen = j?['seen'] == true || st.store.read('oprep_rec_v1')?['seen'] == true;
  }
  final AppState st;
  late RecordPrefs prefs;
  late PopupGate gate;
  late bool seen;

  void save() => st.store.write(_storeKey, {'p': prefs.toJson(), 'g': gate.toJson(), 'seen': seen});
}

// ============================================================ सत्र (intro/outro/armed)

class RecordSession extends ChangeNotifier with SafeNotifier {
  static RecordSession instance = RecordSession();

  /// start-screen का बटन दबाकर sheet पूरी की = अगला खेल शुरू होते ही रिकॉर्डिंग
  bool armed = false;
  RecIntroData? intro;
  RecOutroData? outro;

  /// आख़िरी खेल का नतीजा (कैप्शन/शेयर)
  ArcadePlaySummary? lastSummary;
  bool finishing = false;

  /// चल रही (या अभी बनी) रिकॉर्डिंग में Coin Loot का मैच पूरा हुआ
  bool lootInVideo = false;

  /// Firestore config/promo.h (एक बार पढ़ा)
  static List<String>? remotePromo;

  void set({RecIntroData? intro, RecOutroData? outro, bool clearIntro = false, bool clearOutro = false}) {
    if (intro != null || clearIntro) this.intro = intro;
    if (outro != null || clearOutro) this.outro = outro;
    notifyListeners();
  }

  void arm(bool v) {
    armed = v;
    notifyListeners();
  }

  /// v0.3.7: रिकॉर्डिंग-शीट में चुनी प्रश्न-गिनती (10 · 20 · कस्टम) — खेल का शुरू-पन्ना और राउंड यही लेते हैं।
  /// null = कुछ नहीं चुना (शीट नहीं दिखी / गिनती वाला खेल नहीं)।
  static final questionCount = ValueNotifier<int?>(null);

  /// टेस्ट: इंतज़ार छोटा
  static Duration introWait = introDuration + const Duration(milliseconds: 150);
  static Duration Function(RecOutroData d) outroWait = (d) => outroDuration(d) + const Duration(milliseconds: 200);
}

RecordingController get _rc => RecordingController.instance;

/// promo-खाता? (constant + config/promo; पढ़ना असफल = सिर्फ़ constant)
Future<bool> promoForCurrentUser(AppState st) async {
  final email = st.cloud.email;
  if (email == null) return false;
  if (RecordSession.remotePromo == null && st.cloud.signedIn && st.cloud.store != null) {
    try {
      final d = await st.cloud.store!.get('config/promo').timeout(const Duration(seconds: 4));
      RecordSession.remotePromo = remotePromoHashes(d);
    } catch (_) {
      RecordSession.remotePromo = const [];
    }
  }
  return promoAllowed(email, remote: RecordSession.remotePromo);
}

// ============================================================ popup

enum PopupChoice { record, play, never }

Future<PopupChoice?> showRecordPopup(BuildContext context, {bool big = false}) => showDialog<PopupChoice>(
      context: context,
      barrierDismissible: true,
      builder: (c) => RecordPopup(big: big),
    );

class RecordPopup extends StatelessWidget {
  const RecordPopup({super.key, this.big = false});
  final bool big;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return Dialog(
      key: const ValueKey('rec_popup'),
      backgroundColor: const Duo(0xFF121826, 0xFFFFFDF6, 0xFFFFFFFF),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22),
      shape: const ChamferBorder(cut: 16, gradient: OpLinear(colors: [Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8)]), width: 1.8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (big)
            Container(
              key: const ValueKey('rec_popup_big'),
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(gradient: const OpLinear(colors: [Duo(0xFFD99A1E, 0xFFD99A1E, 0xFF1457B8), Duo(0xFFF5C451, 0xFFF5C451, 0xFF1457B8), Duo(0xFFFFE6A3, 0xFFFFE6A3, 0xFF1457B8)]), borderRadius: opRadius(10)),
              child: Row(children: [
                const Icon(Icons.emoji_events_rounded, color: Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF)),
                const SizedBox(width: 8),
                Expanded(child: Text(s.t('rp_big'), style: ts(14.5, w: FontWeight.w800, c: const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF), h: 1.3))),
              ]),
            ),
          const Center(child: _PulseCam(size: 46)),
          const SizedBox(height: 12),
          Text(s.t('rp_title'), textAlign: TextAlign.center, style: ts(19, w: FontWeight.w800, h: 1.3)),
          const SizedBox(height: 6),
          Text(s.t('rp_line'), textAlign: TextAlign.center, style: ts(14.5, c: C.muted, h: 1.4)),
          const SizedBox(height: 16),
          PrimaryBtn(s.t('rp_record'), key: const ValueKey('rp_record'), icon: Icons.videocam_rounded, color: const Duo(0xFFFF5A5A, 0xFFFF5A5A, 0xFFC62828), onPressed: () => Navigator.pop(context, PopupChoice.record)),
          const SizedBox(height: 8),
          TonalBtn(s.t('rp_play'), key: const ValueKey('rp_play'), color: C.muted, icon: Icons.play_arrow_rounded, onPressed: () => Navigator.pop(context, PopupChoice.play)),
          Center(
            child: TextButton(
              key: const ValueKey('rp_never'),
              onPressed: () => Navigator.pop(context, PopupChoice.never),
              child: Text(s.t('rp_never'), style: ts(13, c: C.faint, w: FontWeight.w700)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// धीरे धड़कता camcorder (start-screen बटन और popup)
class _PulseCam extends StatefulWidget {
  const _PulseCam({this.size = 22});
  final double size;
  static const color = Duo(0xFFFF5A5A, 0xFFFF5A5A, 0xFFC62828);
  @override
  State<_PulseCam> createState() => _PulseCamState();
}

class _PulseCamState extends State<_PulseCam> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GfxScope.still(context)) {
      _a.value = .5;
    } else if (!_a.isAnimating) {
      _a.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (c, child) => Container(
          padding: EdgeInsets.all(widget.size * .22),
          decoration: BoxDecoration(
            shape: BoxShape.circle, // oval-ok: स्पंदित कैमरा-चिह्न (बटन नहीं)
            color: _PulseCam.color.withValues(alpha: .14),
            boxShadow: [OpGlow(color: _PulseCam.color.withValues(alpha: .15 + .35 * _a.value), blurRadius: 6 + 12 * _a.value, spreadRadius: 1 + 2 * _a.value)],
          ),
          child: child,
        ),
        child: Icon(Icons.videocam_rounded, color: Duo.light ? const Color(0xFFC62828) : _PulseCam.color, size: widget.size),
      );
}

/// start-screen का "रिकॉर्ड करें" बटन (oprep_arcade के ArcadeScaffold actions में)
class RecordStartButton extends StatelessWidget {
  const RecordStartButton({super.key, this.info});
  final ArcadePlayInfo? info;
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context).s;
    return ListenableBuilder(
      listenable: Listenable.merge([_rc, RecordSession.instance]),
      builder: (context, _) {
        if (_rc.busy) return const SizedBox.shrink();
        final armed = RecordSession.instance.armed;
        // समीक्षा 08: सादा छोटा 🎥 (44×44, धूसर) — पन्ने का सबसे चमकीला बटन नहीं। लाल सिर्फ़ तब जब रिकॉर्डिंग
        // तैयार/चालू हो ("रिकॉर्डिंग तैयार"); रंग-नियम में लाल = ग़लती/ख़तरा/रिकॉर्डिंग।
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Semantics(
            button: true,
            label: s.t(armed ? 'rec_armed' : 'rec_btn'),
            excludeSemantics: true,
            child: Tooltip(
              message: s.t(armed ? 'rec_armed' : 'rec_btn'),
              child: InkWell(
                key: const ValueKey('rec_start_btn'),
                customBorder: const SlantBorder(slant: 7),
                onTap: () => armRecording(context, info: info),
                child: armed
                    ? Container(
                        constraints: BoxConstraints(minHeight: Plain.h(40)),
                        padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
                        decoration: const ShapeDecoration(
                          color: Duo(0xFFB91C1C, 0xFFB91C1C, 0xFFC02020),
                          shape: SlantBorder(slant: 7, side: BorderSide(color: Duo(0xFFFFD2D2, 0xFFBD0505, 0xFFC02020), width: 1.2)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.fiber_manual_record_rounded, color: Duo(0xFFFFFFFF, 0xFF14192E, 0xFFFFFFFF), size: 16),
                          const SizedBox(width: 5),
                          Text(s.t('rec_armed'), style: ts(13.5, w: FontWeight.w800, c: C.hi, h: 1.1)),
                        ]),
                      )
                    : SizedBox(
                        width: 44,
                        height: Plain.h(44),
                        child: Center(
                          child: Container(
                            width: 38,
                            height: Plain.h(38),
                            decoration: const ShapeDecoration(
                              color: Duo(0x1AFFFFFF, 0x1A14192E, 0x1A17212F),
                              shape: SlantBorder(slant: 7, side: BorderSide(color: C.line, width: 1.2)),
                            ),
                            child: Icon(Icons.videocam_outlined, color: C.muted.pg, size: 21),
                          ),
                        ),
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================ customise sheet

/// (पहली बार) समझाने वाला पन्ना → customise sheet। true = "रिकॉर्डिंग शुरू करें" दबाया (पसंद सहेजी गई)।
/// [info] (खेल) — गिनती वाला खेल हो (maxCount) तो शीट "कितने प्रश्न? 10 · 20 · कस्टम" भी दिखाती है।
///
/// v0.3.8 (निदेशक: MCQ-खिड़की समेत ज़्यादा-से-ज़्यादा 2 खिड़कियाँ): पहली बार की सुरक्षा-सलाह अब इसी शीट के ऊपर
/// (अलग पन्ना नहीं); गिनती MCQ-खिड़की पर ही चुनी जाती है।
Future<bool> prepareRecording(BuildContext context, RecMode mode, {ArcadePlayInfo? info}) async {
  final st = AppScope.read(context);
  final store = RecordStore(st);
  final firstTime = !store.seen;
  final promo = mode != RecMode.game && await promoForCurrentUser(st);
  final sdk = await _rc.port.sdk();
  final room = await _rc.port.longMinutes();
  if (!context.mounted) return false;
  final go = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => RecordSetupSheet(prefs: store.prefs, mode: mode, promoAllowed: promo, sdk: sdk, firstTime: firstTime, room: room),
  );
  if (go != true) return false;
  store.seen = true;
  // v0.3.8: एक ही रूप (सुनहरा) — थीम का चुनाव नहीं
  store.prefs.theme = RecTheme.gold;
  if (!promo) store.prefs.promo = false;
  store.save();
  _rc.prefs = store.prefs;
  _rc.cameraOn = store.prefs.face;
  _rc.micOn = store.prefs.mic;
  return true;
}

class RecordSetupSheet extends StatefulWidget {
  const RecordSetupSheet({super.key, required this.prefs, required this.mode, this.promoAllowed = false, this.sdk = 34, this.firstTime = false, this.room});
  final RecordPrefs prefs;
  final RecMode mode;
  final bool promoAllowed;
  final int sdk;

  /// पहली बार: ऊपर छोटी सुरक्षा-सलाह (पहले अलग पन्ना था)
  final bool firstTime;

  /// फ़ोन की जगह में लंबा वीडियो कितने मिनट का आएगा (null = पता नहीं)
  final int? room;
  @override
  State<RecordSetupSheet> createState() => _RecordSetupSheetState();
}

/// 27 दिसं 2026 (निदेशक): सबसे ऊपर दो बड़े चुनाव, "छोटी रील" या "लंबा वीडियो" (YouTube पर समझाने के लिए, समय-सीमा नहीं);
/// हर एक के नीचे केवल उसके काम के 3 चुनाव; पहचान, ज़िला, आवाज़ जैसी बाकी बातें "और सेटिंग" में।
/// v0.3.8 (निदेशक): "वीडियो रिकॉर्डिंग की सेटिंग" — सुनहरी पट्टी; सिर्फ़ "वीडियो में क्या दिखे" (पहचान, ज़िला, चेहरा +
/// उसका आकार, मेरी आवाज़) और आवाज़/संगीत। थीम, शुरू की पंक्ति, चेहरे के खाने का रंग/कोना और गिनती नहीं।
/// "रिकॉर्डिंग शुरू करें" = रिकॉर्डिंग और खेल साथ-साथ (और कोई खिड़की नहीं)।
class _RecordSetupSheetState extends State<RecordSetupSheet> {
  RecordPrefs get p => widget.prefs;
  bool get game => widget.mode == RecMode.game;
  bool _more = false;
  bool get _noRoom => p.long && widget.room != null && widget.room! < 2;

  @override
  void initState() {
    super.initState();
    // पहचान हमेशा एक चुनी रहती है: username या नाम (पुरानी "कुछ नहीं" पसंद → username)
    if (game) p.showName = true;
  }

  Widget _sub(String t, {IconData? icon}) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: Align(alignment: Alignment.centerLeft, child: GoldStrip(t, icon: icon, size: 14)),
      );

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final oldPhone = widget.sdk > 0 && widget.sdk < 29;
    final user = st.cloud.username ?? '';
    final name = st.profile.name.trim();
    final showWho = !p.promo || game;
    final who = recIdentity(realName: p.showRealName, name: name, username: user);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .9),
        child: Column(key: const ValueKey('rec_setup'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Align(alignment: Alignment.centerLeft, child: GoldStrip(s.t('t8_rs_title'), key: const ValueKey('rs_title'), icon: Icons.videocam_rounded, size: 17.5)),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(12, 0, 12, 10 + MediaQuery.viewInsetsOf(context).bottom),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (widget.firstTime)
                  InfoBox(
                    key: const ValueKey('rec_safety'),
                    tone: C.yellow,
                    margin: const EdgeInsets.only(top: 8),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.shield_rounded, color: C.yellowText, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(s.t('rec_safety'), style: ts(13.5, w: FontWeight.w700, c: C.yellowText, h: 1.4))),
                    ]),
                  ),
                if (widget.promoAllowed)
                  InfoBox(
                    tone: C.gold,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: SwitchRow(
                      key: const ValueKey('rs_promo'),
                      icon: Icons.campaign_rounded,
                      color: C.gold,
                      title: s.t('rs_promo'),
                      sub: s.t('rs_promo_s'),
                      value: p.promo,
                      onChanged: (v) => setState(() => p.promo = v),
                    ),
                  ),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final long in const [false, true]) ...[
                      if (long) const SizedBox(width: 8),
                      Expanded(
                        child: _TypeCard(
                          key: ValueKey(long ? 'rs_long' : 'rs_short'),
                          icon: long ? Icons.smart_display_rounded : Icons.bolt_rounded,
                          title: s.t(long ? 'rs_long' : (game ? 'rs_short' : 'rs_short_app')),
                          sub: s.t(long ? 'rs_long_s' : (game ? 'rs_short_s' : 'rs_short_app_s')),
                          selected: p.long == long,
                          onTap: () => setState(() => p.long = long),
                        ),
                      ),
                    ],
                  ]),
                ),
                if (p.long && widget.room != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      widget.room! < 2 ? s.t('rs_room_no') : s.f('rs_room', {'m': widget.room! > 300 ? '300+' : widget.room!}),
                      key: const ValueKey('rs_room'),
                      textAlign: TextAlign.center,
                      style: ts(13.5, w: FontWeight.w700, c: widget.room! < 10 ? C.redText : C.text, h: 1.35),
                    ),
                  ),
                // केवल इस प्रकार के काम के चुनाव
                SectionBox(
                  key: const ValueKey('rs_box_show'),
                  title: s.t('rs_show'),
                  icon: Icons.visibility_rounded,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SwitchRow(key: const ValueKey('rs_face'), icon: Icons.face_rounded, color: C.ol, title: s.t('rec_cam'), sub: s.t('t8_rs_face_s'), value: p.face, onChanged: (v) => setState(() => p.face = v)),
                    SwitchRow(key: const ValueKey('rs_mic'), icon: Icons.mic_rounded, color: C.ol, title: s.t('rec_mic'), sub: s.t('rec_mic_s'), value: p.mic, onChanged: (v) => setState(() => p.mic = v)),
                    if (p.long)
                      SwitchRow(key: const ValueKey('rs_clock'), icon: Icons.timer_rounded, color: C.ol, title: s.t('rs_clock'), sub: s.t('rs_clock_s'), value: p.longClock, onChanged: (v) => setState(() => p.longClock = v))
                    else if (game)
                      SwitchRow(key: const ValueKey('rs_music'), icon: Icons.music_note_rounded, color: C.ol, title: s.t('rs_music'), sub: s.t('rs_music_s'), value: p.music, onChanged: (v) => setState(() => p.music = v)),
                  ]),
                ),
                const SizedBox(height: 8),
                TonalBtn(s.t(_more ? 'rs_less' : 'rs_moreset'), key: const ValueKey('rs_moreset'), color: C.muted, icon: _more ? Icons.expand_less_rounded : Icons.tune_rounded, onPressed: () => setState(() => _more = !_more)),
                if (_more) SectionBox(
                  key: const ValueKey('rs_box_more'),
                  title: s.t('rs_moreset'),
                  icon: Icons.tune_rounded,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (!game && !p.promo)
                      SwitchRow(key: const ValueKey('rs_name'), icon: Icons.alternate_email_rounded, color: C.ol, title: s.t('rs_strip'), sub: s.t('rs_strip_s'), value: p.strip, onChanged: (v) => setState(() => p.strip = v)),
                    if (showWho && (game || p.strip)) ...[
                      _sub(s.t('t7_rs_who'), icon: Icons.badge_rounded),
                      // दोनों बटन बराबर (समीक्षा 06: एक दो पंक्ति, दूसरा एक)
                      IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          child: _Choice(
                            key: const ValueKey('rs_who_user'),
                            label: s.t('t7_rs_username'),
                            icon: Icons.alternate_email_rounded,
                            selected: !p.showRealName,
                            onTap: () => setState(() => p.showRealName = false),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _Choice(
                            key: const ValueKey('rs_who_name'),
                            label: s.t('t7_rs_realname'),
                            icon: Icons.person_rounded,
                            selected: p.showRealName,
                            onTap: () => setState(() => p.showRealName = true),
                          ),
                        ),
                      ])),
                      const SizedBox(height: 8),
                      InfoBox(
                        key: const ValueKey('rs_who_preview'),
                        tone: p.showRealName && name.isNotEmpty ? C.medium : null,
                        child: Text(
                          p.showRealName && name.isEmpty
                              ? s.t('t7_rs_noname')
                              : (p.showRealName ? s.f('t7_rs_realname_s', {'n': who}) : (who.isEmpty ? s.t('t7_rs_nouser') : s.f('t7_rs_username_s', {'u': who}))),
                          style: ts(13.5, w: FontWeight.w700, c: C.text, h: 1.4),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (game)
                      SwitchRow(key: const ValueKey('rs_district'), icon: Icons.place_rounded, color: C.ol, title: s.t('rs_district'), sub: s.t('rs_district_s'), value: p.showDistrict, onChanged: (v) => setState(() => p.showDistrict = v)),
                    SwitchRow(
                      key: const ValueKey('rs_game_snd'),
                      icon: Icons.graphic_eq_rounded,
                      color: C.ol,
                      title: s.t(game ? 'rs_game_snd' : 'rs_app_snd'),
                      sub: s.t(oldPhone ? 'rs_game_snd_old' : 'rs_game_snd_s'),
                      value: p.gameSounds && !oldPhone,
                      onChanged: oldPhone ? null : (v) => setState(() => p.gameSounds = v),
                    ),
                    if (!game)
                      SwitchRow(key: const ValueKey('rs_touch'), icon: Icons.touch_app_rounded, color: C.ol, title: s.t('rs_touch'), sub: s.t('rs_touch_s'), value: p.touches, onChanged: (v) => setState(() => p.touches = v)),
                  ]),
                ),
                const SizedBox(height: 10),
                InfoBox(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.lock_rounded, size: 18, color: C.text),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.t(game ? 'rs_where' : 'rs_where_app'), style: ts(13, c: C.text, h: 1.45))),
                  ]),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: PrimaryBtn(s.t('rec_go'), key: const ValueKey('rec_go'), icon: Icons.fiber_manual_record_rounded, color: const Duo(0xFFFF5A5A, 0xFFFF5A5A, 0xFFC62828), onPressed: _noRoom ? null : () => Navigator.pop(context, true)),
          ),
        ]),
      ),
    );
  }
}

/// रिकॉर्डिंग के प्रकार का बड़ा बटन: नाम + एक पंक्ति में किस काम का; चुना = सुनहरा
class _TypeCard extends StatelessWidget {
  const _TypeCard({super.key, required this.icon, required this.title, required this.sub, required this.selected, required this.onTap});
  final IconData icon;
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : C.text;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $sub',
      excludeSemantics: true,
      child: Material(
        color: selected ? const Duo(0xFFFFB300, 0xFFFFB300, 0xFF1457B8) : C.fieldFill,
        shape: SlantBorder(slant: 9, side: BorderSide(color: selected ? C.goldLight : C.fieldLine, width: selected ? 2 : 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(selected ? Icons.check_circle_rounded : icon, size: 24, color: selected ? fg : C.gold),
              const SizedBox(height: 4),
              Text(title, style: ts(16, w: FontWeight.w800, c: fg, h: 1.2)),
              const SizedBox(height: 3),
              Text(sub, style: ts(12.5, w: FontWeight.w600, c: selected ? fg : C.muted, h: 1.35)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// एक चुनाव-बटन (segmented का खाना): चुना = सुनहरा भराव + ✓, बाकी = साफ़ किनारा; ऊँचाई ≥ 50
class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? const Duo(0xFF1A1205, 0xFF1A1205, 0xFFFFFFFF) : C.text;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? const Duo(0xFFFFB300, 0xFFFFB300, 0xFF1457B8) : C.fieldFill,
        shape: RoundedRectangleBorder(borderRadius: opRadius(12), side: BorderSide(color: selected ? C.goldLight : C.fieldLine, width: selected ? 2 : 1.4)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: Plain.h(50)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (selected) Icon(Icons.check_circle_rounded, size: 19, color: fg) else if (icon != null) Icon(icon, size: 18, color: C.muted),
                if (selected || icon != null) const SizedBox(width: 7),
                Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: ts(14.5, w: FontWeight.w800, c: fg, h: 1.2))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================ शुरू / intro / outro / बंद

RecIntroData _introData(AppState st, RecMode mode, ArcadePlayInfo? info) {
  final p = _rc.prefs;
  final s = st.s;
  final user = st.cloud.username ?? '';
  final game = mode == RecMode.game;
  return RecIntroData(
    mode: mode,
    theme: p.theme,
    username: mode == RecMode.promo ? '' : ((game ? p.showName : true) ? user : ''),
    name: mode == RecMode.promo || (game && !p.showName) || !p.showRealName ? '' : st.profile.name.trim(),
    place: game && p.showDistrict ? placeLine(s, st.profile.district ?? '', st.profile.domicile) : '',
    examGame: game ? examGameLine(st.examName(st.exam), info?.title(st.lang) ?? '') : '',
    line: p.line(s, st.exam),
    level: st.coins.levelIndex,
    equipped: st.coins.equippedSet.toList(),
    // वीडियो बाहर जाता है: फ़ोटो केवल 18+ की, और तभी जब पहचान दिखाना चुना हो
    photo: PhotoPolicy.adult(st) && mode != RecMode.promo && (!game || p.showName),
  );
}

/// अनुमतियाँ → कैमरा → Android की अनुमति → intro। false = शुरू नहीं हुई (कारण toast में)
Future<bool> beginRecording(BuildContext context, {required RecMode mode, ArcadePlayInfo? info}) async {
  final st = AppScope.read(context);
  final s = st.s;
  final p = _rc.prefs;
  final rc = _rc;
  await rc.askPermissions(gameAudio: p.gameSounds);
  if (rc.cameraOn && !await FaceCam.instance.open()) {
    rc.cameraOn = false;
    if (context.mounted) toast(context, s.t('rec_cam_busy'));
  }
  rc.bubble = p.facePos == null ? null : Offset(p.facePos!.$1, p.facePos!.$2);
  RecordSession.instance
    ..lastSummary = null
    ..lootInVideo = false;
  final ok = await rc.start(mode: mode, gameAudio: p.gameSounds, long: p.long);
  if (!ok) {
    await FaceCam.instance.close();
    if (context.mounted && rc.error != null) toast(context, s.t(rc.error!));
    return false;
  }
  final ses = RecordSession.instance;
  ses.set(intro: _introData(st, mode, info));
  rc.setPhase(RecPhase.intro);
  await Future<void>.delayed(RecordSession.introWait);
  ses.set(clearIntro: true);
  if (rc.recording) rc.setPhase(RecPhase.live);
  return rc.recording;
}

/// outro दिखाकर रोकें (खेल ख़त्म या "बंद करें")
Future<void> finishWithOutro({ArcadePlaySummary? summary}) async {
  final rc = _rc;
  final ses = RecordSession.instance;
  if (!rc.recording || ses.finishing) return;
  // लाइव मैच / चुनौती / टेस्ट चल रहा है: वहाँ घड़ी नहीं रुकती, इसलिए अंत का पर्दा प्रश्न न ढके; तुरंत रोककर सहेजें
  if (summary == null && rc.shareHeld) return rc.stop();
  ses.finishing = true;
  if (summary == null) rc.freeze.value++; // "बंद करें" छूते ही खेल रुके (outro चलते समय प्रश्न न भागे)
  try {
    if (rc.paused) await rc.resume();
    final d = RecOutroData(
      mode: rc.mode,
      theme: rc.prefs.theme,
      points: summary?.points,
      correct: summary?.correct,
      total: summary?.answered,
      seconds: summary?.seconds,
      bestStreak: summary?.bestStreak,
    );
    ses.set(outro: d);
    rc.setPhase(RecPhase.outro);
    await Future<void>.delayed(RecordSession.outroWait(d));
    ses.set(clearOutro: true);
    await rc.stop(reason: summary == null ? 'user' : 'end');
  } finally {
    ses.finishing = false;
  }
}

/// start-screen बटन: sheet पूरी → अगला खेल शुरू होते ही रिकॉर्डिंग
Future<void> armRecording(BuildContext context, {ArcadePlayInfo? info}) async {
  if (_rc.busy) return;
  final s = AppScope.read(context).s;
  if (RecordingController.blocked) {
    toast(context, s.t('rec_err_blocked'));
    return;
  }
  if (await prepareRecording(context, RecMode.game, info: info)) {
    RecordSession.instance.arm(true);
    if (context.mounted) toast(context, s.t('rec_armed_hint'));
  }
}

/// खेल के रिकॉर्ड-hooks (arcadeHooks में)
ArcadeRecordHooks gameRecordHooks(AppState st) => ArcadeRecordHooks(
      button: (c, info) => RecordStartButton(info: info),
      beforePlay: (c, info) => gameBeforePlay(c, st, info),
      onPlayEnd: (sum) {
        RecordSession.questionCount.value = null;
        unawaited(gameOnPlayEnd(st, sum));
      },
      questionCount: RecordSession.questionCount,
      // v0.3.8: MCQ-खिड़की का "रिकॉर्ड करके खेलें" → यही शीट → हाँ = तैयार (खेल शुरू होते ही रिकॉर्डिंग)
      prepare: (c, info) async {
        if (_rc.busy || RecordingController.blocked) {
          if (c.mounted && RecordingController.blocked) toast(c, st.s.t('rec_err_blocked'));
          return false;
        }
        RecordSession.questionCount.value = null;
        final ok = await prepareRecording(c, RecMode.game, info: info);
        if (ok) RecordSession.instance.arm(true);
        return ok;
      },
      onPlayLeave: () {
        RecordSession.questionCount.value = null;
        final rc = _rc;
        if (rc.recording && rc.mode == RecMode.game && !rc.long && !RecordSession.instance.finishing) unawaited(rc.stop(reason: 'leave'));
      },
      pauseRequests: _rc.pauseRequests,
      onGamePause: (p) => _rc.onGamePause(p),
      freeze: _rc.freeze,
      tutor: _rc.tutor,
    );

/// जिन खेलों पर शुरू होने से पहले "रिकॉर्ड करके शेयर करें" popup नहीं आता
const noRecordPopupGames = {'practice', 'fast_fire'};

/// खेल शुरू होने से पहले: armed → सीधे अनुमति + intro; वरना popup (पहले 3 / उपलब्धि के बाद)
Future<void> gameBeforePlay(BuildContext context, AppState st, ArcadePlayInfo info) async {
  final rc = _rc;
  if (rc.busy || RecordingController.blocked) return;
  final ses = RecordSession.instance;
  final store = RecordStore(st);
  // पुरानी (बिना रिकॉर्डिंग) गिनती इस राउंड पर न लगे — शीट अभी दिखे तो वही नई गिनती रखेगी
  if (!ses.armed) RecordSession.questionCount.value = null;
  if (ses.armed) {
    ses.arm(false);
    store.gate.noteStart(PopupKind.none);
    store.save();
    rc.prefs = store.prefs;
    rc.cameraOn = store.prefs.face;
    rc.micOn = store.prefs.mic;
    await beginRecording(context, mode: RecMode.game, info: info);
    return;
  }
  // v0.3.8: MCQ-खिड़की पर "रिकॉर्ड करके खेलें" पहले से है — वहाँ यह popup (तीसरी खिड़की) नहीं।
  // समीक्षा 08: झटपट सवाल में डेक छूते ही खेल शुरू होता है और ऊपर 🎥 बटन पहले से है — डेक खोलते ही popup नहीं।
  final kind = noRecordPopupGames.contains(info.gameId) ? PopupKind.none : store.gate.next();
  store.gate.noteStart(kind);
  store.save();
  if (kind == PopupKind.none || !context.mounted) return;
  final choice = await showRecordPopup(context, big: kind == PopupKind.big);
  if (choice == PopupChoice.never) {
    final again = RecordStore(st)..gate.never = true;
    again.save();
    return;
  }
  if (choice != PopupChoice.record || !context.mounted) return;
  if (!await prepareRecording(context, RecMode.game, info: info) || !context.mounted) return;
  await beginRecording(context, mode: RecMode.game, info: info);
}

/// राउंड ख़त्म: रिकॉर्ड हो रहा था → outro → रोकें; नहीं हो रहा था और बड़ी उपलब्धि → अगले खेल पर popup
Future<void> gameOnPlayEnd(AppState st, ArcadePlaySummary sum) async {
  final rc = _rc;
  if (rc.recording && rc.long) return; // लंबा वीडियो "बंद करें" तक चलता है: अगला राउंड, दूसरा टॉपिक, नोट्स सब इसी में
  if (rc.recording && rc.mode == RecMode.game) {
    RecordSession.instance.lastSummary = sum;
    await finishWithOutro(summary: sum);
  } else if (sum.big && !rc.busy) {
    noteBigAchievement(st);
  }
}

/// चुनौती-जीत जैसी बड़ी उपलब्धि (रिकॉर्ड नहीं हो रही थी) → अगले खेल पर "यह कमाल रिकॉर्ड होना चाहिए था!"
void noteBigAchievement(AppState st) {
  if (_rc.busy) return;
  final store = RecordStore(st);
  store.gate.noteBig();
  store.save();
}

/// "वीडियो बनाएँ" (drawer / सेटिंग)
Future<void> startAppRecording(BuildContext context) async {
  final st = AppScope.read(context);
  if (_rc.busy) return;
  if (RecordingController.blocked) {
    toast(context, st.s.t('rec_err_blocked'));
    return;
  }
  if (!await prepareRecording(context, RecMode.app) || !context.mounted) return;
  final mode = _rc.prefs.promo ? RecMode.promo : RecMode.app;
  RecordSession.instance.lastSummary = null;
  await beginRecording(context, mode: mode);
}

// ============================================================ शेयर-स्क्रीन

/// WhatsApp / Instagram / YouTube के package (manifest के `queries` में)
const sharePackages = {'wa': 'com.whatsapp', 'ig': 'com.instagram.android', 'yt': 'com.google.android.youtube'};

class RecordShareScreen extends StatefulWidget {
  const RecordShareScreen({super.key, required this.result, required this.mode, this.summary});
  final RecordResult result;
  final RecMode mode;
  final ArcadePlaySummary? summary;
  @override
  State<RecordShareScreen> createState() => RecordShareScreenState();
}

class RecordShareScreenState extends State<RecordShareScreen> {
  Uint8List? thumb;
  bool copied = false;

  /// इसी वीडियो में Coin Loot का पूरा मैच है
  final bool _loot = RecordSession.instance.lootInVideo;
  late String caption;

  @override
  void initState() {
    super.initState();
    final st = AppScope.read(context);
    final sm = widget.summary;
    caption = buildCaption(st.s, exam: st.exam, correct: sm?.correct, total: sm?.answered, seconds: sm?.seconds ?? 0);
    _copy();
    final path = widget.result.path;
    if (path != null) {
      _rc.port.thumb(path).then((b) {
        if (mounted && b != null) setState(() => thumb = b);
      });
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: caption));
      if (mounted) setState(() => copied = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    // unmount के बीच सूचना नहीं (पेड़ बंद होता है) — अगले microtask में
    final rc = _rc;
    scheduleMicrotask(rc.dismiss);
    super.dispose();
  }

  String? get _uri => widget.result.gallery != null && widget.result.gallery!.startsWith('content://') ? widget.result.gallery : null;

  Future<void> _share(String? key) async {
    final s = AppScope.read(context).s;
    final uri = _uri;
    if (uri != null) {
      final r = await _rc.port.share(uri, pkg: key == null ? null : sharePackages[key], text: caption);
      if (r == 'ok') return _shared();
      if (r == 'missing' && key != null && mounted) toast(context, s.f('rs_missing', {'a': s.t('rs_app_$key')}));
      if (key != null) {
        final r2 = await _rc.port.share(uri, text: caption);
        if (r2 == 'ok') return _shared();
      }
    }
    // content:// पता नहीं (पुराना फ़ोन/गैलरी में नहीं) → ऐप की cache-प्रति से फ़ोन की share sheet
    final path = widget.result.path;
    if (path == null) return;
    try {
      await shareFiles([XFile(path, mimeType: 'video/mp4')], caption);
      _shared();
    } catch (_) {
      if (mounted) toast(context, s.t('sc_fail'));
    }
  }

  /// हफ़्ते का काम "Coin Loot खेलो, रिकॉर्ड और शेयर करो": मैच वाला वीडियो शेयर खुलते ही (कहाँ डाला, यह फ़ोन नहीं बताता)
  void _shared() {
    if (mounted && _loot) AppScope.read(context).progress.markWeek('loot', lootShare, target: weekLootSteps);
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final r = widget.result;
    final game = widget.mode == RecMode.game;
    Widget big(String key, IconData icon, Color color, String label) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PrimaryBtn(label, key: ValueKey('rs_share_$key'), icon: icon, color: color, onPressed: () => _share(key == 'more' ? null : key)),
        );
    return Scaffold(
      key: const ValueKey('rec_share_screen'),
      appBar: AppBar(title: BarTitle(s.t('rs_share_title'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
          // पूर्वावलोकन: पहला frame + ▶ (फ़ोन के video player में)
          Center(
            child: OpGesture(
              key: const ValueKey('rs_preview'),
              onTap: _uri == null ? null : () => _rc.port.view(_uri!),
              child: Container(
                width: 150,
                height: 230,
                decoration: ShapeDecoration(color: C.card, shape: ChamferBorder(cut: 12, gradient: neonEdge(C.gold), width: 1.6)),
                clipBehavior: Clip.antiAlias,
                child: Stack(fit: StackFit.expand, children: [
                  if (thumb != null) Image.memory(thumb!, fit: BoxFit.cover) else const Center(child: Icon(Icons.movie_rounded, color: C.faint, size: 48)),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(color: Color(0xAA000000), shape: BoxShape.circle), // oval-ok: वीडियो-थंबनेल पर ▶ चिह्न (पूरा कार्ड बटन है)
                      child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(r.inGallery ? s.f('rs_saved', {'t': mmss(r.seconds)}) : s.t('rec_saved_app'), textAlign: TextAlign.center, style: ts(14, w: FontWeight.w700, h: 1.35).pg),
          if (r.audioLostMs >= 500) ...[
            const SizedBox(height: 4),
            Text(s.f('rs_audio_lost', {'n': '${(r.audioLostMs / 1000).round()}'}), key: const ValueKey('rs_audio_lost'), textAlign: TextAlign.center, style: ts(12.5, c: C.muted, h: 1.3).pg),
          ],
          const SizedBox(height: 8),
          if (copied)
            Container(
              key: const ValueKey('rs_copied'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: C.greenBg, borderRadius: opRadius(12), border: Border.all(color: C.green.withValues(alpha: .6))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.content_paste_rounded, color: C.greenText, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.t('rs_copied'), style: ts(13.5, w: FontWeight.w800, c: C.greenText, h: 1.3)),
                    const SizedBox(height: 2),
                    Text(caption, key: const ValueKey('rs_caption'), maxLines: 3, overflow: TextOverflow.ellipsis, style: ts(12.5, c: C.muted, h: 1.3)),
                  ]),
                ),
              ]),
            ),
          const SizedBox(height: 12),
          big('wa', Icons.chat_rounded, const Duo(0xFF25D366, 0xFF136C34, 0xFF1457B8), s.t('rs_wa')),
          big('ig', Icons.camera_alt_rounded, const Duo(0xFFE1306C, 0xFFE1306C, 0xFF1457B8), s.t('rs_ig')),
          big('yt', Icons.smart_display_rounded, const Duo(0xFFFF4E45, 0xFFFF4E45, 0xFFC62828), s.t('rs_yt')),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TonalBtn(s.t('rs_more'), key: const ValueKey('rs_share_more'), color: C.ol, icon: Icons.share_rounded, onPressed: () => _share(null)),
          ),
          TonalBtn(s.t('rs_gallery'), key: const ValueKey('rs_gallery'), color: C.muted, icon: Icons.photo_library_rounded, onPressed: _uri == null ? null : () => _rc.port.view(_uri!)),
          if (game) ...[
            const SizedBox(height: 8),
            TonalBtn(s.t('rs_again'), key: const ValueKey('rs_again'), color: const Duo(0xFFFF5A5A, 0xFFFF5A5A, 0xFFC62828), icon: Icons.replay_rounded, onPressed: () {
              RecordSession.instance.arm(true);
              Navigator.pop(context);
              final c = navigatorKey.currentContext;
              if (c != null) toast(c, s.t('rs_again_hint'));
            }),
          ],
          const SizedBox(height: 10),
          Text(s.t('rs_privacy'), textAlign: TextAlign.center, style: ts(12, w: FontWeight.w400, c: C.muted).pg),
        ]),
      ),
    );
  }
}

/// पिछली बार लंबी रिकॉर्डिंग के बीच ऐप बंद हो गया था? बचा वीडियो गैलरी में रखकर एक पंक्ति में बताएँ (main.dart, शुरू में)
Future<void> recoverLongRecording(AppState st) async {
  if (_rc.busy) return;
  final r = await _rc.port.recover();
  final c = navigatorKey.currentContext;
  if (r == null || !r.ok || c == null || !c.mounted) return;
  toast(c, st.s.f('rec_recovered', {'t': mmss(r.seconds)}));
}
