// v0.3.7 घंटी 🔔 — ऐप के अंदर की सारी सूचनाएँ एक जगह (निदेशक): दोस्ती के निवेदन, लाइव चैलेंज / Coin Loot / साथ-पढ़ाई
// के न्योते, स्टडी-ग्रुप के संदेश, आपकी परीक्षा के नए सवाल (सिर्फ़ जवाब देने के योग्य छात्र को), याद दिलाना।
// • इसी फ़ोन में (खाते के हिसाब से) — 60 तक, 14 दिन से पुरानी हटती हैं। स्रोत: NotifyService के Firestore listeners
//   (जो पहले से चलते हैं — कोई नया सर्वर-ख़र्च नहीं) और ऐप के अपने काम।
// • हर पंक्ति छूने पर सही पन्ना ([InboxItem.go]); पढ़ी/न पढ़ी; "सब पढ़ लिया"।
// • निजता: सिर्फ़ उस छात्र से जुड़ी बातें। किसी और छात्र की गतिविधि नाम से सबको कभी नहीं (doc 06 — नाबालिग छात्र)।
import '../core/safe_notifier.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';

/// सूचना का प्रकार (आइकन/रंग और "कहाँ खुले")
enum InboxKind { friend, live, loot, together, group, qa, remind, report }

InboxKind inboxKindFrom(String s) => InboxKind.values.firstWhere((k) => k.name == s, orElse: () => InboxKind.remind);

class InboxItem {
  const InboxItem({required this.id, required this.kind, required this.title, this.body = '', required this.atMs, this.read = false, this.go = const {}});

  /// पहचान — वही id दोबारा = नया नहीं जुड़ता (जैसे 'fr:uid:in:123', 'gm:gid:mid')
  final String id;
  final InboxKind kind;
  final String title, body;
  final int atMs;
  final bool read;

  /// छूने पर कहाँ: {'open': 'friends'|'live'|'loot'|'together'|'group'|'qa'|'mod', + 'mid'/'code'/'rid'/'gid'/'qid'/'exam'}
  final Map<String, String> go;

  InboxItem copyWith({bool? read}) => InboxItem(id: id, kind: kind, title: title, body: body, atMs: atMs, read: read ?? this.read, go: go);

  Map<String, Object?> toJson() => {'id': id, 'k': kind.name, 't': title, 'b': body, 'at': atMs, 'r': read, 'go': go};
  static InboxItem? fromJson(Object? j) => j is Map && j['id'] is String
      ? InboxItem(
          id: j['id'] as String,
          kind: inboxKindFrom('${j['k']}'),
          title: '${j['t'] ?? ''}',
          body: '${j['b'] ?? ''}',
          atMs: (j['at'] as num? ?? 0).toInt(),
          read: j['r'] == true,
          go: {for (final e in ((j['go'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
        )
      : null;
}

final _inst = Expando<InboxService>();

class InboxService extends ChangeNotifier with SafeNotifier {
  InboxService._(this.st);
  static InboxService of(AppState st) => _inst[st] ??= InboxService._(st);
  final AppState st;

  static const max = 60;
  static const keep = Duration(days: 14);
  static const localKey = 'oprep_inbox_v1';
  String get _key => '$localKey.${st.cloud.uid ?? ''}';

  /// ऊपर का छोटा पत्ता (top_banner.dart लगाता है) — नई सूचना आते ही
  static void Function(InboxItem item)? onBanner;

  List<InboxItem> get items {
    final raw = (st.store.read(_key)?['l'] as List?) ?? const [];
    final cut = st.now.subtract(keep).millisecondsSinceEpoch;
    return [for (final x in raw) ?InboxItem.fromJson(x)].where((i) => i.atMs >= cut).toList()..sort((a, b) => b.atMs.compareTo(a.atMs));
  }

  int get unread => items.where((i) => !i.read).length;

  void _save(List<InboxItem> l) {
    st.store.write(_key, {'l': [for (final i in l.take(max)) i.toJson()]});
    notifyListeners();
  }

  bool has(String id) => items.any((i) => i.id == id);

  /// नई सूचना (वही id पहले से = कुछ नहीं)। [banner] = ऊपर पत्ता भी दिखे। true = जुड़ी।
  bool add(InboxItem item, {bool banner = true}) {
    final l = items;
    if (l.any((i) => i.id == item.id)) return false;
    _save([item, ...l]);
    if (banner) onBanner?.call(item);
    return true;
  }

  void markRead(String id) {
    final l = items;
    if (!l.any((i) => i.id == id && !i.read)) return;
    _save([for (final i in l) i.id == id ? i.copyWith(read: true) : i]);
  }

  /// जिस चीज़ पर छात्र पहुँच गया (जैसे ग्रुप की चैट खुली) — उससे जुड़ी सब पढ़ी हुई
  void markWhere(bool Function(InboxItem i) test) {
    final l = items;
    if (!l.any((i) => !i.read && test(i))) return;
    _save([for (final i in l) !i.read && test(i) ? i.copyWith(read: true) : i]);
  }

  void markAllRead() {
    final l = items;
    if (!l.any((i) => !i.read)) return;
    _save([for (final i in l) i.copyWith(read: true)]);
  }

  void remove(String id) => _save([for (final i in items) if (i.id != id) i]);
}
