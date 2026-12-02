"""app/pubspec.yaml के `version: X.Y.Z+N` से app/lib/core/version.dart लिखता है (एक ही स्रोत)।
चलाएँ (app/ में): python3 -I ../tools/gen_version.py"""
import pathlib
import re
import sys

app = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.').resolve()
m = re.search(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$', (app / 'pubspec.yaml').read_text(encoding='utf-8'), re.M)
if not m:
    sys.exit('pubspec.yaml में version: X.Y.Z+N नहीं मिला')
name, build = m.group(1), int(m.group(2))
(app / 'lib/core/version.dart').write_text(f"""// ऐप का संस्करण — एक ही स्रोत। pubspec.yaml के `version:` से बनता है:
//   python3 -I ../tools/gen_version.py   (pubspec बदलने पर चलाएँ; test/version_test.dart मेल जाँचता है)
// GENERATED — हाथ से न बदलें।

/// pubspec का संस्करण (versionName), जैसे 0.3.1
const appVersion = '{name}';

/// pubspec का build-नंबर (versionCode का आधार; split-per-abi में ABI के हिसाब से जोड़ जुड़ता है)
const appBuild = {build};

/// About/Settings में: "v{name} ({build})"
const appVersionLabel = 'v$appVersion ($appBuild)';
""", encoding='utf-8')
print(f'version.dart → {name}+{build}')
