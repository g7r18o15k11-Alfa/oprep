// "ALFA ACADEMY के बारे में" और "हमारे दूसरे ऐप": वेबसाइट की एक ही फ़ाइल से।
// नेट हो तो ताज़ा, न हो तो पिछली प्रति, पहली बार APK वाली प्रति। छात्र की कोई जानकारी साथ नहीं जाती।
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:oprep_physical/oprep_physical.dart';
import 'package:oprep_style/oprep_style.dart';
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'device.dart';

const academyUrl = 'https://www.alfaacademy.in/app-data/alfa.json';
const _hosts = {'www.alfaacademy.in', 'alfaacademy.in', 'static.wixstatic.com'};

/// फ़ोटो की फ़ाइल का नाम: पते से, हर फ़ोन पर वही (FNV-1a)। tool/academy_assets.py में भी यही।
String photoName(String url) {
  var h = 0x811c9dc5;
  for (final b in utf8.encode(url)) {
    h = ((h ^ b) * 0x01000193) & 0xffffffff;
  }
  return 'p${h.toRadixString(16).padLeft(8, '0')}.jpg';
}

String? _safe(Object? url) {
  final u = Uri.tryParse(url is String ? url : '');
  return u != null && u.scheme == 'https' && _hosts.contains(u.host) ? url as String : null;
}

typedef Line = ({String hi, String en});
Line _line(Object? x) => switch (x) {
      final String t => (hi: t, en: t),
      {'hi': final String hi} => (hi: hi, en: x['en'] is String ? x['en'] as String : hi),
      _ => (hi: '', en: ''),
    };
List<Map> _list(Object? x) => x is List ? [for (final e in x) if (e is Map) e] : const [];

/// एक उपलब्धि या एक ऐप
typedef AcademyCard = ({String id, Line name, Line text, String date, String? photo, String? url});

class AcademyInfo {
  const AcademyInfo({this.phone = '+919955150786', this.whatsapp = '919955150786', this.instagram, this.map, this.address = (hi: '', en: ''), this.name = (hi: '', en: ''), this.role = (hi: '', en: ''), this.bio = (hi: '', en: ''), this.photo, this.won = const [], this.apps = const []});
  final String phone, whatsapp;
  final String? instagram, map, photo;
  final Line address, name, role, bio;
  final List<AcademyCard> won, apps;

  /// null = यह फ़ाइल हमारे ढाँचे की नहीं
  static AcademyInfo? parse(String text) {
    try {
      final j = jsonDecode(text);
      if (j is! Map || j['v'] is! int || j['contact'] is! Map) return null;
      final c = j['contact'] as Map, m = j['mentor'] is Map ? j['mentor'] as Map : const {};
      String? https(Object? x) => x is String && x.startsWith('https://') ? x : null;
      String digits(Object? x, String or) => x is String && RegExp(r'^\+?\d{10,14}$').hasMatch(x) ? x : or;
      const d = AcademyInfo();
      return AcademyInfo(
        phone: digits(c['phone'], d.phone),
        whatsapp: digits(c['whatsapp'], d.whatsapp),
        instagram: https(c['instagram']),
        map: https(c['map']),
        address: _line(c['address']),
        name: _line(m['name']),
        role: _line(m['role']),
        bio: _line(m['bio']),
        photo: _safe(m['photo']),
        won: [for (final x in _list(j['achievements'])) (id: '${x['id']}', name: _line(x['title']), text: _line(x['text']), date: '${x['date'] ?? ''}', photo: _safe(x['photo']), url: null)],
        apps: [for (final x in _list(j['apps'])) (id: '${x['id']}', name: _line(x['name']), text: _line(x['line']), date: '', photo: _safe(x['icon']), url: _safe(x['url']))],
      );
    } catch (_) {
      return null;
    }
  }

  Iterable<String> get photos => [?photo, for (final x in won) ?x.photo, for (final x in apps) ?x.photo];
}

/// फ़ाइल और फ़ोटो: फ़ोन की प्रति, नहीं तो APK वाली।
class AcademyStore {
  AcademyStore({Future<Directory> Function()? dir, this.get = _get}) : _dir = dir ?? getApplicationSupportDirectory;
  final Future<Directory> Function() _dir;

  /// टेस्ट में बदला जा सकता है
  final Future<List<int>?> Function(String url, int maxBytes) get;
  Directory? _home;

