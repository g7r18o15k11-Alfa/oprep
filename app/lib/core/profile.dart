import 'storage.dart';

const categories = ['UR', 'EWS', 'BC', 'EBC', 'SC', 'ST'];
const genders = ['M', 'F', 'T'];
const educationLevels = ['below10', '10', '12', 'graduate', 'pg'];
const domicileStates = ['BR', 'JH', 'UP', 'WB', 'OT'];

int eduRank(String e) => switch (e) { 'below10' => 0, '10' => 1, '12' => 2, 'graduate' => 3, 'pg' => 4, _ => 0 };

/// छात्र-जानकारी — शुरुआत में ही भरवाई जाती है (निदेशक), My Progress → सेटिंग से बदल सकते हैं।
/// ट्रायल में सब इसी फ़ोन में। दूसरों को कभी नहीं दिखेगा: फ़ोन, जन्मतिथि, श्रेणी, लंबाई-वज़न, अंक।
class Profile {
  String name = '';
  String? dob; // yyyy-mm-dd
  String gender = 'M';
  String category = 'UR';
  String domicile = 'BR';
  String education = '12';
  double? heightCm;
  double? chestCm;
  double? weightKg;
  List<String> exams = [];
  bool guardianConsent = false;
  String? consentDate;
  String createdAt = '';

  /// पढ़ाई का स्तर: beginner (🌱 शुरुआत) · intermediate (📘 मध्यम) · advanced (🔥 एडवांस); null = अभी चुना नहीं (मध्यम माना)
  String? level;

  /// ज़िला (वैकल्पिक) — लीडरबोर्ड/प्रोफ़ाइल में दूसरों को दिखता है (निजता नीति के अनुसार)
  String? district;

  bool get domicileBihar => domicile == 'BR';

  int? ageOn(DateTime on) {
    if (dob == null) return null;
    final b = parseDay(dob!);
    var a = on.year - b.year;
    if (on.month < b.month || (on.month == b.month && on.day < b.day)) a--;
    return a;
  }

  Map<String, Object?> toJson() => {
        'name': name, 'dob': dob, 'gender': gender, 'category': category, 'domicile': domicile, 'education': education,
        'height': heightCm, 'chest': chestCm, 'weight': weightKg, 'exams': exams, 'consent': guardianConsent,
        'consentDate': consentDate, 'created': createdAt, if (level != null) 'level': level, if (district != null) 'district': district,
      };

  static Profile fromJson(Map<String, dynamic> j) => Profile()
    ..name = (j['name'] as String?) ?? ''
    ..dob = j['dob'] as String?
    ..gender = (j['gender'] as String?) ?? 'M'
    ..category = (j['category'] as String?) ?? 'UR'
    ..domicile = (j['domicile'] as String?) ?? 'BR'
    ..education = (j['education'] as String?) ?? '12'
    ..heightCm = (j['height'] as num?)?.toDouble()
    ..chestCm = (j['chest'] as num?)?.toDouble()
    ..weightKg = (j['weight'] as num?)?.toDouble()
    ..exams = List<String>.from(j['exams'] as List? ?? const [])
    ..guardianConsent = j['consent'] == true
    ..consentDate = j['consentDate'] as String?
    ..createdAt = (j['created'] as String?) ?? ''
    ..level = j['level'] as String?
    ..district = j['district'] as String?;

  Profile copy() => fromJson(toJson());
}
