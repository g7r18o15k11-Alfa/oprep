// शर्तें और निजता नीति बदलने की एक बार वाली सूचना (निजता नीति भाग 12 का वादा)। केवल उन्हें जिनका खाता [kLegalSince] से पहले
// बना: नए छात्र ने login पर नई शर्तें ही देखी हैं। अगली बार शर्तें बदलें तो [kLegalVersion] बढ़ाएँ और [kLegalSince] बदलें।
import 'package:oprep_style/plain.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/flavor.dart';
import '../core/trial.dart' show AccountClock;
import 'common.dart';
import 'gfx/game.dart';

const kLegalVersion = 4;

/// इस दिन (भारत) से नई शर्तें; इससे पहले बने खातों को सूचना
const kLegalSince = '2026-12-30';
const _key = 'oprep_legal_seen';

bool legalNoticeDue(AppState st) {
  if ((st.store.prefs.getInt(_key) ?? 1) >= kLegalVersion) return false;
  final a = st.cloud.auth;
  final made = a is AccountClock ? (a as AccountClock).accountCreatedAt : null;
  return made != null && made.isBefore(DateTime.parse('${kLegalSince}T00:00:00+05:30'));
}

/// true = दिखी
Future<bool> maybeShowLegalNotice(BuildContext context) async {
  final st = AppScope.read(context);
  if (!legalNoticeDue(st)) return false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) {
      final s = AppScope.of(c).s;
      Widget link(String key, String label, String url) => Expanded(
            child: GameBtn(key: ValueKey(key), label: label, kind: GameBtnKind.dark, icon: Icons.open_in_new_rounded, height: 40, fontSize: 13, onTap: () => openLink(c, url)),
          );
      return Dialog(
        key: const ValueKey('legal_notice'),
        backgroundColor: const Duo(0xFF111631, 0xFFFFFDF6, 0xFFFFFFFF),
        shape: const ChamferShape(cut: 12, side: BorderSide(color: Duo(0xFFFFC233, 0xFF7C5803, 0xFF1457B8), width: 1.4)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(s.t('lg_n_t'), textAlign: TextAlign.center, style: ts(18, w: FontWeight.w800, c: Plain.title(G.gold1), h: 1.2)),
            const SizedBox(height: 8),
            for (final k in [if (Flavor.isDirect) 'lg_n_pro', 'lg_n_find', 'lg_n_ai', 'lg_n_photo'])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(padding: EdgeInsets.only(top: 3), child: Icon(Icons.check_circle_rounded, size: 16, color: G.green)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s.t(k), style: ts(14.5, w: FontWeight.w600, h: 1.35))),
                ]),
              ),
            const SizedBox(height: 4),
            Row(children: [link('legal_terms', s.t('lg_n_terms'), termsUrl), const SizedBox(width: 6), link('legal_privacy', s.t('lg_n_priv'), privacyUrl)]),
            const SizedBox(height: 6),
            GameBtn(key: const ValueKey('legal_ok'), label: s.t('lg_n_ok'), icon: Icons.check_rounded, onTap: () => Navigator.pop(c)),
          ]),
        ),
      );
    },
  );
  await st.store.prefs.setInt(_key, kLegalVersion);
  return true;
}
