// दोस्त-खोज की कुंजियाँ (28 दिसं 2026): "राहुल", "Rahul" और "rahool" एक ही कुंजी बनें, ताकि छात्र जिस लिपि में लिखे नाम मिल जाए।
// Firestore में "contains" नहीं होता, इसलिए नाम के हर शब्द के शुरुआती टुकड़े सूची (k) में रखे जाते हैं:
//   '~rhul' = बोली का ढाँचा (दोनों लिपियों का एक) · 'रा' = बहुत छोटा टुकड़ा जस का तस · '@rahul' = username के टुकड़े

const _cons = {
  'क': 'k', 'ख': 'k', 'ग': 'g', 'घ': 'g', 'ङ': 'n', 'च': 'c', 'छ': 'c', 'ज': 'j', 'झ': 'j', 'ञ': 'n', //
  'ट': 't', 'ठ': 't', 'ड': 'd', 'ढ': 'd', 'ण': 'n', 'त': 't', 'थ': 't', 'द': 'd', 'ध': 'd', 'न': 'n', //
  'प': 'p', 'फ': 'f', 'ब': 'b', 'भ': 'b', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'ळ': 'l', 'व': 'v', //
  'श': 's', 'ष': 's', 'स': 's', 'ह': 'h',
};
const _vow = {
  'अ': 'a', 'आ': 'a', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', 'ऋ': 'ri', 'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au', 'ऑ': 'o', 'ऍ': 'e', //
  'ा': 'a', 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u', 'ृ': 'ri', 'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au', 'ॉ': 'o', 'ॅ': 'e', //
  'ं': 'n', 'ँ': 'n',
};
// रोमन में एक ही ध्वनि की अलग-अलग वर्तनी (लंबे टुकड़े पहले)
const _latin = [
  ('chh', 'c'), ('ch', 'c'), ('ksh', 'ks'), ('ck', 'k'), ('sh', 's'), ('kh', 'k'), ('gh', 'g'), ('jh', 'j'), ('th', 't'), ('dh', 'd'), ('bh', 'b'), //
  ('ph', 'f'), ('ee', 'i'), ('oo', 'u'), ('q', 'k'), ('w', 'v'), ('z', 'j'), ('x', 'ks'), ('y', 'i'),
];

bool _deva(int c) => c >= 0x900 && c <= 0x97f;

/// नाम → शब्द (छोटे अक्षर, नुक़्ता/चिह्न हटे)। अंक और चिह्न शब्द तोड़ते हैं।
List<String> nameWords(String s) => s
    .toLowerCase()
    // जुड़े नुक़्ता-अक्षर (क़ ख़ ग़ ज़ ड़ ढ़ फ़ य़) को सादे अक्षर में; अलग नुक़्ता (U+093C) और अदृश्य जोड़ हटें
    .split('')
    .map((c) => const {'\u0958': 'क', '\u0959': 'ख', '\u095a': 'ग', '\u095b': 'ज', '\u095c': 'ड', '\u095d': 'ढ', '\u095e': 'फ', '\u095f': 'य', '\u093c': '', '\u200c': '', '\u200d': ''}[c] ?? c)
    .join()
    .split(RegExp('[^a-z\u0900-\u0963\u0970-\u097f]+'))
    .where((w) => w.isNotEmpty)
    .toList();

/// एक शब्द का बोली-ढाँचा: बीच का "a" हटता है (राहुल → rahul → rhul; kamal/कमल → kml), y और i एक (चौधरी/Chaudhary), दोहरे अक्षर एक
String soundOf(String word) {
  final b = StringBuffer();
  for (var i = 0; i < word.length; i++) {
    final c = word[i];
    // ज्ञ = "gy" (ज्ञान/Gyan)
    if (c == 'ज' && word.startsWith('ज्ञ', i)) {
      b.write('gy');
      i += 2;
      continue;
    }
    b.write(_deva(word.codeUnitAt(i)) ? (_cons[c] ?? _vow[c] ?? '') : c);
  }
  var r = b.toString();
  for (final (x, y) in _latin) {
    r = r.replaceAll(x, y);
  }
  // सिंह/Singh, और "ं" के आगे m/n का फ़र्क़ (संबित/Sambit)
  r = r.replaceAll('ngh', 'nh').replaceAll('sing', 'sinh').replaceAll('mb', 'nb').replaceAll('mp', 'np');
  if (r.isEmpty) return '';
  r = r[0] + r.substring(1).replaceAll('a', '');
  return r.replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);
}

