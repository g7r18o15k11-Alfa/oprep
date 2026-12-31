import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_style/oprep_style.dart';
import 'package:oprep_style/plain.dart';

import '../format.dart';
import '../models.dart';
import '../pet_engine.dart';
import '../pet_rules.dart';
import '../physical_log.dart';
import '../strings.dart';
import '../theme.dart';
import 'home_widgets.dart';

// कूद और गोले की अपनी फ़ोटो। फ़ाइलें और चुनना host का काम; यहाँ केवल दिखाना और बताना कि क्या दबा।

/// जिन स्पर्धाओं की फ़ोटो रखी जाती है।
const photoEvents = {PetEvent.highJump, PetEvent.longJump, PetEvent.shotPut};

/// फ़ोटो दिखाने वाला (टेस्ट में बना हुआ चित्र देने के लिए बदला जा सकता है)।
typedef PhotoBuilder = Widget Function(BuildContext context, PhotoRef photo, BoxFit fit);

/// host से आए फ़ोटो-काम। [onAdd] न हो तो फ़ोटो का पूरा हिस्सा छिपा रहता है।
class PhotoActions {
  const PhotoActions({this.photos = const [], this.onAdd, this.onDelete, this.onShare, this.builder});
  final List<PhotoRef> photos;
  final void Function(PetExam exam, PetEvent event)? onAdd;
  final ValueChanged<PhotoRef>? onDelete, onShare;
  final PhotoBuilder? builder;

  bool shows(PetEvent e) => onAdd != null && photoEvents.contains(e);
}

/// कैमरा या गैलरी? true = कैमरा, false = गैलरी, null = रद्द।
Future<bool?> showPhotoSourceSheet(BuildContext context, {required String lang, required DateTime date}) {
  final s = PStrings(lang);
  return showPSheet<bool>(
    context,
    (c) => Column(key: const ValueKey('ph_source'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(s.t('ph_source'), style: pH2.copyWith(color: Plain.title(PC.text))),
      Text(s.f('ph_date_note', {'d': fmtDate(s, date)}), style: pSmall),
      const SizedBox(height: 8),
      PButton(label: s.t('ph_camera'), icon: Icons.photo_camera_rounded, onPressed: () => Navigator.of(c).pop(true)),
      const SizedBox(height: 4),
      PButton(label: s.t('ph_gallery'), icon: Icons.photo_library_rounded, outline: true, onPressed: () => Navigator.of(c).pop(false)),
    ]),
  );
}

/// उस दिन की नाप (उसी दिन की आख़िरी); null = दर्ज नहीं।
num? _valueOn(PhysicalLog log, EventRule rule, DateTime date) {
  num? v;
  for (final x in log.samples(rule.event)) {
    if (DateUtils.isSameDay(x.day, date)) v = PetEngine.normalize(rule, x.value);
  }
  return v;
}

String _valueText(PStrings s, EventRule rule, num? v) => v == null ? s.t('ph_no_value') : fmtEventValue(s, rule.event, v, wholeFeet: rule.wholeFeet);

/// खुली पट्टी में अभ्यास की सूची के नीचे: "पहले | अब", सब फ़ोटो (नई पहले), और फ़ोटो जोड़ना।
class PhotoDiary extends StatelessWidget {
  const PhotoDiary({super.key, required this.log, required this.rule, required this.s, required this.actions});
  final PhysicalLog log;
  final EventRule rule;
  final PStrings s;
  final PhotoActions actions;

  List<PhotoRef> _sorted() {
    final l = [
      for (final (i, p) in actions.photos.indexed)
        if (p.exam == log.exam && p.event == rule.event) (i, p),
    ]..sort((a, b) {
        final c = DateUtils.dateOnly(b.$2.date).compareTo(DateUtils.dateOnly(a.$2.date));
        return c != 0 ? c : b.$1.compareTo(a.$1); // एक ही दिन की: बाद में जोड़ी पहले
      });
    return [for (final x in l) x.$2];
  }

