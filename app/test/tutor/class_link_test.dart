import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:oprep/tutor/class_board.dart';
import 'package:oprep/tutor/class_link.dart';

void main() {
  test('सर्वर को संदेश पूरी नाप के साथ जाता है (Python सर्वर टुकड़ों वाला नहीं पढ़ता)', () async {
    final srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    Map<String, dynamic>? got;
    var length = -1;
    srv.listen((q) async {
      length = q.contentLength;
      got = jsonDecode(await utf8.decodeStream(q)) as Map<String, dynamic>;
      q.response.write('{"ok":1}');
      await q.response.close();
    });
    final k = ClassLink(server: Uri.parse('http://127.0.0.1:${srv.port}'), classId: 'c', uid: 's1', name: 'अनिता', board: ClassBoard(pages: 1), dev: 'd' * 32);
    await HttpOverrides.runWithHttpOverrides(() => k.raiseHand(true), _Real());
    expect(length, greaterThan(0));
    expect([got!['t'], got!['ok'], got!['name']], ['hand', true, 'अनिता']);
    await srv.close(force: true);
  });
}

class _Real extends HttpOverrides {}
