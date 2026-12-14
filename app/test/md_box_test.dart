import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/widgets/markdown.dart';

void main() {
  test('लगातार > पंक्तियाँ एक बक्सा बनती हैं', () {
    final b = parseMarkdown('> **ट्रिक: नाम**\n> - पहला\n> - दूसरा\n\nअनुच्छेद\n\n> एक पंक्ति');
    expect(b.whereType<MdQuote>().length, 2);
    expect((b.first as MdQuote).text.split('\n').length, 3);
  });
}