  void _open(BuildContext context, PhotoRef p) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PhotoView(photo: p, value: _valueOn(log, rule, p.date), rule: rule, s: s, actions: actions),
      ));

  @override
  Widget build(BuildContext context) {
    final photos = _sorted();
    return Column(key: ValueKey('ph_photos_${log.exam.id}_${rule.event.id}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.only(left: 6, bottom: 4), child: Text(s.t('ph_title'), style: pH3.copyWith(color: Plain.title(PC.text)))),
      if (photos.length >= 2) ...[_compare(context, photos.last, photos.first), const SizedBox(height: 8)],
      SizedBox(
        height: 124,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          _AddTile(label: s.t('ph_add'), onTap: () => actions.onAdd!(log.exam, rule.event)),
          for (final p in photos)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: SizedBox(width: 104, child: _tile(context, p, key: ValueKey('ph_photo_${p.path}'))),
            ),
        ]),
      ),
      const SizedBox(height: 6),
      Text(s.t('ph_local'), style: pSmall),
    ]);
  }

  Widget _tile(BuildContext context, PhotoRef p, {Key? key, String? tag, bool gold = false}) => _PhotoTile(
        key: key,
        photo: p,
        value: _valueText(s, rule, _valueOn(log, rule, p.date)),
        date: fmtDate(s, p.date),
        tag: tag,
        gold: gold,
        builder: actions.builder,
        onTap: () => _open(context, p),
      );

  Widget _compare(BuildContext context, PhotoRef old, PhotoRef now) {
    final a = _valueOn(log, rule, old.date), b = _valueOn(log, rule, now.date);
    final (line, color) = DateUtils.isSameDay(old.date, now.date)
        ? (s.t('ph_same_day'), PC.muted)
        : a == null || b == null
            ? (s.t('ph_need_values'), PC.muted)
            : switch (graphChange(s, log.rules, rule.event, [PetSample(old.date, a), PetSample(now.date, b)], exactDays: true)) {
                (final t, 1) => (t, PC.greenText),
                (final t, -1) => (t, PC.redText),
                (final t, _) => (t, PC.text),
              };
    return Column(key: const ValueKey('ph_compare'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: AspectRatio(aspectRatio: .86, child: _tile(context, old, tag: s.t('ph_before')))),
        const SizedBox(width: 8),
        Expanded(child: AspectRatio(aspectRatio: .86, child: _tile(context, now, tag: s.t('ph_now'), gold: true))),
      ]),
      const SizedBox(height: 6),
      Text(line, key: const ValueKey('ph_compare_line'), textAlign: TextAlign.center, style: pH3.copyWith(color: color)),
    ]);
  }
}

/// host का चित्र, नहीं तो फ़ाइल; फ़ाइल न मिले तो सादी जगह।
class _Photo extends StatelessWidget {
  const _Photo({required this.photo, required this.fit, this.builder, this.missing});
  final PhotoRef photo;
  final BoxFit fit;
  final PhotoBuilder? builder;
  final String? missing;

