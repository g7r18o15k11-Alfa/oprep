// सूचनाओं के शब्द — ऐप की strings (nt_*) जैसे ही; हिंदी/English (push-doc का lang)। कोई उर्दू शब्द नहीं।
export type Lang = 'hi' | 'en';
export type Kind = 'live' | 'fr_new' | 'fr_ch' | 'fr_ok' | 'together' | 'loot' | 'group' | 'group_msg' | 'report';

const T: Record<Kind, Record<Lang, [string, string]>> = {
  live: { hi: ['@{u} ने आपको लाइव चैलेंज भेजा है', '{t} · {n} प्रश्न — 2 मिनट के अंदर स्वीकार करें।'], en: ['@{u} sent you a live challenge', '{t} · {n} questions — accept within 2 minutes.'] },
  fr_new: { hi: ['@{u} ने दोस्ती का निवेदन भेजा है', 'साथी टैब में दोस्त खोलकर निवेदन मानें।'], en: ['@{u} sent you a friend request', 'Open Friends in the Friends tab to accept it.'] },
  fr_ch: { hi: ['@{u} ने दोस्ती का निवेदन और एक चुनौती भेजी है', 'निवेदन मानते ही चुनौती आपको मिल जाएगी।'], en: ['@{u} sent you a friend request and a challenge', 'You get the challenge as soon as you accept.'] },
  fr_ok: { hi: ['@{u} अब आपके दोस्त हैं', 'साथ पढ़ें या खेल की चुनौती दें।'], en: ['@{u} is now your friend', 'Study together or send a game challenge.'] },
  together: { hi: ['@{u} ने आपको साथ पढ़ने बुलाया है', 'टॉपिक: {t}'], en: ['@{u} invited you to study together', 'Topic: {t}'] },
  loot: { hi: ['@{u} ने आपको सिक्का लूट में बुलाया है', 'साथी टैब में सिक्का लूट खोलें।'], en: ['@{u} invited you to Coin Loot', 'Open Coin Loot in the Friends tab.'] },
  group: { hi: ['आपको स्टडी ग्रुप "{g}" में जोड़ा गया है', 'साथी टैब में ग्रुप खोलकर देखें।'], en: ['You were added to the study group "{g}"', 'Open groups in the Friends tab to see it.'] },
  // v0.3.7: ग्रुप में नया संदेश (सिर्फ़ उसी ग्रुप के सदस्यों को)
  // v0.3.8 (निदेशक): शीर्षक सिर्फ़ "@username", पाठ = संदेश (≤ 80) — कोई "…ने ग्रुप में लिखा" वाक्य नहीं
  report: { hi: ['नई रिपोर्ट आई है', '{t}'], en: ['New report', '{t}'] }, // केवल संचालक को
  group_msg: { hi: ['@{u}', '{t}'], en: ['@{u}', '{t}'] },
};

/** (title, body) — {u}, {t}, {g} भरकर */
export function text(kind: Kind, lang: string | undefined, args: Record<string, string>): [string, string] {
  const l: Lang = lang === 'en' ? 'en' : 'hi';
  const fill = (s: string) => s.replace(/\{(\w)\}/g, (_, k: string) => (args[k] ?? '').slice(0, k === 't' ? 80 : 60));
  const [a, b] = T[kind][l];
  return [fill(a), fill(b)];
}

/** सूचना पर "स्वीकार करें" बटन का पाठ (ऐप: lv_accept) */
export function acceptLabel(lang: string | undefined): string {
  return lang === 'en' ? 'Accept' : 'स्वीकार करें';
}

/** सूचना का प्रकार (= ऐप का Android channel और सेटिंग का switch) */
export function typeOf(kind: Kind): 'challenge' | 'friend' | 'together' | 'loot' | 'group' {
  if (kind === 'live') return 'challenge';
  if (kind.startsWith('fr_')) return 'friend';
  if (kind === 'group_msg' || kind === 'report') return 'group';
  return kind as 'together' | 'loot' | 'group';
}
