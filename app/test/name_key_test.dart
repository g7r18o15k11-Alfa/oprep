import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/engine/name_key.dart';

void main() {
  test('हिंदी और अंग्रेज़ी का एक ही नाम एक ही कुंजी', () {
    const same = [
      ('राहुल', 'Rahul'), ('कमल', 'Kamal'), ('राजकुमार', 'Rajkumar'), ('सिंह', 'Singh'), ('शर्मा', 'Sharma'), ('प्रिया', 'Priya'), ('कृष्ण', 'Krishna'), //
      ('लक्ष्मी', 'Laxmi'), ('लक्ष्मी', 'Lakshmi'), ('विकास', 'Vikas'), ('विकास', 'Wikas'), ('सौरभ', 'Saurabh'), ('शैलेश', 'Shailesh'), ('फ़ातिमा', 'Fatima'), //
      ('ज़ीशान', 'Zeeshan'), ('ज्ञान', 'Gyan'), ('आरती', 'Aarti'), ('अमन', 'Aman'), ('अंजलि', 'Anjali'), ('सत्यम', 'Satyam'), ('कौशल', 'Kaushal'), ('सुनील', 'Suneel'), //
      ('यादव', 'Yadav'), ('कुमारी', 'Kumari'), ('पासवान', 'Paswan'), ('छोटू', 'Chhotu'), ('मुस्कान', 'Muskan'), ('चौधरी', 'Chaudhary'),
    ];
    final bad = [for (final (h, e) in same) if (soundOf(nameWords(h).single) != soundOf(nameWords(e).single)) '$h ${soundOf(nameWords(h).single)} ≠ $e ${soundOf(nameWords(e).single)}'];
    expect(bad, isEmpty);
  });

  test('नाम के किसी भी शब्द की शुरुआत से मिलता है, बीच से नहीं', () {
    bool hit(String name, String q) {
      final k = nameQueryKey(q);
      return k != null && searchKeys(name: name, username: 'x_1').contains(k) && nameMatches(name, q);
    }

    for (final q in ['राहु', 'राहुल', 'rah', 'Rahul', 'कुमा', 'kumar', 'राहुल कुमार', 'kumar rahul', 'यादव', 'रा', 'rahul yad']) {
      expect(hit('राहुल कुमार यादव', q), isTrue, reason: q);
      expect(hit('Rahul Kumar Yadav', q), q == 'रा' ? isFalse : isTrue, reason: 'EN $q');
    }
    for (final q in ['हुल', 'मार', 'अमित', 'राहुल सिंह', 'राहुलदेव']) {
      expect(hit('राहुल कुमार यादव', q), isFalse, reason: q);
    }
    expect(nameQueryKey('र'), isNull);
    expect(nameQueryKey('  '), isNull);
    expect(nameQueryKey('98765'), isNull);
  });

  test('username की कुंजी', () {
    expect(userQueryKey('@Rahul_9'), '@rahul_9');
    expect(searchKeys(name: '', username: 'rahul_9'), containsAll(['@ra', '@rahul_9']));
    expect(userQueryKey('राहुल'), isNull);
    expect(userQueryKey('rahul kumar'), isNull);
  });

  test('कुंजियाँ सीमा में; नाम में फ़ोन नंबर/ईमेल नहीं', () {
    expect(searchKeys(name: 'वेंकटरमनस्वामी सुब्रमण्यमप्रसाद श्रीनिवासनारायण बालकृष्णदेवराज पुरुषोत्तमलाल', username: 'a' * 20).length, lessThanOrEqualTo(90));
    expect(publicName('राहुल 9876543210'), 'राहुल');
    expect(publicName('राहुल ९८७६५४३२१०  कुमार'), 'राहुल कुमार');
    expect(publicName('राहुल \uff19\uff18\uff17\uff16 कुमार'), 'राहुल कुमार');
    expect(publicName('a\uff20b'), 'a b');
    expect(publicName('a@b'), 'a b');
    expect(publicName('क' * 60).length, 40);
  });

  test('38 ज़िले: कोई दो एक कुंजी के नहीं; हिंदी = English; लिखने के आम ढंग', () {
    expect(biharDistricts.length, 38);
    expect({for (final (h, _) in biharDistricts) districtKey(h)}.length, 38);
    for (final (h, e) in biharDistricts) {
      expect(districtKey(h), districtKey(e), reason: e);
      expect(districtLabel(h, 'en'), e);
      expect(districtLabel(e, 'hi'), h);
    }
    for (final (t, e) in [('patna', 'Patna'), ('PATNA ', 'Patna'), ('पटना, बिहार', 'Patna'), ('मुजफ्फरपुर', 'Muzaffarpur'), ('Mujaffarpur', 'Muzaffarpur'), ('छपरा', 'Saran'), ('मोतिहारी', 'East Champaran'), ('पश्चिमी चंपारण', 'West Champaran'), ('सिवान', 'Siwan'), ('बांका', 'Banka'), ('ज़िला गया', 'Gaya')]) {
      expect(biharDistrictOf(t), e, reason: t);
    }
    expect(biharDistrictOf('Ranchi'), isNull);
    expect(districtKey('राँची'), districtKey('Ranchi'));
    expect(districtLabel('Ranchi', 'hi'), 'Ranchi');
    expect(districtKey(''), '');
  });
}
