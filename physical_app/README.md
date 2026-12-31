# ALFA Physical (ALFA फ़िज़िकल)

भर्ती परीक्षाओं के फ़िज़िकल टेस्ट का अलग ऐप। काम की हर चीज़ `packages/oprep_physical` में है (वही OPrep का फ़िज़िकल टैब चलाती है);
यहाँ केवल खोल है: पहला पन्ना, शीर्ष पट्टी, मेनू, सहेजना, शेयर, फ़ोटो, बैकअप। फ़िज़िकल के पन्ने बदलने हों तो package में बदलें।

- **Package:** `in.alfaacademy.physical` · minSdk 24 · केवल ARM फ़ोन · इंटरनेट की अनुमति नहीं।
- **संस्करण:** `pubspec.yaml` में बदलें, फिर `dart run tool/gen_version.dart` (`lib/version.dart` लिखता है; टेस्ट मेल जाँचता है)।
- **जाँच:** `flutter analyze` और `flutter test`। झलक के चित्र: `SHOTS=/folder/ flutter test --update-goldens test/shots_test.dart`
- **चिह्न:** `node tool/make_icon.js` (Playwright)।

## APK बनाना
`ci/BUILD_TRIGGER` का अंक बढ़ाकर push करें, या GitHub Actions → "Build ALFA Physical APK" → Run workflow।
बना APK **draft release** `physical-<run>` में आता है। Actions की artifact कभी नहीं (repo सार्वजनिक है)।

## Signing
CI में कोई चाबी नहीं: वह APK debug key से sign होता है और बाँटने लायक नहीं। असली key से दोबारा sign करें
(`zipalign`, फिर `apksigner`)। हर संस्करण उसी एक key से, वरना पुराना ऐप अपडेट नहीं होगा।
अपने कंप्यूटर पर: `android/key.properties` (keyAlias, keyPassword, storeFile, storePassword) हो तो बिल्ड सीधे उसी से sign होता है; यह फ़ाइल repo में नहीं जाती।

## डेटा कहाँ है
सब इसी फ़ोन में, कहीं upload नहीं। Google backup बंद।
- `shared_preferences`: `alfa_physical_profile_v1` (नाम, लिंग, परीक्षाएँ, थीम, भाषा, आवाज़), `alfa_physical_log_v1` (अभ्यास, दौड़ें, वज़न, लक्ष्य)
- फ़ोटो: ऐप के documents folder में `physical_photos/`
- फ़ोन बदलना: मेनू → डेटा का बैकअप → एक JSON फ़ाइल (फ़ोटो समेत); नए फ़ोन में "फ़ाइल से वापस लाएँ"।
  फ़ाइल ताला-बंद (encrypted) नहीं होती: नाम, दौड़ और फ़ोटो उसमें पढ़े जा सकते हैं।
