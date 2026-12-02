import 'dart:math';

import 'sentence_data.dart';

/// Words that keep their capital letter inside a sentence (R1).
const kProperWords = {'I', 'English', 'Bihar', 'Sunday', 'Monday', 'June'};

/// Final phrases that may move to the front (R2). Lowercase, as tiles.
const kMovablePhrases = [
  'yesterday', 'today', 'tomorrow', 'now', 'tonight', //
  'every day', 'every morning', 'every year', 'these days',
  'last night', 'last year', 'last month', 'last sunday', 'last week',
  'next week', 'next month', 'next year', 'next monday',
  'in the morning', 'in the evening', 'at night', 'by evening',
  'at nine', 'at ten', 'at six', "at five o'clock", 'on sunday',
  'due to rain', 'in bihar', 'in the storm', 'all over the world',
];

/// Prepared sentence: tiles, accepted orders and checking.
class SentencePuzzle {
  SentencePuzzle(this.item) : punct = item.text.substring(item.text.length - 1), tiles = _tiles(item.text) {
    final orders = <List<String>>[tiles];
    if (item.front > 0 && item.front < tiles.length) {
      final cut = tiles.length - item.front;
      orders.add([...tiles.sublist(cut), ...tiles.sublist(0, cut)]);
    }
    accepted = List.unmodifiable(orders);
  }

  final SentenceItem item;

  /// "." or "?" — attached to the last tile automatically.
  final String punct;

  /// Canonical order, as shown on tiles (R1 casing).
  final List<String> tiles;
  late final List<List<String>> accepted;

  bool get isQuestion => punct == '?';

  static List<String> _tiles(String text) {
    final body = text.substring(0, text.length - 1);
    final words = body.split(' ');
    if (!kProperWords.contains(words.first)) {
      words[0] = words.first[0].toLowerCase() + words.first.substring(1);
    }
    return words;
  }

  /// Tiles in a shuffled order that is not already an accepted order.
  List<String> shuffled(Random rnd) {
    final l = [...tiles];
    for (var k = 0; k < 20; k++) {
      l.shuffle(rnd);
      if (!isAccepted(l)) return l;
    }
    return l.reversed.toList();
  }

  bool isAccepted(List<String> words) => accepted.any((o) => _same(o, words));

  static bool _same(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Index of the first wrong word (against the closest accepted order), or −1 if correct.
  int firstWrong(List<String> words) {
    var best = 0;
    for (final o in accepted) {
      var k = 0;
      while (k < words.length && k < o.length && words[k] == o[k]) {
        k++;
      }
      if (k == o.length && k == words.length) return -1;
      best = max(best, k);
    }
    return best;
  }

  /// The sentence as the student sees it when finished: capital first letter + punctuation.
  static String display(List<String> words, String punct) {
    if (words.isEmpty) return '';
    final first = words.first[0].toUpperCase() + words.first.substring(1);
    return [first, ...words.skip(1)].join(' ') + punct;
  }

  String get answerText => display(tiles, punct);
}

GrammarTopic grammarTopic(String id) => kGrammarTopics.firstWhere((t) => t.id == id);
