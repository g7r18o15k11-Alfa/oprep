# OPrep v0.3.8 — "नौकरी की पूरी जानकारी" और "सिलेबस" का डेटा (app/assets/info/*.json)।
# हर तथ्य आधिकारिक सूचना-पत्र से (1 दिसंबर 2026 को फिर से खोलकर मिलाया गया), अपने शब्दों में सार।
# दूसरा स्रोत = "sec": true (UI में "दूसरा स्रोत — सरकारी पुष्टि बाकी")।
# चलाएँ (oprep/ से): python3 -I tools/info_pack/gen_info.py app   → app/assets/info/jobs.json, syllabus.json
import json
import sys

CHECKED = '2026-12-01'


def R(lhi, len_, vhi, ven):
    r = {'v': [vhi, ven]}
    if lhi:
        r['l'] = [lhi, len_]
    return r


def B(vhi, ven):
    return {'v': [vhi, ven]}


def S(id_, rows, src=None, sec=False, note=None):
    s = {'id': id_, 'rows': rows}
    if src:
        s['src'] = src
    if sec:
        s['sec'] = True
    if note:
        s['note'] = note
    return s


# ---------------------------------------------------------------- स्रोत
CSBC_ADVT = 'https://csbc.bihar.gov.in/Advt/Advt-01-2025-Constables.pdf'
CSBC_EXT = 'https://csbc.bihar.gov.in/Advt/Notice%20-%2016-04-2025.pdf'
CSBC_FINAL = 'https://csbc.bihar.gov.in/Advt/Results-01-2025-Final-27-05-2026.pdf'
CSBC_HOME = 'https://csbc.bihar.gov.in/'
CSBC_SYL = 'https://csbc.bihar.gov.in/Advt/Syllabus%20-%2001-2025.pdf'
BPSSC_ADVT = 'https://bpssc.bihar.gov.in/Notices/Advt.%2005-2025.pdf'
BPSSC_HOME = 'https://bpssc.bihar.gov.in/'
BPSSC_CANCEL = 'https://bpssc.bihar.gov.in/Notices/Exam%20Cancel%20Pdf.pdf'
BPSSC_LATEST = 'https://bpssc.bihar.gov.in/Notices/Notice%20for%20cancel%20of%20candidates.pdf'
BPSSC_SYL = 'https://bpssc.bihar.gov.in/Advts/Syllabus-SI-Eq-Posts.pdf'
NTPC_G = 'https://globaldrishti.in/pdfs/rrb-ntpc-cen-06-2026-notification.pdf'
NTPC_UG = 'https://www.piyushwairale.com/blog/rrb-ntpc-ug-2026-notification-1688-vacancies-eligibility-syllabus-exam-pattern'
NTPC_DATE = 'https://utkarsh.com/exams/ntpc/ntpc-news/rrb-ntpc-graduate-cbt-1-exam-date-2026'
NTPC_UG_DATES = 'https://news.careers360.com/rrb-ntpc-2026-notification-out-for-5236-graduate-undergraduate-posts-eligibility-selection-process-govt-jobs/amp'
GD_PDF = 'https://cdn.s3waas.gov.in/s3e5841df2166dd424a57127423d276bbe/uploads/2025/12/17646730408096.pdf'
GD_2027 = 'https://www.pw.live/ssc/exams/ssc-gd-2027-notification'
GD_RESULT = 'https://news.careers360.com/ssc-gd-constable-result-2026-out-at-ssc-gov-in-cut-off-qualifying-marks-capf-ssf-rifleman-assam-rifles-sarkari-naukri-govt-jobs/amp'
AGNI_PDF = 'https://www.telangana.gov.in/wp-content/uploads/2026/02/Recruitment-Notification-for-AGNIVEER-2027.pdf'
AGNI_BIHAR_H = 'https://www.ssbcrack.com/2023/07/indian-army-minimum-height-chest-and-weight-for-soldiers.html'
AGNI_SYL = 'https://www.pw.live/defence/exams/indian-army-agniveer-syllabus'

