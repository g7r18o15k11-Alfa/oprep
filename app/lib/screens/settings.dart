import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/study_nudge.dart';
import '../core/theme_mode.dart' show kLooks;
import '../core/version.dart';

import '../core/flavor.dart';
import 'cloud_ui.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import '../widgets/old_code_row.dart';
import '../widgets/page_kit.dart';
import 'about.dart';
import 'onboarding.dart';
import 'privacy.dart';
import 'qfilter_sheet.dart';
import 'record_flow.dart' show startAppRecording;
import '../cloud/together_service.dart';
import '../cloud/notify_service.dart';
import '../widgets/coach_marks.dart';
import '../core/voice_guide.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    // दौर 2 (जाँच-रिपोर्ट #19): ऊँचे सादे कार्ड → साइड-पैनल जैसी पतली एक-रंग पट्टी (KitRow), छोटा शीर्षक (KitHead)
    Widget row(IconData icon, String title, {String? sub, VoidCallback? onTap, Widget? trailing, Color color = C.gold, Key? key}) =>
        KitRow(key: key, icon: icon, title: title, sub: sub, onTap: onTap, trailing: trailing, color: color == C.red ? G.red : color, danger: color == C.red);
    return Scaffold(
      appBar: GoldTitleBar(title: s.t('settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(14, 0, 14, 24), children: [
        KitHead(s.t('set_account')),
        const AccountCard(),
        const SizedBox(height: 8),
        KitHead(s.t('profile')),
        row(Icons.person_rounded, s.t('edit_profile'), sub: s.t('edit_profile_s'), onTap: () => Navigator.push(context, page(const ProfileEditScreen()))),
        row(Icons.translate_rounded, s.t('language'),
            key: const ValueKey('set_lang_row'),
            // समीक्षा 08: गोल pill नहीं — बाकी ऐप जैसा तिरछा chip
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              ChipX('हिंदी', key: const ValueKey('set_lang_hi'), selected: st.lang == 'hi', onTap: () => st.setLang('hi')),
              const SizedBox(width: 6),
              ChipX('English', key: const ValueKey('set_lang_en'), selected: st.lang == 'en', onTap: () => st.setLang('en')),
            ])),
        row(Icons.contrast_rounded, s.t('set_look'),
            key: const ValueKey('set_look_row'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final (i, l) in kLooks.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                ChipX(s.t('look_$l'), key: ValueKey('set_look_$l'), selected: st.look == l, onTap: () => st.setLook(l)),
              ],
            ])),
        row(levelIcon(st.level), s.t('my_level'),
            sub: '${s.t('lv_${st.level.name}')} · ${s.t('lv_${st.level.name}_s')}', color: levelColor(st.level), onTap: () => showLevelPicker(context)),
        // सिपाही-ऐप: परीक्षा बदलती नहीं — "मेरी परीक्षाएँ" पंक्ति नहीं
        if (!Flavor.isConstable)
          row(Icons.school_rounded, s.t('my_exams'), sub: st.profile.exams.map(st.examName).join(' · '), onTap: () => Navigator.push(context, page(const ProfileEditScreen()))),
        // गेम-रूप चरण A: आवाज़ से जुड़े चारों switch एक साफ़ समूह में — संगीत · ध्वनि · आवाज़ · कंपन
        KitHead(s.t('set2_g_sound')),
        KitPanel(
          key: const ValueKey('set_group_sound'),
          child: Column(children: [
            SwitchRow(key: const ValueKey('set_music'), icon: Icons.music_note_rounded, color: G.violet, title: s.t('set2_music'), sub: s.t('set_music_s'), value: st.musicOn, onChanged: st.setMusic),
            SwitchRow(key: const ValueKey('set_sound'), icon: Icons.volume_up_rounded, color: G.cyan, title: s.t('set2_sound'), sub: s.t('set_sound_s'), value: st.soundOn, onChanged: st.setSound),
            // आवाज़ से मार्गदर्शन (पहले से चालू) — बंद करने पर कोई स्क्रीन अपने-आप नहीं बोलती; 🔊 फिर भी सुनाता है
            ListenableBuilder(
              listenable: VoiceGuide.instance,
              builder: (context, _) => SwitchRow(
                key: const ValueKey('set_voice'),
                icon: Icons.record_voice_over_rounded,
                color: G.gold2,
                title: s.t('set2_voice'),
                sub: s.t('set_voice_s'),
                value: VoiceGuide.instance.enabled,
                onChanged: VoiceGuide.instance.setEnabled,
              ),
            ),
            SwitchRow(key: const ValueKey('set_haptic'), icon: Icons.vibration_rounded, color: G.orange, title: s.t('set2_haptic'), sub: s.t('set_haptic_s'), value: st.hapticOn, onChanged: st.setHaptic),
          ]),
        ),
        KitHead(s.t('set2_g_look')),
        KitPanel(
          child: Column(children: [
            SwitchRow(
                key: const ValueKey('set_lite'),
                icon: Icons.bolt_rounded,
                color: C.gold,
                title: s.t('set2_lite'),
                sub: s.t(st.liteFx == null && st.autoLite ? 'set_lite_auto' : 'set_lite_s'),
                value: st.liteEffects,
                onChanged: st.setLiteFx),
            SwitchRow(
                key: const ValueKey('set_board'),
                icon: Icons.leaderboard_rounded,
                color: C.mock,
                title: s.t('set_board'),
                sub: s.t('set_board_s'),
                value: st.boardVisible,
                onChanged: (v) {
                  st.setBoardVisible(v);
                  st.cloud.syncNow(force: true);
                }),
            SwitchRow(
                key: const ValueKey('set_share_study'),
                icon: Icons.visibility_rounded,
                color: C.notes,
                title: s.t('set_share_study'),
                sub: s.t('set_share_study_s'),
                value: st.shareStudying,
                onChanged: (v) {
                  st.setShareStudying(v);
                  if (st.cloud.signedIn) TogetherService.of(st.cloud).writeStatus(studying: st.tracker.counting);
                }),
          ]),
        ),
        // (2026-12 रिलीज़) ऐप-वीडियो ("वीडियो बनाएँ")
        KitHead(s.t('set_rec_section')),
        row(Icons.videocam_rounded, s.t('set_video'), sub: s.t('set_video_s'), color: const Duo(0xFFFF5A5A, 0xFFC62828), onTap: () {
          Navigator.pop(context);
          startAppRecording(navigatorKey.currentContext ?? context);
        }),
        // (2026-11 रिलीज़) सूचनाएँ: हर प्रकार का switch + (Android 13+) अनुमति
        KitHead(s.t('rem_head')),
        const ReminderSettings(),
        KitHead(s.t('nt_section')),
        const NotifySettings(),
        // (2026-11 रिलीज़) पहली बार वाला मार्गदर्शन
        KitHead(s.t('tour_section')),
        row(Icons.tour_rounded, s.t('tour_again'), key: const ValueKey('set_tour_again'), color: C.ol, onTap: () => restartTour(context)),
        // परीक्षा-जानकारी, योग्यता-जाँच, फ़िज़िकल — ये सेटिंग नहीं; साइड पैनल ("नौकरी" समूह) में पहले से हैं (समीक्षा 06)
        KitHead(s.t('app')),
        row(Icons.info_rounded, s.t('about'), onTap: () => Navigator.push(context, page(const AboutScreen()))),
        // पूरी सूची sheet में — यहाँ एक छोटी पंक्ति (पहले पूरा लंबा पाठ सेटिंग में ही भरा था)
        // दौर 2: नीचे का सादा sheet नहीं — नया "निजता और शर्तें" पन्ना
        row(Icons.lock_rounded, s.t('privacy_t'), sub: s.t('privacy_short'), key: const ValueKey('set_privacy'), color: G.green, onTap: () => openPrivacy(context)),
        row(Icons.delete_forever_rounded, s.t('del_title'), sub: s.t('del_row_s'), color: C.red,
            onTap: () => Navigator.push(context, page(const DeleteAccountScreen()))),
        const SizedBox(height: 10),
        Center(child: Text('OPrep $appVersionLabel · ${Flavor.packageId}', key: const ValueKey('settings_version'), style: tiny)),
        const OldCodeRow(),
      ]),
    );
  }
}

