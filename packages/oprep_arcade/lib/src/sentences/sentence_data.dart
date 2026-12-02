// Sentence Builder content: 10 grammar levels × 20 sentences (4–9 words each).
// Written for OPrep (original). No names of real people, brands, politics or religion.
//
// WORD-ORDER RULE (tested in test/sentences_test.dart):
//  R1  Tiles are shown in lowercase (except "I", days/months and place names), so the first
//      word is never given away by a capital letter. The capital and the final "." / "?" are
//      added automatically to the built sentence.
//  R2  The only accepted alternative order is FRONTING of the final time/place/reason
//      phrase (yesterday, every day, in the morning, at night, due to rain …). A sentence
//      that ends in such a phrase stores `front: n` (the phrase's word count) and BOTH
//      orders are accepted: "I went to the market yesterday." / "Yesterday I went to the market."
//      Questions never front (the phrase stays at the end).
//  R3  Sentences are chosen so that no other order is natural English: no floating adverbs
//      (sometimes, often, here, soon), no "A and B" pairs, no two swappable noun phrases
//      (a subject noun phrase never shares the sentence with a second determiner + noun).
//  R4  A lint test enforces R2 and R3 mechanically (movable-phrase list + determiner check).

/// One sentence: [text] with its final punctuation, Hindi meaning, and how many final words
/// may move to the front (0 = word order is unique).
class SentenceItem {
  const SentenceItem(this.id, this.text, this.hi, {this.front = 0});
  final String id;
  final String text;
  final String hi;
  final int front;
}

/// A colour-coded part of a structure (Subject, am/is/are, V-ing …).
class GrammarPart {
  const GrammarPart(this.hi, this.en, this.color);
  final String hi;
  final String en;
  final int color;
}

/// The सीखें card of a level.
class GrammarTopic {
  const GrammarTopic({
    required this.id,
    required this.titleHi,
    required this.titleEn,
    required this.parts,
    required this.explainHi,
    required this.explainEn,
    required this.examples,
    required this.sentences,
  });
  final String id;
  final String titleHi;
  final String titleEn;
  final List<GrammarPart> parts;
  final String explainHi;
  final String explainEn;

  /// Each example: list of (text, part index); part index −1 = plain.
  final List<List<(String, int)>> examples;
  final List<SentenceItem> sentences;

  /// v0.3.2 (director): an English grammar game — titles and rules always in English; Hindi only as the one-line
  /// help [explainNote] under the rule (Hindi app).
  String title(String lang) => titleEn;
  String explain(String lang) => explainEn;
  String? explainNote(String lang) => lang == 'hi' ? explainHi : null;
}

const _subj = 0xFF7AB8FF; // blue
const _aux = 0xFFFACC15; // yellow
const _verb = 0xFFC9F24D; // lime
const _obj = 0xFFFF8FC7; // pink
const _time = 0xFF5EEAD4; // teal
const _neg = 0xFFF87171; // red
const _wh = 0xFFB394FF; // purple

