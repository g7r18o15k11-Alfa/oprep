"""Polity Essential Kit — every fact checked against the official text: The Constitution of India (diglot pocket edition,
as on 1 May 2024, incorporating amendments up to the 106th Amendment Act, 2023), Legislative Department, Ministry of Law & Justice.
English article titles below are the official headings (used as `evidence`); Hindi wording is our own."""
import json, os
from build_common import Deck, ALL

COI = 'भारत का संविधान (1 मई 2024 तक अद्यतन), विधायी विभाग, विधि एवं न्याय मंत्रालय — https://cdnbbsr.s3waas.gov.in/s380537a945c7aaa788ccfcdf1b99b5d8f/uploads/2024/07/20240716890312078.pdf'
PIB107 = 'संविधान (107वाँ संशोधन) अधिनियम, 2026 — PIB, विधि एवं न्याय मंत्रालय: https://www.pib.gov.in/PressReleasePage.aspx?PRID=2349050 और FAQ https://www.pib.gov.in/PressNoteDetails.aspx?NoteId=161090&ModuleId=4&reg=3&lang=1'
NIOS16 = 'NIOS सामाजिक विज्ञान (213), पाठ 16 — https://digital.nios.ac.in/content/213en/Lesson-16.pdf'

ARTS = [  # (article, hindi gist, official English heading (evidence), level)
    ('1', 'संघ का नाम और राज्यक्षेत्र ("इंडिया, अर्थात् भारत, राज्यों का संघ")', 'Name and territory of the Union.', 'b'),
    ('3', 'नए राज्यों का निर्माण, सीमाओं या नामों में बदलाव', 'Formation of new States and alteration of areas, boundaries or names of existing States.', 'i'),
    ('5', 'संविधान के प्रारंभ पर नागरिकता', 'Citizenship at the commencement of the Constitution.', 'i'),
    ('11', 'नागरिकता पर क़ानून बनाने का अधिकार संसद को', 'Parliament to regulate the right of citizenship by law.', 'i'),
    ('13', 'मौलिक अधिकारों से असंगत क़ानून शून्य', 'Laws inconsistent with or in derogation of the fundamental rights.', 'i'),
    ('14', 'विधि के समक्ष समता', 'Equality before law.', 'b'),
    ('15', 'धर्म, मूलवंश, जाति, लिंग या जन्मस्थान के आधार पर भेदभाव का निषेध', 'Prohibition of discrimination on grounds of religion, race, caste, sex or place of birth.', 'b'),
    ('16', 'सरकारी नौकरियों में अवसर की समानता', 'Equality of opportunity in matters of public employment.', 'b'),
    ('17', 'अस्पृश्यता (छुआछूत) का अंत', 'Abolition of Untouchability.', 'b'),
    ('18', 'उपाधियों का अंत', 'Abolition of titles.', 'b'),
    ('19', 'वाक्-स्वतंत्रता आदि कुछ अधिकारों का संरक्षण', 'Protection of certain rights regarding freedom of speech, etc.', 'b'),
    ('20', 'अपराधों के लिए दोषसिद्धि के संबंध में संरक्षण', 'Protection in respect of conviction for offences.', 'i'),
    ('21', 'प्राण और दैहिक स्वतंत्रता का संरक्षण', 'Protection of life and personal liberty.', 'b'),
    ('21A', 'शिक्षा का अधिकार', 'Right to education.', 'b'),
    ('22', 'कुछ दशाओं में गिरफ़्तारी और निरोध से संरक्षण', 'Protection against arrest and detention in certain cases.', 'i'),
    ('23', 'मानव तस्करी और बलात् श्रम का निषेध', 'Prohibition of traffic in human beings and forced labour.', 'i'),
    ('24', 'कारख़ानों आदि में बच्चों के नियोजन का निषेध', 'Prohibition of employment of children in factories, etc.', 'i'),
    ('25', 'अंतःकरण की और धर्म को मानने, आचरण व प्रचार की स्वतंत्रता', 'Freedom of conscience and free profession, practice and propagation of religion.', 'i'),
    ('29', 'अल्पसंख्यकों के हितों का संरक्षण', 'Protection of interests of minorities.', 'i'),
    ('30', 'अल्पसंख्यकों को शिक्षा संस्थान स्थापित करने का अधिकार', 'Right of minorities to establish and administer educational institutions.', 'i'),
    ('32', 'मौलिक अधिकार लागू कराने के उपचार (संवैधानिक उपचारों का अधिकार)', 'Remedies for enforcement of rights conferred by this Part.', 'b'),
    ('39A', 'समान न्याय और निःशुल्क विधिक सहायता', 'Equal justice and free legal aid.', 'i'),
    ('40', 'ग्राम पंचायतों का संगठन', 'Organisation of village panchayats.', 'b'),
    ('44', 'नागरिकों के लिए समान सिविल संहिता', 'Uniform civil code for the citizens.', 'i'),
    ('45', '6 वर्ष से कम आयु के बच्चों की देखभाल और शिक्षा', 'Provision for early childhood care and education to children below the age of six years.', 'i'),
    ('48A', 'पर्यावरण का संरक्षण तथा वन और वन्यजीवों की रक्षा', 'Protection and improvement of environment and safeguarding of forests and wild life.', 'i'),
    ('50', 'कार्यपालिका से न्यायपालिका का पृथक्करण', 'Separation of judiciary from executive.', 'i'),
    ('51', 'अंतरराष्ट्रीय शांति और सुरक्षा की अभिवृद्धि', 'Promotion of international peace and security.', 'i'),
    ('51A', 'मौलिक कर्तव्य', 'Fundamental duties.', 'b'),
    ('52', 'भारत का राष्ट्रपति', 'The President of India.', 'b'),
    ('53', 'संघ की कार्यपालिका शक्ति (राष्ट्रपति में निहित)', 'Executive power of the Union.', 'i'),
    ('54', 'राष्ट्रपति का निर्वाचन', 'Election of President.', 'i'),
    ('61', 'राष्ट्रपति पर महाभियोग की प्रक्रिया', 'Procedure for impeachment of the President.', 'i'),
    ('63', 'भारत का उपराष्ट्रपति', 'The Vice-President of India.', 'b'),
    ('72', 'राष्ट्रपति की क्षमादान आदि की शक्ति', 'Power of President to grant pardons, etc., and to suspend, remit or commute sentences in certain cases.', 'i'),
    ('74', 'राष्ट्रपति को सहायता और सलाह देने के लिए मंत्रिपरिषद', 'Council of Ministers to aid and advise President.', 'i'),
    ('76', 'भारत का महान्यायवादी (अटॉर्नी जनरल)', 'Attorney-General for India.', 'i'),
    ('79', 'संसद का गठन', 'Constitution of Parliament.', 'i'),
    ('80', 'राज्यसभा की संरचना', 'Composition of the Council of States.', 'i'),
    ('81', 'लोकसभा की संरचना', 'Composition of the House of the People.', 'i'),
    ('108', 'कुछ दशाओं में दोनों सदनों की संयुक्त बैठक', 'Joint sitting of both Houses in certain cases.', 'i'),
    ('110', '"धन विधेयक" की परिभाषा', 'Definition of “Money Bills”.', 'i'),
    ('112', 'वार्षिक वित्तीय विवरण (बजट)', 'Annual financial statement.', 'b'),
    ('123', 'संसद के विश्रांति काल में राष्ट्रपति की अध्यादेश जारी करने की शक्ति', 'Power of President to promulgate Ordinances during recess of Parliament.', 'i'),
    ('124', 'सर्वोच्च न्यायालय की स्थापना और गठन', 'Establishment and constitution ofthe Supreme Court.', 'b'),
    ('143', 'राष्ट्रपति की सर्वोच्च न्यायालय से परामर्श की शक्ति', 'Power of the President to consult the Supreme Court.', 'a'),
    ('148', 'भारत का नियंत्रक-महालेखापरीक्षक (CAG)', 'Comptroller and Auditor-General of India.', 'b'),
    ('153', 'राज्यों के राज्यपाल', 'Governors of States.', 'i'),
    ('155', 'राज्यपाल की नियुक्ति', 'Appointment of Governor.', 'i'),
    ('165', 'राज्य का महाधिवक्ता', 'Advocate-General for the State.', 'a'),
    ('169', 'राज्यों में विधान परिषदों का उत्सादन या सृजन', 'Abolition or creation of Legislative Councils in States.', 'a'),
    ('214', 'राज्यों के लिए उच्च न्यायालय', 'High Courts for States.', 'i'),
    ('226', 'उच्च न्यायालय की रिट जारी करने की शक्ति', 'Power of High Courts to issue certain writs.', 'i'),
    ('243B', 'पंचायतों का गठन', 'Constitution of Panchayats.', 'a'),
    ('263', 'अंतरराज्यीय परिषद', 'Provisions with respect to an inter-State Council.', 'a'),
    ('265', 'विधि के प्राधिकार के बिना कोई कर नहीं', 'Taxes not to be imposed save by authority of law.', 'a'),
    ('266', 'भारत और राज्यों की संचित निधि और लोक लेखे', 'Consolidated Funds and public accounts of India and of the States.', 'a'),
    ('267', 'आकस्मिकता निधि', 'Contingency Fund.', 'a'),
    ('280', 'वित्त आयोग', 'Finance Commission.', 'i'),
    ('300A', 'विधि के प्राधिकार के बिना किसी को संपत्ति से वंचित नहीं किया जाएगा', 'Persons not to be deprived of property save by authority of law.', 'i'),
    ('312', 'अखिल भारतीय सेवाएँ', 'All-India services.', 'a'),
    ('315', 'संघ और राज्यों के लिए लोक सेवा आयोग', 'Public Service Commissions for the Union and for the States.', 'i'),
    ('324', 'चुनावों का अधीक्षण, निदेशन और नियंत्रण निर्वाचन आयोग में', 'Superintendence, direction and control of elections to be vested in an Election Commission.', 'b'),
    ('326', 'लोकसभा और विधानसभाओं के चुनाव वयस्क मताधिकार पर', 'Elections to the House of the People and to the Legislative Assemblies of States to be on the basis of adult suffrage.', 'i'),
    ('330', 'लोकसभा में अनुसूचित जाति/जनजाति के लिए स्थानों का आरक्षण', 'Reservation of seats for Scheduled Castes and Scheduled Tribes in the House of the People.', 'a'),
    ('338', 'राष्ट्रीय अनुसूचित जाति आयोग', 'National Commission for Scheduled Castes.', 'a'),
    ('343', 'संघ की राजभाषा', 'Official language of the Union.', 'i'),
    ('350A', 'प्राथमिक स्तर पर मातृभाषा में शिक्षा की सुविधा', 'Facilities for instruction in mother-tongue at primary stage.', 'a'),
    ('351', 'हिंदी भाषा के विकास के लिए निदेश', 'Directive for development of the Hindi language.', 'a'),
    ('352', 'आपात की उद्घोषणा (राष्ट्रीय आपातकाल)', 'Proclamation of Emergency.', 'b'),
    ('356', 'राज्यों में संवैधानिक तंत्र विफल होने पर उपबंध (राष्ट्रपति शासन)', 'Provisions in case of failure of constitutional machinery in States.', 'b'),
    ('360', 'वित्तीय आपात के बारे में उपबंध', 'Provisions as to financial emergency.', 'b'),
    ('361', 'राष्ट्रपति और राज्यपालों का संरक्षण', 'Protection of President and Governors and Rajpramukhs.', 'a'),
    ('368', 'संविधान संशोधन की संसद की शक्ति और प्रक्रिया', 'Power of Parliament to amend the Constitution and procedure therefor.', 'b'),
    ('370', 'जम्मू-कश्मीर राज्य के बारे में अस्थायी उपबंध', 'Temporary provisions with respect to the State of Jammu and Kashmir.', 'i'),
]