# ================================================================ सिपाही
sipahi = {
    'id': 'sipahi', 'exam': 'sipahi',
    'name': ['बिहार पुलिस सिपाही (CSBC)', 'Bihar Police Constable (CSBC)'],
    'body': ['केंद्रीय चयन पर्षद (सिपाही भर्ती), बिहार, पटना — CSBC', 'Central Selection Board of Constable (CSBC), Bihar, Patna'],
    'notice': ['विज्ञापन संख्या 01/2025 · दिनांक 10.03.2025', 'Advt. No. 01/2025 · dated 10.03.2025'],
    'site': 'https://csbc.bihar.gov.in', 'pdf': CSBC_ADVT, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('यह भर्ती', 'This recruitment', 'विज्ञापन 01/2025 की भर्ती पूरी हो चुकी है। अंतिम परिणाम 27.05.2026 को आया था।',
              'Recruitment under Advt. 01/2025 is complete. The final result came out on 27.05.2026.'),
            R('नया विज्ञापन', 'New advertisement', '1 दिसंबर 2026 तक CSBC की वेबसाइट पर नया सामान्य सिपाही विज्ञापन नहीं आया है। नीचे के नियम 01/2025 के हैं — नया विज्ञापन आने पर ये बदल सकते हैं।',
              'As of 1 December 2026 there is no new general Constable advertisement on the CSBC website. The rules below are from Advt. 01/2025 and may change in the next advertisement.'),
            R('01/2025 की तिथियाँ', 'Dates of 01/2025', 'ऑनलाइन आवेदन 18.03.2025 से 25.04.2025 तक चला (अंतिम तिथि 18.04.2025 से बढ़ाई गई थी)। लिखित परीक्षा जुलाई–अगस्त 2025 में और PET 15.12.2025 से 11.03.2026 तक हुई।',
              'Online application ran from 18.03.2025 to 25.04.2025 (the last date was extended from 18.04.2025). The written exam was in July–August 2025 and the PET from 15.12.2025 to 11.03.2026.'),
        ], src=CSBC_FINAL),
        S('posts', [
            R('पद', 'Post', 'सिपाही — बिहार पुलिस और बिहार विशेष सशस्त्र पुलिस (BSAP)।', 'Constable — Bihar Police and Bihar Special Armed Police (BSAP).'),
            R('कुल पद', 'Total posts', '19,838 पद (महिलाओं के लिए 6,717 पद इन्हीं में शामिल हैं)।', '19,838 posts (6,717 posts for women are included in this).'),
            R('श्रेणी के अनुसार', 'By category', 'UR 7,935 · EWS 1,983 · SC 3,174 · ST 199 · EBC 3,571 · BC 2,381 · BCW 595', 'UR 7,935 · EWS 1,983 · SC 3,174 · ST 199 · EBC 3,571 · BC 2,381 · BCW 595'),
            R('वेतन', 'Pay', 'वेतन लेवल-3 (₹21,700 – ₹69,100)।', 'Pay Level-3 (₹21,700 – ₹69,100).'),
        ], src=CSBC_ADVT),
        S('age', [
            R('UR (पुरुष और महिला)', 'UR (men and women)', '18 से 25 वर्ष', '18 to 25 years'),
            R('BC और EBC पुरुष', 'BC and EBC men', '18 से 27 वर्ष (2 वर्ष की छूट)', '18 to 27 years (2 years relaxation)'),
            R('BC और EBC महिला', 'BC and EBC women', '18 से 28 वर्ष (3 वर्ष की छूट)', '18 to 28 years (3 years relaxation)'),
            R('SC, ST और ट्रांसजेंडर', 'SC, ST and transgender', '18 से 30 वर्ष (5 वर्ष की छूट)', '18 to 30 years (5 years relaxation)'),
            R('होमगार्ड', 'Home Guards', 'हर श्रेणी के होमगार्ड को अधिकतम आयु में 5 वर्ष की और छूट।', '5 more years on the maximum age for Home Guards of every category.'),
            R('किस तिथि से गिनें', 'Counted on', 'न्यूनतम आयु 01.08.2025 को, अधिकतम आयु 01.08.2023 को। आयु मैट्रिक प्रमाण-पत्र की जन्मतिथि से गिनी जाती है।',
              'Minimum age on 01.08.2025, maximum age on 01.08.2023. Age is taken from the date of birth in the Matric certificate.'),
        ], src=CSBC_ADVT),
        S('education', [
            B('इंटरमीडिएट (12वीं) पास, या बिहार मदरसा बोर्ड का मौलवी, या बिहार संस्कृत बोर्ड का शास्त्री/आचार्य, या राज्य सरकार से मान्य समकक्ष।',
              'Intermediate (12th) pass, or Maulvi of Bihar Madrasa Board, or Shastri/Acharya of Bihar Sanskrit Board, or an equivalent recognised by the State Government.'),
            B('योग्यता आवेदन की अंतिम तिथि तक पूरी होनी चाहिए।', 'You must hold the qualification by the last date of application.'),
        ], src=CSBC_ADVT),
        S('domicile', [
            R('नागरिकता', 'Citizenship', 'केवल भारतीय नागरिक आवेदन कर सकते हैं।', 'Only Indian citizens can apply.'),
            R('आरक्षण', 'Reservation', 'जाति-आधारित आरक्षण केवल बिहार के मूल निवासियों को मिलता है। दूसरे राज्य के अभ्यर्थी UR माने जाते हैं और उन पर UR की आयु-सीमा लगती है।',
              'Caste-based reservation is only for permanent residents of Bihar. Candidates from other states are treated as UR and the UR age limit applies to them.'),
            R('महिलाओं का 35% आरक्षण', '35% for women', 'यह क्षैतिज आरक्षण अब केवल बिहार की मूल निवासी महिलाओं को मिलता है (सामान्य प्रशासन विभाग संकल्प, 09.07.2025)।',
              'This horizontal reservation is now only for women who are permanent residents of Bihar (GAD resolution, 09.07.2025).'),
            R('विवाह', 'Marriage', 'विवाह से जुड़ा कोई नियम नहीं है। गर्भवती महिलाएँ PET में भाग नहीं ले सकतीं।', 'No condition about marriage. Pregnant women cannot take part in the PET.'),
        ], src=CSBC_ADVT),
        S('physical', [
            R('UR और BC पुरुष', 'UR and BC men', 'ऊँचाई 165 से.मी. · सीना 81 से.मी. (फुलाकर 86)', 'Height 165 cm · chest 81 cm (86 expanded)'),
            R('EBC पुरुष', 'EBC men', 'ऊँचाई 160 से.मी. · सीना 81 से.मी. (फुलाकर 86)', 'Height 160 cm · chest 81 cm (86 expanded)'),
            R('SC और ST पुरुष', 'SC and ST men', 'ऊँचाई 160 से.मी. · सीना 79 से.मी. (फुलाकर 84)', 'Height 160 cm · chest 79 cm (84 expanded)'),
            R('सभी महिलाएँ', 'All women', 'ऊँचाई 155 से.मी. · न्यूनतम भार 48 कि.ग्रा. · सीने की माप नहीं', 'Height 155 cm · minimum weight 48 kg · no chest measurement'),
            B('सीना फुलाने पर कम से कम 5 से.मी. बढ़ना चाहिए। इन मापों के अंक नहीं मिलते, पर कम होने पर अभ्यर्थी बाहर हो जाता है।',
              'The chest must expand by at least 5 cm. These measurements carry no marks, but falling short means you are out.'),
        ], src=CSBC_ADVT),
        S('selection', [
            B('1. लिखित परीक्षा — केवल पास होना है (कम से कम 30% अंक)। श्रेणी के अनुसार पदों के 5 गुना अभ्यर्थी PET के लिए चुने जाते हैं।',
              '1. Written exam — qualifying only (at least 30% marks). Five times the posts in each category are called for the PET.'),
            B('2. शारीरिक माप (ऊँचाई, सीना, भार) और फ़िज़िकल टेस्ट (PET, 100 अंक)।', '2. Physical measurement (height, chest, weight) and physical test (PET, 100 marks).'),
            B('3. अंतिम मेधा सूची केवल PET के अंकों से बनती है। फिर प्रमाण-पत्रों की जाँच।', '3. The final merit list is made only from PET marks. Then document verification.'),
        ], src=CSBC_ADVT),
        S('written', [
            R('प्रश्न और अंक', 'Questions and marks', '100 प्रश्न · 100 अंक · हर सही उत्तर पर 1 अंक', '100 questions · 100 marks · 1 mark per right answer'),
            R('समय', 'Time', '2 घंटे · OMR पर वस्तुनिष्ठ प्रश्न', '2 hours · objective questions on OMR'),
            R('ग़लत उत्तर', 'Wrong answer', 'विज्ञापन में ग़लत उत्तर पर अंक काटने (negative marking) का उल्लेख नहीं है।', 'The advertisement does not mention negative marking.'),
            R('स्तर और विषय', 'Level and subjects', 'मैट्रिक (10वीं) स्तर: हिंदी, अंग्रेज़ी, गणित, सामाजिक विज्ञान, विज्ञान, सामान्य ज्ञान और समसामयिक घटनाएँ।',
              'Matric (10th) level: Hindi, English, Maths, Social Science, Science, General Knowledge and current affairs.'),
            R('पास अंक', 'Pass marks', 'कम से कम 30% अंक। ये अंक अंतिम मेधा सूची में नहीं जुड़ते।', 'At least 30%. These marks are not added to the final merit list.'),
        ], src=CSBC_ADVT),
        S('pet', [
            R('दौड़ (50 अंक)', 'Race (50 marks)', 'पुरुष: 1 मील (1.6 कि.मी.) 6 मिनट में; 5 मिनट से कम पर पूरे 50 अंक। महिला: 1 कि.मी. 5 मिनट में; 4 मिनट से कम पर 50 अंक।',
              'Men: 1 mile (1.6 km) within 6 minutes; under 5 minutes gets full 50. Women: 1 km within 5 minutes; under 4 minutes gets 50.'),
            R('गोला फेंक (25 अंक)', 'Shot put (25 marks)', 'पुरुष: 16 पाउंड का गोला, कम से कम 16 फ़ीट। महिला: 12 पाउंड का गोला, कम से कम 12 फ़ीट।',
              'Men: 16-pound shot, at least 16 feet. Women: 12-pound shot, at least 12 feet.'),
            R('ऊँची कूद (25 अंक)', 'High jump (25 marks)', 'पुरुष: कम से कम 4 फ़ीट (5 फ़ीट पर 25 अंक)। महिला: कम से कम 3 फ़ीट (4 फ़ीट पर 25 अंक)।',
              'Men: at least 4 feet (25 marks at 5 feet). Women: at least 3 feet (25 marks at 4 feet).'),
            B('तीनों स्पर्धाओं में अलग-अलग पास होना अनिवार्य है। गोला और कूद में अधिकतम 3 अवसर मिलते हैं। लंबी कूद नहीं है।',
              'You must pass all three events separately. Up to 3 attempts in shot put and high jump. There is no long jump.'),
        ], src=CSBC_ADVT),
        S('fee', [
            R('SC, ST, बिहार की सभी महिलाएँ, ट्रांसजेंडर', 'SC, ST, all women of Bihar, transgender', '₹180', '₹180'),
            R('अन्य सभी अभ्यर्थी', 'All other candidates', '₹675', '₹675'),
        ], src=CSBC_ADVT),
        S('apply', [
            B('केवल ऑनलाइन आवेदन, CSBC की वेबसाइट पर। फ़ोटो, हस्ताक्षर और प्रमाण-पत्र की जानकारी तैयार रखें।', 'Online application only, on the CSBC website. Keep your photo, signature and certificate details ready.'),
            B('CSBC की नई वेबसाइट csbc-bih.bihar.gov.in है (CSBC सूचना, 12.05.2026)।', 'The new CSBC website is csbc-bih.bihar.gov.in (CSBC notice, 12.05.2026).'),
        ], src=CSBC_HOME),
    ],
}