const List<GrammarTopic> kGrammarTopics = [
  GrammarTopic(
    id: 'sp',
    titleHi: 'सामान्य वर्तमान',
    titleEn: 'Present Simple',
    parts: [
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('V1 / V1+s,es', 'V1 / V1+s,es', _verb),
      GrammarPart('कर्म', 'Object', _obj),
      GrammarPart('समय', 'Time', _time),
    ],
    explainHi: 'आदतें, रोज़ के काम और सच्चाइयाँ। He / She / It / एक व्यक्ति के साथ क्रिया में s या es लगता है (goes, teaches)।',
    explainEn: 'Habits, daily actions and facts. With he / she / it / one person the verb takes s or es (goes, teaches).',
    examples: [
      [('I', 0), ('drink', 1), ('milk', 2), ('every morning', 3)],
      [('She', 0), ('teaches', 1), ('English', 2)],
    ],
    sentences: [
      SentenceItem('sp01', 'I drink milk every morning.', 'मैं हर सुबह दूध पीता हूँ।', front: 2),
      SentenceItem('sp02', 'She teaches English at a school.', 'वह एक स्कूल में अंग्रेज़ी पढ़ाती है।'),
      SentenceItem('sp03', 'Water freezes at zero degrees.', 'पानी शून्य डिग्री पर जमता है।'),
      SentenceItem('sp04', 'He goes to the office by bus.', 'वह बस से दफ़्तर जाता है।'),
      SentenceItem('sp05', 'We play cricket in the evening.', 'हम शाम को क्रिकेट खेलते हैं।', front: 3),
      SentenceItem('sp06', 'She lives near the railway station.', 'वह रेलवे स्टेशन के पास रहती है।'),
      SentenceItem('sp07', 'They work very hard.', 'वे बहुत मेहनत करते हैं।'),
      SentenceItem('sp08', 'He reads the newspaper every day.', 'वह हर दिन अख़बार पढ़ता है।', front: 2),
      SentenceItem('sp09', "I get up at five o'clock.", 'मैं पाँच बजे उठता हूँ।', front: 3),
      SentenceItem('sp10', 'My mother cooks tasty food.', 'मेरी माँ स्वादिष्ट खाना बनाती हैं।'),
      SentenceItem('sp11', 'The shop opens at nine.', 'दुकान नौ बजे खुलती है।', front: 2),
      SentenceItem('sp12', 'He never tells a lie.', 'वह कभी झूठ नहीं बोलता।'),
      SentenceItem('sp13', 'Cows give us milk.', 'गायें हमें दूध देती हैं।'),
      SentenceItem('sp14', 'She sings very well.', 'वह बहुत अच्छा गाती है।'),
      SentenceItem('sp15', 'I like to read books.', 'मुझे किताबें पढ़ना पसंद है।'),
      SentenceItem('sp16', 'Birds fly in the sky.', 'पक्षी आकाश में उड़ते हैं।'),
      SentenceItem('sp17', 'My brother studies in class ten.', 'मेरा भाई दसवीं कक्षा में पढ़ता है।'),
      SentenceItem('sp18', 'We visit our village every year.', 'हम हर साल अपने गाँव जाते हैं।', front: 2),
      SentenceItem('sp19', 'The train leaves at six.', 'ट्रेन छह बजे छूटती है।', front: 2),
      SentenceItem('sp20', 'He wants a new bicycle.', 'वह एक नई साइकिल चाहता है।'),
    ],
  ),
  GrammarTopic(
    id: 'pc',
    titleHi: 'अपूर्ण वर्तमान',
    titleEn: 'Present Continuous',
    parts: [
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('am / is / are', 'am / is / are', _aux),
      GrammarPart('V-ing', 'V-ing', _verb),
      GrammarPart('बाक़ी', 'Rest', _obj),
    ],
    explainHi: 'जो काम अभी चल रहा है। I के साथ am, He/She/It के साथ is, We/You/They के साथ are; क्रिया में ing।',
    explainEn: 'An action happening now. I → am, he/she/it → is, we/you/they → are; the verb takes ing.',
    examples: [
      [('I', 0), ('am', 1), ('going', 2), ('to school', 3)],
      [('They', 0), ('are', 1), ('playing', 2), ('football', 3)],
    ],
    sentences: [
      SentenceItem('pc01', 'I am going to school.', 'मैं स्कूल जा रहा हूँ।'),
      SentenceItem('pc02', 'She is cooking food in the kitchen.', 'वह रसोई में खाना बना रही है।'),
      SentenceItem('pc03', 'They are playing football now.', 'वे अभी फ़ुटबॉल खेल रहे हैं।', front: 1),
      SentenceItem('pc04', 'It is raining heavily.', 'तेज़ बारिश हो रही है।'),
      SentenceItem('pc05', 'We are waiting for the bus.', 'हम बस का इंतज़ार कर रहे हैं।'),
      SentenceItem('pc06', 'He is writing a letter.', 'वह एक पत्र लिख रहा है।'),
      SentenceItem('pc07', 'The children are sleeping.', 'बच्चे सो रहे हैं।'),
      SentenceItem('pc08', 'My sister is learning to drive.', 'मेरी बहन गाड़ी चलाना सीख रही है।'),
      SentenceItem('pc09', 'I am reading an interesting book.', 'मैं एक रोचक किताब पढ़ रहा हूँ।'),
      SentenceItem('pc10', 'You are making a big mistake.', 'तुम एक बड़ी ग़लती कर रहे हो।'),
      SentenceItem('pc11', 'The baby is crying loudly.', 'बच्चा ज़ोर से रो रहा है।'),
      SentenceItem('pc12', 'We are preparing for the exam.', 'हम परीक्षा की तैयारी कर रहे हैं।'),
      SentenceItem('pc13', 'She is talking on the phone.', 'वह फ़ोन पर बात कर रही है।'),
      SentenceItem('pc14', 'They are building a new house.', 'वे एक नया घर बना रहे हैं।'),
      SentenceItem('pc15', 'He is running in the park.', 'वह पार्क में दौड़ रहा है।'),
      SentenceItem('pc16', 'I am learning English these days.', 'मैं आजकल अंग्रेज़ी सीख रहा हूँ।', front: 2),
      SentenceItem('pc17', 'Farmers are working in the fields.', 'किसान खेतों में काम कर रहे हैं।'),
      SentenceItem('pc18', 'My friends are coming tonight.', 'मेरे दोस्त आज रात आ रहे हैं।', front: 1),
      SentenceItem('pc19', 'She is wearing a blue dress.', 'उसने नीली ड्रेस पहनी हुई है।'),
      SentenceItem('pc20', 'The teacher is checking copies.', 'शिक्षक कॉपियाँ जाँच रहे हैं।'),
    ],
  ),
  GrammarTopic(
    id: 'ps',
    titleHi: 'सामान्य भूतकाल',
    titleEn: 'Past Simple',
    parts: [
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('V2 (went, bought)', 'V2 (went, bought)', _verb),
      GrammarPart('कर्म', 'Object', _obj),
      GrammarPart('समय', 'Time', _time),
    ],
    explainHi: 'जो काम बीते समय में पूरा हुआ। क्रिया का दूसरा रूप (V2): go → went, buy → bought, watch → watched।',
    explainEn: 'An action finished in the past. Use the second form of the verb (V2): go → went, buy → bought, watch → watched.',
    examples: [
      [('I', 0), ('went', 1), ('to the market', 2), ('yesterday', 3)],
      [('She', 0), ('bought', 1), ('a new phone', 2)],
    ],
    sentences: [
      SentenceItem('ps01', 'I went to the market yesterday.', 'मैं कल बाज़ार गया।', front: 1),
      SentenceItem('ps02', 'She bought a new phone.', 'उसने एक नया फ़ोन ख़रीदा।'),
      SentenceItem('ps03', 'We watched a movie last night.', 'हमने कल रात एक फ़िल्म देखी।', front: 2),
      SentenceItem('ps04', 'He passed the exam with good marks.', 'वह अच्छे अंकों से परीक्षा में पास हुआ।'),
      SentenceItem('ps05', 'They reached the station on time.', 'वे समय पर स्टेशन पहुँचे।'),
      SentenceItem('ps06', 'I lost my pen in the bus.', 'मेरी कलम बस में खो गई।'),
      SentenceItem('ps07', 'She cleaned her room in the morning.', 'उसने सुबह अपना कमरा साफ़ किया।', front: 3),
      SentenceItem('ps08', 'He wrote a poem for his mother.', 'उसने अपनी माँ के लिए एक कविता लिखी।'),
      SentenceItem('ps09', 'We visited the zoo last Sunday.', 'हम पिछले रविवार चिड़ियाघर गए।', front: 2),
      SentenceItem('ps10', 'I met an old friend today.', 'आज मैं एक पुराने दोस्त से मिला।', front: 1),
      SentenceItem('ps11', 'It rained heavily last night.', 'कल रात तेज़ बारिश हुई।', front: 2),
      SentenceItem('ps12', 'She told me a funny story.', 'उसने मुझे एक मज़ेदार कहानी सुनाई।'),
      SentenceItem('ps13', 'They won the match easily.', 'उन्होंने मैच आसानी से जीत लिया।'),
      SentenceItem('ps14', 'My uncle came to meet us.', 'मेरे चाचा हमसे मिलने आए।'),
      SentenceItem('ps15', 'I forgot my umbrella at home.', 'मैं अपना छाता घर पर भूल गया।'),
      SentenceItem('ps16', 'He drank a glass of water.', 'उसने एक गिलास पानी पिया।'),
      SentenceItem('ps17', 'The bus left before time.', 'बस समय से पहले चली गई।'),
      SentenceItem('ps18', 'We walked to the river.', 'हम पैदल नदी तक गए।'),
      SentenceItem('ps19', 'She sent me a message.', 'उसने मुझे एक संदेश भेजा।'),
      SentenceItem('ps20', 'I finished my homework early.', 'मैंने अपना गृहकार्य जल्दी पूरा किया।'),
    ],
  ),
  GrammarTopic(
    id: 'fu',
    titleHi: 'भविष्य काल (will / going to)',
    titleEn: 'Future (will / going to)',
    parts: [
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('will / am-is-are going to', 'will / am-is-are going to', _aux),
      GrammarPart('V1', 'V1', _verb),
      GrammarPart('बाक़ी', 'Rest', _obj),
    ],
    explainHi: 'आगे होने वाला काम। will + V1 (I will call)। पहले से तय योजना के लिए am / is / are going to + V1।',
    explainEn: 'Something that will happen. will + V1 (I will call). For a plan already made: am / is / are going to + V1.',
    examples: [
      [('I', 0), ('will', 1), ('call', 2), ('you tomorrow', 3)],
      [('I', 0), ('am going to', 1), ('buy', 2), ('a bicycle', 3)],
    ],
    sentences: [
      SentenceItem('fu01', 'I will call you tomorrow.', 'मैं तुम्हें कल फ़ोन करूँगा।', front: 1),
      SentenceItem('fu02', 'She will join the police.', 'वह पुलिस में भर्ती होगी।'),
      SentenceItem('fu03', 'We will win the next match.', 'हम अगला मैच जीतेंगे।'),
      SentenceItem('fu04', 'They will reach home by evening.', 'वे शाम तक घर पहुँच जाएँगे।', front: 2),
      SentenceItem('fu05', 'It will rain today.', 'आज बारिश होगी।', front: 1),
      SentenceItem('fu06', 'He will help you with your studies.', 'वह पढ़ाई में तुम्हारी मदद करेगा।'),
      SentenceItem('fu07', 'I am going to buy a bicycle.', 'मैं एक साइकिल ख़रीदने वाला हूँ।'),
      SentenceItem('fu08', 'She is going to visit her grandmother.', 'वह अपनी दादी से मिलने जाने वाली है।'),
      SentenceItem('fu09', 'The shop will remain closed tomorrow.', 'दुकान कल बंद रहेगी।', front: 1),
      SentenceItem('fu10', 'We will plant trees next week.', 'हम अगले हफ़्ते पेड़ लगाएँगे।', front: 2),
      SentenceItem('fu11', 'You will get your result next month.', 'तुम्हें अगले महीने तुम्हारा परिणाम मिलेगा।', front: 2),
      SentenceItem('fu12', 'I will never forget this day.', 'मैं यह दिन कभी नहीं भूलूँगा।'),
      SentenceItem('fu13', 'They are going to open a library.', 'वे एक पुस्तकालय खोलने वाले हैं।'),
      SentenceItem('fu14', 'He will become a good officer.', 'वह एक अच्छा अधिकारी बनेगा।'),
      SentenceItem('fu15', 'The train will arrive at platform two.', 'ट्रेन प्लेटफ़ॉर्म दो पर आएगी।'),
      SentenceItem('fu16', 'I will wait for your reply.', 'मैं तुम्हारे जवाब का इंतज़ार करूँगा।'),
      SentenceItem('fu17', 'We are going to clean the room.', 'हम कमरा साफ़ करने वाले हैं।'),
      SentenceItem('fu18', 'She will cook dinner tonight.', 'वह आज रात खाना बनाएगी।', front: 1),
      SentenceItem('fu19', 'My cousin will come next Monday.', 'मेरा चचेरा भाई अगले सोमवार आएगा।', front: 2),
      SentenceItem('fu20', 'It is going to be a hot day.', 'आज गर्म दिन रहने वाला है।'),
    ],
  ),
  GrammarTopic(
    id: 'ar',
    titleHi: 'आर्टिकल (a / an / the)',
    titleEn: 'Articles (a / an / the)',
    parts: [
      GrammarPart('a (व्यंजन ध्वनि)', 'a (consonant sound)', _aux),
      GrammarPart('an (स्वर ध्वनि)', 'an (vowel sound)', _verb),
      GrammarPart('the (ख़ास / एकमात्र)', 'the (specific / only one)', _time),
      GrammarPart('संज्ञा', 'Noun', _obj),
    ],
    explainHi: 'आवाज़ देखें, अक्षर नहीं: a university (यू), an hour (आवर), an honest (ऑनेस्ट)। the — ख़ास या एक ही चीज़: the sky, the moon।',
    explainEn: 'Go by sound, not spelling: a university (yu-), an hour (silent h), an honest. Use the for a specific or unique thing: the sky, the moon.',
    examples: [
      [('She is', -1), ('an', 1), ('honest girl', 3)],
      [('It was', -1), ('a', 0), ('unique experience', 3)],
    ],
    sentences: [
      SentenceItem('ar01', 'She is an honest girl.', 'वह एक ईमानदार लड़की है।'),
      SentenceItem('ar02', 'He is an engineer.', 'वह एक इंजीनियर है।'),
      SentenceItem('ar03', 'I saw an elephant in the zoo.', 'मैंने चिड़ियाघर में एक हाथी देखा।'),
      SentenceItem('ar04', 'This is a useful book.', 'यह एक उपयोगी किताब है।'),
      SentenceItem('ar05', 'She eats an apple every day.', 'वह हर दिन एक सेब खाती है।', front: 2),
      SentenceItem('ar06', 'He waited for an hour.', 'उसने एक घंटा इंतज़ार किया।'),
      SentenceItem('ar07', 'The moon shines at night.', 'चाँद रात में चमकता है।', front: 2),
      SentenceItem('ar08', 'I want a glass of water.', 'मुझे एक गिलास पानी चाहिए।'),
      SentenceItem('ar09', 'He is the tallest boy in class.', 'वह कक्षा का सबसे लंबा लड़का है।'),
      SentenceItem('ar10', 'She is a university student.', 'वह विश्वविद्यालय की छात्रा है।'),
      SentenceItem('ar11', 'It was a unique experience.', 'यह एक अनोखा अनुभव था।'),
      SentenceItem('ar12', 'He wants to become an officer.', 'वह एक अधिकारी बनना चाहता है।'),
      SentenceItem('ar13', 'I have an umbrella.', 'मेरे पास एक छाता है।'),
      SentenceItem('ar14', 'She opened the window.', 'उसने खिड़की खोली।'),
      SentenceItem('ar15', 'It is an easy question.', 'यह एक आसान प्रश्न है।'),
      SentenceItem('ar16', 'He is a brave soldier.', 'वह एक बहादुर सैनिक है।'),
      SentenceItem('ar17', 'I read an article about health.', 'मैंने स्वास्थ्य पर एक लेख पढ़ा।'),
      SentenceItem('ar18', 'The sky is blue.', 'आकाश नीला है।'),
      SentenceItem('ar19', 'He gave me an orange.', 'उसने मुझे एक संतरा दिया।'),
      SentenceItem('ar20', 'It is an old building.', 'यह एक पुरानी इमारत है।'),
    ],
  ),
  GrammarTopic(
    id: 'pr',
    titleHi: 'प्रीपोज़िशन (in / on / at …)',
    titleEn: 'Prepositions (in / on / at …)',
    parts: [
      GrammarPart('कर्ता + क्रिया', 'Subject + verb', _subj),
      GrammarPart('प्रीपोज़िशन', 'Preposition', _aux),
      GrammarPart('जगह / समय / चीज़', 'Place / time / thing', _obj),
    ],
    explainHi: 'in — अंदर / महीना (in June); on — सतह / दिन (on Monday); at — ठीक जगह / समय (at the station, at ten)। कुछ शब्दों के साथ तय: afraid of, good at, angry with, proud of।',
    explainEn: 'in — inside / months (in June); on — surfaces / days (on Monday); at — exact place / time (at the station, at ten). Fixed pairs: afraid of, good at, angry with, proud of.',
    examples: [
      [('We will meet', 0), ('at', 1), ('the station', 2)],
      [('He is afraid', 0), ('of', 1), ('dogs', 2)],
    ],
    sentences: [
      SentenceItem('pr01', 'She is sitting on the chair.', 'वह कुर्सी पर बैठी है।'),
      SentenceItem('pr02', 'He lives in a small village.', 'वह एक छोटे गाँव में रहता है।'),
      SentenceItem('pr03', 'We will meet at the station.', 'हम स्टेशन पर मिलेंगे।'),
      SentenceItem('pr04', 'I was born in June.', 'मेरा जन्म जून में हुआ था।'),
      SentenceItem('pr05', 'The meeting is on Monday.', 'बैठक सोमवार को है।'),
      SentenceItem('pr06', 'He jumped into the river.', 'वह नदी में कूद गया।'),
      SentenceItem('pr07', 'She walked across the road.', 'वह सड़क के पार गई।'),
      SentenceItem('pr08', 'They are standing near the gate.', 'वे गेट के पास खड़े हैं।'),
      SentenceItem('pr09', 'I kept the keys in my pocket.', 'मैंने चाबियाँ अपनी जेब में रखीं।'),
      SentenceItem('pr10', 'He is afraid of dogs.', 'उसे कुत्तों से डर लगता है।'),
      SentenceItem('pr11', 'She is good at mathematics.', 'वह गणित में अच्छी है।'),
      SentenceItem('pr12', 'He is waiting outside the office.', 'वह दफ़्तर के बाहर इंतज़ार कर रहा है।'),
      SentenceItem('pr13', 'They went to the market by bus.', 'वे बस से बाज़ार गए।'),
      SentenceItem('pr14', 'I am interested in sports.', 'मेरी खेलों में रुचि है।'),
      SentenceItem('pr15', 'She divided the sweets among her friends.', 'उसने मिठाइयाँ अपनी सहेलियों में बाँट दीं।'),
      SentenceItem('pr16', 'He is angry with me.', 'वह मुझसे नाराज़ है।'),
      SentenceItem('pr17', 'The class starts at ten.', 'कक्षा दस बजे शुरू होती है।', front: 2),
      SentenceItem('pr18', 'She is proud of her son.', 'उसे अपने बेटे पर गर्व है।'),
      SentenceItem('pr19', 'He fell off the ladder.', 'वह सीढ़ी से गिर गया।'),
      SentenceItem('pr20', 'They live next to a hospital.', 'वे एक अस्पताल के बगल में रहते हैं।'),
    ],
  ),
  GrammarTopic(
    id: 'qu',
    titleHi: 'प्रश्न-वाक्य',
    titleEn: 'Questions',
    parts: [
      GrammarPart('प्रश्न-शब्द', 'Wh-word', _wh),
      GrammarPart('सहायक क्रिया', 'Helping verb', _aux),
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('मुख्य क्रिया + बाक़ी', 'Main verb + rest', _verb),
    ],
    explainHi: 'प्रश्न में सहायक क्रिया (do / does / did / is / are / can / will) कर्ता से पहले आती है। Wh-शब्द (what, where, why, how) सबसे पहले।',
    explainEn:
        'In a question the helping verb (do / does / did / is / are / can / will) comes before the subject. A wh-word (what, where, why, how) comes first.',
    examples: [
      [('Where', 0), ('do', 1), ('you', 2), ('live', 3)],
      [('Can', 1), ('you', 2), ('help me', 3)],
    ],
    sentences: [
      SentenceItem('qu01', 'Where do you live?', 'तुम कहाँ रहते हो?'),
      SentenceItem('qu02', 'What is your name?', 'तुम्हारा नाम क्या है?'),
      SentenceItem('qu03', 'How old are you?', 'तुम्हारी उम्र कितनी है?'),
      SentenceItem('qu04', 'Why are you late today?', 'आज तुम देर से क्यों आए?'),
      SentenceItem('qu05', 'Do you speak English?', 'क्या तुम अंग्रेज़ी बोलते हो?'),
      SentenceItem('qu06', 'Is he your brother?', 'क्या वह तुम्हारा भाई है?'),
      SentenceItem('qu07', 'When does the train leave?', 'ट्रेन कब छूटती है?'),
      SentenceItem('qu08', 'Can you help me?', 'क्या तुम मेरी मदद कर सकते हो?'),
      SentenceItem('qu09', 'Who is your favourite teacher?', 'तुम्हारे पसंदीदा शिक्षक कौन हैं?'),
      SentenceItem('qu10', 'Did you finish your homework?', 'क्या तुमने अपना गृहकार्य पूरा किया?'),
      SentenceItem('qu11', 'Which book do you want?', 'तुम्हें कौन-सी किताब चाहिए?'),
      SentenceItem('qu12', 'How do you go to school?', 'तुम स्कूल कैसे जाते हो?'),
      SentenceItem('qu13', 'Are they coming with us?', 'क्या वे हमारे साथ आ रहे हैं?'),
      SentenceItem('qu14', 'What time is it now?', 'अभी कितने बजे हैं?'),
      SentenceItem('qu15', 'Where did you buy this bag?', 'तुमने यह बैग कहाँ से ख़रीदा?'),
      SentenceItem('qu16', 'How much does this cost?', 'इसकी क़ीमत कितनी है?'),
      SentenceItem('qu17', 'Have you ever seen the sea?', 'क्या तुमने कभी समुद्र देखा है?'),
      SentenceItem('qu18', 'Why is she crying?', 'वह क्यों रो रही है?'),
      SentenceItem('qu19', 'Will you come to my house?', 'क्या तुम मेरे घर आओगे?'),
      SentenceItem('qu20', 'What are you doing?', 'तुम क्या कर रहे हो?'),
    ],
  ),
  GrammarTopic(
    id: 'ne',
    titleHi: 'नकारात्मक वाक्य (not)',
    titleEn: 'Negative Sentences (not)',
    parts: [
      GrammarPart('कर्ता', 'Subject', _subj),
      GrammarPart('सहायक क्रिया', 'Helping verb', _aux),
      GrammarPart('not', 'not', _neg),
      GrammarPart('क्रिया + बाक़ी', 'Verb + rest', _verb),
    ],
    explainHi: 'not हमेशा सहायक क्रिया के बाद: do not, does not, did not, is not, will not, cannot। does / did के बाद क्रिया का पहला रूप (V1)।',
    explainEn: 'not always comes after the helping verb: do not, does not, did not, is not, will not, cannot. After does / did use the base verb (V1).',
    examples: [
      [('She', 0), ('does', 1), ('not', 2), ('eat meat', 3)],
      [('He', 0), ('did', 1), ('not', 2), ('come yesterday', 3)],
    ],
    sentences: [
      SentenceItem('ne01', 'I do not like coffee.', 'मुझे कॉफ़ी पसंद नहीं है।'),
      SentenceItem('ne02', 'She does not eat meat.', 'वह मांस नहीं खाती।'),
      SentenceItem('ne03', 'They are not at home.', 'वे घर पर नहीं हैं।'),
      SentenceItem('ne04', 'He did not come yesterday.', 'वह कल नहीं आया।', front: 1),
      SentenceItem('ne05', 'We cannot go out now.', 'हम अभी बाहर नहीं जा सकते।', front: 1),
      SentenceItem('ne06', 'It is not my fault.', 'यह मेरी ग़लती नहीं है।'),
      SentenceItem('ne07', 'I have not seen this film.', 'मैंने यह फ़िल्म नहीं देखी है।'),
      SentenceItem('ne08', 'You should not waste time.', 'तुम्हें समय बर्बाद नहीं करना चाहिए।'),
      SentenceItem('ne09', 'She was not feeling well.', 'उसकी तबीयत ठीक नहीं थी।'),
      SentenceItem('ne10', 'The shop does not open on Sunday.', 'दुकान रविवार को नहीं खुलती।', front: 2),
      SentenceItem('ne11', 'I will not tell anyone.', 'मैं किसी को नहीं बताऊँगा।'),
      SentenceItem('ne12', 'He is not a lazy boy.', 'वह आलसी लड़का नहीं है।'),
      SentenceItem('ne13', 'We did not miss the bus.', 'हमारी बस नहीं छूटी।'),
      SentenceItem('ne14', 'Do not touch the wire.', 'तार को मत छुओ।'),
      SentenceItem('ne15', 'They were not ready for the test.', 'वे टेस्ट के लिए तैयार नहीं थे।'),
      SentenceItem('ne16', 'My phone is not working.', 'मेरा फ़ोन काम नहीं कर रहा है।'),
      SentenceItem('ne17', 'I could not sleep last night.', 'मैं कल रात सो नहीं सका।', front: 2),
      SentenceItem('ne18', 'She never misses her class.', 'वह अपनी कक्षा कभी नहीं छोड़ती।'),
      SentenceItem('ne19', 'There is no water in the bottle.', 'बोतल में पानी नहीं है।'),
      SentenceItem('ne20', 'He has not paid the fees.', 'उसने फ़ीस नहीं भरी है।'),
    ],
  ),
  GrammarTopic(
    id: 'mo',
    titleHi: 'मोडल (can / should / must …)',
    titleEn: 'Modals (can / should / must …)',
    parts: [GrammarPart('कर्ता', 'Subject', _subj), GrammarPart('मोडल', 'Modal', _aux), GrammarPart('V1', 'V1', _verb), GrammarPart('बाक़ी', 'Rest', _obj)],
    explainHi: 'can — सकना, should — चाहिए, must — ज़रूर / ही होगा, may / might — शायद, need not — ज़रूरत नहीं। मोडल के बाद हमेशा क्रिया का पहला रूप (V1)।',
    explainEn:
        'can — ability, should — advice, must — strong duty, may / might — possibility, need not — no need. After a modal always use the base verb (V1).',
    examples: [
      [('You', 0), ('should', 1), ('drink', 2), ('more water', 3)],
      [('She', 0), ('can', 1), ('speak', 2), ('three languages', 3)],
    ],
    sentences: [
      SentenceItem('mo01', 'You must wear a helmet.', 'तुम्हें हेलमेट पहनना ही होगा।'),
      SentenceItem('mo02', 'We should respect our elders.', 'हमें अपने बड़ों का सम्मान करना चाहिए।'),
      SentenceItem('mo03', 'Can I use your pen?', 'क्या मैं तुम्हारी कलम इस्तेमाल कर सकता हूँ?'),
      SentenceItem('mo04', 'She can speak three languages.', 'वह तीन भाषाएँ बोल सकती है।'),
      SentenceItem('mo05', 'It may rain in the evening.', 'शाम को बारिश हो सकती है।', front: 3),
      SentenceItem('mo06', 'You should drink more water.', 'तुम्हें ज़्यादा पानी पीना चाहिए।'),
      SentenceItem('mo07', 'He might be at home.', 'वह शायद घर पर हो।'),
      SentenceItem('mo08', 'Students must reach on time.', 'छात्रों को समय पर पहुँचना ही होगा।'),
      SentenceItem('mo09', 'May I come in?', 'क्या मैं अंदर आ सकता हूँ?'),
      SentenceItem('mo10', 'I could not find my keys.', 'मुझे अपनी चाबियाँ नहीं मिल सकीं।'),
      SentenceItem('mo11', 'You need not worry about it.', 'तुम्हें इसकी चिंता करने की ज़रूरत नहीं है।'),
      SentenceItem('mo12', 'We must save electricity.', 'हमें बिजली बचानी ही चाहिए।'),
      SentenceItem('mo13', 'Would you like some tea?', 'क्या आप थोड़ी चाय लेंगे?'),
      SentenceItem('mo14', 'He can run very fast.', 'वह बहुत तेज़ दौड़ सकता है।'),
      SentenceItem('mo15', 'You should not tell lies.', 'तुम्हें झूठ नहीं बोलना चाहिए।'),
      SentenceItem('mo16', 'She must be very tired.', 'वह ज़रूर बहुत थकी होगी।'),
      SentenceItem('mo17', 'Could you open the window?', 'क्या आप खिड़की खोल सकते हैं?'),
      SentenceItem('mo18', 'I can solve this question.', 'मैं यह प्रश्न हल कर सकता हूँ।'),
      SentenceItem('mo19', 'They may come tomorrow.', 'वे कल आ सकते हैं।', front: 1),
      SentenceItem('mo20', 'We should exercise every day.', 'हमें हर दिन व्यायाम करना चाहिए।', front: 2),
    ],
  ),
  GrammarTopic(
    id: 'pa',
    titleHi: 'कर्मवाच्य (Passive Voice)',
    titleEn: 'Passive Voice',
    parts: [
      GrammarPart('कर्म (अब पहले)', 'Object (now first)', _obj),
      GrammarPart('is / was / will be …', 'is / was / will be …', _aux),
      GrammarPart('V3 (written, built)', 'V3 (written, built)', _verb),
      GrammarPart('by + करने वाला', 'by + doer', _subj),
    ],
    explainHi: 'जब काम ज़्यादा ज़रूरी हो, करने वाला नहीं। कर्म पहले आता है, फिर be का रूप + क्रिया का तीसरा रूप (V3)। करने वाला by के साथ (ज़रूरी हो तो)।',
    explainEn: 'Used when the action matters more than the doer. The object comes first, then a form of be + the third form of the verb (V3). The doer follows by (if needed).',
    examples: [
      [('The letter', 0), ('was', 1), ('written', 2), ('by him', 3)],
      [('This bridge', 0), ('was', 1), ('built', 2), ('last year', -1)],
    ],
    sentences: [
      SentenceItem('pa01', 'The letter was written by him.', 'पत्र उसके द्वारा लिखा गया था।'),
      SentenceItem('pa02', 'English is spoken all over the world.', 'अंग्रेज़ी पूरी दुनिया में बोली जाती है।', front: 4),
      SentenceItem('pa03', 'The thief was caught yesterday.', 'चोर कल पकड़ा गया।', front: 1),
      SentenceItem('pa04', 'This bridge was built last year.', 'यह पुल पिछले साल बनाया गया था।', front: 2),
      SentenceItem('pa05', 'The match was cancelled due to rain.', 'बारिश के कारण मैच रद्द कर दिया गया।', front: 3),
      SentenceItem('pa06', 'Rice is grown in Bihar.', 'बिहार में चावल उगाया जाता है।', front: 2),
      SentenceItem('pa07', 'The doors are closed at night.', 'दरवाज़े रात को बंद किए जाते हैं।', front: 2),
      SentenceItem('pa08', 'My bicycle was stolen.', 'मेरी साइकिल चोरी हो गई।'),
      SentenceItem('pa09', 'The results will be announced tomorrow.', 'परिणाम कल घोषित किए जाएँगे।', front: 1),
      SentenceItem('pa10', 'A new school is being built.', 'एक नया स्कूल बनाया जा रहा है।'),
      SentenceItem('pa11', 'The room is cleaned every day.', 'कमरा हर दिन साफ़ किया जाता है।', front: 2),
      SentenceItem('pa12', 'The work has been completed.', 'काम पूरा हो चुका है।'),
      SentenceItem('pa13', 'Letters are delivered by the postman.', 'पत्र डाकिये द्वारा पहुँचाए जाते हैं।'),
      SentenceItem('pa14', 'The exam was postponed.', 'परीक्षा स्थगित कर दी गई।'),
      SentenceItem('pa15', 'Trees should not be cut.', 'पेड़ नहीं काटे जाने चाहिए।'),
      SentenceItem('pa16', 'Two windows were broken in the storm.', 'तूफ़ान में दो खिड़कियाँ टूट गईं।', front: 3),
      SentenceItem('pa17', 'The prize was given to her.', 'इनाम उसे दिया गया।'),
      SentenceItem('pa18', 'This song is sung by children.', 'यह गीत बच्चों द्वारा गाया जाता है।'),
      SentenceItem('pa19', 'The form must be filled in ink.', 'फ़ॉर्म स्याही से भरा जाना चाहिए।'),
      SentenceItem('pa20', 'Our house was painted last month.', 'हमारा घर पिछले महीने रंगा गया था।', front: 2),
    ],
  ),
];