  Future<Directory> _open() async => _home ??= await Directory('${(await _dir()).path}/alfa').create(recursive: true);

  static Future<List<int>?> _get(String url, int maxBytes) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final r = await (await client.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final out = <int>[];
      await for (final part in r.timeout(const Duration(seconds: 8))) {
        out.addAll(part);
        if (out.length > maxBytes) return null;
      }
      return out;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<AcademyInfo> load() async {
    try {
      final f = File('${(await _open()).path}/alfa.json');
      if (await f.exists()) {
        if (AcademyInfo.parse(await f.readAsString()) case final x?) return x;
      }
    } catch (_) {}
    try {
      return AcademyInfo.parse(await rootBundle.loadString('assets/alfa/alfa.json')) ?? const AcademyInfo();
    } catch (_) {
      return const AcademyInfo();
    }
  }

  /// नई फ़ाइल और उसकी फ़ोटो; null = नेट नहीं या फ़ाइल ठीक नहीं (पुरानी प्रति बनी रहती है)
  Future<AcademyInfo?> refresh() async {
    try {
      final raw = await get(academyUrl, 200 * 1024);
      if (raw == null) return null;
      final text = utf8.decode(raw), info = AcademyInfo.parse(text); // header में charset नहीं: हमेशा UTF-8
      if (info == null) return null;
      final home = await _open();
      for (final url in info.photos) {
        final f = File('${home.path}/${photoName(url)}');
        if (await f.exists()) continue;
        final b = await get(url, 400 * 1024);
        if (b != null) await _write(f, b);
      }
      await _write(File('${home.path}/alfa.json'), raw);
      return info;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(File f, List<int> b) async => (await File('${f.path}.part').writeAsBytes(b, flush: true)).rename(f.path);

  ImageProvider photo(String url) {
    final f = _home == null ? null : File('${_home!.path}/${photoName(url)}');
    return f != null && f.existsSync() ? FileImage(f) : AssetImage('assets/alfa/${photoName(url)}');
  }
}

/// [apps] = केवल "हमारे दूसरे ऐप"
class AcademyScreen extends StatefulWidget {
  const AcademyScreen({super.key, this.apps = false, this.store});
  final bool apps;
  final AcademyStore? store;
  @override
  State<AcademyScreen> createState() => _AcademyScreenState();
}

class _AcademyScreenState extends State<AcademyScreen> {
  late final _store = widget.store ?? AcademyStore();
  AcademyInfo? _info;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = await _store.load();
    if (mounted) setState(() => _info = now);
    final fresh = await _store.refresh();
    if (mounted && fresh != null) setState(() => _info = fresh);
  }

  Future<void> _open(String? uri) async {
    if (uri == null) return;
    final st = AppScope.read(context), bar = ScaffoldMessenger.of(context);
    if (!await Device.open(uri)) bar.showSnackBar(SnackBar(content: Text('${st.s('यहाँ नहीं खुला', 'Could not open')}: ${_info?.phone ?? ''}')));
  }

  @override
  Widget build(BuildContext context) {
    final st = AppScope.of(context), x = _info;
    String t(Line l) => st.s(l.hi, l.en);
    return Scaffold(
      backgroundColor: G.page,
      appBar: AppBar(toolbarHeight: 46, title: Text(widget.apps ? st.s('हमारे दूसरे ऐप', 'Our other apps') : 'ALFA ACADEMY')),
      body: PageBack(
        stadium: true,
        child: SafeArea(
          top: false,
          child: x == null
              ? const SizedBox.expand()
              : ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 20), children: [
                  if (widget.apps)
                    for (final a in x.apps)
                      if (a.id != 'physical') ...[_app(a, t), const SizedBox(height: 10)]
                  else
                    ...[],
                  if (!widget.apps) ...[
                    if (x.name.hi.isNotEmpty) _mentor(x, t),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(child: ActionBtn(key: const ValueKey('ac_wa'), label: 'WhatsApp', icon: Icons.chat_rounded, tone: ActTone.green, onTap: () => _open('https://wa.me/${x.whatsapp}'))),
                      const SizedBox(width: 8),
                      Expanded(child: ActionBtn(key: const ValueKey('ac_call'), label: st.s('कॉल करें', 'Call'), icon: Icons.call_rounded, tone: ActTone.blue, onTap: () => _open('tel:${x.phone}'))),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      if (x.instagram != null) Expanded(child: ActionBtn(key: const ValueKey('ac_ig'), label: 'Instagram', icon: Icons.photo_camera_rounded, tone: ActTone.red, onTap: () => _open(x.instagram))),
                      if (x.instagram != null && x.map != null) const SizedBox(width: 8),
                      if (x.map != null) Expanded(child: ActionBtn(key: const ValueKey('ac_map'), label: st.s('रास्ता', 'Directions'), icon: Icons.place_rounded, onTap: () => _open(x.map))),
                    ]),
                    if (x.address.hi.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.location_on_rounded, size: 19, color: G.gold1.pg),
                        const SizedBox(width: 6),
                        Flexible(child: Text(t(x.address), textAlign: TextAlign.center, style: wSmall.copyWith(height: 1.3, color: PC.text.pg))),
                      ]),
                    ],
                    if (x.won.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      GoldHead(st.s('हमारे चयनित छात्र', 'Our selected students'), size: 19),
                      const SizedBox(height: 10),
                      for (var i = 0; i < x.won.length; i += 2) ...[
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: _win(x.won[i], t)),
                          const SizedBox(width: 10),
                          Expanded(child: i + 1 < x.won.length ? _win(x.won[i + 1], t) : const SizedBox()),
                        ]),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ]),
        ),
      ),
    );
  }

  ShapeDecoration _card({double cut = 12, Color? line}) => ShapeDecoration(
      shape: ChamferShape(cut: cut, side: BorderSide(color: line ?? G.gold2.pg, width: 1.3)), gradient: const OpLinear(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: G.cardGrad));

  Widget _photo(String? url, {double? size, IconData icon = Icons.person_rounded}) => ClipPath(
        clipper: const ShapeBorderClipper(shape: ChamferShape(cut: 10)),
        child: ColoredBox(
          color: const Color(0xFF22305E),
          child: SizedBox(
            width: size,
            height: size,
            child: url == null
                ? Icon(icon, size: 40, color: const Color(0xFFFFE27A))
                : Image(image: _store.photo(url), fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true, errorBuilder: (_, _, _) => Icon(icon, size: 40, color: const Color(0xFFFFE27A))),
          ),
        ),
      );

  Widget _mentor(AcademyInfo x, String Function(Line) t) => Container(
        padding: const EdgeInsets.all(12),
        decoration: _card(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            _photo(x.photo, size: 104),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(x.name), style: wTitle.copyWith(fontSize: 21, height: 1.2, fontWeight: FontWeight.w800, color: WC.title.pg)),
                const SizedBox(height: 2),
                Text(t(x.role), style: wRow.copyWith(fontSize: 15, color: PC.text.pg)),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Text(t(x.bio), style: wSmall.copyWith(height: 1.45, color: PC.text.pg)),
        ]),
      );

  /// शीर्षक "नाम: चयन" हो तो नाम बड़ा, बाकी नीचे
  Widget _win(AcademyCard a, String Function(Line) t) {
    final title = t(a.name), cut = title.indexOf(':');
    final name = cut < 0 ? title : title.substring(0, cut), rest = cut < 0 ? '' : title.substring(cut + 1).trim();
    return Container(
      key: ValueKey('won_${a.id}'),
      padding: const EdgeInsets.all(8),
      decoration: _card(cut: 11),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(aspectRatio: 1, child: _photo(a.photo)),
        const SizedBox(height: 6),
        Text(name, textAlign: TextAlign.center, style: wRow.copyWith(fontSize: 16.5, height: 1.25, fontWeight: FontWeight.w800, color: WC.title.pg)),
        Text([if (rest.isNotEmpty) rest, if (a.date.isNotEmpty) a.date].join('\n'), textAlign: TextAlign.center, style: wSmall.copyWith(fontSize: 14, height: 1.3, color: PC.text.pg)),
      ]),
    );
  }

  Widget _app(AcademyCard a, String Function(Line) t) => Tap(
        key: ValueKey('app_${a.id}'),
        label: t(a.name),
        onTap: () => _open(a.url),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: _card(),
          child: Row(children: [
            _photo(a.photo, size: 64, icon: Icons.apps_rounded),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(a.name), style: wRow.copyWith(fontSize: 17, fontWeight: FontWeight.w800, color: WC.title.pg)),
                Text(t(a.text), style: wSmall.copyWith(height: 1.3, color: PC.text.pg)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, size: 26, color: G.gold1.pg),
          ]),
        ),
      );
}