  @override
  Widget build(BuildContext context) {
    if (builder != null) return builder!(context, photo, fit);
    return LayoutBuilder(
      // छोटे खाने के लिए पूरी फ़ोटो याद में न खोलें
      builder: (context, c) => Image.file(
        File(photo.path),
        fit: fit,
        cacheWidth: fit == BoxFit.cover && c.maxWidth.isFinite ? (c.maxWidth * MediaQuery.devicePixelRatioOf(context) * 1.4).ceil() : null,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => ColoredBox(
          color: PC.line,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.image_not_supported_outlined, color: PC.muted, size: 30),
            if (missing != null) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text(missing!, textAlign: TextAlign.center, style: pBody)),
          ]),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({super.key, required this.photo, required this.value, required this.date, required this.onTap, this.tag, this.gold = false, this.builder});
  final PhotoRef photo;
  final String value, date;
  final String? tag;
  final bool gold;
  final PhotoBuilder? builder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const cut = ChamferShape(cut: 10.5); // किनार से ज़रा भीतर, ताकि कोने पर फ़ोटो न झाँके
    // फ़ोटो के ऊपर के अक्षर: काली छाया पर सफ़ेद, दोनों थीम में एक जैसे
    return Semantics(
      button: true,
      label: [?tag, date, value].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: ShapeDecoration(shape: ChamferShape(cut: 9, side: BorderSide(color: gold ? G.gold2 : PC.line, width: 2))),
          child: ClipPath(
            clipper: const ShapeBorderClipper(shape: cut),
            child: Stack(fit: StackFit.expand, children: [
              _Photo(photo: photo, fit: BoxFit.cover, builder: builder),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(8, 18, 10, 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient( // plain-ok: फ़ोटो पर अक्षर पढ़ने की छाया
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0, .45, 1],
                      colors: [Colors.black.withValues(alpha: 0), Colors.black.withValues(alpha: .66), Colors.black.withValues(alpha: .84)],
                    ),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    PFit(Text(value, style: numStyle(tag == null ? 15 : 19, color: Colors.white))),
                    PFit(Text(date, style: pSmall.copyWith(color: Colors.white, height: 1.2))),
                  ]),
                ),
              ),
              if (tag != null)
                Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                    margin: const EdgeInsets.only(left: 12),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    decoration: ShapeDecoration(color: gold ? G.goldB : Colors.black.withValues(alpha: .78), shape: const SlantBorder(slant: 7, both: false)),
                    child: Text(tag!, style: pSmall.copyWith(fontWeight: FontWeight.w800, color: gold ? G.onGold : Colors.white)),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: SizedBox(
          width: 104,
          child: OpCard(
            key: const ValueKey('ph_add_photo'),
            edge: G.gold2,
            cut: 9,
            pad: const EdgeInsets.symmetric(horizontal: 6),
            onTap: onTap,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.add_a_photo_rounded, color: PC.lime, size: 28),
              const SizedBox(height: 6),
              PFit(Text(label, style: pH3), alignment: Alignment.center),
            ]),
          ),
        ),
      );
}

/// एक फ़ोटो पूरी स्क्रीन पर: सहेजना/शेयर और हटाना (वहीं पूछकर)।
class PhotoView extends StatefulWidget {
  const PhotoView({super.key, required this.photo, required this.value, required this.rule, required this.s, required this.actions});
  final PhotoRef photo;
  final num? value;
  final EventRule rule;
  final PStrings s;
  final PhotoActions actions;

  @override
  State<PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<PhotoView> {
  bool _asking = false;
  late final bool _missing = widget.actions.builder == null && !File(widget.photo.path).existsSync();

  @override
  Widget build(BuildContext context) {
    final s = widget.s, a = widget.actions, p = widget.photo;
    return themed(Scaffold(
      appBar: pAppBar(context, '${eventName(s, p.event)} · ${fmtDate(s, p.date)}'),
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: InteractiveViewer(
              maxScale: 5,
              child: SizedBox.expand(child: _Photo(photo: p, fit: BoxFit.contain, builder: a.builder, missing: s.t('ph_missing_long'))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(PS.edge, 6, PS.edge, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_valueText(s, widget.rule, widget.value),
                  textAlign: TextAlign.center, style: widget.value == null ? pBody.copyWith(color: PC.muted.pg) : numStyle(22, color: Plain.title(PC.lime.pg))),
              const SizedBox(height: 4),
              if (_asking) ...[
                Text(s.t('ph_delete_q'), textAlign: TextAlign.center, style: pBody.copyWith(color: PC.text.pg)),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: PButton(label: s.t('pl_keep'), outline: true, onPressed: () => setState(() => _asking = false))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PButton(
                      label: s.t('pl_delete'),
                      icon: Icons.delete_outline_rounded,
                      danger: true,
                      onPressed: () {
                        HapticFeedback.mediumImpact();
                        Navigator.of(context).pop();
                        a.onDelete!(p);
                      },
                    ),
                  ),
                ]),
              ] else ...[
                if (a.onShare != null && !_missing) PButton(label: s.t('ph_share'), icon: Icons.ios_share_rounded, onPressed: () => a.onShare!(p)),
                if (a.onDelete != null) PButton(label: s.t('ph_delete'), icon: Icons.delete_outline_rounded, outline: true, danger: true, onPressed: () => setState(() => _asking = true)),
              ],
            ]),
          ),
        ]),
      ),
    ));
  }
}