# ================================================================ दरोगा
daroga = {
    'id': 'daroga', 'exam': 'daroga',
    'name': ['बिहार दरोगा / SI (BPSSC)', 'Bihar Police SI (BPSSC)'],
    'body': ['बिहार पुलिस अवर सेवा आयोग, पटना — BPSSC', 'Bihar Police Subordinate Services Commission (BPSSC), Patna'],
    'notice': ['विज्ञापन संख्या 05/2025 · दिनांक 23.09.2025', 'Advt. No. 05/2025 · dated 23.09.2025'],
    'site': 'https://bpssc.bihar.gov.in', 'pdf': BPSSC_ADVT, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('आवेदन', 'Application', 'ऑनलाइन आवेदन 26.09.2025 से 26.10.2025 तक हुआ था।', 'Online application ran from 26.09.2025 to 26.10.2025.'),
            R('प्रारंभिक परीक्षा', 'Preliminary exam', '18.01.2026 और 21.01.2026 को हुई; परिणाम 16.03.2026 को आया।', 'Held on 18.01.2026 and 21.01.2026; result on 16.03.2026.'),
            R('मुख्य परीक्षा', 'Main exam', '27.05.2026 की मुख्य परीक्षा आयोग ने 23.09.2026 की सूचना से रद्द कर दी है। नई तिथि की सूचना अभी नहीं आई है (1 दिसंबर 2026 तक)।',
              'The main exam of 27.05.2026 was cancelled by the Commission (notice of 23.09.2026). No new date has been announced yet (as of 1 December 2026).'),
            R('नई सूचना', 'Latest notice', '05.11.2026: प्रारंभिक परीक्षा में गड़बड़ी करने वाले 2 अभ्यर्थियों की अभ्यर्थिता रद्द की गई।', '05.11.2026: candidature of 2 candidates involved in malpractice in the preliminary exam was cancelled.'),
        ], src=BPSSC_CANCEL),
        S('posts', [
            R('पद', 'Post', 'पुलिस अवर निरीक्षक (दरोगा / SI), गृह (आरक्षी) विभाग, बिहार।', 'Police Sub-Inspector (SI), Home (Police) Department, Bihar.'),
            R('कुल पद', 'Total posts', '1,799 पद (महिलाओं के लिए 614 और स्वतंत्रता सेनानी के आश्रितों के लिए 36 इन्हीं में शामिल)।', '1,799 posts (614 for women and 36 for freedom fighters\' dependants are included).'),
            R('श्रेणी के अनुसार', 'By category', 'UR 850 · EWS 180 · SC 210 · ST 15 · EBC 273 · BC 222 · BCW 42 · ट्रांसजेंडर 7', 'UR 850 · EWS 180 · SC 210 · ST 15 · EBC 273 · BC 222 · BCW 42 · transgender 7'),
            R('वेतन', 'Pay', 'वेतन लेवल-6।', 'Pay Level-6.'),
        ], src=BPSSC_ADVT),
        S('age', [
            R('UR पुरुष', 'UR men', '20 से 37 वर्ष', '20 to 37 years'),
            R('UR महिला', 'UR women', '20 से 40 वर्ष', '20 to 40 years'),
            R('BC और EBC (पुरुष और महिला)', 'BC and EBC (men and women)', '20 से 40 वर्ष', '20 to 40 years'),
            R('SC, ST और थर्ड जेंडर', 'SC, ST and third gender', '20 से 42 वर्ष', '20 to 42 years'),
            R('और छूट', 'More relaxation', 'बिहार सरकार के कर्मचारी (3 वर्ष की नियमित सेवा): 5 वर्ष। भूतपूर्व सैनिक: नियम के अनुसार।', 'Bihar Government employees (3 years regular service): 5 years. Ex-servicemen: as per rules.'),
            R('किस तिथि से गिनें', 'Counted on', 'न्यूनतम आयु 01.08.2025 को, अधिकतम आयु 01.08.2024 को (मैट्रिक प्रमाण-पत्र की जन्मतिथि से)।', 'Minimum age on 01.08.2025, maximum age on 01.08.2024 (date of birth as in the Matric certificate).'),
        ], src=BPSSC_ADVT),
        S('education', [
            B('किसी मान्यता प्राप्त विश्वविद्यालय से स्नातक (Graduation) या समकक्ष — 01.08.2025 तक पूरा होना चाहिए।', 'Graduation from a recognised university or equivalent — completed by 01.08.2025.'),
        ], src=BPSSC_ADVT),
        S('domicile', [
            R('नागरिकता', 'Citizenship', 'भारतीय नागरिक; पुरुष, महिला और थर्ड जेंडर आवेदन कर सकते हैं।', 'Indian citizen; men, women and third gender can apply.'),
            R('आरक्षण', 'Reservation', 'आरक्षण केवल बिहार के मूल निवासियों को। दूसरे राज्य के आरक्षित अभ्यर्थी UR माने जाते हैं।', 'Reservation only for permanent residents of Bihar. Reserved candidates from other states are treated as UR.'),
            R('महिलाओं का 35% आरक्षण', '35% for women', 'केवल बिहार की मूल निवासी महिलाओं को।', 'Only for women who are permanent residents of Bihar.'),
        ], src=BPSSC_ADVT),
        S('physical', [
            R('UR और BC पुरुष', 'UR and BC men', 'ऊँचाई 165 से.मी. · सीना 81 से.मी. (फुलाकर 86)', 'Height 165 cm · chest 81 cm (86 expanded)'),
            R('EBC पुरुष', 'EBC men', 'ऊँचाई 160 से.मी. · सीना 81 से.मी. (फुलाकर 86)', 'Height 160 cm · chest 81 cm (86 expanded)'),
            R('SC और ST पुरुष', 'SC and ST men', 'ऊँचाई 160 से.मी. · सीना 79 से.मी. (फुलाकर 84)', 'Height 160 cm · chest 79 cm (84 expanded)'),
            R('सभी महिलाएँ', 'All women', 'ऊँचाई 155 से.मी. · न्यूनतम भार 48 कि.ग्रा.', 'Height 155 cm · minimum weight 48 kg'),
            B('थर्ड जेंडर के मापदंड पिछड़े वर्ग की महिलाओं के समान हैं। इन मापों के अंक नहीं मिलते।', 'Third-gender standards are the same as for backward-class women. These measurements carry no marks.'),
        ], src=BPSSC_ADVT),
        S('selection', [
            B('1. प्रारंभिक परीक्षा — कम से कम 30% अंक; पदों के 20 गुना अभ्यर्थी मुख्य परीक्षा में।', '1. Preliminary exam — at least 30%; 20 times the posts go to the main exam.'),
            B('2. मुख्य परीक्षा — पेपर-1 सामान्य हिंदी (केवल पास होना, 30%) और पेपर-2 सामान्य अध्ययन। पदों के 6 गुना अभ्यर्थी PET में।', '2. Main exam — Paper-1 General Hindi (qualifying, 30%) and Paper-2 General Studies. Six times the posts go to the PET.'),
            B('3. शारीरिक माप और PET (केवल पास होना) तथा प्रमाण-पत्रों की जाँच।', '3. Physical measurement and PET (qualifying only) and document verification.'),
            B('4. अंतिम मेधा सूची मुख्य परीक्षा के पेपर-2 के अंकों से बनती है।', '4. The final merit list is made from Main exam Paper-2 marks.'),
        ], src=BPSSC_ADVT),
        S('written', [
            R('प्रारंभिक परीक्षा', 'Preliminary exam', '100 प्रश्न · 200 अंक · 2 घंटे · सामान्य ज्ञान और समसामयिक विषय', '100 questions · 200 marks · 2 hours · General Knowledge and current affairs'),
            R('मुख्य पेपर-1', 'Main Paper-1', 'सामान्य हिंदी · 100 प्रश्न · 200 अंक · 2 घंटे (केवल पास होना, 30%)', 'General Hindi · 100 questions · 200 marks · 2 hours (qualifying, 30%)'),
            R('मुख्य पेपर-2', 'Main Paper-2', 'सामान्य अध्ययन · 100 प्रश्न · 200 अंक · 2 घंटे', 'General Studies · 100 questions · 200 marks · 2 hours'),
            R('ग़लत उत्तर', 'Wrong answer', 'दोनों चरणों में हर ग़लत उत्तर पर 0.2 अंक कटेगा।', '0.2 mark is cut for every wrong answer in both stages.'),
            R('अंतिम सूची के न्यूनतम अंक', 'Minimum for final list', 'सामान्य 40% · BC 36.5% · EBC 34% · SC, ST और महिला 32%', 'General 40% · BC 36.5% · EBC 34% · SC, ST and women 32%'),
        ], src=BPSSC_ADVT),
        S('pet', [
            R('दौड़', 'Race', 'पुरुष: 1 मील (1.6 कि.मी.) 6 मिनट 30 सेकंड में। महिला: 1 कि.मी. 6 मिनट में।', 'Men: 1 mile (1.6 km) in 6 min 30 s. Women: 1 km in 6 minutes.'),
            R('ऊँची कूद', 'High jump', 'पुरुष कम से कम 4 फ़ीट · महिला कम से कम 3 फ़ीट', 'Men at least 4 feet · women at least 3 feet'),
            R('लंबी कूद', 'Long jump', 'पुरुष कम से कम 12 फ़ीट · महिला कम से कम 9 फ़ीट', 'Men at least 12 feet · women at least 9 feet'),
            R('गोला फेंक', 'Shot put', 'पुरुष: 16 पाउंड, कम से कम 16 फ़ीट · महिला: 12 पाउंड, कम से कम 10 फ़ीट', 'Men: 16 pound, at least 16 feet · Women: 12 pound, at least 10 feet'),
            B('PET में अंक नहीं मिलते, केवल पास होना है। हर स्पर्धा अलग से पास करनी है; कूद और गोले में अधिकतम 3 अवसर।', 'The PET has no marks; you only need to pass. Each event must be passed separately; up to 3 attempts in jumps and shot put.'),
        ], src=BPSSC_ADVT),
        S('fee', [
            R('सभी अभ्यर्थी', 'All candidates', '₹100 (बैंक शुल्क अलग) — हर श्रेणी के पुरुष, महिला और थर्ड जेंडर के लिए एक ही शुल्क।', '₹100 (plus bank charges) — the same for men, women and third gender of every category.'),
        ], src=BPSSC_ADVT),
        S('apply', [
            B('केवल ऑनलाइन, bpssc.bihar.gov.in पर: पहले पंजीकरण और शुल्क, फिर लॉगिन करके विवरण, फ़ोटो और हस्ताक्षर अपलोड करें।', 'Online only, at bpssc.bihar.gov.in: first register and pay, then log in and upload details, photo and signature.'),
            B('OMR पर दिया गया हिंदी और अंग्रेज़ी अनुच्छेद लिखना अनिवार्य है — न लिखने पर अभ्यर्थी अयोग्य होता है।', 'Writing the given Hindi and English paragraph on the OMR is compulsory — not writing it makes you ineligible.'),
        ], src=BPSSC_ADVT),
    ],
}

