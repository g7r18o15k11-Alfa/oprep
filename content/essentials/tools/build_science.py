"""General Science Essential Kit. Sources: BIPM SI Brochure (9th ed.), PubChem (NIH), WordNet 3.0, Merck Manual (Consumer),
MedlinePlus (NIH), NCI SEER Training, American Red Cross, NobelPrize.org. Element data computed from the `periodictable` package (NIST data)."""
import json, periodictable
from build_common import Deck

EX = ['sipahi', 'daroga', 'ntpc', 'sscgd', 'agniveer']
BIPM = 'BIPM, The International System of Units (SI Brochure, 9th ed.) — https://www.bipm.org/documents/20126/41483022/SI-Brochure-9-EN.pdf'
WN = 'WordNet 3.0, Princeton University — https://wordnet.princeton.edu/'
PUB = 'PubChem (NIH) — https://pubchem.ncbi.nlm.nih.gov/ (नाम → आणविक सूत्र API से जाँचा)'
M = 'https://www.merckmanuals.com/home/'
MERCK = {
    'vitamins': M + 'disorders-of-nutrition/vitamins/overview-of-vitamins', 'vitC': M + 'disorders-of-nutrition/vitamins/vitamin-c-deficiency',
    'vitA': M + 'disorders-of-nutrition/vitamins/vitamin-a-deficiency', 'vitD': M + 'disorders-of-nutrition/vitamins/vitamin-d-deficiency',
    'thiamin': M + 'disorders-of-nutrition/vitamins/thiamin-deficiency', 'niacin': M + 'disorders-of-nutrition/vitamins/niacin-deficiency',
    'vitK': M + 'disorders-of-nutrition/vitamins/vitamin-k-deficiency', 'b12': M + 'disorders-of-nutrition/vitamins/vitamin-b12-deficiency',
    'folate': M + 'disorders-of-nutrition/vitamins/folate-deficiency', 'iodine': M + 'disorders-of-nutrition/minerals/iodine-deficiency',
    'iron': M + 'disorders-of-nutrition/minerals/iron-deficiency', 'teeth': M + 'mouth-and-dental-disorders/biology-of-the-mouth-and-teeth/biology-of-the-teeth',
    'heart': M + 'heart-and-blood-vessel-disorders/biology-of-the-heart-and-blood-vessels/biology-of-the-heart', 'skin': M + 'skin-disorders/biology-of-the-skin/structure-and-function-of-the-skin',
    'ear': M + 'ear-nose-and-throat-disorders/biology-of-the-ears-nose-and-throat/ears', 'anemia': M + 'blood-disorders/anemia/overview-of-anemia',
}
SEER = 'NCI SEER Training — https://training.seer.cancer.gov/anatomy/skeletal/divisions/'
MED_T = 'MedlinePlus (NIH) — https://medlineplus.gov/ency/article/001982.htm'
MED_C = 'MedlinePlus Genetics — https://medlineplus.gov/genetics/understanding/basics/howmanychromosomes/'
RC = 'American Red Cross — https://www.redcrossblood.org/donate-blood/blood-types.html'
NOBEL = 'NobelPrize.org — https://www.nobelprize.org/prizes/medicine/1930/landsteiner/facts/'

ELEM_HI = {1: 'हाइड्रोजन', 2: 'हीलियम', 3: 'लीथियम', 4: 'बेरिलियम', 5: 'बोरॉन', 6: 'कार्बन', 7: 'नाइट्रोजन', 8: 'ऑक्सीजन', 9: 'फ़्लोरीन', 10: 'नियॉन',
           11: 'सोडियम', 12: 'मैग्नीशियम', 13: 'ऐलुमिनियम', 14: 'सिलिकॉन', 15: 'फ़ॉस्फ़ोरस', 16: 'सल्फ़र (गंधक)', 17: 'क्लोरीन', 18: 'आर्गन', 19: 'पोटैशियम', 20: 'कैल्शियम',
           21: 'स्कैंडियम', 22: 'टाइटेनियम', 23: 'वैनेडियम', 24: 'क्रोमियम', 25: 'मैंगनीज़', 26: 'आयरन (लोहा)', 27: 'कोबाल्ट', 28: 'निकेल', 29: 'कॉपर (ताँबा)', 30: 'ज़िंक (जस्ता)',
           47: 'सिल्वर (चाँदी)', 50: 'टिन', 53: 'आयोडीन', 56: 'बेरियम', 74: 'टंगस्टन', 78: 'प्लैटिनम', 79: 'गोल्ड (सोना)', 80: 'मर्करी (पारा)', 82: 'लेड (सीसा)', 92: 'यूरेनियम'}


