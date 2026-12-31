// निदेशक (25 दिसं): English चुनने पर हर जगह English। Essential Kit के 264 कार्ड (सूत्र, संशोधन, दिवस, बिहार, इतिहास…)
// केवल हिंदी में थे और English में भी हिंदी दिखते थे। हिंदी Kit के कार्ड हिंदी में ही रहते हैं।
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/content/essentials.dart';

void main() {
  final dev = RegExp('[ऀ-ॿ]');
  for (final exam in const ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer', 'bssc', 'ssc_chsl', 'ssc_cgl', 'capf', 'rpf', 'alp', 'rrb_groupd', 'ntpc_cbt2', 'ssc_mts', 'ssc_cpo', 'bpsc', 'bpsc_ldc', 'bpsc_aedo', 'bihar_civil_court', 'nda', 'cds', 'upsc_prelims', 'vidhan_parishad', 'patna_high_court', 'bihar_fireman_homeguard', 'bssc_office_attendant', 'bssc_field_assistant', 'bssc_ldc_welfare', 'ssc_matric', 'ssc_steno']) {
    test('$exam: Essential Kit English में पूरी English', () {
      final j = jsonDecode(utf8.decode(gzip.decode(File('assets/content/$exam/essentials.json.gz').readAsBytesSync())));
      final cat = EssentialsCatalog.fromJson(j);
      expect(cat.ready, isTrue);
      final bad = <String>[];
      for (final d in cat.decks.values) {
        final seen = [d.title('en'), d.studentSrcIn('en') ?? '', if (d.kit != 'hindi') for (final c in d.cards) ...[c.front('en'), c.back('en')]];
        for (final s in seen) {
          if (dev.hasMatch(s) && !(d.kit == 'hindi' && s.startsWith('McGregor'))) bad.add('${d.id}: $s');
        }
      }
      expect(bad, isEmpty);
      // हिंदी में कुछ नहीं बदला
      final card = cat.decks['science-acids-ph'];
      if (card != null) {
        expect(card.cards.first.front('hi'), 'pH स्केल का परिसर');
        expect(card.cards.first.front('en'), 'Range of the pH scale');
        expect(card.cards.first.back('en'), '0 to 14');
      }
    });
  }
}