# ================================================================ NTPC (दूसरा स्रोत)
ntpc_common_sel = [
    B('1. CBT-1 (छँटनी) — पदों के 15 गुना अभ्यर्थी CBT-2 में।', '1. CBT-1 (screening) — 15 times the posts go to CBT-2.'),
    B('2. CBT-2 — इसी के अंकों से मेधा सूची।', '2. CBT-2 — the merit list is made from these marks.'),
    B('3. प्रमाण-पत्रों की जाँच और 4. चिकित्सा जाँच।', '3. Document verification and 4. medical test.'),
]
ntpc_written = [
    R('CBT-1', 'CBT-1', '100 प्रश्न · 90 मिनट · सामान्य जागरूकता 40, गणित 30, तर्कशक्ति 30', '100 questions · 90 minutes · General Awareness 40, Maths 30, Reasoning 30'),
    R('CBT-2', 'CBT-2', '120 प्रश्न · 90 मिनट · सामान्य जागरूकता 50, गणित 35, तर्कशक्ति 35', '120 questions · 90 minutes · General Awareness 50, Maths 35, Reasoning 35'),
    R('ग़लत उत्तर', 'Wrong answer', 'हर ग़लत उत्तर पर 1/3 अंक कटेगा।', '1/3 mark is cut for every wrong answer.'),
    R('न्यूनतम अंक', 'Minimum marks', 'UR और EWS 40% · OBC और SC 30% · ST 25%', 'UR and EWS 40% · OBC and SC 30% · ST 25%'),
    R('भाषा', 'Language', 'अंग्रेज़ी, हिंदी और 13 क्षेत्रीय भाषाएँ।', 'English, Hindi and 13 regional languages.'),
]
ntpc_fee = [
    R('सामान्य श्रेणी', 'General', '₹500 — CBT-1 में बैठने पर ₹400 वापस।', '₹500 — ₹400 refunded if you appear in CBT-1.'),
    R('SC, ST, महिला, ट्रांसजेंडर, PwBD, भूतपूर्व सैनिक, अल्पसंख्यक, EBC*', 'SC, ST, women, transgender, PwBD, ex-servicemen, minorities, EBC*', '₹250 — CBT-1 में बैठने पर पूरा वापस।', '₹250 — fully refunded if you appear in CBT-1.'),
    B('* यहाँ EBC का अर्थ आर्थिक रूप से पिछड़ा वर्ग (वार्षिक आय ₹50,000 से कम) है — बिहार का "अत्यंत पिछड़ा वर्ग" प्रमाण-पत्र नहीं।', '* EBC here means Economically Backward Class (annual income below ₹50,000) — not Bihar\'s "Extremely Backward Class" certificate.'),
]
ntpc_age_relax = [
    R('OBC (केंद्रीय सूची, NCL)', 'OBC (central list, NCL)', '3 वर्ष की छूट', '3 years relaxation'),
    R('SC और ST', 'SC and ST', '5 वर्ष की छूट', '5 years relaxation'),
    R('PwBD', 'PwBD', 'UR/EWS 10 · OBC 13 · SC/ST 15 वर्ष', 'UR/EWS 10 · OBC 13 · SC/ST 15 years'),
]
ntpc_domicile = [
    R('नागरिकता', 'Citizenship', 'भारत का नागरिक (या नेपाल/भूटान के नागरिक, नियम के अनुसार)।', 'Citizen of India (or of Nepal/Bhutan, as per rules).'),
    R('निवास', 'Domicile', 'किसी राज्य का निवासी होना आवश्यक नहीं। केवल एक RRB चुनें — एक से अधिक RRB में आवेदन करने पर सारे आवेदन रद्द होते हैं।', 'No state domicile condition. Choose only one RRB — applying to more than one cancels all your applications.'),
    R('OBC छूट', 'OBC relaxation', 'छूट केवल केंद्रीय OBC-NCL सूची वालों को — बिहार की BC/EBC सूची अलग हो सकती है।', 'Relaxation only for the central OBC-NCL list — Bihar\'s BC/EBC list may differ.'),
]
ntpc_grad = {
    'id': 'ntpc_grad', 'exam': 'ntpc', 'sec': True,
    'name': ['RRB NTPC — स्नातक स्तर', 'RRB NTPC — Graduate level'],
    'body': ['रेलवे भर्ती बोर्ड (RRB), रेल मंत्रालय — बिहार के लिए RRB पटना और RRB मुज़फ़्फ़रपुर', 'Railway Recruitment Boards (RRB), Ministry of Railways — RRB Patna and RRB Muzaffarpur for Bihar'],
    'notice': ['CEN 06/2026 (स्नातक स्तर)', 'CEN 06/2026 (Graduate level)'],
    'site': 'https://www.rrbapply.gov.in', 'pdf': NTPC_G, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('आवेदन', 'Application', '08.10.2026 से 06.11.2026 तक (बंद हो चुका है)।', '08.10.2026 to 06.11.2026 (closed).'),
            R('CBT-1', 'CBT-1', 'संभावित: दिसंबर 2026 का चौथा सप्ताह। सटीक तिथि RRB अलग से बताएगा।', 'Expected: fourth week of December 2026. RRB will announce the exact date separately.'),
        ], src=NTPC_DATE, sec=True),
        S('posts', [
            R('Goods Train Manager', 'Goods Train Manager', '2,750 पद · लेवल-5', '2,750 posts · Level-5'),
            R('Chief Commercial cum Ticket Supervisor', 'Chief Commercial cum Ticket Supervisor', '127 पद · लेवल-6', '127 posts · Level-6'),
            R('Junior Accounts Assistant cum Typist', 'Junior Accounts Assistant cum Typist', '300 पद · लेवल-5', '300 posts · Level-5'),
            R('Senior Clerk cum Typist', 'Senior Clerk cum Typist', '371 पद · लेवल-5', '371 posts · Level-5'),
            R('कुल पद', 'Total posts', '3,548 (UR 1,517 · OBC 873 · SC 553 · ST 300 · EWS 305)', '3,548 (UR 1,517 · OBC 873 · SC 553 · ST 300 · EWS 305)'),
        ], src=NTPC_G, sec=True),
        S('age', [R('सामान्य (UR/EWS)', 'General (UR/EWS)', '18 से 33 वर्ष, 01.01.2027 को', '18 to 33 years, on 01.01.2027')] + ntpc_age_relax, src=NTPC_G, sec=True),
        S('education', [
            B('किसी मान्यता प्राप्त विश्वविद्यालय से स्नातक — आवेदन की अंतिम तिथि तक पूरा। परिणाम की प्रतीक्षा वाले आवेदन न करें।', 'Graduation from a recognised university — completed by the last date of application. Those awaiting results should not apply.'),
        ], src=NTPC_G, sec=True),
        S('domicile', ntpc_domicile, src=NTPC_G, sec=True),
        S('physical', [
            B('कोई ऊँचाई या दौड़ की परीक्षा नहीं। केवल चिकित्सा मानक: Goods Train Manager के लिए A2 (आँखों की कड़ी जाँच), अन्य पदों के लिए B2 या C2।', 'No height or running test. Only medical standards: A2 for Goods Train Manager (strict eye test), B2 or C2 for other posts.'),
        ], src=NTPC_G, sec=True),
        S('selection', ntpc_common_sel + [B('इस बार Senior Clerk और JAA के लिए टाइपिंग टेस्ट नहीं है — टाइपिंग नियुक्ति के बाद जाँची जाएगी।', 'This time there is no typing test for Senior Clerk and JAA — typing is checked after appointment.')], src=NTPC_G, sec=True),
        S('written', ntpc_written, src=NTPC_G, sec=True),
        S('pet', [B('RRB NTPC में कोई फ़िज़िकल टेस्ट (PET) नहीं है।', 'RRB NTPC has no physical test (PET).')], src=NTPC_G, sec=True),
        S('fee', ntpc_fee, src=NTPC_G, sec=True),
        S('apply', [
            B('एक ही ऑनलाइन आवेदन, rrbapply.gov.in पर: खाता बनाएँ, आवेदन भरें, फ़ोटो खींचें, प्रमाण-पत्र अपलोड करें और ऑनलाइन शुल्क दें।', 'One online application at rrbapply.gov.in: create an account, fill the form, take a live photo, upload documents and pay online.'),
        ], src=NTPC_G, sec=True),
    ],
}
ntpc_ug = {
    'id': 'ntpc_ug', 'exam': 'ntpc', 'sec': True,
    'name': ['RRB NTPC — 12वीं स्तर (अंडरग्रेजुएट)', 'RRB NTPC — Undergraduate (12th) level'],
    'body': ntpc_grad['body'],
    'notice': ['CEN 07/2026 (12वीं स्तर)', 'CEN 07/2026 (Undergraduate level)'],
    'site': 'https://www.rrbapply.gov.in', 'pdf': NTPC_UG, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('आवेदन', 'Application', '15.10.2026 से 13.11.2026 तक (बंद हो चुका है)।', '15.10.2026 to 13.11.2026 (closed).'),
            R('CBT-1', 'CBT-1', 'तिथि अभी घोषित नहीं हुई है।', 'Date not announced yet.'),
        ], src=NTPC_UG_DATES, sec=True),
        S('posts', [
            R('Commercial cum Ticket Clerk', 'Commercial cum Ticket Clerk', '700 पद · लेवल-3', '700 posts · Level-3'),
            R('Junior Clerk cum Typist', 'Junior Clerk cum Typist', '600 पद · लेवल-2', '600 posts · Level-2'),
            R('Accounts Clerk cum Typist', 'Accounts Clerk cum Typist', '200 पद · लेवल-2', '200 posts · Level-2'),
            R('Trains Clerk', 'Trains Clerk', '188 पद · लेवल-2', '188 posts · Level-2'),
            R('कुल पद', 'Total posts', '1,688 (UR 686 · OBC 414 · SC 258 · ST 167 · EWS 163)', '1,688 (UR 686 · OBC 414 · SC 258 · ST 167 · EWS 163)'),
        ], src=NTPC_UG, sec=True),
        S('age', [R('सामान्य (UR/EWS)', 'General (UR/EWS)', '18 से 30 वर्ष, 01.01.2027 को', '18 to 30 years, on 01.01.2027')] + ntpc_age_relax, src=NTPC_UG, sec=True),
        S('education', [
            B('12वीं (+2) पास, कम से कम 50% अंकों के साथ। SC, ST, PwBD, भूतपूर्व सैनिक और 12वीं से ऊँची योग्यता वालों पर 50% का नियम लागू नहीं।', '12th (+2) pass with at least 50% marks. The 50% condition does not apply to SC, ST, PwBD, ex-servicemen and those with a higher qualification.'),
        ], src=NTPC_UG, sec=True),
        S('domicile', ntpc_domicile, src=NTPC_G, sec=True),
        S('physical', [B('कोई ऊँचाई या दौड़ की परीक्षा नहीं — केवल पद के अनुसार चिकित्सा मानक।', 'No height or running test — only medical standards for the post.')], src=NTPC_UG, sec=True),
        S('selection', ntpc_common_sel, src=NTPC_UG, sec=True),
        S('written', ntpc_written, src=NTPC_UG, sec=True),
        S('pet', [B('RRB NTPC में कोई फ़िज़िकल टेस्ट (PET) नहीं है।', 'RRB NTPC has no physical test (PET).')], src=NTPC_UG, sec=True),
        S('fee', ntpc_fee, src=NTPC_G, sec=True),
        S('apply', [B('एक ही ऑनलाइन आवेदन, rrbapply.gov.in पर — केवल एक RRB चुनें।', 'One online application at rrbapply.gov.in — choose only one RRB.')], src=NTPC_G, sec=True),
    ],
}

