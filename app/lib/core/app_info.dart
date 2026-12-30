// "ऐप के बारे में" पन्ने की सामग्री (निदेशक, 30 दिसं 2026: हर ऐप के साइड पैनल में संस्करण और फीचर एक पन्ने पर)।
// नया संस्करण बनाते समय [appLog] के सबसे ऊपर उसकी पंक्ति जोड़ें; app_info_screen_test.dart मेल न होने पर रुकता है।
// हर बात Play और Direct दोनों में सच हो। Play की नीति: यहाँ डाउनलोड पन्ने, APK या भुगतान का शब्द कभी नहीं।

/// (हिंदी, English)
typedef Duet = (String, String);

/// (संस्करण, build, तारीख़ YYYY-MM-DD, नया क्या) — सबसे नया ऊपर
const appLog = <(String, int, String, List<Duet>)>[
  ('0.6.7', 40, '2026-12-30', [
    ('11 नई परीक्षाएँ: NDA, CDS, UPSC प्रारंभिक, SSC मैट्रिक, SSC स्टेनो और बिहार की 6', '11 new exams: NDA, CDS, UPSC Prelims, SSC Matric, SSC Steno and 6 Bihar exams'),
    ('249 और टॉपिक के नोट्स, वन-लाइनर और MCQ', 'Notes, one-liners and MCQs for 249 more topics'),
    ('मॉक में करंट अफ़ेयर्स का बँटवारा असली पेपर जैसा', 'Current affairs in mocks spread across areas, as in real papers'),
    ('साइड पैनल में "ऐप के बारे में"', '"About this app" in the side panel'),
  ]),
  ('0.6.6', 39, '2026-12-28', [
    ('आज का मिशन: रोज़ के 6 और हफ़्ते के 3 काम', "Today's mission: 6 daily and 3 weekly tasks"),
    ('वन-लाइनर एक लगातार सूची में, अगली बार वहीं से शुरू', 'One-liners in one continuous list that resumes where you stopped'),
    ('दौड़ में बोलने वाला कोच', 'A voice coach while you run'),
  ]),
  ('0.6.4', 34, '2026-12-27', [
    ('नई परीक्षाएँ जुड़ीं', 'More exams added'),
    ('तीन रूप: डार्क, लाइट और सफ़ेद', 'Three looks: dark, light and white'),
  ]),
  ('0.6.3', 33, '2026-12-27', [
    ('मेरी डायरी, पसंदीदा और समाचार', 'My diary, favourites and news'),
  ]),
];

/// (खंड, आइकन की कुंजी, पंक्तियाँ); नाम वही जो साइड पैनल में
const appFeatures = <(Duet, String, List<Duet>)>[
  (('पढ़ाई', 'Study'), 'study', [
    ('हर टॉपिक के स्टडी नोट्स, वन-लाइनर और MCQ अभ्यास', 'Study notes, one-liners and MCQ practice for every topic'),
    ('एसेंशियल किट, करंट अफ़ेयर्स और मास्टर बैंक', 'Essential Kit, current affairs and Master bank'),
    ('AI टीचर, Study Bot और माइंड मैप', 'AI teacher, Study Bot and mind maps'),
    ('मेरी डायरी और पसंदीदा', 'My diary and favourites'),
  ]),
  (('टेस्ट', 'Tests'), 'test', [
    ('मॉक टेस्ट और पिछले सालों के प्रश्न', "Mock tests and previous years' questions"),
    ('ग़लतियाँ और सुधार: छूटे प्रश्न दोबारा', 'Mistakes & fixes: try missed questions again'),
  ]),
  (('नौकरी और फ़िज़िकल', 'Jobs and physical'), 'job', [
    ('नौकरी की सूचना, योग्यता जाँच और सिलेबस', 'Job notifications, eligibility check and syllabus'),
    ('फ़िज़िकल टेस्ट की तैयारी और दौड़ का रिकॉर्ड', 'Physical test training and running records'),
  ]),
  (('खेल', 'Games'), 'game', [
    ('OP आर्केड: गणित, शब्द और तेज़ जवाब के खेल', 'OP Arcade: maths, word and quick-answer games'),
    ('दोस्त के साथ Coin Loot, सिक्के और अवतार', 'Coin Loot with a friend, coins and avatars'),
  ]),
  (('और', 'More'), 'more', [
    ('पूरा ऐप हिंदी और English में', 'The whole app in Hindi and English'),
    ('पढ़ाई का वीडियो रिकॉर्ड करें', 'Record a video of your study'),
  ]),
];

const _mHi = ['जनवरी', 'फ़रवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', 'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर'];
const _mEn = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

/// '2026-12-28' → 28 दिसंबर 2026
String appLogDate(String d, {required bool en}) {
  final p = d.split('-').map(int.parse).toList();
  return '${p[2]} ${(en ? _mEn : _mHi)[p[1] - 1]} ${p[0]}';
}