PARTS = [('I', 'संघ और उसका राज्यक्षेत्र', 'THE UNION AND ITS TERRITORY'), ('II', 'नागरिकता', 'CITIZENSHIP'), ('III', 'मौलिक अधिकार', 'FUNDAMENTAL RIGHTS'),
         ('IV', 'राज्य के नीति-निदेशक तत्व', 'DIRECTIVE PRINCIPLES OF STATE POLICY'), ('IVA', 'मौलिक कर्तव्य', 'FUNDAMENTAL DUTIES'), ('V', 'संघ', 'THE UNION'),
         ('VI', 'राज्य', 'THE STATES'), ('VIII', 'संघ राज्यक्षेत्र', 'THE UNION TERRITORIES'), ('IX', 'पंचायतें', 'THE PANCHAYATS'), ('IXA', 'नगरपालिकाएँ', 'THE MUNICIPALITIES'),
         ('IXB', 'सहकारी समितियाँ', 'THE CO-OPERATIVE SOCIETIES'), ('X', 'अनुसूचित और जनजाति क्षेत्र', 'THE SCHEDULED AND TRIBAL AREAS'), ('XI', 'संघ और राज्यों के बीच संबंध', 'RELATIONS BETWEEN THE UNION AND THE STATES'),
         ('XII', 'वित्त, संपत्ति, संविदाएँ और वाद', 'FINANCE, PROPERTY, CONTRACTS AND SUITS'), ('XIII', 'भारत के राज्यक्षेत्र में व्यापार, वाणिज्य और समागम', 'TRADE, COMMERCE AND INTERCOURSE'),
         ('XIV', 'संघ और राज्यों के अधीन सेवाएँ', 'SERVICES UNDER THE UNION AND THE STATES'), ('XIVA', 'अधिकरण (ट्रिब्यूनल)', 'TRIBUNALS'), ('XV', 'निर्वाचन', 'ELECTIONS'),
         ('XVI', 'कुछ वर्गों के लिए विशेष उपबंध', 'SPECIAL PROVISIONS RELATING TO CERTAIN CLASSES'), ('XVII', 'राजभाषा', 'OFFICIAL LANGUAGE'), ('XVIII', 'आपात उपबंध', 'EMERGENCY PROVISIONS'),
         ('XIX', 'प्रकीर्ण', 'MISCELLANEOUS'), ('XX', 'संविधान का संशोधन', 'AMENDMENT OF THE CONSTITUTION'), ('XXI', 'अस्थायी, संक्रमणकालीन और विशेष उपबंध', 'TEMPORARY, TRANSITIONAL AND SPECIAL PROVISIONS'),
         ('XXII', 'संक्षिप्त नाम, प्रारंभ, हिंदी में प्राधिकृत पाठ और निरसन', 'SHORT TITLE, COMMENCEMENT, AUTHORITATIVE TEXT')]

