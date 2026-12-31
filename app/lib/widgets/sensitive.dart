// v0.3.4 निजता (निदेशक: "automatic"): कोई भी रिकॉर्डिंग चल रही हो (खेल या पूरा ऐप) तो छात्र की निजी जानकारी —
// असली नाम, ईमेल, जन्मतिथि, फ़ोन — स्क्रीन पर धुंधली दिखती है, ताकि वीडियो में न आए।
// `Sensitive(child: …)` उस हिस्से को लपेटता है; RecordingController.masking (अनुमति-खिड़की से सहेजे जाने तक) सुनता है।
// दूसरों के संदेश वाली स्क्रीन (स्टडी ग्रुप, सवाल-जवाब, साथ पढ़ाई) पर रिकॉर्डिंग शुरू होते ही एक बार सूचना।
import 'package:oprep_style/plain.dart';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/recorder.dart';
import 'common.dart';
import 'shot_share.dart' show ShotMask;

class Sensitive extends StatelessWidget {
  const Sensitive({super.key, required this.child, this.controller});
  final Widget child;

  /// टेस्ट; null = RecordingController.instance
  final RecordingController? controller;

  @override
  Widget build(BuildContext context) {
    final rc = controller ?? RecordingController.instance;
    return ListenableBuilder(
      // F2.5: प्रगति/रैंक पन्ने का स्क्रीनशॉट बनते समय भी (ShotMask) धुंधला
      listenable: Listenable.merge([rc, ShotMask.active]),
      builder: (context, _) {
        if (!rc.masking && !ShotMask.active.value) return child;
        return Stack(key: const ValueKey('sensitive_masked'), children: [
          ExcludeSemantics(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.decal),
              child: child,
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: opRadius(8)),
                child: const Icon(Icons.lock_rounded, color: C.goldLight, size: 18),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// दूसरों के संदेश वाली स्क्रीन: रिकॉर्डिंग शुरू होते ही (या रिकॉर्डिंग के दौरान खुलते ही) एक बार सूचना
class OthersMessagesNotice extends StatefulWidget {
  const OthersMessagesNotice({super.key, required this.child, this.controller});
  final Widget child;
  final RecordingController? controller;
  @override
  State<OthersMessagesNotice> createState() => _OthersMessagesNoticeState();
}

class _OthersMessagesNoticeState extends State<OthersMessagesNotice> {
  RecordingController get rc => widget.controller ?? RecordingController.instance;

  /// किस रिकॉर्डिंग (startedAt) पर दिखा चुके — हर रिकॉर्डिंग में एक बार
  static final Set<int> shownFor = {};

  @override
  void initState() {
    super.initState();
    rc.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    rc.removeListener(_check);
    super.dispose();
  }

  void _check() {
    if (!mounted || !rc.recording || rc.startedAt == null) return;
    final id = rc.startedAt!.millisecondsSinceEpoch;
    if (!shownFor.add(id)) return;
    final s = AppScope.read(context).s;
    toast(context, s.t('rec_others_notice'));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
