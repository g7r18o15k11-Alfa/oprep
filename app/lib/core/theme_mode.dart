import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'package:oprep_style/plain.dart';

import 'app_state.dart';
import 'theme.dart';

/// थीम का चुनाव: डार्क (पहले से), लाइट (सुनहरा), सफ़ेद (सादा), फ़ोन जैसा (डार्क/लाइट)। रंग [Duo] से; यहाँ केवल "अभी कौन-सी" और बदलते ही पूरा पेड़ ताज़ा।
const kLooks = ['dark', 'light', 'white', 'system'];

bool lookIsLight(AppState st) => switch (st.look) {
      'light' || 'white' => true,
      'system' => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.light,
      _ => false,
    };

/// [Duo] को चुनी थीम पर रखता है; true = कुछ बदला
bool applyLook(AppState st) {
  final light = lookIsLight(st), white = st.look == 'white';
  if (light == Duo.light && white == Duo.simple) return false;
  Duo.light = light;
  Duo.simple = white;
  return true;
}

/// status bar / नीचे की पट्टी के चिह्न, थीम के हिसाब से
SystemUiOverlayStyle lookOverlay() => SystemUiOverlayStyle(
      statusBarColor: const Color(0x00000000),
      statusBarIconBrightness: Plain.on ? Brightness.dark : Brightness.light,
      statusBarBrightness: Plain.on ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: C.nav.withValues(),
      systemNavigationBarIconBrightness: Duo.light ? Brightness.dark : Brightness.light,
    );

/// पूरे ऐप को चुनी थीम में रखता है। build से पहले [Duo.light] सही होता है; चलते ऐप में बदले तो हर widget, अक्षर
/// और सजावट दोबारा बनती है (const widget और cache भी), पन्ना और उसकी स्थिति वही रहती है।
class LookScope extends StatefulWidget {
  const LookScope({super.key, required this.st, required this.child});
  final AppState st;
  final Widget child;
  @override
  State<LookScope> createState() => _LookScopeState();
}

class _LookScopeState extends State<LookScope> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    applyLook(widget.st);
    widget.st.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(LookScope old) {
    super.didUpdateWidget(old);
    if (old.st == widget.st) return;
    old.st.removeListener(_sync);
    widget.st.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didChangePlatformBrightness() => _sync();

  void _sync() {
    if (mounted && applyLook(widget.st)) refreshLook();
  }

  @override
  void dispose() {
    widget.st.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// एक ही रंग-वस्तु का मान बदला है, इसलिए Flutter को बराबर दिखती है: हर टुकड़े को ख़ुद ताज़ा करना पड़ता है।
void refreshLook() {
  void el(Element e) {
    e.markNeedsBuild();
    e.visitChildren(el);
  }

  void ro(RenderObject o) {
    if (o is RenderParagraph) {
      final t = o.text;
      o.text = const TextSpan(text: '');
      o.text = t;
    } else if (o is RenderEditable) {
      final t = o.text;
      o.text = const TextSpan(text: '');
      o.text = t;
    } else if (o is RenderDecoratedBox) {
      final d = o.decoration;
      o.decoration = const BoxDecoration(color: Color(0x00000001));
      o.decoration = d;
    }
    o.markNeedsPaint();
    o.visitChildren(ro);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root == null) return;
  root.visitChildren(el);
  for (final v in RendererBinding.instance.renderViews) {
    v.visitChildren(ro);
  }
}