SCHED = [(1, 'राज्यों और संघ राज्यक्षेत्रों के नाम व क्षेत्र', 'FIRST SCHEDULE'), (2, 'राष्ट्रपति, राज्यपाल, अध्यक्ष, न्यायाधीश, CAG आदि के वेतन-भत्ते संबंधी उपबंध', 'SECOND SCHEDULE'),
         (3, 'शपथ या प्रतिज्ञान के प्रारूप', 'THIRD SCHEDULE—Forms of Oaths or Affirmations.'), (4, 'राज्यसभा में स्थानों का आवंटन', 'FOURTH SCHEDULE—Allocation of seats in the Council of States.'),
         (5, 'अनुसूचित क्षेत्रों के प्रशासन और नियंत्रण संबंधी उपबंध', 'Provisions as to the Administration and Control of Scheduled Areas'), (6, 'कुछ राज्यों (असम, मेघालय, त्रिपुरा, मिज़ोरम) के जनजाति क्षेत्रों का प्रशासन', 'Provisions as to the Administration of Tribal Areas in the States of'),
         (7, 'संघ सूची, राज्य सूची और समवर्ती सूची', 'List I — Union List.'), (8, 'भाषाएँ', 'EIGHTH SCHEDULE—Languages.'), (9, 'कुछ अधिनियमों और विनियमों का विधिमान्यकरण', 'NINTH SCHEDULE—Validation of certain Acts and Regulations.'),
         (10, 'दल-बदल के आधार पर निरर्हता (दल-बदल विरोधी)', 'TENTH SCHEDULE—Provisions as to disqualification on ground of'), (11, 'पंचायतों की शक्तियाँ, प्राधिकार और उत्तरदायित्व', 'ELEVENTH SCHEDULE—Powers, authority and responsibilities of Panchayats.'),
         (12, 'नगरपालिकाओं की शक्तियाँ, प्राधिकार और उत्तरदायित्व', 'TWELFTH SCHEDULE—Powers, authority and responsibilities of')]


