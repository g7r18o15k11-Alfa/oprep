import '../core/plain_web.dart';

/// WebView वाले पन्ने (AI पाठ, Study Bot, माइंड मैप) लाइट थीम में: पैकेज की फ़ाइलें अपरिवर्तित रहती हैं,
/// सादे रूप की CSS (core/plain_web.dart, tools/plain_web.py से बनी) पेज के ऊपर से लगती है।
/// यह वही CSS पेज में डालने (या थीम बदलने पर हटाने) का JS है।
String plainWebJs(String css, bool light) => light
    ? "(function(){if(document.getElementById('oprepLight'))return;var e=document.createElement('style');e.id='oprepLight';e.textContent='${css.replaceAll('\n', ' ')}';(document.body||document.documentElement).appendChild(e);})();"
    : "(function(){var e=document.getElementById('oprepLight');if(e)e.remove();})();";

String aiLessonLookJs(bool light) => plainWebJs(kPlainWebLesson, light);
