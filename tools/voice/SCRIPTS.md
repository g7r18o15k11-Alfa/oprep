# OPrep — आवाज़ से मार्गदर्शन: स्क्रिप्ट (Voice guide scripts)

आवाज़ / Voice: **Ananya - Bright Friendly Host** · voice_id `AIA-9D8Q-E3A2-6X6H` · model v3 · speed 1.0 · हिंदी hi-IN · English en-IN (AI Awaaz). v3 = सादा पाठ, कोई tag नहीं।

नियम: हर क्लिप 10–20 s; "आप"; छोटे वाक्य; बटन/लेबल वही नाम जो ऐप में दिखते हैं; हिंदी में उर्दू शब्द नहीं (ऐप के लेबल जैसे "दोस्तों के साथ खेलें", "बाद में देखें", "सवाल-जवाब" हूबहू); ब्रांड/संक्षेप देवनागरी उच्चारण में (ओ-प्रेप, अल्फ़ा एकेडमी, एम-सी-क्यू, जी-पी-एस, ओ-पी, कॉइन लूट); अंक शब्दों में; रैंक/गारंटी/"सबसे अच्छा ऐप" नहीं; सिक्के कभी पैसे नहीं। मार्गदर्शक आवाज़ स्त्री है — अपने लिए "बताऊँगी"।

फ़ाइल: `app/assets/voice/<hi|en>/<id>.mp3` · कब बजती है: `screen` · flavor: all = दोनों ऐप, oprep = मुख्य ऐप, constable = सिपाही-ऐप।

## `welcome_oprep` — Onboarding: after choosing the language (main app, next step = exam) (oprep)

| हिंदी | English |
|---|---|
| नमस्ते! ओ-प्रेप में आपका स्वागत है। इसे अल्फ़ा एकेडमी, किशनगंज ने परीक्षा की तैयारी के लिए बनाया है। हर स्क्रीन पहली बार खुलने पर मैं बताऊँगी कि वहाँ क्या करना है। स्पीकर बटन से फिर सुनें, या सेटिंग में बंद करें। चलिए, शुरू करते हैं, पहले अपनी परीक्षा चुनें। | Hello, and welcome to O-Prep! ALFA Academy, Kishanganj made this app for your exam preparation. On every new screen, I will explain once what to do there. Press the speaker button to hear it again, or turn it off in Settings. Let's begin. First, choose your exam. |

## `welcome_constable` — Onboarding: after choosing the language (Constable app, next step = details) (constable)

| हिंदी | English |
|---|---|
| नमस्ते! ओ-प्रेप में आपका स्वागत है। इसे अल्फ़ा एकेडमी, किशनगंज ने बिहार पुलिस सिपाही परीक्षा की तैयारी के लिए बनाया है। हर स्क्रीन पहली बार खुलने पर मैं बताऊँगी कि वहाँ क्या करना है। स्पीकर बटन से फिर सुनें, या सेटिंग में बंद करें। चलिए, शुरू करते हैं, पहले अपनी जानकारी भरें। | Hello, and welcome to O-Prep! ALFA Academy, Kishanganj made this app for the Bihar Police Constable exam. On every new screen, I will explain once what to do there. Press the speaker button to hear it again, or turn it off in Settings. Let's begin. First, fill in your details. |

## `today` — Tab: आज / Today (all)

| हिंदी | English |
|---|---|
| यह आज टैब है। यहाँ आज की पढ़ाई का लक्ष्य और आज का मिशन दिखता है। मिशन के किसी भी काम का बटन दबाएँ, वह सीधे खुल जाएगा। सभी काम पूरे करने पर बोनस सिक्के मिलते हैं। अन्य सुविधाएँ ऊपर-बाएँ के मेनू बटन में हैं। | This is the Today tab. Here you see today's study goal and Today's mission. Tap the button on any mission task, and it opens straight away. Finish all the tasks to get bonus coins. Everything else is in the menu button at the top left. |

## `study` — Tab: पढ़ाई / Study (all)

| हिंदी | English |
|---|---|
| यह पढ़ाई टैब है। पहले विषय, भाग और टॉपिक चुनें। फिर एक बटन दबाएँ: नोट्स पढ़ें, वन-लाइनर याद करें, या एम-सी-क्यू से परखें। पहले नोट्स, फिर वन-लाइनर, फिर प्रश्न, यही क्रम सबसे उपयोगी है। टेस्ट और पूरे पेपर मेनू में हैं। | This is the Study tab. First choose the subject, part and topic. Then press one button: Read the notes, Revise one-liners, or Test with MCQs. Notes first, then one-liners, then questions works best. Tests and full papers are in the menu. |