def build():
    decks = []
    lvl = {'b': 'beginner', 'i': 'intermediate', 'a': 'advanced'}
    pyq = json.load(open(os.path.join(os.path.dirname(__file__), '..', 'pyq_freq.json')))['items']['constitution_articles_top40']
    for L in ['b', 'i', 'a']:
        d = Deck(f'polity-articles-{lvl[L]}', 'polity', f'संविधान के प्रमुख अनुच्छेद ({ {"b": "मूल", "i": "आगे के", "a": "उन्नत"}[L] })', f'Key constitutional articles ({lvl[L]})',
                 lvl[L], ALL, 'अनुच्छेद वाले ~400 PYQ (अनु. 21, 19, 32, 14 सबसे ज़्यादा) — राजव्यवस्था की रीढ़।', {'b': 5, 'i': 4, 'a': 2}[L], 'flash', COI)
        for a, hi, en, l in ARTS:
            if l != L: continue
            d.card(f'अनुच्छेद {a} किस बारे में है?', hi, f'Article {a} deals with?', en.rstrip('.'), tags=['अनुच्छेद', f'pyq-mentions-{pyq.get(a, 0)}'], evidence=en)
            if L == 'b':
                d.card(f'{hi} — कौन-सा अनुच्छेद?', f'अनुच्छेद {a}', f'Which article: {en.rstrip(".")}?', f'Article {a}', tags=['अनुच्छेद', 'उलटा'], evidence=en)
        decks.append(d)

    d = Deck('polity-parts', 'polity', 'संविधान के भाग (Parts)', 'Parts of the Constitution', 'intermediate', ALL,
             '"संविधान के किस भाग में…" वाले ~190 PYQ; भाग III, IV, IVA, IX सबसे ज़्यादा पूछे जाते हैं।', 4, 'table', COI)
    for p, hi, en in PARTS:
        d.card(f'भाग {p} का विषय', hi, f'Part {p} deals with', en.title(), tags=['भाग'], evidence=en)
    d.card('भाग VII की स्थिति', 'हटा दिया गया (संविधान के वर्तमान पाठ में भाग VII नहीं है)', 'Status of Part VII', 'Omitted (not in the current text)', tags=['भाग'], calc={'fn': 'coi_part_absent', 'args': ['VII']})
    d.card('वर्तमान संविधान में कुल कितने भाग (शीर्षक) हैं? (I–XXII, जिनमें IVA, IXA, IXB, XIVA जुड़े और VII हटा)', str(len(PARTS)), 'How many Parts in the current text?', str(len(PARTS)),
           tags=['भाग'], calc={'fn': 'coi_part_count'}, changeable=True)
    decks.append(d)

    d = Deck('polity-schedules', 'polity', 'संविधान की 12 अनुसूचियाँ', 'The 12 Schedules', 'beginner', ALL,
             'अनुसूची वाले ~125 PYQ; 8वीं (भाषाएँ), 10वीं (दल-बदल), 11वीं (पंचायत) और 7वीं (सूचियाँ) सबसे आगे।', 5, 'table', COI)
    for n, hi, ev in SCHED:
        d.card(f'{n}वीं अनुसूची का विषय', hi, f'Schedule {n} deals with', ev.split('—')[-1].rstrip('.') if '—' in ev else ev, tags=['अनुसूची'], evidence=ev)
    d.card('संविधान में कुल कितनी अनुसूचियाँ हैं?', '12', 'How many Schedules?', '12', tags=['अनुसूची'], evidence='TWELFTH SCHEDULE', changeable=True)
    d.card('आठवीं अनुसूची में कुल कितनी भाषाएँ हैं?', '22', 'Languages in the Eighth Schedule', '22', tags=['अनुसूची', '8वीं'], calc={'fn': 'coi_eighth_count'}, changeable=True)
    d.card('आठवीं अनुसूची में बिहार से जुड़ी भाषा जो 92वें संशोधन (2003) से जुड़ी', 'मैथिली (बोडो, डोगरी, संथाली के साथ)', 'Bihar-related language added by 92nd Amendment', 'Maithili (with Bodo, Dogri, Santhali)',
           tags=['अनुसूची', '8वीं', 'बिहार'], evidence='Ninety-second Amendment) Act, 2003')
    decks.append(d)

    d = Deck('polity-amendments', 'polity', 'प्रमुख संविधान संशोधन', 'Major constitutional amendments', 'intermediate', ALL,
             'संशोधन वाले ~240 PYQ: 42वाँ (33 बार), 44वाँ (19), 73वाँ, 74वाँ, 52वाँ, 86वाँ सबसे ज़्यादा।', 4, 'flash', COI)
    for n, yr, hi, ev in [
        ('पहला', '1951', 'संविधान का पहला संशोधन (नौवीं अनुसूची जोड़ी गई)', 'First Amendment) Act, 1951'),
        ('7वाँ', '1956', 'राज्यों का पुनर्गठन; भाग VII (पार्ट-B राज्य) हटाया गया', 'Seventh Amendment) Act, 1956'),
        ('42वाँ', '1976', 'प्रस्तावना में "समाजवादी", "पंथनिरपेक्ष" और "अखंडता" जोड़े; मौलिक कर्तव्य (अनु. 51A) जोड़े', 'Forty-second Amendment) Act, 1976'),
        ('44वाँ', '1978', 'संपत्ति का अधिकार मौलिक अधिकारों से हटाया (अब अनु. 300A में विधिक अधिकार)', 'Forty-fourth Amendment) Act, 1978'),
        ('52वाँ', '1985', 'दसवीं अनुसूची (दल-बदल विरोधी उपबंध) जोड़ी', 'Fifty-second Amendment) Act, 1985'),
        ('61वाँ', '1988', 'मतदान की आयु 21 से घटाकर 18 वर्ष', 'Sixty-first Amendment) Act, 1988'),
        ('73वाँ', '1992', 'पंचायती राज — भाग IX और ग्यारहवीं अनुसूची', 'Seventy-third Amendment) Act, 1992'),
        ('74वाँ', '1992', 'नगरपालिकाएँ — भाग IXA और बारहवीं अनुसूची', 'Seventy-fourth Amendment) Act, 1992'),
        ('86वाँ', '2002', 'शिक्षा का अधिकार — अनुच्छेद 21A', 'Eighty-sixth Amendment) Act, 2002'),
        ('91वाँ', '2003', 'मंत्रिपरिषद का आकार लोकसभा सदस्यों के 15% तक सीमित', 'Ninety-first Amendment) Act, 2003'),
        ('92वाँ', '2003', 'आठवीं अनुसूची में बोडो, डोगरी, मैथिली, संथाली जोड़ी गईं', 'Ninety-second Amendment) Act, 2003'),
        ('97वाँ', '2011', 'सहकारी समितियाँ — भाग IXB', 'Ninety-seventh Amendment) Act, 2011'),
        ('101वाँ', '2016', 'वस्तु एवं सेवा कर (GST)', 'One Hundred and First Amendment) Act, 2016'),
        ('103वाँ', '2019', 'आर्थिक रूप से कमज़ोर वर्गों (EWS) के लिए आरक्षण का प्रावधान', 'One Hundred and Third Amendment) Act, 2019'),
        ('106वाँ', '2023', 'नारी शक्ति वंदन अधिनियम: लोकसभा/विधानसभा में महिलाओं के लिए एक-तिहाई आरक्षण (107वें संशोधन के अनुसार पहले परिसीमन के बाद प्रभावी)', 'One Hundred and Sixth Amendment) Act, 2023'),
    ]:
        d.card(f'{n} संविधान संशोधन — वर्ष और मुख्य बदलाव', f'{yr} — {hi}', tags=['संशोधन'], evidence=ev)
    d.card('107वाँ संविधान संशोधन — वर्ष और मुख्य बदलाव', '2026 — लोकसभा की अधिकतम सीमा 850 (815 + 35), विधानसभा की 650; 12 दिसंबर 2026 से लागू', tags=['संशोधन'], source=PIB107, changeable=True, checked_on='2026-12-22', evidence='The Act was also brought into force on 12 December 2026')
    decks.append(d)

    d = Deck('polity-numbers', 'polity', 'संविधान की ज़रूरी संख्याएँ (आयु, कार्यकाल, सदस्य)', 'Key constitutional numbers', 'beginner', ALL,
             'आयु-सीमा, कार्यकाल और सदस्य-संख्या के सीधे प्रश्न सिपाही और दारोगा दोनों में आते हैं।', 5, 'table', COI)
    for fh, bh, ev, ch in [
        ('राष्ट्रपति बनने की न्यूनतम आयु (अनु. 58)', '35 वर्ष', 'has completed the age of thirty-five years', False),
        ('राष्ट्रपति का कार्यकाल (अनु. 56)', '5 वर्ष', 'shall hold office for a term of five years', False),
        ('लोकसभा सदस्य की न्यूनतम आयु (अनु. 84)', '25 वर्ष', 'not less than twenty-five years of age', False),
        ('राज्यसभा सदस्य की न्यूनतम आयु (अनु. 84)', '30 वर्ष', 'not less than thirty years of age', False),
        ('सर्वोच्च न्यायालय के न्यायाधीश की सेवानिवृत्ति आयु (अनु. 124)', '65 वर्ष', 'attains the age of sixty-five years', False),
        ('उच्च न्यायालय के न्यायाधीश की सेवानिवृत्ति आयु (अनु. 217)', '62 वर्ष', 'sixty-two years', False),
        ('राष्ट्रपति द्वारा राज्यसभा में मनोनीत सदस्य (अनु. 80)', '12', 'twelve members to be nominated by the President', True),
        ('राज्यसभा में राज्यों/संघ राज्यक्षेत्रों के अधिकतम प्रतिनिधि (अनु. 80)', '238', 'not more than two hundred and thirty-eight representatives', True),
        ('लोकसभा में राज्यों से अधिकतम सदस्य (अनु. 81)', '815 (12 दिसंबर 2026 से, 107वाँ संशोधन; पहले 530)', 'Up to 815 members will come from States', True),
        ('लोकसभा में संघ राज्यक्षेत्रों से अधिकतम सदस्य (अनु. 81)', '35 (12 दिसंबर 2026 से, 107वाँ संशोधन; पहले 20)', 'up to 35 from Union Territories', True),
        ('मतदान की न्यूनतम आयु (अनु. 326)', '18 वर्ष', 'not less than 2[eighteen years]', False),
        ('धन विधेयक राज्यसभा कितने दिन में लौटाएगी? (अनु. 109)', '14 दिन', 'within a period of fourteen days', False),
        ('वित्त आयोग का गठन (अनु. 280)', 'हर पाँचवें वर्ष (या पहले, यदि राष्ट्रपति आवश्यक समझें); अध्यक्ष + 4 सदस्य', 'at the expiration of every fifth year', False),
        ('राष्ट्रीय आपात की उद्घोषणा को संसद की मंज़ूरी कितने समय में? (अनु. 352)', '1 महीने के भीतर, नहीं तो उद्घोषणा समाप्त', 'cease to operate at the expiration of one month', False),
        ('मंत्रिपरिषद का अधिकतम आकार (अनु. 75(1A))', 'लोकसभा की कुल सदस्य-संख्या का 15%', 'shall not exceed fifteen per cent', False),
        ('संविधान सभा ने संविधान किस तिथि को अंगीकृत किया? (उद्देशिका)', '26 नवंबर 1949', 'twenty-sixth day of November, 1949', False),
    ]:
        new = dict(source=PIB107, checked_on='2026-12-22') if '107वाँ' in bh else {}
        d.card(fh, bh, tags=['संख्या'], evidence=ev, changeable=ch, **new)
    decks.append(d)
    return [x.out() for x in decks]
