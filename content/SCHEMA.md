# OPrep सामग्री-ढाँचा (content schema) — v1

सारी निकाली गई सामग्री `/home/claude/oprep/content/<exam>/` में रहेगी। `<exam>` कोड:
`sipahi` (बिहार पुलिस सिपाही, CSBC) · `daroga` (बिहार पुलिस SI, BPSSC) · `ntpc` (RRB NTPC) · `sscgd` (SSC GD) · `agniveer` (अग्निवीर GD)

## कड़े नियम
1. **Drive सिर्फ़ पढ़ना है।** कोई फ़ाइल/फ़ोल्डर बनाना, बदलना, हटाना, खिसकाना या share करना मना। (ये फ़ोल्डर दूसरे Claude प्रोजेक्ट भी चलाते हैं।)
2. **सामग्री के तथ्य, प्रश्न, उत्तर, व्याख्या जस-के-तस।** कुछ नया न जोड़ें, अपनी तरफ़ से "सुधार" न करें। OCR/फ़ॉर्मेट की गड़बड़ी (टूटे अक्षर, गलत पंक्ति) ठीक कर सकते हैं; संदेह हो तो `"flag": "..."` में लिखें।
3. परीक्षाओं की सामग्री आपस में न मिलाएँ — हर परीक्षा अपने फ़ोल्डर में।
4. हर रिकॉर्ड में `source` (Drive file id + फ़ाइल नाम) ज़रूर।
5. फ़ाइलें UTF-8; JSON Lines (`.jsonl`) = हर पंक्ति एक JSON।

## फ़ाइलें

### `inventory.md`
उस परीक्षा की Drive सामग्री की सूची: फ़ोल्डर-ढाँचा, हर प्रकार की फ़ाइलों की गिनती (नोट्स PDF, क्विज़ DOCX, PYQ, मॉक, वन-लाइनर, e-book, PPTX), विषय-अध्याय-टॉपिक सूची, और **कमियाँ** (किस विषय/टॉपिक में क्या नहीं है)।

### `manifest.json` — विषय → अध्याय → टॉपिक
```json
{"exam":"sipahi","updated":"2026-11-28",
 "subjects":[{"id":"bio","name_hi":"जीव विज्ञान","name_en":"Biology",
   "chapters":[{"id":"bio-1","name_hi":"…","topics":[
     {"id":"bio-1-1","name_hi":"रक्त और हृदय","name_en":"Blood and Heart",
      "has":{"notes":true,"oneliners":true,"quiz":true,"ncert":false},
      "source":[{"drive_id":"…","name":"1.1 रक्त और हृदय - Student-Mobile.pdf","kind":"notes"}]}]}]}]}
```
id: छोटे अंग्रेज़ी अक्षर, अंक, `-` ही।

### `questions.jsonl` — हर प्रश्न एक पंक्ति
```json
{"id":"sipahi-q-000123","exam":"sipahi","subject":"bio","chapter":"bio-1","topic":"bio-1-1",
 "type":"mcq|statement|match|assertion|numeric",
 "q_hi":"…","q_en":"… या null","options_hi":["…","…","…","…"],"options_en":[…] ,
 "answer":0,"exp_hi":"…","exp_en":"… या null",
 "origin":"pyq|alfa_bank|quiz|mock","pyq":{"year":2023,"shift":"1","exam_name":"CSBC सिपाही"} ,
 "difficulty":"E|M|H|null","source":{"drive_id":"…","name":"…"},"flag":null}
```
- `answer` = 0-आधारित (0 = पहला विकल्प)। Appx/Prahar DOCX में Answer 1–4 होता है → 1 घटाएँ।
- जो टॉपिक तय न हो सके: `topic: null`, पर `subject` ज़रूर।

### `oneliners.jsonl`
```json
{"id":"sipahi-ol-000045","subject":"bio","chapter":"bio-1","topic":"bio-1-1",
 "text_hi":"…","text_en":null,"tier":"normal|important|very_important|null","pyq_count":null,
 "source":{"drive_id":"…","name":"…"}}
```

### `notes/<topic_id>.md`
टॉपिक के नोट्स, मोबाइल पर पढ़ने लायक Markdown (हिंदी)। ऊपर YAML-जैसा सिर:
```
---
topic: bio-1-1
title: रक्त और हृदय
kind: alfa          # alfa | ncert_based
source: <drive_id> | <file name>
---
```
PDF से पाठ निकालें; शीर्षक `##`, बिंदु `-`, तालिका Markdown तालिका। चित्र छोड़ें पर जगह पर `> [चित्र: मूल PDF देखें]` लिखें।

### `mocks/<mock_id>.json`
```json
{"id":"sipahi-mock-prahar-01","title_hi":"PRAHAR मॉक 01","total_q":100,"duration_min":120,
 "marking":{"correct":1,"wrong":0,"note":"अधिसूचना से पुष्टि बाकी"},
 "question_ids":["sipahi-q-…", "…"],"source":{"drive_id":"…","name":"…"}}
```
मॉक के प्रश्न `questions.jsonl` में ही (`origin:"mock"`), यहाँ सिर्फ़ उनकी सूची।

### `blueprint.json` — रोज़ के पेपर का नक़्शा (विश्लेषण से)
```json
{"exam":"sipahi","total_q":100,"duration_min":120,
 "subjects":{"history":13.3,"bio":12.6,"…":0},
 "basis":"analysis: 33 papers 2010–2025, 2023–25 avg","source":"…"}
```

### `info.json` — परीक्षा-जानकारी (सिर्फ़ research agent)
पात्रता, आयु-सीमा व छूट, शैक्षिक योग्यता, शारीरिक माप (लंबाई/सीना), PET इवेंट व अंक-खाँचे (लिंग-वार), परीक्षा पैटर्न, negative marking, सिलेबस, चयन प्रक्रिया, पिछला कट-ऑफ़ — **हर तथ्य के साथ `source_url` और `checked` (तारीख़)**; आधिकारिक स्रोत (आयोग की वेबसाइट/अधिसूचना PDF) सबसे ऊपर।

### `REPORT.md`
agent का अंतिम सारांश: क्या निकाला (गिनती), क्या छूटा, कौन-सी फ़ाइलें पढ़ी नहीं जा सकीं, किन रिकॉर्ड पर `flag` लगा।
