import 'package:material_ui/material_ui.dart';

import '../core/version.dart';

import '../core/app_state.dart';
import '../core/flavor.dart';
import '../integrations.dart';
import 'cloud_ui.dart';
import '../widgets/common.dart';
import '../widgets/gfx/game.dart';
import 'about.dart';
import 'eligibility.dart';
import 'exam_info.dart';
import 'onboarding.dart';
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
    Widget row(IconData icon, String title, {String? sub, VoidCallback? onTap, Widget? trailing, Color color = C.gold}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Box(
            onTap: onTap,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: body.copyWith(color: color == C.red ? C.redText : C.text)),
                  if (sub != null) Text(sub, style: small),
                ]),
              ),
              trailing ?? (onTap != null ? const Icon(Icons.chevron_right_rounded, color: C.muted) : const SizedBox()),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(s.t('settings'))),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        SectionTitle(s.t('cl_account')),
        const AccountCard(),
        const SizedBox(height: 8),
        SectionTitle(s.t('profile')),
        row(Icons.person_rounded, s.t('edit_profile'), sub: s.t('edit_profile_s'), onTap: () => Navigator.push(context, page(const ProfileEditScreen()))),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Box(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              const Icon(Icons.translate_rounded, color: C.gold),
              const SizedBox(width: 12),
              Expanded(child: Text(s.t('language'), style: body)),
              Choice(label: 'हिंदी', selected: st.lang == 'hi', pill: true, onTap: () => st.setLang('hi')),
              const SizedBox(width: 6),
              Choice(label: 'English', selected: st.lang == 'en', pill: true, onTap: () => st.setLang('en')),
            ]),
          ),
        ),
        row(levelIcon(st.level), s.t('my_level'),
            sub: '${s.t('lv_${st.level.name}')} · ${s.t('lv_${st.level.name}_s')}', color: levelColor(st.level), onTap: () => showLevelPicker(context)),
        // सिपाही-ऐप: परीक्षा बदलती नहीं — "मेरी परीक्षाएँ" पंक्ति नहीं
        if (!Flavor.isConstable)
          row(Icons.school_rounded, s.t('my_exams'), sub: st.profile.exams.map(st.examName).join(' · '), onTap: () => Navigator.push(context, page(const ProfileEditScreen()))),
        // गेम-रूप चरण A: आवाज़ से जुड़े चारों switch एक साफ़ समूह में — संगीत · ध्वनि · आवाज़ · कंपन
        SectionTitle(s.t('set2_g_sound')),
        Glass(
          key: const ValueKey('set_group_sound'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
        SectionTitle(s.t('set2_g_look')),
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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
        SectionTitle(s.t('set_rec_section')),
        row(Icons.videocam_rounded, s.t('set_video'), sub: s.t('set_video_s'), color: const Color(0xFFFF5A5A), onTap: () {
          Navigator.pop(context);
          startAppRecording(navigatorKey.currentContext ?? context);
        }),
        // (2026-11 रिलीज़) सूचनाएँ: हर प्रकार का switch + (Android 13+) अनुमति
        SectionTitle(s.t('nt_section')),
        const NotifySettings(),
        // (2026-11 रिलीज़) पहली बार वाला मार्गदर्शन
        SectionTitle(s.t('tour_section')),
        Glass(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Column(children: [
            ListTile(
              key: const ValueKey('set_tour_again'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.tour_rounded, color: C.ol),
              title: Text(s.t('tour_again'), style: body),
              onTap: () => restartTour(context),
            ),
          ]),
        ),
        SectionTitle(s.t('exam_info')),
        for (final e in appExams)
          row(Icons.article_rounded, st.examName(e), onTap: () => Navigator.push(context, page(ExamInfoScreen(exam: e)))),
        row(Icons.verified_rounded, s.t('elig_title'), onTap: () => Navigator.push(context, page(const EligibilityScreen()))),
        row(Icons.directions_run_rounded, s.t('physical_title'),
            onTap: () => Navigator.push(context, page(Integrations.physicalScreen(context, exam: st.exam, lang: st.lang, gender: st.profile.gender))),
            trailing: Integrations.physicalReady ? null : const SoonTag()),
        SectionTitle(s.t('app')),
        row(Icons.info_rounded, s.t('about'), onTap: () => Navigator.push(context, page(const AboutScreen()))),
        // पूरी सूची sheet में — यहाँ एक छोटी पंक्ति (पहले पूरा लंबा पाठ सेटिंग में ही भरा था)
        row(Icons.lock_rounded, s.t('privacy_t'), sub: s.t('privacy_short'),
            onTap: () => infoSheet(context, s.t('privacy_t'), s.t('privacy_trial'), links: legalLinks(s))),
        row(Icons.delete_forever_rounded, s.t('del_title'), sub: s.t('del_row_s'), color: C.red,
            onTap: () => Navigator.push(context, page(const DeleteAccountScreen()))),
        const SizedBox(height: 10),
        Center(child: Text('OPrep $appVersionLabel · ${Flavor.packageId}', key: const ValueKey('settings_version'), style: tiny)),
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
    return Glass(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 4), child: Text(s.t('nt_section_s'), style: small)),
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
                    : null),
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
