// माइंड मैप का ताला और MCQ अभ्यास: दोनों ऐप की अपनी सूचियों से, मैप की कोई अलग गिनती नहीं।
// नियम (oprep-free-pro): एक ही चाबी। टॉपिक खुला तो उसका नोट, मैप और अभ्यास सब खुला; बंद तो सब बंद।
import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/services.dart' show rootBundle;

import '../core/app_state.dart';
import '../core/pro_access.dart';
import '../master/master_models.dart';
import 'models.dart';

/// परीक्षा के टॉपिक से जुड़े NCERT नोट (नोट्स-पाठक का "NCERT" बटन ठीक यही खोलता है, और मैप का ताला भी यहीं से)
List<NoteRef> ncertRefsOf(MasterTree tree, String exam, Topic topic) {
  final refs = <NoteRef>[];
  void add(MTopic? t) {
    for (final n in t?.notes ?? const <NoteRef>[]) {
      if (n.kind == 'ncert' && !refs.any((r) => r.id == n.id)) refs.add(n);
    }
  }

  // खंड K (exam_coverage.py): टॉपिक सीधे मास्टर-टॉपिक से जुड़ा (NTPC/SSC GD/अग्निवीर का पेड़, दरोगा के सबूत-लिंक)
  if (topic.mt != null) add(tree.topicByCode[topic.mt!]);
  final id = 'alfa-$exam-${topic.id}';
  for (final sj in tree.subjects) {
    for (final c in sj.chapters) {
      for (final t in c.topics) {
        if (t.notes.any((n) => n.kind == 'alfa' && n.id == id)) add(t);
      }
    }
  }
  return refs;
}

Iterable<(MSubject, MTopic)> _ncertTopics(MasterTree tree) sync* {
  for (final sj in tree.subjects) {
    for (final c in sj.chapters) {
      for (final t in c.topics) {
        if (t.notes.any((n) => n.kind == 'ncert')) yield (sj, t);
      }
    }
  }
}

/// ताले लगे हों तब मैप के खुले टॉपिक (मास्टर-कोड): वही जिनका NCERT नोट ऐप में कहीं मुफ़्त खुलता है,
/// यानी मास्टर बैंक की सूची में या छात्र की परीक्षा के पढ़ाई टैब में।
Set<String> mindMapFreeCodes(MasterTree tree, {String? exam, Manifest? manifest}) => {
      for (final (sj, t) in _ncertTopics(tree))
        if (ProAccess.freeRank(sj.topicRank(t))) t.code,
      if (exam != null && manifest != null)
        for (final s in manifest.subjects)
          for (final t in s.topics)
            if (ProAccess.topicFree(t))
              for (final r in ncertRefsOf(tree, exam, t)) r.id.replaceFirst('ncert-', ''),
    };

/// परीक्षा के पैक में ठीक यही टॉपिक (बिना इंटरनेट, प्रगति में गिना जाता है)
Topic? mindMapPackTopic(Manifest? m, String code) {
  final t = m?.topicById['mb-${code.toLowerCase()}'];
  return t != null && t.q > 0 && ProAccess.topicOpen(t) ? t : null;
}

/// हर टॉपिक पर छात्र की परीक्षा के कितने MCQ हैं (0 वाला टॉपिक सूची में नहीं, तो मैप में बटन भी नहीं)
Map<String, int> mindMapPractice(MasterTree tree, {Manifest? manifest, ExamProfile? profile}) {
  final out = <String, int>{};
  for (final (_, t) in _ncertTopics(tree)) {
    final n = mindMapPackTopic(manifest, t.code)?.q ?? (t.file == null ? 0 : profile?.forTopic(t).q ?? 0);
    if (n > 0) out[t.code] = n;
  }
  return out;
}

/// मास्टर बैंक से पूरे टॉपिक के प्रश्न: अपनी परीक्षा के PYQ पहले, फिर दूसरी परीक्षाओं के, फिर ALFA अभ्यास
List<MQuestion> mindMapQuestions(MTopic t, TopicPack pack, ExamProfile p, {required int max}) {
  int rank(MQuestion q) => q.ownIn(p.id) ? 0 : (q.isPyq ? 1 : 2);
  final all = [for (final s in t.subs) if (p.has(s.code)) ...pack.questionsFor(s.code, p)];
  return [for (var r = 0; r < 3; r++) ...all.where((q) => rank(q) == r)].take(max).toList();
}

/// नया पेड़ इंटरनेट से आने में अटके तो APK वाली प्रति, ताकि मैप खुलने में देर न हो
Future<MasterTree> _apkTree() async {
  final b = await rootBundle.load('assets/master/tree.json.gz');
  return MasterTree.fromJson(jsonDecode(utf8.decode(gzip.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)))) as Map<String, dynamic>);
}

/// मैप के लिए ऐप का हिसाब एक साथ; कुछ न मिले तो वह हिस्सा ख़ाली (बंद टॉपिक खुला नहीं दिखेगा, मरा बटन नहीं बनेगा)
Future<({MasterTree tree, Manifest? manifest, ExamProfile? profile})?> loadMindMapLinks(AppState st) async {
  final MasterTree tree;
  try {
    tree = await st.master.tree().timeout(const Duration(seconds: 4), onTimeout: _apkTree);
  } catch (_) {
    return null;
  }
  Manifest? m;
  ExamProfile? p;
  try {
    m = await st.repo.manifest(st.exam);
  } catch (_) {}
  try {
    p = await st.master.profile(st.exam);
  } catch (_) {}
  return (tree: tree, manifest: m, profile: p);
}