/// पूरे पाठ का ढाँचा एक साथ (ज़िला: "पश्चिम चंपारण" = "Paschim Champaran")
String soundAll(String s) => nameWords(s).map(soundOf).join();

const _soundMin = 2, _soundMax = 8, _wordMin = 2, _wordMax = 3, _userMin = 2, _userMax = 20;

/// खोज-सूची में रखने की कुंजियाँ (≤ 90; नियम की सीमा)
List<String> searchKeys({required String name, required String username}) {
  final out = <String>{};
  final u = username.toLowerCase();
  for (var n = _userMin; n <= u.length && n <= _userMax; n++) {
    out.add('@${u.substring(0, n)}');
  }
  for (final w in nameWords(name).take(5)) {
    final s = soundOf(w);
    for (var n = _soundMin; n <= s.length && n <= _soundMax; n++) {
      out.add('~${s.substring(0, n)}');
    }
    for (var n = _wordMin; n <= w.length && n <= _wordMax; n++) {
      out.add(w.substring(0, n));
    }
  }
  return out.take(90).toList();
}

String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

/// नाम के लिखे टुकड़े से पूछने की कुंजी (null = बहुत छोटा)। कई शब्द हों तो सबसे लंबे से; बाकी शब्द [nameMatches] जाँचता है।
String? nameQueryKey(String typed) {
  final ws = nameWords(typed);
  if (ws.isEmpty) return null;
  final w = ws.reduce((a, b) => soundOf(b).length > soundOf(a).length ? b : a);
  final s = soundOf(w);
  if (s.length >= _soundMin) return '~${_cut(s, _soundMax)}';
  return w.length >= _wordMin ? _cut(w, _wordMax) : null;
}

/// username के लिखे टुकड़े की कुंजी (null = username जैसा नहीं)
String? userQueryKey(String typed) {
  final t = typed.trim().toLowerCase().replaceFirst(RegExp('^@ *'), '');
  return RegExp(r'^[a-z0-9_]{2,20}$').hasMatch(t) ? '@$t' : null;
}

/// लिखा हर शब्द नाम के किसी शब्द की शुरुआत हो (जस का तस या बोली में)
bool nameMatches(String name, String typed) {
  final ns = nameWords(name);
  final ss = [for (final n in ns) soundOf(n)];
  for (final w in nameWords(typed)) {
    final s = soundOf(w);
    if (!ns.any((n) => n.startsWith(w)) && !(s.length >= _soundMin && ss.any((n) => n.startsWith(s)))) return false;
  }
  return true;
}

