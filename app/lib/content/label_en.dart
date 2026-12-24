/// पैक के छोटे हिंदी लेबल English मोड में English में दिखें (निदेशक, 24 दिसं: English दबाने पर हिंदी न रहे)।
/// केवल तय शब्द बदलते हैं, तारीख़/पाली/साल वही। कोई अनजान हिंदी शब्द बचे तो मूल लेबल ही लौटता है (आधा-अधूरा नहीं)।
library;

final _dev = RegExp(r'[\u0900-\u097F]');

const _exam = <(String, String)>[
  // लंबे वाक्यांश पहले
  ('सहायक उत्पाद अवर निरीक्षक', 'Assistant Excise SI'),
  ('बिहार अवर निरीक्षक उत्पाद', 'Bihar Excise SI'),
  ('उत्पाद दारोगा (उत्पाद अवर निरीक्षक)', 'Excise SI'),
  ('प्रवर्त्तन दारोगा (प्रवर्त्तन अवर निरीक्षक)', 'Enforcement SI'),
  ('बिहार दारोगा (पुलिस अवर निरीक्षक)', 'Bihar Police SI'),
  ('बिहार दारोगा (प्रवर्तन अवर निरीक्षक)', 'Bihar Enforcement SI'),
  ('बिहार पुलिस (प्रवर्त्तन अवर निरीक्षक)', 'Bihar Enforcement SI'),
  ('बिहार दारोगा (वन पदाधिकारी)', 'Bihar Forest Officer'),
  ('बिहार दारोगा (मद्य निषेध उत्पाद)', 'Bihar Excise SI'),
  ('प्रवर्तन अवर निरीक्षक', 'Enforcement SI'),
  ('मद्य निषेध सिपाही', 'Excise Constable'),
  ('अग्निशमन सिपाही', 'Fire Service Constable'),
  ('होमगार्ड सिपाही', 'Home Guard Constable'),
  ('मद्य निषेध', 'Excise'),
  ('(प्रथम पाली)', '(Shift 1)'),
  ('(द्वितीय पाली)', '(Shift 2)'),
  ('(प्रा.) परीक्षा', 'Prelims'),
  ('प्रारंभिक परीक्षा', 'Prelims'),
  ('मुख्य परीक्षा', 'Mains'),
  ('स्नातक-पूर्व (UG)', 'Undergraduate'),
  ('स्नातक', 'Graduate'),
  ('कांस्टेबल', 'Constable'),
  ('सिपाही', 'Constable'),
  ('दरोगा', 'SI'),
  ('दारोगा', 'SI'),
  ('परीक्षा', 'Exam'),
  ('प्रश्न', 'question'),
  ('पाली', 'Shift'),
];

String _swap(String s, List<(String, String)> pairs) {
  var out = s;
  for (final (hi, en) in pairs) {
    out = out.replaceAll(hi, en);
  }
  return _dev.hasMatch(out) ? s : out;
}

/// "CSBC मद्य निषेध सिपाही 2024-08-07" → "CSBC Excise Constable 2024-08-07"
String pyqLabelEn(String label) => _swap(label, _exam);

/// वन-लाइनर के "★ 2016, मद्य 2022" वाले हिस्से का रूप: "2016, Excise 2022"
String paperTagEn(String tag) => _swap(tag, const [
      ('मद्य', 'Excise'),
      ('वन', 'Forest'),
      ('अग्नि', 'Fire'),
      ('होमगार्ड', 'Home Guard'),
      ('सिपाही', 'Constable'),
      ('दरोगा', 'SI'),
    ]);

/// नौकरी की योग्यता: "10वीं / 12वीं / ITI / डिप्लोमा" → "10th / 12th / ITI / Diploma"
String jobQualEn(String qual) => _swap(qual, const [
      ('पद के अनुसार (12वीं से स्नातकोत्तर और शिक्षक पात्रता)', 'as per post (12th to postgraduate, with teacher eligibility)'),
      ('(पद के अनुसार संबंधित विषय)', '(relevant subject as per post)'),
      ('(12वीं से अधिक नहीं)', '(not above 12th)'),
      ('10वीं', '10th'),
      ('12वीं', '12th'),
      ('8वीं', '8th'),
      ('स्नातकोत्तर', 'Postgraduate'),
      ('स्नातक', 'Graduate'),
      ('डिप्लोमा', 'Diploma'),
      ('पद के अनुसार', 'as per post'),
      ('पास', 'pass'),
      ('और', 'and'),
      ('या', 'or'),
    ]);
