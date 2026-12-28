import 'package:oprep_style/plain.dart';

import '../core/plain_web.dart';

/// AI टीचर का पाठ (WebView) लाइट थीम में: पैकेज की फ़ाइलें अपरिवर्तित रहती हैं, यह CSS पेज खुलने के बाद ऊपर से लगता है।
/// बीच का पीला बोर्ड, रंगीन बटन और टीचर का वीडियो वैसे ही; चारों ओर की गहरी पट्टियाँ, कार्ड और पाठ क्रीम + स्याही में।
/// पैकेज में `--ink` सुनहरे बटन के अक्षर भी है, इसलिए वह चर नहीं बदलता; हर सतह अलग से।
const kAiLessonLightCss = '''
:root{color-scheme:light;--ln:#CDBF95;--mute:#4F5874}
body{background:#F3ECDA;color:#14192E}
header{background:linear-gradient(180deg,#FFFDF6,#F4EBD3)}
.ttl b{color:#14192E}.ttl span{color:#4F5874}
#steps i{background:#E9DFC4;color:#4F5874}#steps i.done{background:#CFEBD8;color:#14753B}
#dots:before{color:#4F5874}#dots i{border-color:#A99A6B;background:#FFFDF6}
#trk{background:#FBF5E6}#trk .tl{color:#14192E}#trkn{color:#14192E}#trkn small{color:#4F5874}
#trkbar{background:#E9DFC4;border-color:#A99A6B}
#trkbar u{background:repeating-linear-gradient(90deg,transparent 0 calc(100%/7 - 1.5px),#FBF5E6 calc(100%/7 - 1.5px) calc(100%/7))}
#cap,#cap.show{color:#6B4500}
.strip{background:linear-gradient(180deg,#FFFDF6,#F4EBD3)}
#lvlnow{color:#4F5874}#lvlnow b{color:#7F5200}
nav{background:linear-gradient(180deg,#F4EBD3,#FFFDF6)}
.ib,#pp{background:#A99A6B}
.ib:before,#pp:before{background:linear-gradient(180deg,#FFFFFF,#F4EBD3);box-shadow:inset 0 -3px 0 #D9CBA0}
.ib svg{stroke:#14192E}#pp svg{stroke:#7F5200;fill:#7F5200}
@keyframes ppl{50%{background:linear-gradient(180deg,#FFE9A8,#FFD35C)}}
#spd button{background:#A99A6B;color:#14192E}
#spd button:before{background:linear-gradient(180deg,#FFFFFF,#F4EBD3);box-shadow:inset 0 -3px 0 #D9CBA0}
#spd .mid small{color:#4F5874}#spv{color:#7F5200}
.gb:not(.ok):not(.no):not(.up):not(.dn){color:#14192E;background:#A99A6B}
.gb:not(.ok):not(.no):not(.up):not(.dn):before{background:linear-gradient(180deg,#FFFFFF,#F4EBD3);box-shadow:inset 0 -4px 0 #D9CBA0}
.gb:not(.ok):not(.no):not(.up):not(.dn) span{text-shadow:none}
.gb.ok{--bf:linear-gradient(180deg,#1E9A55,#14753B)}
.gb.no{--bf:linear-gradient(180deg,#D84B2C,#B83A1D)}
.gb.dn{--bf:linear-gradient(180deg,#1587AE,#0A6F89)}
.ov{background:#F3ECDAF2}
.card,#start .card{background:linear-gradient(180deg,#FFFFFF,#FFF9E9);border-color:#CDBF95}
#start .card p[style]{color:#14192E!important}.card p,.card li{color:#3A425E}.card h1{color:#14192E}.card h1 em{color:#7F5200}
.card li b{background:#F4EBD3;color:#7F5200}
.hello .say{color:#14192E}.hello .say b{color:#7F5200}
.btn.sec{background:linear-gradient(180deg,#FFFFFF,#F4EBD3);color:#14192E;box-shadow:inset 0 -4px 0 #D9CBA0,inset 0 0 0 1px #CDBF95}
#lvl .btn.sec small{color:#4F5874}
#sheet{background:#FFFDF6;border-top-color:#CDBF95;box-shadow:0 -10px 40px #0003}
#sheet h2{color:#14192E}.lim{color:#7F5200}.lim.no,#err{color:#B3261E}
#qt{background:#FFFFFF;color:#14192E;border-color:#CDBF95}#qt:focus{outline-color:#A26A00}
#mic:not(.on){background:#F4EBD3}#mic:not(.on) svg{stroke:#14192E}
.sug button{color:#14192E;border-color:#A99A6B;background:#FFFFFF}
#gt,#vsrc{color:#7F5200}#pd{border-color:#A26A00}
#pad button:not([data-k=ok]){background:linear-gradient(180deg,#FFFFFF,#F4EBD3);color:#14192E;box-shadow:inset 0 -3px 0 #D9CBA0,inset 0 0 0 1px #CDBF95}
''';

/// WebView वाले पन्ने (AI पाठ, Study Bot, माइंड मैप) लाइट थीम में: पैकेज की फ़ाइलें अपरिवर्तित रहती हैं,
/// सादे रूप की CSS (core/plain_web.dart, tools/plain_web.py से बनी) पेज के ऊपर से लगती है।
/// यह वही CSS पेज में डालने (या थीम बदलने पर हटाने) का JS है।
String plainWebJs(String css, bool light) => light
    ? "(function(){if(document.getElementById('oprepLight'))return;var e=document.createElement('style');e.id='oprepLight';e.textContent='${css.replaceAll('\n', ' ')}';(document.body||document.documentElement).appendChild(e);})();"
    : "(function(){var e=document.getElementById('oprepLight');if(e)e.remove();})();";

String aiLessonLookJs(bool light) => plainWebJs(Plain.on ? kPlainWebLesson : kAiLessonLightCss, light);