## `room` — Tab: सेल्फ़ स्टडी रूम / Self Study Room (all)

| हिंदी | English |
|---|---|
| यह सेल्फ़ स्टडी रूम है। पहले समय चुनें, फिर चुनें कि आप क्या पढ़ेंगे। अब पढ़ाई की घड़ी में शुरू करें दबाएँ। टाइमर चलने पर हर मिनट की पढ़ाई पर दो सिक्के मिलते हैं। ध्यान दें, देर तक ऐप से बाहर रहने पर गिनती रुक जाती है। | This is the Self Study Room. First choose the time, then choose what you will study. Now press Start on the study clock. While the timer runs, every minute of study earns two coins. Note: staying out of the app too long stops the counting. |

## `community` — Tab: साथी (title: समुदाय) / Friends (title: Community) (all)

| हिंदी | English |
|---|---|
| यह समुदाय टैब है। गूगल से जुड़कर आप दोस्त बनाएँ, अपना स्टडी ग्रुप बनाएँ, दोस्तों के साथ खेलें, या कॉइन लूट खेलें। अटका हुआ प्रश्न सवाल-जवाब में पूछें। यहाँ सब कुछ वास्तविक छात्रों का है। | This is the Community tab. After signing in with Google, you can make friends, create your study group, play with friends, or play Coin Loot. Ask your doubts in Questions and answers. Everything here is from real students. |

## `progress` — Tab: मेरी प्रगति / My Progress (all)

| हिंदी | English |
|---|---|
| यह मेरी प्रगति टैब है। ऊपर आपका लेवल, सिक्के और लगातार पढ़ाई के दिन दिखते हैं। नीचे पढ़ाई का समय, विषय-वार तैयारी और मॉक के अंकों का रुझान है। जिन टॉपिक में आप पीछे हैं, वे सबसे नीचे हैं, उनका अभ्यास पहले करें। | This is the My Progress tab. At the top you see your level, coins and study streak. Below are your study time, subject progress and the mock score trend. Your weak topics are at the bottom, so practise them first. |

## `leaderboard` — Tab: लीडरबोर्ड (रैंक) / Leaderboard (Rank) (all)

| हिंदी | English |
|---|---|
| यह लीडरबोर्ड है। यहाँ स्थान केवल पढ़ाई से कमाए सिक्कों से तय होता है। ऊपर की पट्टी में इस हफ़्ते या अब तक चुनें। हर सोमवार शाम छह बजे पिछले सप्ताह की रैंकिंग पक्की होती है। आपके मॉक के अंक किसी को नहीं दिखते। | This is the Leaderboard. Your place depends only on coins earned by studying. In the bar at the top, choose This week or All time. Every Monday at 6 pm, last week's ranking becomes final. Nobody sees your mock scores. |

## `menu` — Side menu (☰) (all)

| हिंदी | English |
|---|---|
| यह मेनू है। सबसे ऊपर ओ-पी एसेंशियल किट है, शुरुआती छात्र सबसे पहले इसे करें। नीचे खंड हैं: पढ़ाई की सामग्री, टेस्ट और पेपर, नौकरी और फ़िज़िकल, खेल और सिक्के, और सेटिंग। किसी भी पंक्ति को छूते ही वह खुल जाती है। | This is the menu. At the top is the O-P Essential Kit; beginners should start there. Below are the sections: Study material, Tests and papers, Jobs and physical, Games and coins, and Settings. Tap any row to open it. |

## `notes` — स्टडी नोट्स / Study notes (all)

| हिंदी | English |
|---|---|
| ये स्टडी नोट्स हैं। टॉपिक को ध्यान से अंत तक पढ़ें, पूरा पढ़ने पर सिक्के मिलते हैं। अक्षर छोटे या बड़े करने के लिए ऊपर ए-माइनस और ए-प्लस दबाएँ। अंत में इसी टॉपिक के वन-लाइनर और दस प्रश्नों का टेस्ट मिलता है। | These are the study notes, written in Hindi. Read the topic carefully to the end; you earn coins when you finish. Press A minus or A plus at the top to change the text size. At the end you get this topic's one-liners and a ten-question test. |

