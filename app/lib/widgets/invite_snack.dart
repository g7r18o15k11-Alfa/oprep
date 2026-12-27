// न्योते वाली नीचे की सूचना (शेयर करें, दोस्त को चुनौती): कई सेकंड रहती है, इसलिए नया पन्ना या popup खुलते ही हट जाती है,
// नहीं तो अगले पन्ने का नीचे वाला बटन (जैसे "स्टार्ट MCQ") इसके पीछे छिपता है।
import 'package:material_ui/material_ui.dart';

class InviteSnack {
  InviteSnack._();
  static ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _open;

  static void show(BuildContext context, SnackBar bar) {
    final c = ScaffoldMessenger.maybeOf(context)?.showSnackBar(bar);
    if (c == null) return;
    _open = c;
    c.closed.whenComplete(() {
      if (identical(_open, c)) _open = null;
    });
  }

  static final NavigatorObserver observer = _InviteSnackObserver();
}

class _InviteSnackObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final c = InviteSnack._open;
    if (c == null) return;
    InviteSnack._open = null;
    c.close();
  }
}
