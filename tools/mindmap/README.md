# माइंड मैप (NCERT, सातों विषय)

पाठ हाथ से नहीं बदलते; नोट बदले तो यही दोबारा चलाएँ (10 सेकंड)।

```
python3 tools/mindmap/build_all.py <oprep_text_en> content/master_notes app/assets/master <पुराना data.js> app/assets/mindmap/www <hosting फ़ोल्डर> --v N
python3 tools/mindmap/check_all.py <oprep_text_en> app/assets/mindmap/www <hosting फ़ोल्डर के पास overlay_log.json>
cd app/assets/mindmap && node ../../../tools/mindmap/page_check.js 320 hi 0   # भाग 0, 1, 2; hi और en
cd app/assets/mindmap && node ../../../tools/mindmap/flow_check.js
```

- `<oprep_text_en>`: `/mnt/project-files/ncert_notes/oprep_text_en` (209 JSON)। ऐप में बाद में हुए सुधार `content/master_notes/ncert*/*.md` से अपने-आप चढ़ते हैं; क्या चढ़ा, `overlay_log.json` में।
- `<पुराना data.js>`: `/mnt/project-files/mindmap_app/oprep_pkg/www/data.js` (जीव विज्ञान अध्याय 1 के 439 MCQ, चित्र और लिंक)।
- `app/assets/mindmap/www/data/`: `catalog.js` (विषय → अध्याय → टॉपिक), 34 अध्याय-फ़ाइलें, `search.js`।
- बिना नई APK के सुधार: `--v` बढ़ाकर बनाएँ और hosting फ़ोल्डर (`catalog.json` + `f/`) को `oprep-packs` की `/mindmap/` पर चढ़ाएँ (निदेशक की हाँ के बाद)। ऐप केवल बदले अध्याय उतारता है (`app/lib/content/mind_map_repo.dart`)।
- छात्रों के निशान localStorage में उप-टॉपिक के क्रमांक से हैं: अध्याय या टॉपिक का क्रम न बदलें, नए आख़िर में जोड़ें।
- मुफ़्त: हर विषय के पहले अध्याय के पहले 2 टॉपिक (`lockedIn`, app.js)।
