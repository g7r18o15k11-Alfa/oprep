#!/bin/bash
# जाँच के सब सुधार, अनुवाद और नोट सही क्रम में लगाता है। दोबारा चलाने पर कुछ नहीं बदलता।
# OL_EN_DIR = अनुवाद की खेप (exam_oneliners/ol_en), NOTES = study_notes (2026-12-24 और 2026-12-25_सुधार वाला फ़ोल्डर)
set -e
cd "$(dirname "$0")/../.."
export PYTHONDONTWRITEBYTECODE=1 OL_EN_DIR="${OL_EN_DIR:-/mnt/project-files/exam_oneliners/ol_en}"
NOTES="${NOTES:-/mnt/project-files/exam_packs/study_notes}"
T=tools/content_pack
fix() { python3 -I $T/apply_fixes.py || [ $? = 1 ]; }  # 1 = कोई पुराना पाठ नहीं मिला (नीचे सूची छपती है)
python3 -I $T/fix_print_marks.py
python3 -I $T/fix_qa_text.py
python3 -I $T/fill_mcq.py --clear
python3 -I $T/hide_questions.py --restore | head -1
python3 -I $T/fill_oneliners.py --clear
python3 -I $T/mock_topics.py  # मॉक में एक टॉपिक के कई प्रश्न नहीं; छिपे प्रश्न लौटने के बाद और पहले सुधार से पहले
python3 -I $T/add_study_notes.py "$NOTES/2026-12-24" "$NOTES/2026-12-25_सुधार" "$OL_EN_DIR/study_notes_en"
python3 -I $T/add_new_topics.py
python3 -I $T/add_pack_english.py  # apply_rates.py से पहले, ताकि तथ्य-सुधार English पर भी लगे
python3 -I $T/pack_sipahi_notes.py
fix
python3 -I $T/fix_oneliners.py
python3 -I $T/apply_english.py
python3 -I $T/apply_explanations.py
fix
python3 -I $T/apply_verdicts.py
python3 -I $T/apply_rates.py || [ $? = 1 ]
python3 -I $T/agniveer_practice.py --ca
python3 -I $T/hide_questions.py | head -1
python3 -I $T/fill_oneliners.py ${FILL_REPORT:+--report "$FILL_REPORT"}  # छिपे प्रश्नों के बाद, ताकि रोका हुआ प्रश्न वन-लाइनर न बने
python3 -I $T/fix_oneliners.py  # अभी भरी पंक्तियों पर भी
python3 -I $T/apply_rates.py || [ $? = 1 ]
python3 -I $T/agniveer_practice.py --mocks
python3 -I $T/fill_mcq.py ${MCQ_REPORT:+--report "$MCQ_REPORT"}  # छिपे प्रश्नों और मॉक के बाद, "+" वाले मॉक की सूची से पहले
python3 -I $T/apply_rates.py || [ $? = 1 ]  # दूसरी परीक्षा से अभी भरे अभ्यास-प्रश्नों पर भी
python3 -I $T/fix_flat_math.py
python3 -I $T/practice_pool.py
python3 -I $T/apply_essentials_en.py
python3 -I $T/tidy_powers.py
python3 -I $T/fix_print_marks.py  # दूसरी परीक्षा या बैंक से अभी जुड़े प्रश्नों पर भी
python3 -I $T/fix_qa_text.py
python3 -I $T/add_pack_english.py  # अभी भरे वन-लाइनर और प्रश्नों पर
python3 -I $T/match_layout.py
python3 -I $T/apply_copy_explanations.py  # सबसे अंत में: ख़ाली या केवल-दोहराव व्याख्या की जगह उसी प्रश्न की अच्छी व्याख्या
python3 -I $T/mock_topics.py --check  # आख़िर में फिर: बीच के किसी कदम ने मॉक न बिगाड़ा हो