/// रोज़ की पढ़ाई की याद (चालू/बंद, समय) + "ऐप को बंद होने से रोकें"
class ReminderSettings extends StatefulWidget {
  const ReminderSettings({super.key});
  @override
  State<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends State<ReminderSettings> with WidgetsBindingObserver {
  bool? free;
  void _load() => StudyNudge.port.batteryFree().then((v) {
        if (mounted) setState(() => free = v);
      });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  // फ़ोन की सेटिंग से लौटे → ताज़ी हालत
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final n = StudyNudge(st);
    return KitPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SwitchRow(
          key: const ValueKey('set_rem'),
          icon: Icons.alarm_rounded,
          color: G.gold2,
          title: s.t('rem_row'),
          sub: s.f('rem_row_s', {'t': n.timeText}),
          value: n.reminderOn,
          onChanged: (v) {
            n.setReminder(on: v);
            setState(() {});
          },
        ),
        if (n.reminderOn)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: TonalBtn(s.f('rem_time', {'t': n.timeText}), key: const ValueKey('set_rem_time'), color: G.gold2, icon: Icons.schedule_rounded, onPressed: () async {
              final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: n.hour, minute: n.minute));
              if (t == null) return;
              await n.setReminder(h: t.hour, m: t.minute);
              if (mounted) setState(() {});
            }),
          ),
        if (free != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: free!
                ? Text(s.t('nud_bt_ok'), key: const ValueKey('set_bt_ok'), style: ts(13, c: G.green, h: 1.35))
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    TonalBtn(s.t('nud_bt_row'), key: const ValueKey('set_bt'), color: C.ol, icon: Icons.battery_saver_rounded, onPressed: () => StudyNudge.port.openSettings('app')),
                    const SizedBox(height: 2),
                    Text(s.t('nud_bt_row_s'), textAlign: TextAlign.center, style: ts(12, c: C.muted, h: 1.3)),
                  ]),
          ),
      ]),
    );
  }
}

