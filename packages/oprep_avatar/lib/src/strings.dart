import 'catalog.dart';

/// Bilingual text for the package. `lang` is 'hi' (default) or 'en'.
class AvatarStrings {
  const AvatarStrings(this.lang);
  final String lang;

  static const Map<String, Map<String, String>> _m = {
    'shop_title': {'hi': 'अवतार दुकान', 'en': 'Avatar Shop'},
    'tab_gear': {'hi': 'गियर', 'en': 'Gear'},
    'tab_powerups': {'hi': 'पावर-अप', 'en': 'Power-ups'},
    'coins': {'hi': 'सिक्के', 'en': 'coins'},
    'spendable': {'hi': 'ख़र्च के लिए', 'en': 'To spend'},
    'total_earned': {'hi': 'कुल कमाए', 'en': 'Total earned'},
    'buy': {'hi': 'ख़रीदें', 'en': 'Buy'},
    'equip': {'hi': 'पहनें', 'en': 'Wear'},
    'unequip': {'hi': 'उतारें', 'en': 'Take off'},
    'equipped': {'hi': 'पहना है', 'en': 'Wearing'},
    'owned': {'hi': 'आपका', 'en': 'Owned'},
    'locked_at': {'hi': '{level} पर खुलेगा', 'en': 'At {level}'},
    'nc_title': {'hi': 'सिक्के कम हैं', 'en': 'Not enough coins'},
    'nc_body': {
      'hi': 'आपके पास अभी इसके लिए पर्याप्त सिक्के नहीं हैं — {n} सिक्के और चाहिए।\nपढ़कर और खेलकर फिर से सिक्के कमाएँ, और दोबारा कोशिश करें।',
      'en': 'You do not have enough coins for this yet — you need {n} more.\nEarn coins again by studying and playing, then try once more.',
    },
    'nc_ok': {'hi': 'ठीक है', 'en': 'OK'},
    'just_more': {'hi': 'बस {n} सिक्के और!', 'en': 'Just {n} more coins!'},
    'earn_more': {'hi': '{level} तक {n} सिक्के और कमाएँ', 'en': 'Earn {n} more coins to reach {level}'},
    'to_level': {'hi': '{level} तक', 'en': 'To {level}'},
    'coins_to_next': {'hi': 'बस {n} सिक्के और', 'en': '{n} more coins'},
    'max_level': {'hi': 'सबसे ऊँचा लेवल!', 'en': 'Top level!'},
    'legend_stars': {'hi': 'लीजेंड स्टार: {n}', 'en': 'Legend stars: {n}'},
    'next_star': {'hi': 'अगला स्टार', 'en': 'Next star'},
    'confirm_title': {'hi': 'ख़रीदना है?', 'en': 'Buy this?'},
    'confirm_body': {
      'hi': '{item} — {price} सिक्के।\nख़रीदने के बाद बचेंगे: {left} सिक्के',
      'en': '{item} — {price} coins.\nCoins left after buying: {left}',
    },
    'cancel': {'hi': 'रहने दें', 'en': 'Cancel'},
    'yes_buy': {'hi': 'हाँ, ख़रीदें', 'en': 'Yes, buy'},
    'preview': {'hi': 'झलक: {item}', 'en': 'Preview: {item}'},
    'preview_hint': {'hi': 'किसी भी चीज़ को छूकर पहनकर देखें', 'en': 'Tap any item to try it on'},
    'clear_preview': {'hi': 'झलक हटाएँ', 'en': 'Clear preview'},
    'pu_rule': {
      'hi': 'पावर-अप सिर्फ़ अभ्यास और बैटल में चलेंगे — साप्ताहिक मॉक और PYQ पेपर में कभी नहीं।',
      'en': 'Power-ups work only in practice and battles — never in weekly mocks or PYQ papers.',
    },
    'pu_have': {'hi': 'आपके पास: {n}', 'en': 'You have: {n}'},
    'pu_max': {'hi': 'पूरे भरे हैं', 'en': 'Max held'},
    'coins_note': {
      'hi': 'सिक्के सिर्फ़ पढ़ाई से मिलते हैं — पैसे से कभी नहीं ख़रीदे जा सकते।',
      'en': 'Coins come only from studying — they can never be bought with money.',
    },
    'level_up': {'hi': 'लेवल अप!', 'en': 'LEVEL UP!'},
    'now_you_are': {'hi': 'अब आप {level} योद्धा हैं', 'en': 'You are now a {level} warrior'},
    'new_unlocked': {'hi': 'दुकान में नई चीज़ें खुलीं', 'en': 'New gear unlocked in the shop'},
    'great': {'hi': 'शानदार!', 'en': 'Awesome!'},
    'level': {'hi': 'लेवल', 'en': 'Level'},
    'study_hours': {'hi': '≈ {h} घंटे पढ़ाई', 'en': '≈ {h} h of study'},
    'nudge_home': {'hi': 'बस {n} सिक्के और — फिर {item} आपका!', 'en': 'Just {n} more coins — then the {item} is yours!'},
    'nudge_ready': {'hi': '{item} अब ख़रीद सकते हैं!', 'en': 'You can buy the {item} now!'},
    'level_items': {'hi': '{level} की चीज़ें', 'en': '{level} gear'},
  };

  String t(String key) => _m[key]?[lang == 'en' ? 'en' : 'hi'] ?? key;

  String f(String key, Map<String, Object> args) {
    var s = t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  /// Home-screen nudge text ("बस X सिक्के और!"), or null when nothing is left to buy.
  String? nudgeText({required int totalEarned, required int spendable, required Set<String> owned}) {
    final n = ShopCatalog.nudge(totalEarned: totalEarned, spendable: spendable, owned: owned);
    if (n == null) return null;
    final name = n.item.name(lang);
    return n.coinsShort == 0 ? f('nudge_ready', {'item': name}) : f('nudge_home', {'n': n.coinsShort, 'item': name});
  }
}