# ================================================================ SSC GD
sscgd = {
    'id': 'sscgd', 'exam': 'sscgd',
    'name': ['SSC GD कांस्टेबल', 'SSC GD Constable'],
    'body': ['कर्मचारी चयन आयोग (SSC) — CAPF, SSF और असम राइफ़ल्स के लिए', 'Staff Selection Commission (SSC) — for CAPFs, SSF and Assam Rifles'],
    'notice': ['GD कांस्टेबल परीक्षा 2026 · F. No. HQ-C-3007/10/2025-C-3 · 01.12.2025', 'Constable (GD) Exam 2026 · F. No. HQ-C-3007/10/2025-C-3 · 01.12.2025'],
    'site': 'https://ssc.gov.in', 'pdf': GD_PDF, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('परीक्षा 2026', 'Exam 2026', 'आवेदन 01.12.2025 से 31.12.2025 तक हुए थे। नीचे के नियम इसी सूचना के हैं।', 'Applications ran from 01.12.2025 to 31.12.2025. The rules below are from this notice.'),
        ], src=GD_PDF),
        S('status', [
            R('परीक्षा 2026 का परिणाम', 'Result of exam 2026', 'CBE का परिणाम 12.10.2026 को आया; आगे PET/PST होगा।', 'The CBE result came on 12.10.2026; PET/PST comes next.'),
            R('GD 2027', 'GD 2027', '1 दिसंबर 2026 तक GD 2027 की सूचना जारी होने की पुष्टि नहीं मिली।', 'As of 1 December 2026, the GD 2027 notice is not confirmed as released.'),
        ], src=GD_2027, sec=True),
        S('posts', [
            R('पद', 'Posts', 'कांस्टेबल (GD) — BSF, CISF, CRPF, SSB, ITBP, SSF; राइफ़लमैन (GD) — असम राइफ़ल्स।', 'Constable (GD) — BSF, CISF, CRPF, SSB, ITBP, SSF; Rifleman (GD) — Assam Rifles.'),
            R('कुल पद (अस्थायी)', 'Total posts (tentative)', '25,487 (पुरुष 23,467 · महिला 2,020)', '25,487 (men 23,467 · women 2,020)'),
            R('फ़ोर्स के अनुसार', 'By force', 'CISF 14,595 · CRPF 5,490 · SSB 1,764 · असम राइफ़ल्स 1,706 · ITBP 1,293 · BSF 616 · SSF 23', 'CISF 14,595 · CRPF 5,490 · SSB 1,764 · Assam Rifles 1,706 · ITBP 1,293 · BSF 616 · SSF 23'),
            R('वेतन', 'Pay', 'वेतन लेवल-3 (₹21,700 – ₹69,100)।', 'Pay Level-3 (₹21,700 – ₹69,100).'),
        ], src=GD_PDF),
        S('age', [
            R('सामान्य', 'General', '18 से 23 वर्ष, 01.01.2026 को (जन्म 02.01.2003 से 01.01.2008 के बीच)', '18 to 23 years on 01.01.2026 (born between 02.01.2003 and 01.01.2008)'),
            R('OBC', 'OBC', '3 वर्ष की छूट', '3 years relaxation'),
            R('SC और ST', 'SC and ST', '5 वर्ष की छूट', '5 years relaxation'),
            R('भूतपूर्व सैनिक', 'Ex-servicemen', 'सेना की सेवा घटाने के बाद 3 वर्ष', '3 years after deducting military service'),
        ], src=GD_PDF),
        S('education', [B('किसी मान्यता प्राप्त बोर्ड से मैट्रिक (10वीं) पास — 01.01.2026 तक।', 'Matric (10th) pass from a recognised board — by 01.01.2026.')], src=GD_PDF),
        S('domicile', [
            R('राज्य', 'State', 'पद राज्य के अनुसार बँटे हैं। आवेदन में जो राज्य भरा, उसी का निवास प्रमाण-पत्र बाद में देना होता है — बाद में राज्य नहीं बदलता।', 'Posts are divided by state. You must later show a domicile certificate for the state you filled — it cannot be changed later.'),
            R('NCC बोनस', 'NCC bonus', 'NCC C प्रमाण-पत्र पर 5%, B पर 3%, A पर 2% अतिरिक्त अंक।', 'Extra marks: 5% for NCC C, 3% for B, 2% for A certificate.'),
        ], src=GD_PDF),
        S('physical', [
            R('सामान्य (बिहार भी)', 'General (incl. Bihar)', 'पुरुष: ऊँचाई 170 से.मी., सीना 80 से.मी. (कम से कम 5 से.मी. फुलाव) · महिला: ऊँचाई 157 से.मी.', 'Men: height 170 cm, chest 80 cm (at least 5 cm expansion) · Women: height 157 cm'),
            R('सभी ST अभ्यर्थी', 'All ST candidates', 'पुरुष: 162.5 से.मी., सीना 76 से.मी. · महिला: 150 से.मी.', 'Men: 162.5 cm, chest 76 cm · Women: 150 cm'),
            R('भार', 'Weight', 'ऊँचाई और आयु के अनुपात में (चिकित्सा मानक के अनुसार)।', 'In proportion to height and age (as per medical standards).'),
        ], src=GD_PDF),
        S('selection', [
            B('1. कंप्यूटर आधारित परीक्षा (CBE)।', '1. Computer Based Examination (CBE).'),
            B('2. PET (दौड़) और PST (ऊँचाई, सीना, भार) — केवल पास होना।', '2. PET (race) and PST (height, chest, weight) — qualifying only.'),
            B('3. चिकित्सा जाँच और प्रमाण-पत्रों की जाँच।', '3. Medical examination and document verification.'),
            B('4. अंतिम सूची CBE के अंकों (और NCC बोनस) से बनती है।', '4. The final list is made from CBE marks (plus NCC bonus).'),
        ], src=GD_PDF),
        S('written', [
            R('प्रश्न और अंक', 'Questions and marks', '80 प्रश्न · 160 अंक (हर प्रश्न 2 अंक) · 60 मिनट', '80 questions · 160 marks (2 marks each) · 60 minutes'),
            R('विषय', 'Subjects', 'तर्कशक्ति 20 · सामान्य ज्ञान 20 · प्रारंभिक गणित 20 · अंग्रेज़ी/हिंदी 20', 'Reasoning 20 · General Knowledge 20 · Elementary Maths 20 · English/Hindi 20'),
            R('ग़लत उत्तर', 'Wrong answer', 'हर ग़लत उत्तर पर 0.25 अंक कटेगा।', '0.25 mark is cut for every wrong answer.'),
            R('PET/PST के लिए न्यूनतम अंक', 'Minimum for PET/PST', 'UR 30% · OBC और EWS 25% · अन्य सभी 20%', 'UR 30% · OBC and EWS 25% · all others 20%'),
        ], src=GD_PDF),
        S('pet', [
            R('पुरुष (बिहार सहित)', 'Men (incl. Bihar)', '5 कि.मी. दौड़ 24 मिनट में', '5 km race in 24 minutes'),
            R('महिला (बिहार सहित)', 'Women (incl. Bihar)', '1.6 कि.मी. दौड़ 8½ मिनट में', '1.6 km race in 8½ minutes'),
            B('केवल दौड़ है — कूद या गोला नहीं। PET में अंक नहीं मिलते, केवल पास होना है।', 'Only a race — no jumps or shot put. The PET has no marks; you only need to pass.'),
        ], src=GD_PDF),
        S('fee', [
            R('सामान्य', 'General', '₹100', '₹100'),
            R('महिलाएँ, SC, ST, भूतपूर्व सैनिक', 'Women, SC, ST, ex-servicemen', 'निःशुल्क', 'No fee'),
        ], src=GD_PDF),
        S('apply', [B('केवल ऑनलाइन, ssc.gov.in पर: पहले एक बार का पंजीकरण (OTR), फिर आवेदन, फ़ोटो और 7 फ़ोर्स की वरीयता भरें।', 'Online only, at ssc.gov.in: first One-Time Registration (OTR), then the application, photo and your preference of the 7 forces.')], src=GD_PDF),
    ],
}