/// सूचनाओं के switch (चुनौती · दोस्ती · साथ पढ़ाई · स्टडी ग्रुप · Coin Loot) + Android 13+ अनुमति का बटन
class NotifySettings extends StatefulWidget {
  const NotifySettings({super.key});
  @override
  State<NotifySettings> createState() => _NotifySettingsState();
}

class _NotifySettingsState extends State<NotifySettings> {
  String? perm;
  @override
  void initState() {
    super.initState();
    NotifyService.port.permission().then((p) {
      if (mounted) setState(() => perm = p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context);
    final s = st.s;
    final n = NotifyService.of(st);
    const icons = {
      'challenge': Icons.sports_kabaddi_rounded,
      'friend': Icons.people_alt_rounded,
      'together': Icons.menu_book_rounded,
      'group': Icons.groups_rounded,
      'loot': Icons.bolt_rounded,
    };
    return KitPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 2), child: Text(s.t('nt_section_s'), style: ts(12, c: C.muted, h: 1.3))),
        if (perm == 'ask' || perm == 'denied')
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: TonalBtn(s.t(perm == 'ask' ? 'nt_allow' : 'nt_denied'), key: const ValueKey('set_nt_allow'), color: C.ol, icon: Icons.notifications_active_rounded,
                onPressed: perm == 'ask'
                    ? () async {
                        await n.request();
                        final p = await NotifyService.port.permission();
                        if (mounted) setState(() => perm = p);
                      }
                    : () => StudyNudge.port.openSettings('notif')),
          ),
        for (final t in notifyTypes)
          SwitchRow(
            key: ValueKey('set_nt_$t'),
            icon: icons[t],
            color: C.mock,
            title: s.t('nt_type_$t'),
            sub: s.t('nt_type_${t}_s'),
            value: n.enabled(t),
            onChanged: (v) => setState(() => n.setEnabled(t, v)),
          ),
      ]),
    );
  }
}
