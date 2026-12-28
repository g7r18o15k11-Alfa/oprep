// Play Store वाले ऐप में छात्र Google के पन्ने पर Razorpay चुने, तब एक बार पूछना कि वह किस राज्य में है: उस बिक्री की सूचना में Google यह
// माँगता है। केवल [Flavor.playUcb] में खुलता है। चुना हुआ राज्य फ़ोन में रहता है; और किसी काम में नहीं आता।
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'gfx/game.dart';
import 'pay_ui.dart';

/// Google को जाने वाला नाम (पे-रिले pay/play.py की सूची से मिले) → हिंदी
const kStates = {
  'BIHAR': 'बिहार',
  'ANDAMAN AND NICOBAR ISLANDS': 'अंडमान और निकोबार',
  'ANDHRA PRADESH': 'आंध्र प्रदेश',
  'ARUNACHAL PRADESH': 'अरुणाचल प्रदेश',
  'ASSAM': 'असम',
  'CHANDIGARH': 'चंडीगढ़',
  'CHHATTISGARH': 'छत्तीसगढ़',
  'DADRA AND NAGAR HAVELI AND DAMAN AND DIU': 'दादरा नगर हवेली और दमन दीव',
  'DELHI': 'दिल्ली',
  'GOA': 'गोवा',
  'GUJARAT': 'गुजरात',
  'HARYANA': 'हरियाणा',
  'HIMACHAL PRADESH': 'हिमाचल प्रदेश',
  'JAMMU AND KASHMIR': 'जम्मू और कश्मीर',
  'JHARKHAND': 'झारखंड',
  'KARNATAKA': 'कर्नाटक',
  'KERALA': 'केरल',
  'LADAKH': 'लद्दाख',
  'LAKSHADWEEP': 'लक्षद्वीप',
  'MADHYA PRADESH': 'मध्य प्रदेश',
  'MAHARASHTRA': 'महाराष्ट्र',
  'MANIPUR': 'मणिपुर',
  'MEGHALAYA': 'मेघालय',
  'MIZORAM': 'मिज़ोरम',
  'NAGALAND': 'नागालैंड',
  'ODISHA': 'ओडिशा',
  'PUDUCHERRY': 'पुडुचेरी',
  'PUNJAB': 'पंजाब',
  'RAJASTHAN': 'राजस्थान',
  'SIKKIM': 'सिक्किम',
  'TAMIL NADU': 'तमिलनाडु',
  'TELANGANA': 'तेलंगाना',
  'TRIPURA': 'त्रिपुरा',
  'UTTAR PRADESH': 'उत्तर प्रदेश',
  'UTTARAKHAND': 'उत्तराखंड',
  'WEST BENGAL': 'पश्चिम बंगाल',
};

const _key = 'pay_area';

String _title(String k) => k.split(' ').map((w) => w == 'AND' ? 'and' : '${w[0]}${w.substring(1).toLowerCase()}').join(' ');

/// null = छात्र ने बंद कर दिया
Future<String?> pickState(BuildContext context) async {
  final st = AppScope.read(context), prefs = st.store.prefs;
  final old = prefs.getString(_key);
  if (kStates.containsKey(old)) return old;
  final v = await showDialog<String>(
    context: context,
    builder: (c) => Dialog(
      key: const ValueKey('state_pick'),
      backgroundColor: PayInk.paper,
      shape: const ChamferShape(fixed: true, cut: 12, side: BorderSide(color: PayInk.gold, width: 1.4)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(st.s.t('gp_area_h'), textAlign: TextAlign.center, style: payText(17, w: FontWeight.w800)),
          Text(st.s.t('gp_area_s'), textAlign: TextAlign.center, style: payText(12.5, color: PayInk.soft, w: FontWeight.w600)),
          const SizedBox(height: 6),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final e in kStates.entries)
                InkWell(
                  key: ValueKey('state_${e.key}'),
                  onTap: () => Navigator.pop(c, e.key),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: PayInk.line))),
                    child: Text(st.lang == 'en' ? _title(e.key) : e.value, style: payText(15)),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    ),
  );
  if (v != null) await prefs.setString(_key, v);
  return v;
}