# ================================================================ अग्निवीर
agniveer = {
    'id': 'agniveer', 'exam': 'agniveer',
    'name': ['सेना अग्निवीर (GD)', 'Army Agniveer (GD)'],
    'body': ['भारतीय सेना — अपने क्षेत्र का सेना भर्ती कार्यालय (ARO)', 'Indian Army — the Army Recruiting Office (ARO) of your area'],
    'notice': ['अग्निवीर भर्ती वर्ष 2027 की अधिसूचना (ARO-वार)', 'Agniveer notification, Recruiting Year 2027 (per ARO)'],
    'site': 'https://joinindianarmy.nic.in', 'pdf': AGNI_PDF, 'checked': CHECKED,
    'sections': [
        S('status', [
            R('भर्ती वर्ष 2027', 'Recruiting Year 2027', 'ऑनलाइन पंजीकरण 13.02.2026 से 01.04.2026 तक हुआ था। ऑनलाइन परीक्षा (CEE) जून 2026 में प्रस्तावित थी।', 'Online registration ran from 13.02.2026 to 01.04.2026. The online exam (CEE) was planned for June 2026.'),
            R('यह अधिसूचना', 'This notification', 'यहाँ दी गई अधिसूचना ARO सिकंदराबाद की है (सामान्य नियम हर ARO में एक जैसे)। बिहार के ARO की अपनी अधिसूचना joinindianarmy.nic.in पर आती है।', 'The notification here is of ARO Secunderabad (general rules are the same in every ARO). Bihar\'s AROs publish their own on joinindianarmy.nic.in.'),
            R('अगला वर्ष', 'Next year', '1 दिसंबर 2026 तक भर्ती वर्ष 2028 की अधिसूचना नहीं मिली।', 'As of 1 December 2026, the notification for Recruiting Year 2028 was not found.'),
        ], src=AGNI_PDF),
        S('posts', [
            R('पद', 'Post', 'अग्निवीर (जनरल ड्यूटी) — 4 वर्ष की सेवा, अग्निपथ योजना के अंतर्गत।', 'Agniveer (General Duty) — 4 years of service under the Agnipath scheme.'),
            R('पदों की संख्या', 'Number of posts', 'अधिसूचना में पदों की संख्या नहीं दी जाती — रिक्तियों के अनुसार चयन होता है।', 'The notification does not give a number of posts — selection is as per vacancies.'),
            R('दूसरी श्रेणियाँ', 'Other categories', 'टेक्निकल, क्लर्क/स्टोर कीपर, ट्रेड्समैन भी हैं; अधिकतम दो श्रेणियाँ चुन सकते हैं।', 'Technical, Clerk/Store Keeper and Tradesman also exist; you can choose up to two categories.'),
        ], src=AGNI_PDF),
        S('age', [
            R('सभी के लिए', 'For all', '17½ से 22 वर्ष — जन्म 01.07.2005 से 01.07.2009 के बीच (दोनों तिथियाँ शामिल)।', '17½ to 22 years — born between 01.07.2005 and 01.07.2009 (both dates included).'),
            R('श्रेणी की छूट', 'Category relaxation', 'अधिसूचना में जाति के अनुसार आयु-छूट का उल्लेख नहीं है।', 'The notification does not mention any caste-based age relaxation.'),
        ], src=AGNI_PDF),
        S('education', [B('10वीं पास — पाँच मुख्य विषयों में कुल 45% और हर विषय में कम से कम 33% अंक।', '10th pass — 45% overall in five main subjects and at least 33% in each.')], src=AGNI_PDF),
        S('domicile', [
            R('कौन', 'Who', 'केवल अविवाहित पुरुष। 4 वर्ष की सेवा में विवाह नहीं कर सकते।', 'Only unmarried men. You cannot marry during the 4 years of service.'),
            R('निवास', 'Domicile', 'अपने जिले के ARO-क्षेत्र से ही आवेदन करें।', 'Apply only through the ARO area of your district.'),
        ], src=AGNI_PDF),
        S('physical', [
            R('बिहार (पूर्वी मैदान)', 'Bihar (Eastern Plains)', 'ऊँचाई 169 से.मी. · सीना 77 से.मी. (5 से.मी. फुलाव) · भार 50 कि.ग्रा.', 'Height 169 cm · chest 77 cm (5 cm expansion) · weight 50 kg'),
        ], src=AGNI_BIHAR_H, sec=True),
        S('physical', [
            R('भार', 'Weight', 'ऊँचाई के अनुसार भार (BMI चार्ट) — सभी श्रेणियों के लिए एक जैसा।', 'Weight as per height (BMI chart) — same for all categories.'),
            R('खिलाड़ियों को छूट', 'Relaxation for sportspersons', 'उत्कृष्ट खिलाड़ी: ऊँचाई 2 से.मी., सीना 3 से.मी., भार 5 कि.ग्रा. कम चल सकता है।', 'Outstanding sportspersons: 2 cm height, 3 cm chest and 5 kg weight relaxation.'),
        ], src=AGNI_PDF),
        S('selection', [
            B('चरण 1: ऑनलाइन पंजीकरण और ऑनलाइन लिखित परीक्षा (CEE)।', 'Phase 1: online registration and online written exam (CEE).'),
            B('चरण 2: भर्ती रैली — फ़िज़िकल टेस्ट, शारीरिक माप, फिर चिकित्सा जाँच।', 'Phase 2: recruitment rally — physical test, physical measurement, then medical test.'),
            B('अंतिम सूची: CEE + फ़िज़िकल टेस्ट + बोनस अंक (NCC, खिलाड़ी आदि)।', 'Final list: CEE + physical test + bonus marks (NCC, sports etc.).'),
        ], src=AGNI_PDF),
        S('written', [
            R('परीक्षा', 'Exam', 'ऑनलाइन वस्तुनिष्ठ परीक्षा (CEE); श्रेणी के अनुसार 50 प्रश्न 1 घंटे में या 100 प्रश्न 2 घंटे में। 13 भाषाओं में।', 'Online objective exam (CEE); by category, 50 questions in 1 hour or 100 in 2 hours. In 13 languages.'),
            R('बोनस अंक', 'Bonus marks', 'NCC A 5 · B 10 · C 20 · खिलाड़ी 5 से 20 — GD में अधिकतम 25।', 'NCC A 5 · B 10 · C 20 · sports 5 to 20 — at most 25 in GD.'),
        ], src=AGNI_PDF),
        S('written', [
            R('GD के विषय', 'GD subjects', 'सामान्य ज्ञान 15 · सामान्य विज्ञान 15 · गणित 15 · तर्कशक्ति 5 = 50 प्रश्न, 100 अंक', 'General Knowledge 15 · General Science 15 · Maths 15 · Reasoning 5 = 50 questions, 100 marks'),
            R('ग़लत उत्तर', 'Wrong answer', 'हर ग़लत उत्तर पर 0.5 अंक कटता है।', '0.5 mark is cut for every wrong answer.'),
        ], src=AGNI_SYL, sec=True),
        S('pet', [
            R('1.6 कि.मी. दौड़ (60 अंक)', '1.6 km race (60 marks)', '5:30 तक 60 · 5:45 तक 48 · 6:00 तक 36 · 6:15 तक 24 अंक', 'Up to 5:30 = 60 · 5:45 = 48 · 6:00 = 36 · 6:15 = 24 marks'),
            R('पुल-अप (40 अंक)', 'Pull-ups (40 marks)', '10 पर 40 · 9 पर 33 · 8 पर 27 · 7 पर 21 · 6 पर 16 अंक', '10 = 40 · 9 = 33 · 8 = 27 · 7 = 21 · 6 = 16 marks'),
            R('9 फ़ीट गड्ढा और ज़िग-ज़ैग संतुलन', '9 ft ditch and zig-zag balance', 'केवल पास होना है।', 'Only need to pass.'),
            B('सेना रैली से पहले दौड़ के समय और अंक बदल सकती है — रैली से पहले joinindianarmy.nic.in देखें।', 'The Army may change race timings and marks before the rally — check joinindianarmy.nic.in before the rally.'),
        ], src=AGNI_PDF),
        S('fee', [R('हर श्रेणी पर', 'Per category', '₹250 (बैंक शुल्क अलग)', '₹250 (plus bank charges)')], src=AGNI_PDF),
        S('apply', [B('joinindianarmy.nic.in पर ऑनलाइन पंजीकरण (अपने ARO के अनुसार), श्रेणी चुनें और ₹250 दें। एडमिट कार्ड और रैली की सूचना भी वहीं मिलती है।', 'Register online at joinindianarmy.nic.in (as per your ARO), choose the category and pay ₹250. Admit card and rally details also come there.')], src=AGNI_PDF),
    ],
}

JOBS = [sipahi, daroga, ntpc_grad, ntpc_ug, sscgd, agniveer]

# ================================================================ सिलेबस
def SUB(nhi, nen, thi, ten, q=None):
    d = {'name': [nhi, nen], 'topics': [thi, ten]}
    if q:
        d['q'] = q
    return d


