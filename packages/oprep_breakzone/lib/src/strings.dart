/// ब्रेक ज़ोन के सारे शब्द — हिंदी + English. Code में कोई शब्द सीधे नहीं।
class BzStrings {
  BzStrings(String lang) : lang = (lang == 'en') ? 'en' : 'hi';

  final String lang;
  bool get isHi => lang == 'hi';

  String t(String key) => (_m[lang]![key] ?? _m['hi']![key]) ?? key;

  /// `{n}` जैसी जगहें भरें।
  String f(String key, Map<String, Object> args) {
    var s = t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  static const _m = <String, Map<String, String>>{
    'hi': {
      'title': 'ब्रेक ज़ोन',
      'subtitle': 'थोड़ा आराम — खेलें, सुनें, गहरी साँस लें',
      'time_left': 'बाक़ी समय',
      'close': 'ब्रेक बंद करें',
      // आवाज़ें
      'sounds': 'सुकून की आवाज़',
      'waterfall': 'झरना',
      'stream': 'बहता पानी',
      'rain': 'बारिश',
      'off': 'बंद',
      'volume': 'आवाज़',
      'sound_loading': 'आवाज़ तैयार हो रही है…',
      'sound_error': 'इस फ़ोन पर आवाज़ नहीं चल पाई',
      // खेल
      'game_sudoku': 'शब्द-सुडोकू',
      'game_slide': 'स्लाइडिंग',
      'game_shapes': 'आकार मिलाओ',
      'new_game': 'नया खेल',
      'well_done': 'शाबाश!',
      // शब्द-सुडोकू
      'sudoku_rule': 'हर पंक्ति, हर स्तंभ और हर 2×2 खाने में चारों अर्थ एक-एक बार आएँ। ख़ाली खाने पर छूएँ, फिर नीचे से पर्यायवाची चुनें।',
      'sudoku_pick': 'पर्यायवाची चुनें',
      'sudoku_clear': 'मिटाएँ',
      'sudoku_hint': 'जोड़ियाँ देखें',
      'sudoku_hide': 'जोड़ियाँ छिपाएँ',
      'sudoku_solved': 'सारे शब्द सही जगह! पर्यायवाची याद रहे?',
      'sudoku_conflict': 'लाल खाने में वही अर्थ दोबारा आ गया',
      // स्लाइडिंग
      'slide_rule': 'ख़ाली जगह के पास वाली टाइल छूकर खिसकाएँ। 1 से 8 तक क्रम से लगाएँ।',
      'moves': 'चालें',
      'slide_solved': '{n} चालों में पूरा!',
      // आकार
      'shapes_rule': 'हर रंगीन आकार को खींचकर उसकी जैसी ख़ाली जगह पर रखें (या छूकर चुनें, फिर जगह छूएँ)।',
      'round': 'राउंड',
      'shapes_solved': 'सब आकार अपनी जगह!',
      'next_round': 'अगला राउंड',
      // अंत
      'finish_title': 'ब्रेक पूरा — चलिए वापस पढ़ाई पर',
      'finish_body': 'दिमाग़ ताज़ा हो गया। अब पूरे ध्यान से पढ़ाई करें।',
      'back_to_study': 'पढ़ाई पर लौटें',
    },
    'en': {
      'title': 'Break Zone',
      'subtitle': 'A short rest — play, listen, breathe deeply',
      'time_left': 'Time left',
      'close': 'End break',
      'sounds': 'Calming sounds',
      'waterfall': 'Waterfall',
      'stream': 'Stream',
      'rain': 'Rain',
      'off': 'Off',
      'volume': 'Volume',
      'sound_loading': 'Preparing sound…',
      'sound_error': 'Sound could not play on this phone',
      'game_sudoku': 'Word Sudoku',
      'game_slide': 'Sliding',
      'game_shapes': 'Shape Match',
      'new_game': 'New game',
      'well_done': 'Well done!',
      'sudoku_rule': 'Each row, column and 2×2 box must hold all four meanings once. Tap an empty cell, then pick a synonym below.',
      'sudoku_pick': 'Pick a synonym',
      'sudoku_clear': 'Clear',
      'sudoku_hint': 'Show pairs',
      'sudoku_hide': 'Hide pairs',
      'sudoku_solved': 'Every word in place! Remember the synonyms?',
      'sudoku_conflict': 'A red cell repeats a meaning',
      'slide_rule': 'Tap a tile next to the gap to slide it. Put 1 to 8 in order.',
      'moves': 'Moves',
      'slide_solved': 'Solved in {n} moves!',
      'shapes_rule': 'Drag each coloured shape onto its matching outline (or tap a shape, then tap its spot).',
      'round': 'Round',
      'shapes_solved': 'All shapes in place!',
      'next_round': 'Next round',
      'finish_title': 'Break over — let\'s get back to study',
      'finish_body': 'Your mind is fresh again. Now study with full focus.',
      'back_to_study': 'Back to study',
    },
  };

  /// परीक्षण के लिए: दोनों भाषाओं में एक-जैसी keys हों।
  static Set<String> keysOf(String lang) => _m[lang]!.keys.toSet();
}
