/// कौन-सी परीक्षा छात्र को दिखे। एक ही जगह का स्विच; सामग्री और मास्टर बैंक में कुछ नहीं मिटता।
///
/// निदेशक, 26 दिसंबर 2026:
///  • जिस परीक्षा का नाम दिखे, उसका अपना विश्लेषण, ALFA नोट, वन-लाइनर और MCQ हों (सबमें एक ही NCERT नोट काफ़ी नहीं)।
///  • अभी केवल केंद्र और बिहार। बाकी राज्य बाद में, जब छात्र अपना राज्य चुनेगा (बंगाल और UP पहले)।
library;

/// 'IN' = केंद्र; बाकी = राज्य-कोड। '*' = कई राज्यों का समूह
class ShelfExam {
  const ShelfExam(this.region, {this.ready = false});
  final String region;

  /// इस परीक्षा की अपनी सामग्री ऐप में पूरी जुड़ चुकी है। true करने से पहले test/exam_shelf_test.dart पास हो।
  final bool ready;
}

/// अभी खुले क्षेत्र
const openRegions = {'IN', 'BR'};

const examShelf = <String, ShelfExam>{
  'sipahi': ShelfExam('BR', ready: true),
  'daroga': ShelfExam('BR', ready: true),
  'ntpc': ShelfExam('IN', ready: true),
  'sscgd': ShelfExam('IN', ready: true),
  'agniveer': ShelfExam('IN', ready: true),
  'bssc': ShelfExam('BR', ready: true),
  'ssc_chsl': ShelfExam('IN', ready: true),
  'ssc_cgl': ShelfExam('IN', ready: true),
  'capf': ShelfExam('IN', ready: true),
  'rpf': ShelfExam('IN', ready: true),
  'alp': ShelfExam('IN', ready: true),
  'ssc_mts': ShelfExam('IN', ready: true),
  'ssc_cpo': ShelfExam('IN', ready: true),
  'rrb_groupd': ShelfExam('IN', ready: true),
  'ntpc_cbt2': ShelfExam('IN', ready: true),
  'bpsc': ShelfExam('BR', ready: true),
  'bpsc_ldc': ShelfExam('BR', ready: true), // LDC, ASO और अंकेक्षक (सामान्य अध्ययन)
  'bpsc_aedo': ShelfExam('BR', ready: true),
  'bihar_civil_court': ShelfExam('BR', ready: true), // लिपिक और परिचारी
  'vidhan_parishad': ShelfExam('BR', ready: true),
  'patna_high_court': ShelfExam('BR', ready: true), // असिस्टेंट और मज़दूर
  'bihar_fireman_homeguard': ShelfExam('BR', ready: true),
  'bssc_office_attendant': ShelfExam('BR', ready: true),
  'bssc_field_assistant': ShelfExam('BR', ready: true),
  'bssc_ldc_welfare': ShelfExam('BR', ready: true),
  'upsc_prelims': ShelfExam('IN', ready: true),
  'upsc_cse': ShelfExam('IN'), // मास्टर बैंक की पुरानी id; छात्र को 'upsc_prelims' दिखता है, इसलिए ready कभी true नहीं
  'nda': ShelfExam('IN', ready: true),
  'cds': ShelfExam('IN', ready: true),
  'je': ShelfExam('IN'), // तकनीकी परीक्षा: निदेशक, 26 दिसंबर 2026, कवर नहीं करते (ready कभी true नहीं)
  'ssc_matric': ShelfExam('IN', ready: true),
  'ssc_steno': ShelfExam('IN', ready: true),
  'ssc_other': ShelfExam('IN'),
  'up_constable': ShelfExam('UP'),
  'up_si': ShelfExam('UP'),
  'upsssc': ShelfExam('UP'),
  'uppsc': ShelfExam('UP'),
  'mppsc': ShelfExam('MP'),
  'rpsc': ShelfExam('RJ'),
  'state_psc': ShelfExam('*'),
};

/// सूची में न हो, तैयार न हो या उसका राज्य अभी बंद हो, तो नहीं दिखती
bool examShown(String id) {
  final e = examShelf[id];
  return e != null && e.ready && openRegions.contains(e.region);
}

/// जिनके असली प्रश्न-पत्र कभी नहीं छपते: "PYQ" की जगह "सेना के नमूना पेपर" (निदेशक, 27 दिसं 2026)
const sampleExams = {'agniveer'};

/// जिनका कोई पूरा असली पेपर ऐप में नहीं (PYQ प्रश्न हैं): हफ़्ते का काम "पुराना पेपर" इनमें PYQ अभ्यास से पूरा होता है।
/// सूची की सच्चाई test/exam_buttons_test.dart जाँचता है।
const noFullPaperExams = {'alp', 'capf', 'rrb_groupd', 'ssc_cgl', 'ssc_chsl', 'ssc_cpo', 'ssc_mts', 'sscgd'};
