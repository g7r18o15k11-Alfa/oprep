import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart' show PC, PStrings, PhysicalPanel;
import 'package:oprep_style/oprep_style.dart';

import 'about.dart';
import 'academy.dart';
import 'app_state.dart';
import 'backup.dart';
import 'logo.dart';
import 'profile_form.dart';
import 'share.dart' show shareFiles;
import 'package:share_plus/share_plus.dart' show XFile;
import 'ui.dart';
import 'version.dart';

/// साइड पैनल
class AppMenu extends StatelessWidget {
  const AppMenu({super.key, this.panel});

  /// दौड़ वाले पन्ने की चीज़ें: मेरी प्रगति, इतिहास, नियम, कसरत …
  final PhysicalPanel? panel;

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), ps = PStrings(st.lang);
    // पैनल बंद होने के बाद भी जीवित context
    final nav = Navigator.of(context);
    void go(Widget page) {
      nav.pop();
      nav.push(MaterialPageRoute<void>(builder: (_) => page));
    }

    return Drawer(
      width: (MediaQuery.sizeOf(context).width * .86).clamp(0, 330).toDouble(),
      child: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 16), children: [
          Align(alignment: Alignment.centerLeft, child: Wordmark(lang: st.lang, size: 22)),
          const SizedBox(height: 8),
          OpCard(
            edge: G.gold2,
            pad: const EdgeInsets.fromLTRB(12, 7, 12, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (st.name.isNotEmpty) Text(st.name, style: tTitle.copyWith(fontSize: 16, color: Plain.title(G.gold1))),
              Text([for (final e in st.myExams) ps.t('exam_short_${e.id}').replaceAll(' ', '\u00A0')].join(' · '), style: tSmall),
            ]),
          ),
          const SizedBox(height: 6),
          for (final x in panel?.items ?? const [])
            Strip(
                key: ValueKey('m_p_${x.id}'),
                icon: x.icon,
                label: x.label,
                onTap: () {
                  nav.pop();
                  x.open();
                }),
          const SizedBox(height: 10),
          Strip(key: const ValueKey('m_me'), icon: Icons.person_rounded, label: st.s('मेरी जानकारी', 'My details'), onTap: () => go(const DetailsScreen())),
          const SizedBox(height: 4),
          ChoiceLine(
            icon: Icons.palette_rounded,
            label: st.s('थीम', 'Theme'),
            child: SlabRow<String>(
                key: const ValueKey('m_look'),
                items: [('dark', st.s('डार्क', 'Dark')), ('light', st.s('लाइट', 'Light')), ('white', st.s('सफ़ेद', 'White'))],
                value: st.look,
                onPick: st.setLook),
          ),
          ChoiceLine(
            icon: Icons.translate_rounded,
            label: st.s('भाषा', 'Language'),
            child: SlabRow<String>(key: const ValueKey('m_lang'), items: const [('hi', 'हिंदी'), ('en', 'English')], value: st.lang, onPick: st.setLang),
          ),
          ChoiceLine(
            icon: Icons.volume_up_rounded,
            label: st.s('आवाज़', 'Voice'),
            child: SlabRow<bool>(key: const ValueKey('m_sound'), items: [(true, st.s('चालू', 'On')), (false, st.s('बंद', 'Off'))], value: st.sound, onPick: st.setSound),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 0, 4, 6),
            child: Text(st.s('नतीजा और मार्गदर्शन बोलकर। दौड़ के कोच की आवाज़ रनिंग घड़ी पर।', 'Speaks results and the guide. The running coach has its own switch on the watch.'),
                style: tSmall.copyWith(fontSize: 15, color: PC.muted.pg)),
          ),
          Strip(
              key: const ValueKey('m_backup'),
              icon: Icons.save_alt_rounded,
              label: st.s('डेटा का बैकअप', 'Data backup'),
              onTap: () {
                nav.pop();
                openBackup(nav.context);
              }),
          Strip(key: const ValueKey('m_academy'), icon: Icons.stadium_rounded, label: st.s('ALFA ACADEMY के बारे में', 'About ALFA ACADEMY'), onTap: () => go(const AcademyScreen())),
          Strip(key: const ValueKey('m_apps'), icon: Icons.apps_rounded, label: st.s('हमारे दूसरे ऐप', 'Our other apps'), onTap: () => go(const AcademyScreen(apps: true))),
          Strip(key: const ValueKey('m_about'), icon: Icons.info_outline_rounded, label: st.s('ऐप के बारे में', 'About the app'), trailing: 'v$kAppVersion', onTap: () => go(const AboutScreen())),
          const SizedBox(height: 10),
          Strip(
              key: const ValueKey('m_wipe'),
              icon: Icons.delete_forever_rounded,
              label: st.s('सारा डेटा मिटाएँ', 'Delete all data'),
              danger: true,
              onTap: () async {
                nav.pop();
                await _wipe(nav.context);
              }),
        ]),
      ),
    );
  }
}