/// खोज में दिखने वाला नाम: अंक (चौड़े ０-９ भी) और @ (फ़ोन नंबर/ईमेल) हटे, ≤ 40
String publicName(String name) => _cut(name.replaceAll(RegExp('[0-9०-९\uff10-\uff19@\uff20]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim(), 40).trim();

/// बिहार के 38 ज़िले (हिंदी, English): चुनने की सूची। बाकी राज्यों के ज़िले लिखकर।
const biharDistricts = [
  ('अररिया', 'Araria'), ('अरवल', 'Arwal'), ('औरंगाबाद', 'Aurangabad'), ('बाँका', 'Banka'), ('बेगूसराय', 'Begusarai'), ('भागलपुर', 'Bhagalpur'), //
  ('भोजपुर', 'Bhojpur'), ('बक्सर', 'Buxar'), ('दरभंगा', 'Darbhanga'), ('पूर्वी चंपारण', 'East Champaran'), ('गया', 'Gaya'), ('गोपालगंज', 'Gopalganj'), //
  ('जमुई', 'Jamui'), ('जहानाबाद', 'Jehanabad'), ('कैमूर', 'Kaimur'), ('कटिहार', 'Katihar'), ('खगड़िया', 'Khagaria'), ('किशनगंज', 'Kishanganj'), //
  ('लखीसराय', 'Lakhisarai'), ('मधेपुरा', 'Madhepura'), ('मधुबनी', 'Madhubani'), ('मुंगेर', 'Munger'), ('मुज़फ़्फ़रपुर', 'Muzaffarpur'), ('नालंदा', 'Nalanda'), //
  ('नवादा', 'Nawada'), ('पटना', 'Patna'), ('पूर्णिया', 'Purnia'), ('रोहतास', 'Rohtas'), ('सहरसा', 'Saharsa'), ('समस्तीपुर', 'Samastipur'), //
  ('सारण', 'Saran'), ('शेखपुरा', 'Sheikhpura'), ('शिवहर', 'Sheohar'), ('सीतामढ़ी', 'Sitamarhi'), ('सीवान', 'Siwan'), ('सुपौल', 'Supaul'), //
  ('वैशाली', 'Vaishali'), ('पश्चिम चंपारण', 'West Champaran'),
];

// आम दूसरे नाम → ऊपर का English नाम
const _alias = {
  'gayaji': 'Gaya', 'chapra': 'Saran', 'chhapra': 'Saran', 'छपरा': 'Saran', 'motihari': 'East Champaran', 'मोतिहारी': 'East Champaran', //
  'bettiah': 'West Champaran', 'betia': 'West Champaran', 'बेतिया': 'West Champaran', 'bhabua': 'Kaimur', 'भभुआ': 'Kaimur', 'ara': 'Bhojpur', 'arrah': 'Bhojpur', 'आरा': 'Bhojpur', //
  'sasaram': 'Rohtas', 'सासाराम': 'Rohtas', 'बिहारशरीफ': 'Nalanda', 'biharsharif': 'Nalanda', 'hajipur': 'Vaishali', 'हाजीपुर': 'Vaishali', //
  'पूर्वीचंपारण': 'East Champaran', 'पूर्वचंपारण': 'East Champaran', 'purvichamparan': 'East Champaran', 'purbichamparan': 'East Champaran', 'purbachamparan': 'East Champaran', //
  'पश्चिमचंपारण': 'West Champaran', 'पश्चिमीचंपारण': 'West Champaran', 'pashchimchamparan': 'West Champaran', 'paschimchamparan': 'West Champaran', 'pashchimichamparan': 'West Champaran', //
  'jahanabad': 'Jehanabad', 'purnea': 'Purnia', 'monghyr': 'Munger', 'shivhar': 'Sheohar',
};

final Map<String, String> _distBySound = () {
  final m = <String, String>{};
  for (final (hi, en) in biharDistricts) {
    m[soundAll(hi)] = en;
    m[soundAll(en)] = en;
  }
  for (final e in _alias.entries) {
    m[soundAll(e.key)] = e.value;
  }
  return m;
}();

/// लिखा ज़िला बिहार के किस ज़िले का है (English नाम) — "patna", "पटना", "Patna, Bihar", "ज़िला पटना" सब एक। null = सूची से बाहर
String? biharDistrictOf(String typed) {
  final ws = nameWords(typed)..removeWhere((w) => const {'bihar', 'बिहार', 'district', 'dist', 'jila', 'zila', 'जिला', 'जनपद'}.contains(w));
  return _distBySound[ws.map(soundOf).join()];
}

/// ज़िले की खोज-कुंजी (`dk`): बिहार का ज़िला हो तो उसका एक ही रूप, वरना लिखे का ढाँचा
String districtKey(String typed) {
  final en = biharDistrictOf(typed);
  return _cut(en != null ? en.toLowerCase() : soundAll(typed), 40);
}

/// दिखाने का नाम, चुनी भाषा में
String districtLabel(String typed, String lang) {
  final en = biharDistrictOf(typed);
  if (en == null) return typed.trim();
  return lang == 'en' ? en : biharDistricts.firstWhere((d) => d.$2 == en).$1;
}