SYL = [
    {
        'id': 'sipahi', 'exam': 'sipahi', 'name': sipahi['name'], 'checked': CHECKED, 'src': CSBC_SYL,
        'basis': ['CSBC "Syllabus – 01/2025": बिहार बोर्ड (BSEB) की कक्षा 9 और 10 का पाठ्यक्रम। सभी विषय मिलाकर 100 प्रश्न।',
                  'CSBC "Syllabus – 01/2025": Bihar Board (BSEB) Class 9 and 10 syllabus. 100 questions across all subjects.'],
        'subjects': [
            SUB('हिंदी', 'Hindi',
                ['लिंग, वचन, काल', 'उपसर्ग, प्रत्यय, संधि, समास', 'पर्यायवाची, विलोम, अनेकार्थक शब्द', 'मुहावरे और लोकोक्तियाँ', 'वाक्य-शुद्धि, वाच्य', 'अलंकार, छंद, रस', 'कक्षा 9–10 के गद्य और पद्य पाठ'],
                ['Gender, number, tense', 'Prefix, suffix, sandhi, samas', 'Synonyms, antonyms, words with many meanings', 'Idioms and proverbs', 'Sentence correction, voice', 'Figures of speech, metre, rasa', 'Class 9–10 prose and poetry lessons']),
            SUB('अंग्रेज़ी', 'English',
                ['पाठ को समझना (comprehension)', 'Tenses और उनका क्रम', 'Reported speech, passive voice', 'Modals, non-finites, prepositions', 'Clauses, subject-verb agreement', 'Phrases, idioms, phrasal verbs', 'Punctuation, अनुवाद'],
                ['Comprehension', 'Tenses and their sequence', 'Reported speech, passive voice', 'Modals, non-finites, prepositions', 'Clauses, subject-verb agreement', 'Phrases, idioms, phrasal verbs', 'Punctuation, translation']),
            SUB('गणित', 'Mathematics',
                ['वास्तविक संख्याएँ, बहुपद', 'रैखिक और द्विघात समीकरण, समांतर श्रेढ़ी', 'चक्रवृद्धि ब्याज, बट्टा, किस्त, शेयर', 'त्रिभुज, चतुर्भुज, वृत्त, रचना', 'त्रिकोणमिति, निर्देशांक ज्यामिति', 'क्षेत्रफल, पृष्ठ-क्षेत्रफल, आयतन', 'सांख्यिकी और प्रायिकता'],
                ['Real numbers, polynomials', 'Linear and quadratic equations, AP', 'Compound interest, discount, instalments, shares', 'Triangles, quadrilaterals, circles, constructions', 'Trigonometry, coordinate geometry', 'Area, surface area, volume', 'Statistics and probability']),
            SUB('इतिहास', 'History',
                ['भौगोलिक खोजें, अमेरिका और फ्रांस की क्रांति', 'दोनों विश्वयुद्ध, नाज़ीवाद', 'यूरोप और हिंद-चीन में राष्ट्रवाद', 'भारत में राष्ट्रवाद (असहयोग, सविनय अवज्ञा)', 'आदिवासी समाज और उपनिवेशवाद', 'व्यापार, शहरीकरण, प्रेस और संस्कृति'],
                ['Geographical discoveries, American and French revolutions', 'Both World Wars, Nazism', 'Nationalism in Europe and Indo-China', 'Nationalism in India (Non-cooperation, Civil Disobedience)', 'Tribal society and colonialism', 'Trade, urbanisation, press and culture']),
            SUB('भूगोल', 'Geography',
                ['भारत: स्थिति, भौतिक स्वरूप, नदियाँ, जलवायु', 'वनस्पति, वन्य जीव, जनसंख्या', 'संसाधन: भूमि, मिट्टी, जल, खनिज, ऊर्जा', 'कृषि, उद्योग, परिवहन और व्यापार', 'बिहार के प्राकृतिक संसाधन और जनसंख्या', 'मानचित्र और समोच्च रेखाएँ'],
                ['India: location, physical features, rivers, climate', 'Vegetation, wildlife, population', 'Resources: land, soil, water, minerals, energy', 'Agriculture, industry, transport and trade', 'Natural resources and population of Bihar', 'Maps and contour lines']),
            SUB('राजनीति विज्ञान', 'Political Science',
                ['लोकतंत्र और संविधान का निर्माण', 'चुनाव और राजनीतिक दल', 'संसद, राष्ट्रपति, प्रधानमंत्री, सर्वोच्च न्यायालय', 'मौलिक अधिकार, सूचना का अधिकार', 'सत्ता की साझेदारी, संघवाद', 'बिहार में पंचायती राज'],
                ['Democracy and making of the Constitution', 'Elections and political parties', 'Parliament, President, Prime Minister, Supreme Court', 'Fundamental rights, Right to Information', 'Power sharing, federalism', 'Panchayati Raj in Bihar']),
            SUB('अर्थशास्त्र', 'Economics',
                ['गरीबी, बेकारी, मानव संसाधन', 'कृषि और खाद्य सुरक्षा', 'राज्य और राष्ट्रीय आय (बिहार के संदर्भ में)', 'मुद्रा, बचत, साख और वित्तीय संस्थाएँ', 'वैश्वीकरण', 'उपभोक्ता जागरूकता और संरक्षण'],
                ['Poverty, unemployment, human resources', 'Agriculture and food security', 'State and national income (with Bihar context)', 'Money, savings, credit and financial institutions', 'Globalisation', 'Consumer awareness and protection']),
            SUB('विज्ञान', 'Science',
                ['पदार्थ, परमाणु, अणु, मोल', 'अम्ल, क्षार, लवण, रासायनिक अभिक्रियाएँ, धातु-अधातु', 'कार्बन यौगिक, आवर्त सारणी', 'कोशिका, ऊतक, रोग और स्वास्थ्य', 'जीवन की प्रक्रियाएँ, जनन, आनुवंशिकता', 'गति, बल, गुरुत्वाकर्षण, कार्य-ऊर्जा, ध्वनि', 'विद्युत, चुंबकत्व, प्रकाश और मानव नेत्र', 'प्राकृतिक संसाधन और ऊर्जा के स्रोत'],
                ['Matter, atoms, molecules, mole', 'Acids, bases, salts, chemical reactions, metals and non-metals', 'Carbon compounds, periodic table', 'Cell, tissues, diseases and health', 'Life processes, reproduction, heredity', 'Motion, force, gravitation, work-energy, sound', 'Electricity, magnetism, light and the human eye', 'Natural resources and sources of energy']),
            SUB('सामान्य ज्ञान और समसामयिक घटनाएँ', 'General Knowledge and current affairs',
                ['आधिकारिक सिलेबस में इसकी अलग टॉपिक-सूची नहीं है — केवल "सामान्य ज्ञान और समसामयिक घटनाओं के प्रश्न" लिखा है।'],
                ['The official syllabus gives no separate topic list — it only says "questions on general knowledge and current affairs".']),
        ],
    },
    {
        'id': 'daroga', 'exam': 'daroga', 'name': daroga['name'], 'checked': CHECKED, 'src': BPSSC_SYL,
        'basis': ['BPSSC की आधिकारिक सूचना में केवल हर पेपर के विषयों के नाम हैं — टॉपिक-स्तर की आधिकारिक सूची नहीं है। प्रश्न-संख्या विज्ञापन 05/2025 से।',
                  'BPSSC\'s official notice gives only the subject names for each paper — there is no official topic-level list. Question counts are from Advt. 05/2025.'],
        'subjects': [
            SUB('प्रारंभिक परीक्षा: सामान्य ज्ञान और समसामयिक विषय', 'Preliminary: General Knowledge and current affairs',
                ['सामान्य ज्ञान', 'समसामयिक घटनाएँ'], ['General knowledge', 'Current affairs'], q=['100 प्रश्न · 200 अंक · 2 घंटे', '100 questions · 200 marks · 2 hours']),
            SUB('मुख्य पेपर-1: सामान्य हिंदी', 'Main Paper-1: General Hindi',
                ['सामान्य हिंदी (केवल पास होना — 30%)'], ['General Hindi (qualifying only — 30%)'], q=['100 प्रश्न · 200 अंक · 2 घंटे', '100 questions · 200 marks · 2 hours']),
            SUB('मुख्य पेपर-2: सामान्य अध्ययन', 'Main Paper-2: General Studies',
                ['सामान्य अध्ययन', 'सामान्य विज्ञान', 'नागरिक शास्त्र', 'भारतीय इतिहास', 'भारतीय भूगोल', 'गणित', 'मानसिक योग्यता (तर्कशक्ति)'],
                ['General studies', 'General science', 'Civics', 'Indian history', 'Indian geography', 'Mathematics', 'Mental ability (reasoning)'], q=['100 प्रश्न · 200 अंक · 2 घंटे', '100 questions · 200 marks · 2 hours']),
        ],
    },
]

ntpc_subjects = [
    SUB('गणित', 'Mathematics',
        ['संख्या पद्धति, दशमलव, भिन्न, LCM-HCF', 'अनुपात-समानुपात, प्रतिशत', 'लाभ-हानि, साधारण और चक्रवृद्धि ब्याज', 'समय और कार्य, समय और दूरी', 'क्षेत्रमिति', 'प्रारंभिक बीजगणित, ज्यामिति, त्रिकोणमिति', 'प्रारंभिक सांख्यिकी'],
        ['Number system, decimals, fractions, LCM-HCF', 'Ratio and proportion, percentage', 'Profit and loss, simple and compound interest', 'Time and work, time and distance', 'Mensuration', 'Elementary algebra, geometry, trigonometry', 'Elementary statistics'], q=['CBT-1: 30 प्रश्न · CBT-2: 35 प्रश्न', 'CBT-1: 30 questions · CBT-2: 35 questions']),
    SUB('तर्कशक्ति (General Intelligence & Reasoning)', 'General Intelligence & Reasoning',
        ['सादृश्य (analogy), संख्या और अक्षर श्रृंखला', 'कोडिंग-डिकोडिंग, गणितीय संक्रियाएँ', 'संबंध, न्याय-वाक्य (syllogism)', 'वेन आरेख, पहेली', 'डेटा पर्याप्तता', 'कथन-निष्कर्ष, कथन-कार्यवाही, निर्णय', 'मानचित्र और ग्राफ़ पढ़ना'],
        ['Analogies, number and alphabet series', 'Coding-decoding, mathematical operations', 'Relationships, syllogism', 'Venn diagrams, puzzles', 'Data sufficiency', 'Statement-conclusion, statement-course of action, decision making', 'Maps and interpreting graphs'], q=['CBT-1: 30 प्रश्न · CBT-2: 35 प्रश्न', 'CBT-1: 30 questions · CBT-2: 35 questions']),
    SUB('सामान्य जागरूकता (General Awareness)', 'General Awareness',
        ['राष्ट्रीय और अंतरराष्ट्रीय समसामयिक घटनाएँ', 'खेल, कला और संस्कृति, साहित्य, स्मारक', 'सामान्य विज्ञान (10वीं स्तर)', 'भारत का इतिहास और स्वतंत्रता संग्राम', 'भारत और विश्व का भूगोल', 'भारतीय राजव्यवस्था और अर्थव्यवस्था', 'विज्ञान-प्रौद्योगिकी, अंतरिक्ष, पर्यावरण', 'कंप्यूटर की मूल बातें, संक्षिप्त रूप', 'सरकारी योजनाएँ, प्रसिद्ध व्यक्ति, संगठन'],
        ['National and international current events', 'Sports, art and culture, literature, monuments', 'General science (10th level)', 'History of India and freedom struggle', 'Geography of India and the world', 'Indian polity and economy', 'Science-technology, space, environment', 'Computer basics, abbreviations', 'Government schemes, famous people, organisations'], q=['CBT-1: 40 प्रश्न · CBT-2: 50 प्रश्न', 'CBT-1: 40 questions · CBT-2: 50 questions']),
]
for j in (ntpc_grad, ntpc_ug):
    SYL.append({
        'id': j['id'], 'exam': 'ntpc', 'name': j['name'], 'checked': CHECKED, 'src': NTPC_G, 'sec': True,
        'basis': ['CBT-1 और CBT-2 का सिलेबस एक जैसा है; केवल प्रश्नों की संख्या अलग है। स्नातक और 12वीं स्तर में विषय समान, कठिनाई अलग।',
                  'CBT-1 and CBT-2 have the same syllabus; only the number of questions differs. Graduate and 12th level have the same subjects but different difficulty.'],
        'subjects': ntpc_subjects,
    })