Future<void> _wipe(BuildContext context) async {
  final st = AppScope.read(context);
  final yes = await confirm(context,
      title: st.s('सारा डेटा मिटाएँ?', 'Delete all data?'),
      body: st.s('नाम, अभ्यास, दौड़ें और फ़ोटो इस फ़ोन से हमेशा के लिए हट जाएँगे। पहले बैकअप ले लें तो बाद में लौटा सकेंगे।',
          'Your name, practice, runs and photos will be removed from this phone for good. Take a backup first if you may want them back.'),
      yes: st.s('हाँ, सब मिटाएँ', 'Yes, delete everything'),
      no: st.s('नहीं, रहने दें', 'No, keep it'),
      danger: true);
  if (yes) await st.wipe();
}

/// निर्यात और आयात की शीट
Future<void> openBackup(BuildContext context) async {
  final st = AppScope.read(context);
  final out = await showAppSheet<bool>(
    context,
    title: st.s('डेटा का बैकअप', 'Data backup'),
    builder: (c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(st.s('सारा अभ्यास, दौड़ें और फ़ोटो एक फ़ाइल में। उसे Drive या WhatsApp पर रखें; नए फ़ोन में वहीं से वापस लाएँ।',
          'All practice, runs and photos in one file. Keep it on Drive or WhatsApp and bring it back on a new phone.'), style: tSmall),
      const SizedBox(height: 8),
      OpBtn(key: const ValueKey('bk_export'), label: st.s('बैकअप फ़ाइल भेजें', 'Send backup file'), icon: Icons.ios_share_rounded, maxLines: 2, onTap: () => Navigator.of(c).pop(true)),
      const SizedBox(height: 4),
      OpBtn(
          key: const ValueKey('bk_import'),
          label: st.s('फ़ाइल से वापस लाएँ', 'Restore from a file'),
          icon: Icons.settings_backup_restore_rounded,
          kind: OpBtnKind.dark,
          maxLines: 2,
          onTap: () => Navigator.of(c).pop(false)),
    ]),
  );
  if (out == null || !context.mounted) return;
  await (out ? _export(context, st) : _import(context, st));
}

Future<void> _export(BuildContext context, AppState st) async {
  try {
    toast(context, st.s('बैकअप बन रहा है…', 'Making the backup…'));
    final f = await Backup.write(st);
    if (context.mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    await shareFiles([XFile(f.path, mimeType: 'application/json')], st.s('ALFA फ़िज़िकल का बैकअप', 'ALFA Physical backup'));
  } catch (_) {
    if (context.mounted) toast(context, st.s('बैकअप नहीं बना। फ़ोन में जगह देखकर दोबारा करें।', 'The backup was not made. Check free space and try again.'));
  }
}

Future<void> _import(BuildContext context, AppState st) async {
  final BackupData b;
  try {
    final f = await Backup.pick();
    if (f == null) return;
    b = await Backup.read(f.path);
  } catch (_) {
    if (context.mounted) toast(context, st.s('यह ALFA फ़िज़िकल की सही बैकअप फ़ाइल नहीं है। कुछ नहीं बदला।', 'This is not a valid ALFA Physical backup file. Nothing was changed.'));
    return;
  }
  if (!context.mounted) return;
  final yes = await confirm(context,
      title: st.s('अभी का डेटा बदल दें?', 'Replace the current data?'),
      body: st.s('फ़ाइल (${b.day}): ${b.tests} दिन का अभ्यास, ${b.runs} दौड़, ${b.files.length} फ़ोटो। इस फ़ोन का अभी वाला डेटा हट जाएगा।',
          'File (${b.day}): practice entries ${b.tests}, runs ${b.runs}, photos ${b.files.length}. The data now on this phone will be removed.'),
      yes: st.s('हाँ, बदल दें', 'Yes, replace'),
      no: st.s('नहीं, रहने दें', 'No, keep it'));
  if (!yes) return;
  try {
    await Backup.restore(st, b);
    if (context.mounted) toast(context, st.s('बैकअप वापस आ गया', 'Backup restored'));
  } catch (_) {
    if (context.mounted) toast(context, st.s('बैकअप वापस नहीं आया। फ़ोन में जगह देखकर दोबारा करें।', 'The backup was not restored. Check free space and try again.'));
  }
}
