// थीम बदलना: app/lib/core/theme_mode.dart की प्रति ("फ़ोन जैसा" छोड़कर)।
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';

import 'app_state.dart';

bool _apply(String look) {
  final light = look != 'dark', white = look == 'white';
  if (light == Duo.light && white == Duo.simple) return false;
  Duo.light = light;
  Duo.simple = white;
  return true;
}

SystemUiOverlayStyle lookOverlay() => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Plain.on ? Brightness.dark : Brightness.light,
      statusBarBrightness: Plain.on ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: G.page.withValues(),
      systemNavigationBarIconBrightness: Plain.on ? Brightness.dark : Brightness.light,
    );

/// पूरे ऐप को चुनी थीम में रखता है
class LookScope extends StatefulWidget {
  const LookScope({super.key, required this.st, required this.child});
  final AppState st;
  final Widget child;
  @override
  State<LookScope> createState() => _LookScopeState();
}

class _LookScopeState extends State<LookScope> {
  @override
  void initState() {
    super.initState();
    _apply(widget.st.look);
    widget.st.addListener(_sync);
  }

  void _sync() {
    if (mounted && _apply(widget.st.look)) refreshLook();
  }

  @override
  void dispose() {
    widget.st.removeListener(_sync);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// एक ही रंग-वस्तु ([Duo]) का मान बदला है, इसलिए Flutter को बराबर दिखती है: हर टुकड़े को ख़ुद ताज़ा करना पड़ता है।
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
      o.decoration = const BoxDecoration();
      o.decoration = d;
    }
    o.markNeedsPaint();
    o.visitChildren(ro);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(el);
  for (final v in RendererBinding.instance.renderViews) {
    v.visitChildren(ro);
  }
}