SYL.append({
    'id': 'sscgd', 'exam': 'sscgd', 'name': sscgd['name'], 'checked': CHECKED, 'src': GD_PDF,
    'basis': ['SSC GD परीक्षा 2026 की सूचना: 80 प्रश्न, 160 अंक, 60 मिनट — चार भाग, हर भाग में 20 प्रश्न। स्तर: मैट्रिक।',
              'SSC GD Exam 2026 notice: 80 questions, 160 marks, 60 minutes — four parts of 20 questions each. Level: Matric.'],
    'subjects': [
        SUB('भाग A: तर्कशक्ति', 'Part A: General Intelligence & Reasoning',
            ['सादृश्य, समानता और अंतर', 'स्थान का बोध (spatial), दृश्य स्मृति', 'अवलोकन, संबंध', 'अंकगणितीय तर्क, संख्या श्रृंखला', 'आकृति वर्गीकरण, अशाब्दिक श्रृंखला', 'कोडिंग-डिकोडिंग'],
            ['Analogies, similarities and differences', 'Spatial visualisation and orientation, visual memory', 'Observation, relationships', 'Arithmetical reasoning, number series', 'Figural classification, non-verbal series', 'Coding-decoding'], q=['20 प्रश्न · 40 अंक', '20 questions · 40 marks']),
        SUB('भाग B: सामान्य ज्ञान और सामान्य जागरूकता', 'Part B: General Knowledge & General Awareness',
            ['आस-पास का पर्यावरण, समसामयिक घटनाएँ', 'दैनिक जीवन में विज्ञान', 'भारत और पड़ोसी देश: खेल, इतिहास, संस्कृति', 'भूगोल, अर्थव्यवस्था', 'राजव्यवस्था और भारतीय संविधान', 'वैज्ञानिक शोध'],
            ['Surrounding environment, current events', 'Science in everyday life', 'India and neighbours: sports, history, culture', 'Geography, economy', 'Polity and Indian Constitution', 'Scientific research'], q=['20 प्रश्न · 40 अंक', '20 questions · 40 marks']),
        SUB('भाग C: प्रारंभिक गणित', 'Part C: Elementary Mathematics',
            ['संख्या पद्धति, पूर्ण संख्याएँ, दशमलव, भिन्न', 'मूल संक्रियाएँ, प्रतिशत', 'अनुपात-समानुपात, औसत', 'ब्याज, लाभ-हानि, छूट', 'क्षेत्रमिति', 'समय और दूरी, समय और कार्य'],
            ['Number system, whole numbers, decimals, fractions', 'Basic operations, percentage', 'Ratio and proportion, averages', 'Interest, profit and loss, discount', 'Mensuration', 'Time and distance, time and work'], q=['20 प्रश्न · 40 अंक', '20 questions · 40 marks']),
        SUB('भाग D: अंग्रेज़ी या हिंदी', 'Part D: English or Hindi',
            ['भाषा की बुनियादी समझ', 'पाठ को पढ़कर समझना (comprehension)'],
            ['Basic understanding of the language', 'Reading comprehension'], q=['20 प्रश्न · 40 अंक', '20 questions · 40 marks']),
    ],
})
SYL.append({
    'id': 'agniveer', 'exam': 'agniveer', 'name': agniveer['name'], 'checked': CHECKED, 'src': AGNI_SYL, 'sec': True,
    'basis': ['सेना की ARO अधिसूचना में विषय-वार सिलेबस नहीं है। नीचे का सिलेबस दूसरे स्रोत से है: GD — 50 प्रश्न, 100 अंक।',
              'The Army\'s ARO notification has no subject-wise syllabus. The syllabus below is from a secondary source: GD — 50 questions, 100 marks.'],
    'subjects': [
        SUB('सामान्य ज्ञान', 'General Knowledge',
            ['राष्ट्रीय और अंतरराष्ट्रीय घटनाएँ', 'पुरस्कार, पुस्तकें और लेखक, महत्वपूर्ण दिवस', 'भारतीय संविधान, इतिहास, भूगोल', 'खेल, राज्य और राजधानियाँ, देश और मुद्राएँ', 'आविष्कार और खोजें, सौरमंडल', 'अर्थव्यवस्था और बैंकिंग की समाचार'],
            ['National and international events', 'Awards, books and authors, important days', 'Indian Constitution, history, geography', 'Sports, states and capitals, countries and currencies', 'Inventions and discoveries, solar system', 'Economy and banking news'], q=['15 प्रश्न · 30 अंक', '15 questions · 30 marks']),
        SUB('सामान्य विज्ञान', 'General Science',
            ['भौतिकी (10वीं–12वीं स्तर)', 'रसायन (10वीं–12वीं स्तर)', 'जीव विज्ञान (10वीं–12वीं स्तर)'],
            ['Physics (10th–12th level)', 'Chemistry (10th–12th level)', 'Biology (10th–12th level)'], q=['15 प्रश्न · 30 अंक', '15 questions · 30 marks']),
        SUB('गणित', 'Mathematics',
            ['संख्या पद्धति, LCM-HCF, औसत, प्रतिशत', 'लाभ-हानि, साधारण और चक्रवृद्धि ब्याज, साझेदारी', 'अनुपात-समानुपात, मिश्रण', 'समय-कार्य, पाइप और टंकी, चाल-समय-दूरी', 'क्षेत्रमिति, ज्यामिति, त्रिकोणमिति', 'बीजगणित, प्रायिकता, आँकड़ों की व्याख्या'],
            ['Number system, LCM-HCF, average, percentage', 'Profit and loss, simple and compound interest, partnership', 'Ratio and proportion, mixtures', 'Time-work, pipes and cisterns, speed-time-distance', 'Mensuration, geometry, trigonometry', 'Algebra, probability, data interpretation'], q=['15 प्रश्न · 30 अंक', '15 questions · 30 marks']),
        SUB('तर्कशक्ति', 'Logical Reasoning',
            ['श्रृंखला और क्रम', 'कोडिंग-डिकोडिंग, सादृश्य', 'दिशा-ज्ञान, घड़ी और कैलेंडर', 'कथन-निष्कर्ष, वेन आरेख', 'पहेली, लुप्त अंक'],
            ['Series and sequence', 'Coding-decoding, analogy', 'Direction sense, clocks and calendars', 'Statement-conclusion, Venn diagrams', 'Puzzles, missing character'], q=['5 प्रश्न · 10 अंक', '5 questions · 10 marks']),
    ],
})

SOURCES_NOTE = {
    'sipahi': 'CSBC की वेबसाइट और विज्ञापन PDF 1.12.2026 को खोलकर मिलाए।',
    'daroga': 'BPSSC की वेबसाइट और विज्ञापन PDF 1.12.2026 को खोलकर मिलाए।',
    'ntpc': 'RRB की वेबसाइटें इस वातावरण से नहीं खुलीं — दूसरा स्रोत।',
    'sscgd': 'SSC सूचना की सरकारी (s3waas) प्रति 1.12.2026 को खोली; GD 2027 की स्थिति दूसरा स्रोत।',
    'agniveer': 'ARO अधिसूचना की सरकारी प्रति 1.12.2026 को खोली; बिहार की ऊँचाई और CEE विषय दूसरा स्रोत।',
}


def main(app):
    out = {'v': 1, 'checked': CHECKED, 'jobs': JOBS}
    syl = {'v': 1, 'checked': CHECKED, 'exams': SYL}
    import os
    os.makedirs(f'{app}/assets/info', exist_ok=True)
    with open(f'{app}/assets/info/jobs.json', 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    with open(f'{app}/assets/info/syllabus.json', 'w', encoding='utf-8') as f:
        json.dump(syl, f, ensure_ascii=False, indent=1)
    print('jobs', len(JOBS), 'syllabus', len(SYL))


if __name__ == '__main__':
    main(sys.argv[1])