## `mcq` — MCQ टेस्ट start page / MCQ test start page (all)

| हिंदी | English |
|---|---|
| यह एम-सी-क्यू टेस्ट है। पहले चुनें कि प्रश्न कितने कठिन हों, फिर यह कि कितने प्रश्न करने हैं। अब नीचे खेल शुरू करें वाला बटन दबाएँ। हर सही उत्तर पर सिक्के मिलते हैं, और लगातार सही उत्तरों पर बोनस सिक्के भी। | This is the MCQ test. First choose how hard the questions should be, then how many questions you want to do. Now press the Start the game button below. Every right answer earns coins, and a run of right answers earns bonus coins too. |

## `mock` — Exam-style test (daily paper / weekly mock / full paper) (all)

| हिंदी | English |
|---|---|
| यह परीक्षा जैसा टेस्ट है, ऊपर घड़ी चल रही है। उत्तर चुनकर उत्तर सेव करें और अगला प्रश्न दबाएँ। संदेह हो तो बाद में देखें दबाएँ। समय पूरा होते ही पेपर अपने-आप जमा हो जाता है, या पहले ही टेस्ट जमा करें दबाएँ। | This is an exam-style test, and the clock at the top is running. Choose an answer, then press Save answer and next question. If you are unsure, press Mark for review. When time is up, the paper is submitted automatically, or press Submit the test earlier. |

## `run` — रनिंग घड़ी (GPS) / Running watch (all)

| हिंदी | English |
|---|---|
| यह रनिंग घड़ी है, जो जी-पी-एस से आपकी दौड़ नापती है। ऊपर आपकी परीक्षा की दूरी और समय-सीमा दिखती है। खुली जगह में खड़े रहें, और जी-पी-एस तैयार होते ही दौड़ शुरू करें दबाएँ। स्क्रीन बंद होने पर भी दौड़ नापी जाती रहती है। | This is the Running watch. It measures your run with GPS. At the top you see your exam distance and time limit. Stand in an open place, and when GPS is ready, press Start run. The run keeps being measured even with the screen off. |

## `loot` — Coin Loot (all)

| हिंदी | English |
|---|---|
| यह कॉइन लूट है, ज्ञान का चैलेंज। चैलेंज बनाएँ, या मित्र का कोड हो तो कोड से जुड़ें। सब समान एंट्री सिक्के पॉट में डालते हैं, सही उत्तर पर उस प्रश्न के सिक्के आपके। ये सिक्के पढ़ाई से मिलते हैं, पैसों से नहीं। | This is Coin Loot, a knowledge challenge. Press Create a challenge, or if a friend gave you a code, Join with a code. Everyone puts the same entry coins into the pot, and a right answer wins that question's coins. These coins come from study, never from money. |

## `live` — लाइव चैलेंज (दोस्तों के साथ खेलें) / Play with friends (all)

| हिंदी | English |
|---|---|
| यहाँ आप मित्र के साथ लाइव मैच खेलते हैं। दोस्त को चैलेंज भेजें दबाएँ, फिर मित्र और विषय चुनें। दोनों को एक ही प्रश्न एक ही पल में दिखता है, हर प्रश्न के लिए बीस सेकंड। सही और जल्दी उत्तर पर अधिक अंक मिलते हैं। | Here you play a live match with a friend. Press Send a challenge to a friend, then choose the friend and the subject. You both see the same question at the same moment, with twenty seconds for each. Right and quick answers score more. |

## `qa` — सवाल-जवाब / Questions & answers (all)

| हिंदी | English |
|---|---|
| यह सवाल-जवाब है। ऊपर विषय चुनें, अपना प्रश्न लिखें या फ़ोटो लगाएँ, फिर सवाल भेजें दबाएँ। नीचे दूसरे छात्रों के प्रश्न हैं। जब आपके साठ प्रतिशत से अधिक उत्तर सही होने लगेंगे, तब आप भी उत्तर दे पाएँगे, और सत्यापित उत्तर पर सिक्के मिलेंगे। | This is Questions and answers. At the top, choose the subject, write your question or add a photo, then press Send the question. Below are other students' questions. Once more than sixty percent of your answers are right, you can answer too, and verified answers earn coins. |