def build():
    decks = []
    # SI units
    d = Deck('science-si-units', 'science', 'SI मात्रक (मूल और व्युत्पन्न)', 'SI units (base and derived)', 'beginner', EX,
             'हमारे PYQ बैंक में मात्रक वाले ~90 प्रश्न; वोल्ट, न्यूटन, वाट, जूल, ओम सबसे ज़्यादा।', 5, 'table', BIPM)
    base = [('समय', 'time', 'सेकंड (s)', 'second (s)', 'time t second s'), ('लंबाई', 'length', 'मीटर (m)', 'metre (m)', 'metre m'),
            ('द्रव्यमान', 'mass', 'किलोग्राम (kg)', 'kilogram (kg)', 'mass m kilogram kg'), ('विद्युत धारा', 'electric current', 'ऐम्पियर (A)', 'ampere (A)', 'ampere A'),
            ('ऊष्मागतिक ताप', 'thermodynamic temperature', 'केल्विन (K)', 'kelvin (K)', 'kelvin K'), ('पदार्थ की मात्रा', 'amount of substance', 'मोल (mol)', 'mole (mol)', 'mole mol'),
            ('ज्योति-तीव्रता', 'luminous intensity', 'कैंडेला (cd)', 'candela (cd)', 'candela cd')]
    for qh, qe, uh, ue, ev in base:
        d.card(f'{qh} का SI मूल मात्रक', uh, f'SI base unit of {qe}', ue, tags=['SI', 'मूल मात्रक'], evidence=ev)
    d.card('SI में कितने मूल (base) मात्रक हैं?', '7', 'How many SI base units?', '7', tags=['SI'], evidence='seven base units')
    der = [('बल', 'force', 'न्यूटन (N)', 'newton (N)', 'force newton N'), ('दाब', 'pressure', 'पास्कल (Pa)', 'pascal (Pa)', 'pressure, stress pascal Pa'),
           ('ऊर्जा / कार्य / ऊष्मा', 'energy, work, heat', 'जूल (J)', 'joule (J)', 'energy, work, joule J'), ('शक्ति (power)', 'power', 'वाट (W)', 'watt (W)', 'power, radiant flux watt W'),
           ('आवृत्ति', 'frequency', 'हर्ट्ज़ (Hz)', 'hertz (Hz)', 'frequency hertz'), ('विद्युत आवेश', 'electric charge', 'कूलॉम (C)', 'coulomb (C)', 'electric charge coulomb C'),
           ('विभवांतर (वोल्टेज)', 'potential difference', 'वोल्ट (V)', 'volt (V)', 'electric potential difference (e) volt V'), ('विद्युत प्रतिरोध', 'electric resistance', 'ओम (Ω)', 'ohm (Ω)', 'electric resistance ohm'),
           ('धारिता (capacitance)', 'capacitance', 'फ़ैरड (F)', 'farad (F)', 'capacitance farad F'), ('चुंबकीय फ़्लक्स', 'magnetic flux', 'वेबर (Wb)', 'weber (Wb)', 'magnetic flux weber Wb'),
           ('चुंबकीय फ़्लक्स घनत्व', 'magnetic flux density', 'टेस्ला (T)', 'tesla (T)', 'magnetic flux density tesla T'), ('प्रेरकत्व (inductance)', 'inductance', 'हेनरी (H)', 'henry (H)', 'inductance henry H'),
           ('रेडियोसक्रियता (activity)', 'activity of a radionuclide', 'बेकरेल (Bq)', 'becquerel (Bq)', 'becquerel Bq')]
    for qh, qe, uh, ue, ev in der:
        d.card(f'{qh} का SI मात्रक', uh, f'SI unit of {qe}', ue, tags=['SI', 'व्युत्पन्न'], evidence=ev)
    for fh, bh, fe, be, src, ev in [
        ('1 लीटर = ?', '1 dm³ = 10⁻³ m³ (1000 cm³)', '1 litre = ?', '1 dm³ = 10⁻³ m³', BIPM, '1 l = 1 L = 1 dm3'),
        ('1 हेक्टेयर = ?', '10⁴ m² (10,000 वर्ग मीटर)', '1 hectare = ?', '10⁴ m²', BIPM, '1 ha = 1 hm2 = 104 m2'),
        ('1 टन (tonne) = ?', '1000 kg', '1 tonne = ?', '1000 kg', BIPM, '1 t = 1 Mg = 103 kg'),
        ('प्रकाश वर्ष किसका मात्रक है?', 'दूरी का (प्रकाश द्वारा निर्वात में 1 वर्ष में तय दूरी)', 'Light year is a unit of?', 'distance', WN, 'the distance that light travels in a vacuum in 1 year'),
        ('डायोप्टर किसका मात्रक है?', 'लेंस की क्षमता (power) का — फ़ोकस दूरी (मीटर में) का व्युत्क्रम', 'Dioptre measures?', 'power of a lens (1/focal length in metres)', WN, 'reciprocal of the focal length measured in meters'),
        ('डेसिबल (dB) किसका मात्रक है?', 'ध्वनि की तीव्रता (लघुगणकीय मात्रक)', 'Decibel measures?', 'sound intensity (logarithmic)', WN, 'logarithmic unit of sound intensity'),
    ]:
        d.card(fh, bh, fe, be, tags=['मात्रक'], source=src, evidence=ev)
    decks.append(d)

    # elements
    d = Deck('science-elements', 'science', 'तत्व: परमाणु क्रमांक और प्रतीक', 'Elements: atomic number and symbol', 'beginner', EX,
             'रसायन (सिपाही में 6–10 प्रश्न) के प्रतीक, सूत्र और आवर्त सारणी की नींव।', 4, 'table',
             'परमाणु क्रमांक/प्रतीक: Python `periodictable` पैकेज (NIST आँकड़े) से गणना; VALIDATE.py में दोबारा जाँच')
    for z in list(range(1, 31)) + [47, 50, 53, 56, 74, 78, 79, 80, 82, 92]:
        el = periodictable.elements[z]
        d.card(f'{ELEM_HI[z]} — प्रतीक और परमाणु क्रमांक', f'{el.symbol}, {z}', f'{el.name.capitalize()} — symbol and atomic number', f'{el.symbol}, {z}', tags=['तत्व'], calc={'fn': 'element', 'args': [z]})
    decks.append(d)

    # chemical formulas (PubChem-checked)
    chk = {r['hi']: r for r in json.load(open(__import__('os').path.join(__import__('os').path.dirname(__file__), 'sources', 'pubchem_check.json')))} if True else {}
    formulas = [('साधारण नमक', 'NaCl', 'सोडियम क्लोराइड'), ('बेकिंग सोडा (खाने का सोडा)', 'NaHCO₃', 'सोडियम हाइड्रोजन कार्बोनेट'), ('धोने का सोडा', 'Na₂CO₃·10H₂O', 'सोडियम कार्बोनेट डेकाहाइड्रेट'),
                ('बिना बुझा चूना (क्विक लाइम)', 'CaO', 'कैल्शियम ऑक्साइड'), ('बुझा हुआ चूना', 'Ca(OH)₂', 'कैल्शियम हाइड्रॉक्साइड'), ('कास्टिक सोडा', 'NaOH', 'सोडियम हाइड्रॉक्साइड'),
                ('नीला थोथा', 'CuSO₄·5H₂O', 'कॉपर सल्फ़ेट पेंटाहाइड्रेट'), ('हँसाने वाली गैस', 'N₂O', 'नाइट्रस ऑक्साइड'), ('शुष्क बर्फ़ (ठोस कार्बन डाइऑक्साइड)', 'CO₂', 'कार्बन डाइऑक्साइड'),
                ('मार्श गैस', 'CH₄', 'मीथेन'), ('यूरिया', 'CO(NH₂)₂', 'यूरिया'), ('ग्लूकोज़', 'C₆H₁₂O₆', 'ग्लूकोज़'), ('अमोनिया', 'NH₃', 'अमोनिया'), ('ओज़ोन', 'O₃', 'ओज़ोन'),
                ('सल्फ्यूरिक अम्ल', 'H₂SO₄', 'सल्फ्यूरिक अम्ल'), ('नाइट्रिक अम्ल', 'HNO₃', 'नाइट्रिक अम्ल'), ('हाइड्रोक्लोरिक अम्ल', 'HCl', 'हाइड्रोक्लोरिक अम्ल'),
                ('एसिटिक (एथेनॉइक) अम्ल', 'CH₃COOH', 'एसिटिक अम्ल'), ('फ़ॉर्मिक (मेथेनॉइक) अम्ल', 'HCOOH', 'फ़ॉर्मिक अम्ल'), ('कार्बन मोनोऑक्साइड', 'CO', 'कार्बन मोनोऑक्साइड'),
                ('सिल्वर नाइट्रेट', 'AgNO₃', 'सिल्वर नाइट्रेट'), ('हाइड्रोजन पेरॉक्साइड', 'H₂O₂', 'हाइड्रोजन पेरॉक्साइड'), ('एथेनॉल (एथिल ऐल्कोहॉल)', 'C₂H₅OH', 'एथेनॉल'),
                ('क्लोरोफ़ॉर्म', 'CHCl₃', 'क्लोरोफ़ॉर्म'), ('बेंज़ीन', 'C₆H₆', 'बेंज़ीन'), ('सोडियम कार्बोनेट', 'Na₂CO₃', 'सोडियम कार्बोनेट')]
    d = Deck('science-chemical-formulas', 'science', 'आम रासायनिक नाम और सूत्र', 'Common chemical names & formulas', 'intermediate', EX,
             'बेकिंग सोडा, धोने का सोडा, चूना, मीथेन जैसे नाम-सूत्र सिपाही/दारोगा/NTPC में बार-बार (PYQ में ~110 ऐसे प्रश्न)।', 4, 'table', PUB,
             note_hi='हर सूत्र PubChem के आणविक सूत्र से मिलाया गया। विरंजक चूर्ण का सूत्र स्रोतों में अलग-अलग (CaOCl₂ बनाम Ca(OCl)₂) है, इसलिए नहीं रखा।')
    for hi, f, chem in formulas:
        r = chk.get(hi)
        if not r or not r['match']:
            continue
        d.card(f'{hi} का रासायनिक सूत्र', f'{f}  ({chem})', tags=['सूत्र'], pubchem={'query': r['query'], 'formula': r['pubchem']['MolecularFormula']})
    extra = [('प्लास्टर ऑफ़ पेरिस का सूत्र', 'CaSO₄·½H₂O  (कैल्शियम सल्फ़ेट हेमिहाइड्रेट)', 'plaster of paris', 'Ca2H2O9S2 (= 2CaSO₄·H₂O, यानी CaSO₄·½H₂O)'),
             ('जिप्सम का सूत्र', 'CaSO₄·2H₂O  (कैल्शियम सल्फ़ेट डाइहाइड्रेट)', 'calcium sulfate dihydrate', 'CaH4O6S'),
             ('कैल्शियम कार्बोनेट का सूत्र (चूना पत्थर, खड़िया, संगमरमर में)', 'CaCO₃', 'calcium carbonate', 'CCaO3'),
             ('भारी जल का सूत्र', 'D₂O  (ड्यूटेरियम ऑक्साइड)', 'heavy water', 'deuterated water'),
             ('फिटकरी (पोटाश ऐलम) का सूत्र', 'KAl(SO₄)₂·12H₂O', 'aluminum potassium sulfate dodecahydrate', 'AlH24KO20S2')]
    for f, b, q, ev in extra:
        d.card(f, b, tags=['सूत्र'], pubchem={'query': q, 'formula': ev}, evidence=('a salt found in nature as chalk or calcite or aragonite or limestone' if 'CaCO' in b else None),
               source=(PUB + '; ' + WN if 'CaCO' in b else PUB))
    decks.append(d)

    # acids & pH
    d = Deck('science-acids-ph', 'science', 'अम्ल, क्षार और pH', 'Acids, bases and pH', 'beginner', EX,
             'pH और प्राकृतिक अम्ल रसायन के सबसे आम प्रश्न हैं।', 4, 'flash', WN)
    for fh, bh, ev in [('pH स्केल का परिसर', '0 से 14', 'scale from 0 to 14'), ('उदासीन (neutral) विलयन का pH', '7', 'where 7 is neutral'),
                       ('pH 7 से कम हो तो विलयन?', 'अम्लीय', 'less than 7 is more acidic'), ('pH 7 से अधिक हो तो विलयन?', 'क्षारीय (basic)', 'greater than 7 is more basic'),
                       ('खट्टे (सिट्रस) फलों में कौन-सा अम्ल?', 'सिट्रिक अम्ल', 'citrus fruits'), ('खट्टे दूध (दही) में कौन-सा अम्ल?', 'लैक्टिक अम्ल', 'found in sour milk'),
                       ('चींटी के डंक में कौन-सा अम्ल?', 'फ़ॉर्मिक (मेथेनॉइक) अम्ल', 'found naturally in ants'), ('सिरका किसका तनु (dilute) रूप है?', 'एसिटिक अम्ल', 'dilute acetic acid')]:
        d.card(fh, bh, tags=['अम्ल-क्षार'], evidence=ev)
    decks.append(d)

    # vitamins
    d = Deck('science-vitamins', 'science', 'विटामिन, खनिज और कमी से रोग', 'Vitamins, minerals & deficiency diseases', 'beginner', EX,
             'PYQ में विटामिन के ~50 प्रश्न: विटामिन C (20), A (17), D (15) सबसे आगे; स्कर्वी, रिकेट्स, रतौंधी सबसे ज़्यादा।', 5, 'table', MERCK['vitamins'])
    for fh, bh, fe, be, k, ev in [
        ('विटामिन C की कमी से (गंभीर रूप)', 'स्कर्वी', 'Severe vitamin C deficiency', 'Scurvy', 'vitC', 'scurvy'),
        ('विटामिन A की कमी का शुरुआती लक्षण', 'रतौंधी (रात में कम दिखना)', 'Early symptom of vitamin A deficiency', 'Night blindness', 'vitA', 'Night blindness is an early symptom'),
        ('विटामिन D की कमी से (बच्चों में / वयस्कों में)', 'रिकेट्स (सूखा रोग) / ऑस्टियोमलेशिया', 'Vitamin D deficiency causes', 'Rickets (children) / osteomalacia (adults)', 'vitD', 'Rickets; Osteomalacia'),
        ('थायमिन (विटामिन B1) की कमी से', 'बेरी-बेरी', 'Thiamine (B1) deficiency causes', 'Beriberi', 'thiamin', 'causing beriberi'),
        ('नियासिन (विटामिन B3) की कमी से', 'पेलाग्रा', 'Niacin (B3) deficiency causes', 'Pellagra', 'niacin', 'causing pellagra'),
        ('विटामिन K की कमी का मुख्य लक्षण', 'रक्तस्राव (ख़ून का थक्का देर से जमना)', 'Main symptom of vitamin K deficiency', 'Bleeding', 'vitK', 'The deficiency can cause bleeding'),
        ('विटामिन B12 की कमी से', 'रक्ताल्पता (एनीमिया)', 'Vitamin B12 deficiency causes', 'Anaemia', 'b12', 'Anemia develops'),
        ('फ़ोलेट (फ़ोलिक अम्ल) की कमी से', 'रक्ताल्पता (एनीमिया)', 'Folate deficiency causes', 'Anaemia', 'folate', 'Anemia can develop'),
        ('आयोडीन की कमी से', 'घेंघा (थायरॉइड ग्रंथि का बढ़ना)', 'Iodine deficiency causes', 'Goitre (enlarged thyroid)', 'iodine', 'enlargement of the thyroid gland'),
        ('आयरन (लोहा) की कमी से', 'रक्ताल्पता (एनीमिया)', 'Iron deficiency causes', 'Anaemia', 'iron', 'Iron deficiency is a common cause of anemia'),
        ('वसा में घुलनशील विटामिन', 'A, D, E, K', 'Fat-soluble vitamins', 'A, D, E, K', 'vitamins', 'Fat-soluble vitamins dissolve in fats'),
        ('जल में घुलनशील विटामिन', 'B-समूह और C', 'Water-soluble vitamins', 'B group and C', 'vitamins', 'Water-soluble vitamins dissolve in water'),
        ('त्वचा में धूप से बनने वाला विटामिन', 'विटामिन D', 'Vitamin formed in skin', 'Vitamin D', 'vitamins', 'Formed in the skin'),
        ('ख़ून के थक्के जमाने वाले कारक बनाने में सहायक विटामिन', 'विटामिन K', 'Vitamin needed for clotting factors', 'Vitamin K', 'vitamins', 'formation of blood clotting factors'),
    ]:
        d.card(fh, bh, fe, be, tags=['विटामिन'], source='Merck Manual (Consumer) — ' + MERCK[k], evidence=ev)
    decks.append(d)

    # human body
    d = Deck('science-human-body', 'science', 'मानव शरीर: ज़रूरी संख्याएँ और तथ्य', 'Human body: key numbers & facts', 'beginner', EX,
             'हड्डियाँ, दाँत, गुणसूत्र, शरीर का ताप, RBC का जीवनकाल — सिपाही PYQ में शरीर संबंधी ~60 प्रश्न।', 5, 'table')
    for fh, bh, fe, be, src, ev in [
        ('वयस्क मानव शरीर में हड्डियाँ', '206', 'Bones in adult human skeleton', '206', SEER, 'The adult human skeleton usually consists of 206 named bones'),
        ('अक्षीय (axial) कंकाल में हड्डियाँ', '80', 'Bones in axial skeleton', '80', SEER, 'The 80 bones of the axial'),
        ('स्थायी (वयस्क) दाँत', '32', 'Permanent teeth', '32', 'Merck Manual — ' + MERCK['teeth'], 'There are 32 permanent teeth'),
        ('दूध के (प्राथमिक) दाँत', '20', 'Primary (milk) teeth', '20', 'Merck Manual — ' + MERCK['teeth'], 'There are 20 primary teeth'),
        ('मनुष्य की कोशिका में गुणसूत्र', '46 (23 जोड़े)', 'Chromosomes in a human cell', '46 (23 pairs)', MED_C, '23 pairs of chromosomes, for a total of 46'),
        ('शरीर का औसत सामान्य ताप', '98.6°F (37°C)', 'Average normal body temperature', '98.6°F (37°C)', MED_T, 'generally accepted as 98.6'),
        ('लाल रक्त कणिकाओं (RBC) का सामान्य जीवनकाल', 'लगभग 120 दिन', 'Normal lifespan of red blood cells', 'about 120 days', 'Merck Manual — ' + MERCK['anemia'], 'red blood cells live about 120 days'),
        ('हृदय में कुल कक्ष', '4 (2 अलिंद + 2 निलय)', 'Chambers of the heart', '4 (2 atria + 2 ventricles)', 'Merck Manual — ' + MERCK['heart'], 'each have an: Atrium'),
        ('शरीर का सबसे बड़ा अंग', 'त्वचा', 'Largest organ of the body', 'Skin', 'Merck Manual — ' + MERCK['skin'], 'The skin is the body’s largest organ'),
        ('शरीर की सबसे लंबी और मोटी हड्डी', 'फ़ीमर (जाँघ की हड्डी)', 'Longest and thickest bone', 'Femur', WN, 'the longest and thickest bone of the human skeleton'),
        ('मध्य कर्ण की तीन छोटी हड्डियाँ', 'मैलियस (हथौड़ा), इनकस (निहाई), स्टेपीज़ (रकाब)', 'Three ossicles of middle ear', 'Malleus, incus, stapes', 'Merck Manual — ' + MERCK['ear'], 'The hammer (malleus)'),
        ('इंसुलिन किस ग्रंथि से निकलता है?', 'अग्न्याशय (पैंक्रियास) — लैंगरहैंस की द्वीपिकाएँ', 'Insulin is secreted by', 'Pancreas (islets of Langerhans)', WN, 'secreted by the isles of Langerhans in the pancreas'),
        ('रक्त को लाल रंग कौन देता है और वह क्या ढोता है?', 'हीमोग्लोबिन — फेफड़ों से ऊतकों तक ऑक्सीजन', 'What gives blood its red colour?', 'Haemoglobin (carries oxygen)', WN, 'gives red blood cells their characteristic color'),
        ('पित्त (bile) बनाने वाला अंग', 'यकृत (लिवर)', 'Organ that secretes bile', 'Liver', WN, 'secretes bile'),
    ]:
        d.card(fh, bh, fe, be, tags=['मानव शरीर'], source=src, evidence=ev)
    decks.append(d)

    # blood groups
    d = Deck('science-blood-groups', 'science', 'रक्त समूह', 'Blood groups', 'beginner', EX, 'सर्वदाता/सर्वग्राही और खोजकर्ता के प्रश्न सिपाही-दारोगा में आते हैं।', 3, 'flash', RC)
    for fh, bh, fe, be, src, ev in [
        ('लाल रक्त कणिकाओं का सार्वत्रिक दाता (universal donor)', 'O नेगेटिव (O−)', 'Universal red-cell donor', 'O negative', RC, 'The universal red cell donor has Type O negative blood'),
        ('प्लाज़्मा का सार्वत्रिक दाता', 'AB', 'Universal plasma donor', 'AB', RC, 'The universal plasma donor has Type AB blood'),
        ('मानव रक्त समूहों की खोज किसने की?', 'कार्ल लैंडस्टीनर (1930 का नोबेल पुरस्कार)', 'Who discovered human blood groups?', 'Karl Landsteiner (Nobel 1930)', NOBEL, 'for his discovery of human blood groups'),
    ]:
        d.card(fh, bh, fe, be, tags=['रक्त समूह'], source=src, evidence=ev)
    decks.append(d)

    # instruments
    inst = [('बैरोमीटर', 'barometer', 'वायुमंडलीय दाब', 'atmospheric pressure'), ('हाइग्रोमीटर', 'hygrometer', 'वायुमंडल की आपेक्षिक आर्द्रता', 'relative humidity'),
            ('हाइड्रोमीटर', 'hydrometer', 'द्रव का आपेक्षिक घनत्व', 'specific gravity'), ('ऐमीटर', 'ammeter', 'विद्युत धारा (ऐम्पियर में)', 'flow of electrical current'),
            ('वोल्टमीटर', 'voltmeter', 'दो बिंदुओं के बीच विभवांतर', 'potential difference'), ('गैल्वेनोमीटर', 'galvanometer', 'छोटी विद्युत धाराओं का पता लगाना/मापना', 'small electric currents'),
            ('ओममीटर', 'ohmmeter', 'विद्युत प्रतिरोध', 'electrical resistance'), ('सीस्मोग्राफ़', 'seismograph', 'भूकंप (ज़मीन की हलचल) की तीव्रता, दिशा, अवधि', 'movements of the ground'),
            ('एनीमोमीटर', 'anemometer', 'हवा की गति और दिशा', 'speed and direction of wind'), ('ओडोमीटर', 'odometer', 'वाहन द्वारा तय दूरी', 'mileage traversed'),
            ('स्पीडोमीटर', 'speedometer', 'वाहन की चाल', 'measures and displays its speed'), ('थर्मामीटर', 'thermometer', 'ताप', 'measuring temperature'),
            ('पायरोमीटर', 'pyrometer', 'बहुत ऊँचा ताप', 'high temperatures'), ('स्फिग्मोमैनोमीटर', 'sphygmomanometer', 'रक्तचाप', 'blood pressure'),
            ('स्टेथोस्कोप', 'stethoscope', 'शरीर के अंदर की ध्वनियाँ (दिल की धड़कन) सुनना', 'listening to the sounds'), ('अल्टीमीटर', 'altimeter', 'ऊँचाई', 'height above ground'),
            ('मैनोमीटर', 'manometer', 'गैस का दाब (तुलना)', 'pressures of a gas'), ('वर्षामापी (रेन गेज)', 'rain_gauge', 'वर्षा की मात्रा', 'quantity of precipitation'),
            ('ऑडियोमीटर', 'audiometer', 'सुनने की क्षमता', 'sensitivity of hearing'), ('टैकोमीटर', 'tachometer', 'घूर्णन की चाल', 'speed of rotation'),
            ('पेरिस्कोप', 'periscope', 'बाधा के पार (जैसे पनडुब्बी से) देखना', 'otherwise obstructed field'), ('सूक्ष्मदर्शी (माइक्रोस्कोप)', 'microscope', 'छोटी वस्तुओं का बड़ा प्रतिबिंब', 'small objects'),
            ('दूरदर्शी (टेलीस्कोप)', 'telescope', 'दूर की वस्तुओं का बड़ा प्रतिबिंब', 'distant objects')]
    d = Deck('science-instruments', 'science', 'यंत्र और उनका काम', 'Instruments and what they measure', 'beginner', EX,
             'यंत्र वाले ~170 PYQ (बैरोमीटर, थर्मामीटर, दूरदर्शी सबसे आगे) — सीधे अंक।', 5, 'table', WN)
    for hi, en, wh, kw in inst:
        d.card(f'{hi} से क्या मापते/करते हैं?', wh, f'{en.replace("_", " ").capitalize()} measures?', wh, tags=['यंत्र'], evidence=kw, wordnet_check={'word': en, 'keywords': [kw]})
    decks.append(d)

    # light basics
    d = Deck('science-lens-mirror', 'science', 'प्रकाश: लेंस के मूल तथ्य', 'Light: lens basics', 'intermediate', ['sipahi', 'daroga', 'ntpc'],
             'सिपाही PYQ में प्रकाश/लेंस/दर्पण के ~80 प्रश्न — भौतिकी का सबसे बड़ा टॉपिक।', 4, 'flash', WN)
    for fh, bh, fe, be, ev in [
        ('उत्तल लेंस (convex) प्रकाश को क्या करता है?', 'एक बिंदु (फ़ोकस) पर मिलाता है — अभिसारी लेंस', 'What does a convex lens do to light?', 'Converges it to a focus', 'brought to a point or focus'),
        ('अवतल लेंस (concave) प्रकाश को क्या करता है?', 'फैलाता है — अपसारी लेंस', 'What does a concave lens do to light?', 'Diverges it', 'caused to diverge or spread out'),
        ('फ़ोकस दूरी किसे कहते हैं?', 'लेंस से उसके फ़ोकस तक की दूरी', 'Focal length is', 'distance from lens to its focus', 'the distance from a lens to its focus'),
        ('लेंस की क्षमता (power) = ?', '1 / फ़ोकस दूरी (मीटर में); मात्रक डायोप्टर', 'Power of a lens = ?', '1/f (f in metres); unit dioptre', 'reciprocal of the focal length measured in meters'),
    ]:
        d.card(fh, bh, fe, be, tags=['प्रकाश'], evidence=ev)
    decks.append(d)

    # air and elements facts
    d = Deck('science-everyday-facts', 'science', 'वायु और तत्वों के आम तथ्य', 'Air & element facts', 'beginner', EX, 'वायुमंडल की संरचना और "सबसे हल्का/सबसे प्रचुर" जैसे प्रश्न।', 3, 'flash', WN)
    for fh, bh, ev in [('वायुमंडल में नाइट्रोजन (आयतन से)', 'लगभग 78%', 'constitutes 78 percent of the atmosphere by volume'), ('वायुमंडल में ऑक्सीजन (आयतन से)', 'लगभग 21%', 'constitutes 21 percent of the atmosphere by volume'),
                       ('पृथ्वी की पर्पटी (crust) में सबसे प्रचुर तत्व', 'ऑक्सीजन', "the most abundant element in the earth's crust"), ('सबसे हल्का और ब्रह्मांड में सबसे प्रचुर तत्व', 'हाइड्रोजन', 'the simplest and lightest and most abundant element in the universe'),
                       ('प्रकाश-संश्लेषण में पौधे वायु से कौन-सी गैस लेते हैं?', 'कार्बन डाइऑक्साइड', 'absorbed from the air by plants in photosynthesis'),
                       ('ओज़ोन परत किससे बचाती है?', 'पराबैंगनी (UV) विकिरण से', 'screen for ultraviolet radiation')]:
        d.card(fh, bh, tags=['विज्ञान तथ्य'], evidence=ev)
    decks.append(d)
    return [x.out() for x in decks]
