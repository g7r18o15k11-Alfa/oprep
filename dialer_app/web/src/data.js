/* डेटा: फ़ोन के कॉन्टैक्ट + साझा छात्र-सूची + पूछताछ + नोट/शेड्यूल; Google से मिलान; बैकअप। पर्दा ui.js में। */
import { callFile, callDraft } from './calls.js';
import { A, nb, kv, kvs, T, LG, key, dig, tel, prep, pretty, nameKey, iso, dhi, when, clk, day, rollN } from './lib.js';
import { makeLeads, students, score, ts as tsOf } from './more.js';
export { ts, heat, petT, sesT } from './more.js';

const CFG = window.ALFA_CFG || {}, API = 'https://sheets.googleapis.com/v4/spreadsheets/', DRV = 'https://www.googleapis.com/drive/v3/files', UPL = 'https://www.googleapis.com/upload/drive/v3/files';
export const G = {                                                       // पूरी स्थिति, एक जगह
  phone: [], calls: [], blocked: [], leads: [], fees: {}, info: {}, db: { note: {}, meta: {}, sch: {}, done: {} },
  people: [], by: new Map(), ph: {}, thumbs: {}, big: {}, loaded: 0, leadErr: '', leadAt: 0, back: kv('back', { on: 1, at: 0, err: '' }), redraw() { },
};
export let Y = null;
const U10 = s => dig(s).length;
const jget = (n, d) => { const s = A.storeGet(n); if (!s) return d; try { return JSON.parse(s); } catch (e) { return d; } };

// ================= तैयार संदेश =================
export const TPL = {
  tpl_m1: ['छूटी कॉल: क्लास में', 'Missed call: in class', 'नमस्ते, अभी क्लास में हूँ। थोड़ी देर में फ़ोन करता हूँ। ALFA Academy', 'Hello, I am in class right now. I will call you back shortly. ALFA Academy'],
  tpl_m2: ['छूटी कॉल: नई पूछताछ', 'Missed call: new enquiry', 'नमस्ते, ALFA Academy में संपर्क के लिए धन्यवाद। आप किस परीक्षा की तैयारी करना चाहते हैं?', 'Hello, thank you for contacting ALFA Academy. Which exam do you want to prepare for?'],
  tpl_m3: ['छूटी कॉल: काम पूछना', 'Missed call: ask purpose', 'नमस्ते, आपका फ़ोन छूट गया था। कृपया अपना नाम और काम लिख दीजिए।', 'Hello, I missed your call. Please share your name and how I can help.'],
  tpl_class: ['क्लास मोड का SMS', 'Class mode SMS', 'नमस्ते, अभी क्लास में हूँ। थोड़ी देर में फ़ोन करता हूँ। ALFA Academy', 'Hello, I am in class right now. I will call you back shortly. ALFA Academy'],
  tpl_bday: ['जन्मदिन की बधाई', 'Birthday greeting', 'जन्मदिन की हार्दिक शुभकामनाएँ! आपका चयन जल्द हो, यही कामना है। ALFA Academy', 'Happy birthday! Wishing you an early selection. ALFA Academy'],
  tpl_fee: ['फ़ीस की याद', 'Fee reminder', 'नमस्ते, इस महीने की फ़ीस बाकी है। कृपया जल्द जमा करें। ALFA Academy', 'Hello, this month\'s fee is due. Please pay soon. ALFA Academy'],
  tpl_addr: ['अकादमी का पता', 'Academy address', 'ALFA Academy, इंसान स्कूल कैंपस, किशनगंज, बिहार\nhttps://maps.app.goo.gl/XVSvKPErbnoGsCCP9', 'ALFA Academy, Insan School Campus, Kishanganj, Bihar\nhttps://maps.app.goo.gl/XVSvKPErbnoGsCCP9'],
  tpl_w1: ['स्वागत 1: नमस्ते और पता', 'Welcome 1: address', 'नमस्ते {नाम} जी 🙏 *ALFA Academy* में आपका स्वागत है!\nपता: इंसान स्कूल कैंपस, किशनगंज, बिहार\nhttps://maps.app.goo.gl/XVSvKPErbnoGsCCP9', 'Hello {नाम} 🙏 Welcome to *ALFA Academy*!\nAddress: Insan School Campus, Kishanganj, Bihar\nhttps://maps.app.goo.gl/XVSvKPErbnoGsCCP9'],
  tpl_w2: ['स्वागत 2: Instagram', 'Welcome 2: Instagram', 'हमारी तैयारी और चयन यहाँ देखिए:\nhttps://www.instagram.com/alfaacademykne/', 'See our training and selections here:\nhttps://www.instagram.com/alfaacademykne/'],
  tpl_w3: ['स्वागत 3: दो सवाल', 'Welcome 3: two questions', 'आप किस परीक्षा की तैयारी कर रहे हैं?\nऔर किस ज़िले से हैं?', 'Which exam are you preparing for?\nAnd which district are you from?'],
  tpl_meet: ['ग्रुप वीडियो कॉल', 'Group video call', 'नमस्ते, ALFA Academy की वीडियो कॉल का लिंक:\n{लिंक}', 'Hello, here is the ALFA Academy video call link:\n{लिंक}'],
};
export const tplOwn = () => kv('tplx', {});
export const tpl = k => (tplOwn()[k] || {})[LG.en ? 'en' : 'hi'] || TPL[k][LG.en ? 3 : 2];
// ---------- पसंदीदा लिंक: शुरू की सूची निजी config से (ग्रुप के invite repo में नहीं), फिर जो निदेशक बदलें ----------
const LINK0 = [['web', 'वेबसाइट', 'Website', 'https://www.alfaacademy.in/'], ['tgc', 'Telegram चैनल', 'Telegram channel', 'https://t.me/alfaacademykne'], ['yt', 'YouTube', 'YouTube', 'https://youtube.com/@alfakne'], ['ig', 'Instagram', 'Instagram', 'https://instagram.com/alfaacademykne'], ['fb', 'Facebook', 'Facebook', 'https://www.facebook.com/alfaacademykne'], ['map', 'अकादमी का नक्शा', 'Academy map', 'https://maps.app.goo.gl/XVSvKPErbnoGsCCP9']];
const uk = u => String(u).trim().replace(/^https?:\/\/(www\.)?/i, '').replace(/\/+$/, ''), sid = u => 's:' + uk(u);
// अकादमी और ऐप वाले लिंक बाहर की सूची से (निजी शीट, kaam_diary/chadhao.sh); पढ़ी न जा सके तो पिछली, वह भी न हो तो APK के साथ आई सूची
const NOSEND = /^https:\/\/([\w-]+\.)*(drive|docs|console|script|accounts|cloud)\.google\.com|^https:\/\/play\.google\.com\/console|^https:\/\/([\w-]+\.)*(github\.com|claude\.ai|wix\.com|razorpay\.com|firebase\.google\.com|oracle\.com)(\/|$)/i;
function shRows(a) {
  if (!Array.isArray(a) || !a[0] || a[0][0] !== 'grp') return null;
  const o = [], seen = new Set(); for (const r of a.slice(1, 201)) { const [g, gh, ge, n, e, u, nt, ne, lim] = r.map(x => String(x == null ? '' : x).trim()); if (!g || !n || !/^https:\/\/[^\s/]+\S*$/.test(u) || NOSEND.test(u) || seen.has(uk(u))) continue; seen.add(uk(u)); o.push({ g, gh, ge, id: sid(u), n, e, u, nt, ne, lim: lim === '1' }); }
  return o.length ? o : null;
}
const LSOC = ['अकादमी के ग्रुप और चैनल', 'Academy groups and channels'], LSITE = ['अकादमी की वेबसाइट', 'Academy website'];
let SH = null;
const linkD0 = () => (CFG.links || []).concat(LINK0);
const shared = () => SH || (SH = shRows(jget('lnk', null)) || shRows(CFG.shared) || shRows([['grp']].concat(linkD0().map(([id, n, e, u]) => { const w = id === 'web' || id === 'map'; return [w ? 'site' : 'soc', ...(w ? LSITE : LSOC), n, e, u]; }).sort((a, b) => (a[0] < b[0]) - (a[0] > b[0])))) || []);
let lkAt = 0;
/** सूची दोबारा पढ़ना: हर मिलान पर और भेजने का पन्ना खुलते ही। ख़ाली या टूटी सूची पिछली को नहीं मिटाती */
export async function linkPull(force) {
  if (!CFG.linksId || !linked() || force !== true && Date.now() - lkAt < 6e4) return; lkAt = Date.now();
  const a = ((await Y.http(API + encodeURIComponent(CFG.linksId) + '/values/A1:I300')) || {}).values, o = shRows(a); if (!o || JSON.stringify(o) === JSON.stringify(shared())) return;
  if (A.storePut('lnk', JSON.stringify(a))) { SH = o; G.redraw(); }
}
/** निदेशक के अपने लिंक (own) और बाहर की सूची में उनके बदलाव (ov: बदला नाम-पता, 0 = हटाया)। 1.2.2 तक पूरी सूची एक साथ 'links' में थी, उसे यहीं बाँटते हैं */
function linkX() {
  const x = kv('linkx', null); if (x) return x; const l = kv('links', null), o = { own: [], ov: {} }; if (!l) return o; const d0 = linkD0(), ids = new Set(d0.map(d => d[0]));
  for (const [id, n, e, u] of d0) { const z = l.find(q => q.id === id); if (!z) o.ov[sid(u)] = 0; else if (uk(z.u) !== uk(u) || z.n !== n && z.n !== e) o.ov[sid(u)] = { n: z.n, u: z.u }; }
  o.own = l.filter(z => !ids.has(z.id)); return o;
}
/** खुलने-बंद होने वाले समूह: पहले अकादमी के, फिर ऐप, आख़िर में अपने जोड़े */
export function linkGroups() {
  const x = linkX(), g = []; for (const r of shared()) { const o = x.ov[r.id]; if (o === 0) continue; let q = g.find(z => z.k === r.g); if (!q) g.push(q = { k: r.g, n: r.gh, e: r.ge, l: [] }); q.l.push(o ? Object.assign({}, r, { n: o.n, e: '', u: o.u }) : r); }
  g.sort((a, b) => (a.k === 'app') - (b.k === 'app')); return g.concat({ k: 'own', n: 'मेरे लिंक', e: 'My links', l: x.own });
}
export const links = () => linkGroups().flatMap(g => g.l);
export const linkHid = () => { const x = linkX(); return shared().filter(r => x.ov[r.id] === 0).length; };
export function linkBack() { const x = linkX(); for (const k in x.ov) if (x.ov[k] === 0) delete x.ov[k]; kvs('linkx', x); }
export const linkN = l => LG.en && l.e || l.n;
/** लिंक हो तो https जोड़ें; सादा संदेश जैसा लिखा वैसा */
export const linkU = s => { s = s.trim(); return /^[a-z][a-z0-9+.-]*:\/\//i.test(s) || !/^[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(s) ? s : 'https://' + s; };
export function linkPut(id, n, u) {
  const x = linkX(); n = n.trim(); u = linkU(u);
  if (/^s:/.test(id)) { const r = shared().find(z => z.id === id); if (r && r.u === u && (n === r.n || n === r.e)) delete x.ov[id]; else x.ov[id] = { n, u }; }
  else { const i = x.own.findIndex(z => z.id === id); if (i < 0) x.own.push({ id: id = 'l' + Date.now().toString(36), n, e: '', u }); else x.own[i] = { id, n, e: '', u }; }
  kvs('linkx', x); return id;
}
export function linkDel(id) { const x = linkX(); if (/^s:/.test(id)) x.ov[id] = 0; else x.own = x.own.filter(z => z.id !== id); kvs('linkx', x); }
export const linkNote = l => LG.en && l.ne || l.nt || '';
/** जो लिंक हर किसी के लिए नहीं (lim), उसकी शर्त संदेश में भी साथ जाए */
export const linkMsg = l => l.map(z => linkN(z) + (z.lim && linkNote(z) ? ' (' + linkNote(z) + ')' : '') + ':\n' + z.u).join('\n\n');
// ---------- छूटी कॉल के जवाब: तीन तैयार, बाकी अपने लिखे ----------
export const replies = () => ['tpl_m1', 'tpl_m2', 'tpl_m3'].map(k => ({ k, t: tpl(k) })).concat(kv('rpl', []).map(z => ({ k: z.id, t: z.t, own: 1 })));
export function replyPut(k, t) { t = t.trim(); if (TPL[k]) { tplSet(k, t); return k; } const l = kv('rpl', []), z = l.find(q => q.id === k); if (z) z.t = t; else l.push({ id: k = 'r' + Date.now().toString(36), t }); kvs('rpl', l); return k; }
export function replyDel(k) { if (TPL[k]) tplSet(k, ''); else kvs('rpl', kv('rpl', []).filter(z => z.id !== k)); }
/** किस छूटी कॉल का जवाब दे चुके: 10 अंक → समय; 60 दिन से पुराने हटते हैं */
export function replied(n) { const o = kv('rep', {}), t = Date.now(); for (const k in o) if (t - o[k] > 60 * 864e5) delete o[k]; o[key(n)] = t; kvs('rep', o); }
export const repAt = n => kv('rep', {})[key(n)] || 0;
export function tplPush() { for (const k in TPL) A.kvSet(k, tpl(k)); }      // कॉल का पॉपअप यही पढ़ता है
export function tplSet(k, v) { const o = tplOwn(), l = LG.en ? 'en' : 'hi'; o[k] = Object.assign({}, o[k], { [l]: v.trim() }); if (!v.trim() || v.trim() === TPL[k][LG.en ? 3 : 2]) delete o[k][l]; kvs('tplx', o); tplPush(); }

// ================= छात्र =================
export const ST = ['सक्रिय', 'पुराना', 'चयनित', 'छोड़ा'], STE = { 'सक्रिय': 'Active', 'पुराना': 'Old', 'चयनित': 'Selected', 'छोड़ा': 'Left' };
export const done = x => !!(x.roll || x._nr || (x._new && x.form_at));
export const active = x => !x.status || x.status === 'सक्रिय';
const short = s => String(s || '').replace('बिहार पुलिस ', '').replace('बिहार ', '');
/** बैच: शीट का मान वही रहता है (फ़िज़िकल/पढ़ाई/दोनों), पर्दे पर लिखित और कॉम्बो। खाना ख़ाली हो तो Excel वाले पुराने बैच से, वह भी साफ़ हो तभी; अंदाज़ा नहीं */
const BT = [['phy', 'फ़िज़िकल', 'Physical', /फ\u093c?िज\u093c?िकल|physical/i], ['wri', 'लिखित', 'Written', /लिखित|पढ\u093c?ाई|written|study/i], ['com', 'कॉम्बो', 'Combo', /कॉम्बो|दोनों|combo|both/i]], HG = /होम\s*गार्ड|home\s*guard/i;
export const BF = [...BT.map(b => b.slice(0, 3)), ['hg', 'होमगार्ड', 'Home Guard'], ['hos', 'हॉस्टल', 'Hostel']];
export function batch(x) {
  const own = String(x.batch || '').normalize('NFC').trim(), hit = s => BT.filter(b => b[3].test(s.normalize('NFD'))), a = hit(own), b = own ? a : hit(String(x.school_batch || ''));
  const k = b.length > 1 ? 'com' : b.length ? b[0][0] : HG.test(own) ? 'phy' : own ? 'x' : '';                  // Homeguard वाला बैच = फ़िज़िकल + लक्ष्य होमगार्ड
  return { k, own: k === 'x' ? own : '', hg: HG.test(x.target || '') || HG.test(own) || (!x.target && HG.test(x.school_batch || '')), hos: String(x.hostel || '').trim() === 'हाँ' };
}
export const batchT = (x, en = LG.en) => { const b = batch(x), z = BT.find(t => t[0] === b.k); return z ? z[en ? 2 : 1] : b.own; };
export const inBatch = (x, f) => { const b = batch(x); return f === 'hg' ? b.hg : f === 'hos' ? b.hos : f === 'no' ? !b.k : f[0] === '=' ? b.own === f.slice(1) : b.k === f; };
const examOf = x => short(x.target) || (batch(x).hg ? 'होमगार्ड' : '');
/** नाम के साथ का निशान: { t: बैच, hos }। अभिभावक पर उनके बच्चों का */
export const tagOf = (xs, en = LG.en) => ({ t: [...new Set(xs.map(x => batchT(x, en)).filter(Boolean))].join(', '), hos: xs.some(x => batch(x).hos) });
export const FORM = [
  ['छात्र', 'Student', [['name', 'छात्र का नाम', 'Student name', 1, 0, 1], ['father', 'पिता का नाम', "Father's name", 1, 0, 1], ['dob', 'जन्मतिथि', 'Date of birth', 1, 'date'], ['gender', 'लिंग', 'Gender', 1, ['पुरुष', 'महिला', 'अन्य']], ['cat', 'श्रेणी', 'Category', 1, ['Gen', 'OBC', 'EBC', 'SC', 'ST']], ['qual', 'योग्यता', 'Qualification', 1, ['10वीं', '12वीं', 'स्नातक']]]],
  ['संपर्क और पता', 'Contact and address', [['mobile', 'मोबाइल', 'Mobile', 1, 'tel'], ['pmobile', 'अभिभावक मोबाइल', 'Guardian mobile', 1, 'tel'], ['wa', 'WhatsApp नंबर', 'WhatsApp number', 0, 'tel'], ['gmail', 'ईमेल (Gmail)', 'Email (Gmail)', 0, 'email'], ['addr', 'पूरा पता', 'Full address', 1, 0, 1], ['dist', 'ज़िला', 'District', 1], ['pin', 'पिन कोड', 'PIN code', 1, 'pin']]],
  ['एडमिशन', 'Admission', [['target', 'लक्ष्य-परीक्षा', 'Target exam', 1, ['बिहार पुलिस सिपाही', 'बिहार पुलिस दरोगा', 'बिहार होमगार्ड', 'SSC GD', 'अग्निवीर', 'RRB NTPC', 'RRB Group-D', 'SSC CGL', 'SSC CHSL', 'SSC MTS', 'UP पुलिस', 'अन्य'], 1], ['batch', 'बैच', 'Batch', 1, ['फ़िज़िकल', 'पढ़ाई', 'दोनों']], ['hostel', 'हॉस्टल', 'Hostel', 1, ['हाँ', 'ना']], ['date', 'एडमिशन की तारीख़', 'Admission date', 1, 'date', 1]]],
];
export const FL = FORM.flatMap(g => g[2]), fl = k => { const f = FL.find(x => x[0] === k); return T(f[1], f[2]); };
const EN = { 'पुरुष': 'Male', 'महिला': 'Female', 'अन्य': 'Other', '10वीं': '10th', '12वीं': '12th', 'स्नातक': 'Graduate', 'फ़िज़िकल': 'Physical', 'पढ़ाई': 'Written', 'दोनों': 'Combo', 'हाँ': 'Yes', 'ना': 'No', 'बिहार पुलिस सिपाही': 'Bihar Police Constable', 'बिहार पुलिस दरोगा': 'Bihar Police SI', 'बिहार होमगार्ड': 'Bihar Home Guard', 'अग्निवीर': 'Agniveer', 'UP पुलिस': 'UP Police', 'सिपाही': 'Constable', 'दरोगा': 'SI', 'होमगार्ड': 'Home Guard' };
const HI = { 'पढ़ाई': 'लिखित', 'दोनों': 'कॉम्बो' };
export const val = (v, en = LG.en) => (en ? EN : HI)[v] || v || '';
export const missing = x => FL.filter(f => f[3] && !x[f[0]]).map(f => f[0]);
export const stuNum = x => tel(x.mobile) || tel(x.wa) || '';
export const guards = x => [...new Set([tel(x.pmobile), tel(x.pmobile2)].filter(n => n && n !== stuNum(x)))];
export const rs = n => n == null || n === '' ? '' : '₹' + (+n).toLocaleString('en-IN');
/** due null = अकादमी ऐप में शुरुआती बकाया अभी पक्का नहीं (खाना ख़ाली); उसे "जमा है" कभी न कहें */
export function feeT(x, en = LG.en) { const f = G.fees[x.key]; if (!f) return en ? 'Not entered' : 'दर्ज नहीं'; if (f.due == null) return en ? 'Dues not confirmed' : 'बकाया पक्का नहीं'; return +f.due > 0 ? '₹' + (+f.due).toLocaleString('en-IN') + (en ? ' due' : ' बाकी') : en ? 'Paid' : 'जमा है'; }
const rollT = (x, en) => x.roll || (done(x) ? en ? 'Pending' : 'लगना बाकी' : en ? 'Form pending' : 'फ़ॉर्म बाकी');
const word = (x, en) => active(x) ? en ? 'Student' : 'छात्र' : en ? STE[x.status] + ' student' : x.status + ' छात्र';
function stuInfo(x, en = LG.en) { const e = val(examOf(x), en); return word(x, en) + (e ? ', ' + e : ''); }
/** कॉल के पर्दे का खाना। बैच और हॉस्टल नाम के नीचे निशान में अलग दिखते हैं, इसलिए यहाँ केवल वही बैच वाली बात जो दर्ज नहीं */
function stuCard(x, en) { const e = val(examOf(x), en), b = batchT(x, en); return [[word(x, en), [b ? '' : en ? 'batch not entered' : 'बैच दर्ज नहीं', e || (b ? en ? 'exam not entered' : 'परीक्षा दर्ज नहीं' : '')].filter(Boolean).join(', ')], [en ? 'Roll number' : 'रोल नंबर', rollT(x, en)], [en ? 'Fees' : 'फ़ीस', feeT(x, en)]]; }

export const COL = { 'छात्र': '#7a1f5c', 'अभिभावक': '#17586f', 'सप्लायर': '#8a4b08', 'निजी': '#3d4a8a', 'नया छात्र': '#0f6b45' };
/** हाथ से "निजी" चुना नंबर: अकादमी की शीट में कभी नहीं, और यही पहचान सबसे ऊपर */
export const priv = p => p.nums.some(n => (G.db.meta[key(n)] || {}).kind === 'निजी');
/** फ़ोन के अपने नोट और नंबरों के लिए हल्की छलनी: केवल वही 12 अंक हटें जो आधार हों। पास में "आधार/Aadhaar/UID" लिखा हो, या जाँच-संख्या (vh) बैठे।
    रक़म, UTR, साल और विदेशी फ़ोन नंबर बचें; अंक कभी दो पंक्तियों के बीच न जुड़ें। शीट में जाने से पहले इसके ऊपर no12 की कड़ी छलनी अलग से चलती है */
const AD = '(?:आधार|aadha?a?r|adhaa?r|uid(?:ai)?)', AD1 = new RegExp(AD + '([^\\d]{0,24})$', 'i'), AD2 = new RegExp('^[^\\d\\n]{0,10}' + AD, 'i');
const MONEY = /फ़ीस|फीस|₹|रु|रुपय|रकम|रक़म|जमा|बाकी|किस्त|किश्त|utr|upi|rrn|ref|txn|trans|खाता|a\/c|fee|paid|due|फ़ोन|फोन|मोबाइल|नंबर दूसर|whatsapp|phone|mobile/i, PAYID = /(?:utr|upi|rrn|ref|txn|trans|लेनदेन|a\/c|खाता|account)[^\d\n]{0,14}$/i;
const SP = '[ \\t\\u00a0\\u200b-\\u200d\\ufeff.\\-\\u2010-\\u2015_/:|()*]', G12 = new RegExp('^(?:\\d{12}|\\d{4}' + SP + '{1,3}\\d{4}' + SP + '{1,3}\\d{4})(?!\\d)'), G1 = new RegExp('^\\d(?:' + SP + '{0,3}\\d){11}(?!\\d)');
const GULF = /^(?:971|966|974|965|968|973|977|880)/, GULF12 = /^9(?:71|66)5/;
export function noteClean(s, tel) {
  s = String(s || ''); const a = s.replace(/[०-९]/g, c => c.charCodeAt(0) - 0x966), { vh } = window.ALFASync; let o = '', i = 0;
  while (i < a.length) {
    const c = a[i]; if (c < '0' || c > '9' || (i && /\d/.test(a[i - 1]))) { o += s[i++]; continue; }
    const r = a.slice(i), m = (G12.exec(r) || G1.exec(r) || [''])[0], d = m.replace(/\D/g, ''); let cut = false;
    if (d) {
      const q = d.match(/\d{4}/g), split = m.length > 12 && /^\d{4}\D+\d{4}\D+\d{4}$/.test(m), b = a.slice(0, i), l = AD1.exec(b), ok = /^[2-9]/.test(d) && vh(d);
      const named = (l && !MONEY.test(l[1])) || AD2.test(a.slice(i + m.length)), whole = split || m.length === 12;
      const sums = split && (q.every(x => /(?:00|50)$/.test(x)) || q.every(x => /^(?:19|20)/.test(x))), phone = !split && (GULF12.test(d) || (tel && GULF.test(d)) || /^91[6-9]/.test(d) && !vh(d) || /^[6-9]\d{4}[ \-]?\d{5}(?!\d)/.test(m));
      cut = !sums && !(phone && !(named && ok)) && (named ? whole || ok : whole && ok && !PAYID.test(b) && a[i - 1] !== '+');
    }
    if (cut) { o += tel ? '' : T('[12 अंक हटाए]', '[12 digits removed]'); i += m.length; } else o += s[i++];
  }
  return o;
}
const KE = { 'छात्र': 'Student', 'नया छात्र': 'Enquiry', 'अभिभावक': 'Guardian', 'सप्लायर': 'Supplier', 'निजी': 'Personal' };
export const kindT = k => LG.en ? KE[k] || k : k;

// ================= सबको एक सूची में जोड़ना =================
/** व्यक्ति: { id, name, nums, kind, info, x: छात्र, of: किसका अभिभावक, lead, cid, s: खोज-रूप } */
export function build() {
  const by = new Map(), out = [], idx = [], add = (p, nums) => { p.nums = nums; if (priv(p)) { p.kind = 'निजी'; p.info = kindT(p.kind); p.tag = null; } p.id = key(nums[0]); p.s = prep(p.name); out.push(p); nums.forEach(n => { const k = key(n); if (k && !by.has(k)) by.set(k, p); }); return p; };
  const tags = xs => { const a = tagOf(xs, false); return { batch: a.t, batch_en: tagOf(xs, true).t, hostel: a.hos ? '1' : '' }; };
  const list = (Y ? Y.list : []).slice().sort((a, b) => active(b) - active(a) || rollN(b.roll) - rollN(a.roll));
  for (const x of list) {
    const n = stuNum(x); if (!n) continue;
    const nums = [n]; const w = tel(x.wa); if (w && w !== n) nums.push(w);
    add({ name: x.name, kind: 'छात्र', info: stuInfo(x), x, tag: tagOf([x]) }, nums);
    for (const m of nums) idx.push({ num: m, name: x.name, kind: 'छात्र', info: stuInfo(x, false), info_en: stuInfo(x, true), card: JSON.stringify(stuCard(x, false)), card_en: JSON.stringify(stuCard(x, true)), ...tags([x]), photo: G.ph[x.key] ? x.key : '', dob: active(x) ? (x.dob || '').slice(5) : '' });
  }
  const gs = new Map(); for (const x of list) for (const g of guards(x)) { if (!gs.has(g)) gs.set(g, []); gs.get(g).push(x); }
  for (const [g, xs] of gs) {
    if (by.has(g)) continue;                                           // वही नंबर किसी छात्र का भी है
    const ch = xs.some(active) ? xs.filter(active) : xs;
    const nm = xs.map(x => x.name).slice(0, 2).join(', '), c = G.phone.find(p => p.nums.some(n => key(n) === g));
    const p = add({ name: c ? c.name : nm + T(' के अभिभावक', "'s guardian"), kind: 'अभिभावक', info: T('अभिभावक, ' + nm, 'Guardian of ' + nm), of: xs, tag: tagOf(ch), cid: c && c.id, ph: c && c.ph }, [g]);
    const card = en => JSON.stringify([[en ? 'Guardian of' : 'अभिभावक', nm], ...stuCard(xs[0], en).slice(1)]);
    idx.push({ num: g, name: c ? p.name : nm + ' के अभिभावक', kind: 'अभिभावक', info: 'अभिभावक, ' + nm, info_en: 'Guardian of ' + nm, card: card(false), card_en: card(true), ...tags(ch), photo: '', dob: '' });
  }
  for (const l of leadList()) if (!by.has(l.num)) {
    const c = G.phone.find(p => p.nums.some(n => key(n) === l.num)), nm = (c && c.name) || l.name || (G.db.meta[l.num] || {}).name || pretty(l.num);
    add({ name: nm, kind: 'नया छात्र', info: T('नई पूछताछ', 'New enquiry') + (l.exam ? ', ' + val(l.exam) : '') + (l.who && l.who.length ? ', ' + l.who.map(whoT).join(' + ') : ''), lead: l, cid: c && c.id, ph: c && c.ph }, [l.num]); if (l.name && l.name !== nm) { const q = out[out.length - 1]; q.s = prep(nm + ' ' + l.name); if (!priv(q)) q.info += ', ' + l.name; }
    const cd = en => JSON.stringify([[en ? 'New enquiry' : 'नई पूछताछ', val(l.exam, en) || '—'], [en ? 'Source' : 'कहाँ से', l.src || (en ? 'Phone' : 'फ़ोन')]].concat(l.first ? [[en ? 'First contact' : 'पहली बात', dhi(iso(new Date(l.first)))]] : []));
    idx.push({ num: l.num, name: nm, kind: 'नया छात्र', info: 'नई पूछताछ' + (l.exam ? ', ' + l.exam : '') + (l.who && l.who.length ? ', ' + l.who.join(' + ') : ''), info_en: 'New enquiry' + (l.exam ? ', ' + val(l.exam, true) : '') + (l.who && l.who.length ? ', ' + l.who.join(' + ') : ''), card: cd(false), card_en: cd(true), photo: '', dob: '' });
  }
  for (const c of G.phone) {
    const o = c.nums.map(n => by.get(key(n))).find(Boolean); if (o) { if (!o.cid) { o.cid = c.id; o.ph = c.ph; } c.nums.forEach(n => { if (!by.has(key(n))) { by.set(key(n), o); o.nums.push(n); } }); continue; }
    if (!c.nums.length) continue;
    const m = c.nums.map(n => G.db.meta[key(n)]).find(z => z && z.kind) || {};
    add({ name: c.name || pretty(c.nums[0]), kind: m.kind || '', info: kindT(m.kind) || pretty(c.nums[0]), cid: c.id, ph: c.ph }, c.nums.slice());
  }
  for (const l of G.leads) if (l.shut) { const p = by.get(l.num); if (p && p.cid && !p.x && !p.of && !p.lead && !p.old && !priv(p)) p.old = l; }      // बंद पूछताछ फ़ोन में सहेजी हो तब भी उसका पूरा ब्योरा
  for (const o of idx) if ((G.db.meta[o.num] || {}).kind === 'निजी') Object.assign(o, { kind: 'निजी', info: 'निजी', info_en: 'Personal', card: '[]', card_en: '[]', batch: '', batch_en: '', hostel: '' });
  G.by = by;
  const cl = new Intl.Collator('hi'); G.people = out.sort((a, b) => cl.compare(a.name, b.name));
  const j = JSON.stringify(idx); if (j !== build.last) { build.last = j; nb('idxPut', j); }
}
export function who(num) {
  const k = key(num), p = G.by.get(k); if (p) return p;
  const m = G.db.meta[k] || {}, c = G.calls.find(z => key(z.n) === k && z.c), o = m.kind !== 'निजी' && G.leads.find(l => l.shut && l.num === k);
  if (o) return { id: k, name: o.name || m.name || pretty(num), nums: [num], kind: m.kind || '', info: T('पूछताछ, ', 'Enquiry, ') + leadStT(o.st), unk: 1, old: o, s: prep(o.name || '') };      // बंद पूछताछ: कॉल के पॉपअप में नई पूछताछ नहीं, पर छूने पर पूरा ब्योरा
  return { id: k, name: m.name || (c && c.c) || (k ? pretty(num) : T('छिपा हुआ नंबर', 'Hidden number')), nums: num ? [num] : [], kind: m.kind || '', info: kindT(m.kind) || T('सहेजा हुआ नहीं', 'Not saved'), unk: 1, s: prep(m.name || '') };
}
export const noteOf = p => { for (const n of p.nums) { const t = G.db.note[key(n)]; if (t) return t.txt; } return ''; };
/** 10 अंक की पहचान से कॉल लायक पूरा नंबर (+977…, 06456…) */
export function full(num) {
  const k = key(num); if (U10(num) > 10) return String(num);
  const p = G.by.get(k), l = [...(p ? p.nums : []), (G.db.sch[k] || {}).tel, (G.calls.find(c => key(c.n) === k) || {}).n].filter(n => n && key(n) === k);
  return l.sort((a, b) => U10(b) - U10(a))[0] || String(num);
}
export const favOf = p => p.nums.some(n => (G.db.meta[key(n)] || {}).fav);
export const schOf = p => { for (const n of p.nums) { const t = G.db.sch[key(n)]; if (t) return t.at; } return 0; };

export function readDb() {
  const d = JSON.parse(A.db()); if (d.err) return; const m = l => Object.fromEntries((l || []).map(r => [r.num, r]));
  G.db = { note: m(d.note), meta: m(d.meta), sch: m(d.sch), done: m(d.done) };
  for (const k in G.db.note) { const r = G.db.note[k], t = noteClean(r.txt); if (t !== r.txt) { A.noteSet(k, t); if (t) r.txt = t; else delete G.db.note[k]; } }    // कॉल के पॉपअप में लिखा नोट भी यहीं छनता है
}
export async function readPhone() { const r = await nb('contacts'); if (r.ok) G.phone = r.v; }
export async function readCalls() { const r = await nb('calls', 1500, String(Date.now() - 60 * 864e5)); if (r.ok) G.calls = r.v; }
export async function readBlocked() { const r = await nb('blocked'); if (r.ok) G.blocked = r.v.map(key); }
export async function reload(...k) {
  await Promise.all(k.map(x => ({ phone: readPhone, calls: readCalls, blocked: readBlocked, db: async () => readDb() })[x]())); G.info = JSON.parse(A.info()); build(); G.redraw();
}

// ================= फ़ोटो (असली छवि यहाँ, छोटी प्रति कॉल वाले हिस्से के लिए) =================
const PM = {};     // key → { up, mt: Drive पर कब बदली, fid: Drive की फ़ाइल }, ताकि हर मिलान पर पूरी तस्वीरें न पढ़नी पड़ें
const meta = v => ({ up: v.up || 0, mt: v.mt || '', fid: v.fid || '' });
const IDB = {
  open() { return this.db || (this.db = new Promise((ok, no) => { const r = indexedDB.open('alfa_dialer', 1); r.onupgradeneeded = () => r.result.createObjectStore('ph'); r.onsuccess = () => ok(r.result); r.onerror = () => { this.db = null; no(r.error); }; })); },
  async tx(m, f) { const d = await this.open(); return new Promise((ok, no) => { const t = d.transaction('ph', m), q = f(t.objectStore('ph')); t.oncomplete = () => ok(q.result); t.onerror = t.onabort = () => no(t.error); }); },
  get(k) { return this.tx('readonly', s => s.get(k)); }, put(k, v) { PM[k] = meta(v); return this.tx('readwrite', s => s.put(v, k)); }, keys() { return this.tx('readonly', s => s.getAllKeys()); }, del(k) { delete PM[k]; return this.tx('readwrite', s => s.delete(k)); },
};
export async function photoPut(k, src, up, more) { await IDB.put(k, Object.assign({ src, up, at: Date.now() }, more)); A.photoPut(k, src.split(',')[1]); G.ph[k] = Date.now(); if (up) soon(2500); build(); G.redraw(); }
export const photoUrl = x => x && G.ph[x.key] ? 'https://appassets.androidplatform.net/photo/' + x.key + '.jpg?v=' + G.ph[x.key] : '';
export const phK = p => p.cid + ':' + p.ph;
export async function thumb(p, big) { if (!p.ph || !p.cid) return; const m = big ? G.big : G.thumbs, k = phK(p); if (k in m) return; m[k] = ''; const r = await nb(big ? 'photoBig' : 'thumb', String(p.cid)); if (r.ok && r.v) { m[k] = r.v; G.redraw(); } }
/** तस्वीर बदली: पुरानी प्रति भूलें */
export const thumbDrop = (...c) => { for (const m of [G.thumbs, G.big]) for (const k in m) if (c.some(i => k.startsWith(i + ':'))) delete m[k]; };

// ================= Google =================
const TOK = { t: '', at: 0 };
const er = r => { const e = new Error(r.msg || r.code || ''); e.code = r.code || 'ERROR'; return e; };
async function gTok(ask) {
  if (TOK.t && Date.now() - TOK.at < 45 * 60e3) return TOK.t;
  const r = await nb('getToken', Y.st.email, !!ask); if (!r.ok) throw er(r); TOK.t = r.token; TOK.at = Date.now(); return TOK.t;
}
async function http(url, opt, again) {
  const t = await gTok(false); let r;
  try { r = await fetch(url, Object.assign({}, opt, { cache: 'no-store', headers: Object.assign({}, opt && opt.headers, { Authorization: 'Bearer ' + t }) })); } catch (e) { return { status: 0 }; }
  if (r.status === 401 && !again) { A.clearToken(t); TOK.t = ''; return http(url, opt, true); }
  let json = null; try { json = await r.json(); } catch (e) { } return { status: r.status, json };
}
export const linked = () => !!(Y.st.email && Y.st.linked);
export function why(e) {
  const c = String(e && e.code || '').replace('PHOTO:', ''), m = String(e && (e.message || e.msg) || '');
  if (c === 'OFFLINE' || /network|IOException/i.test(m)) return T('इंटरनेट नहीं है। जुड़ते ही अपने-आप मिल जाएगा।', 'No internet. It will sync once you are back online.');
  if (/UNREGISTERED_ON_API_CONSOLE|INVALID_CLIENT|unregistered/i.test(m)) return T('Google Cloud वाला कदम अभी पूरा नहीं हुआ, या उसमें Package name या SHA-1 अलग लिखा है।', 'The Google Cloud step is not complete, or its package name or SHA-1 differs.');
  if (c === 'NEED_CONSENT') return T('Google ने अनुमति दोबारा माँगी है।', 'Google needs your permission again.');
  if (c === 'CANCELLED') return T('खाता नहीं चुना गया या अनुमति नहीं दी गई।', 'No account chosen or permission not given.');
  if (c === 'AUTH' && /BadUsername|account/i.test(m)) return T('यह Google खाता इस फ़ोन में नहीं मिला। दूसरा खाता चुनिए।', 'This Google account is not on this phone. Choose another.');
  if (/disabled|has not been used|accessNotConfigured/i.test(m)) return T('Google Cloud में Sheets या Drive API चालू नहीं है।', 'Sheets or Drive API is not enabled in Google Cloud.');
  if (c === 'HTTP403' || c === 'HTTP404') return T('इस खाते को यह शीट खोलने की अनुमति नहीं है।', 'This account cannot open the sheet.');
  if (c === 'LEDGER') return T('नए रोल नंबर रुके हैं: ', 'New roll numbers are on hold: ') + m;
  return m || T('मिलान नहीं हो पाया। थोड़ी देर बाद फिर कीजिए।', 'Sync failed. Try again later.');
}
export function initSync() {
  const SAVE = { adms: 'adms' };
  Y = window.ALFASync({ sheetId: CFG.sheetId || '', http, load: (k, d) => Object.assign({}, d, jget('adm_' + k, {})), save: (k, v) => { if (!A.storePut(SAVE[k] || 'adm_' + k, JSON.stringify(v))) console.error('store ' + k); }, photo: IDB, moved: async (a, b) => { const p = await IDB.get(a); if (p && !G.ph[b]) await photoPut(b, p.src, 1); IDB.del(a); A.photoDel(a); delete G.ph[a]; } });
  Y.list = jget('adms', []); G.fees = jget('fees', {}); G.stu = (jget('stux', {}).s) || {}; if (CFG.leadsId) MX = makeLeads({ id: CFG.leadsId, http: Y.http, get: jget, put: lStore.put, clean: t => noteClean(t) }); leadsInit(); G.leads = leadAll();
  IDB.keys().then(ks => { ks.forEach(k => { G.ph[k] = 1; }); build(); G.redraw(); }).catch(() => { });
}
let tm = 0;
export function soon(ms = 1200) { clearTimeout(tm); if (Y && linked()) tm = setTimeout(() => sync().catch(() => { }), ms); }
/** पूरा मिलान: छात्र, फ़ोटो, फ़ीस, पूछताछ, रोजनामचा, बैकअप। एक हिस्सा रुके तो बाकी चलते हैं */
export async function sync(need) {
  if (Y.busy && need) try { await Y.busy; } catch (e) { }
  const p = Y.run(); G.redraw(); let r, err;
  try { r = await p; } catch (e) { err = e; }
  build(); G.redraw();
  if (!err || err.code !== 'OFFLINE') { for (const f of [pullPhotos, fees, leadsPull, callPull, chatPull, stuPull, diary, linkPull, backup]) try { await f(); } catch (e) { console.warn(f.name, e.code || '', e.message); } build(); G.redraw(); }
  if (err) throw err; return r;
}
/** नई और बदली हुई फ़ोटो। बदलने पर Drive की फ़ाइल वही रहती है, इसलिए उसका समय मिलाते हैं; अपनी चढ़ने को बाकी फ़ोटो नहीं छूते */
async function pullPhotos() {
  const l = Y.list.filter(x => x.photo); if (!l.length) return;
  let mt = {}; try { mt = await Y.photoTimes(); } catch (e) { console.warn('photoTimes', e.code || '', e.message); }
  for (const x of l) {
    const id = x.photo, m = mt[id] || '';
    if (G.ph[x.key] && !PM[x.key]) { const o = await IDB.get(x.key); if (o && !PM[x.key]) PM[x.key] = meta(o); }
    const p = PM[x.key]; if (p && (p.up || (m ? p.mt === m : !p.fid || p.fid === id))) continue;
    const r = await fetch(Y.photoUrl(id), { cache: 'no-store', headers: { Authorization: 'Bearer ' + await gTok(false) } }); if (!r.ok) continue;
    const b = await r.blob(), src = await new Promise(k => { const f = new FileReader(); f.onload = () => k(f.result); f.readAsDataURL(b); });
    if (PM[x.key] !== p || !Y.list.some(y => y.key === x.key)) continue;      // उतरते-उतरते यहीं नई खींची गई, या छात्र की key बदली
    await photoPut(x.key, src, 0, { mt: m, fid: id });
  }
}
async function tabs(id) { return ((await Y.http(API + encodeURIComponent(id) + '?fields=sheets.properties')).sheets || []).map(s => s.properties.title); }
/** फ़ीस केवल पढ़ी जाती है; हिसाब अकादमी ऐप रखता है (नियम §9)। टैब न हो तो "दर्ज नहीं" */
async function fees() {
  fees.t = await tabs(CFG.sheetId); if (!fees.t.includes('फ़ीस_सार')) return;
  const [a] = await Y.read(["'फ़ीस_सार'!A1:Z"]), h = (a[0] || []).map(s => s.trim()), i = n => h.indexOf(n), o = {};
  if (i('key') < 0 || i('बाकी') < 0) return;
  const g = (r, n) => String(i(n) < 0 || r[i(n)] == null ? '' : r[i(n)]).trim(), m = v => v === '' || isNaN(+v) ? null : +v;     // दाएँ के पाँच खाने अकादमी 1.0.6 से; न हों तो चुप
  // key_2: दाएँ के पाँच खाने इसी छात्र के हैं, इसका सबूत। न मिले तो केवल बाकी और तारीख़, ताकि किसी और की फ़ीस कभी न दिखे
  for (const r of a.slice(1)) if (r[i('key')]) o[r[i('key')]] = g(r, 'key_2') !== r[i('key')] ? { due: m(g(r, 'बाकी')), next: g(r, 'अगली तारीख़').slice(0, 10) } : { due: m(g(r, 'बाकी')), next: g(r, 'अगली तारीख़').slice(0, 10), mon: m(g(r, 'महीने की फ़ीस')), paid: m(g(r, 'कुल जमा')), last: m(g(r, 'आख़िरी जमा')), lastAt: g(r, 'आख़िरी तारीख़').slice(0, 10), plan: g(r, 'योजना') };
  G.fees = o; A.storePut('fees', JSON.stringify(o));
}

// ================= पूछताछ ("Alfa Leads" शीट, दोनों तरफ़) =================
/* पढ़ना-लिखना अकादमी ऐप वाली ही leads_core.js करती है (हूबहू वही फ़ाइल): केवल App_Actions में और केवल बदले खाने; बिना इंटरनेट कतार; दो फ़ोन की टक्कर सुलझी हुई।
   यहाँ केवल उसके औज़ार दिए जाते हैं। निजी नंबर कभी नहीं जाता। */
let LD = null, clkAt = 0, un = 0; const LS = { leads: [] }, p2 = n => String(n).padStart(2, '0');
const lStore = { run: () => '', get: (k, d) => jget(k, d), put: (k, v) => A.storePut(k, JSON.stringify(v)) };
const addD = (d, n) => { const t = new Date(String(d) + 'T00:00'); t.setDate(t.getDate() + n); return iso(t); };
/** शीट से पहले आधार की कड़ी छलनी; तारीख़-समय और नोट की [तारीख़] नहीं छूती */
const lWash = v => { v = String(v == null ? '' : v); if (/^\d\d\/\d\d\/\d{4}( \d\d:\d\d(:\d\d)?)?$/.test(v)) return v; const m = /^(\[[\d\/ :]+\] )?([\s\S]*)$/.exec(v); return (m[1] || '') + window.ALFASync.no12(m[2]); };
function leadsInit() {
  LD = window.ALFALeads(lStore, CFG, {}, T, Y, () => true, () => true, { addD }, { toString: () => iso() }, LS, JSON.stringify, p => p + Date.now().toString(36) + (++un).toString(36) + Math.floor(Math.random() * 46656).toString(36), lWash, () => window.ALFASync.ist(clkAt || Date.now()), p2, window.ALFASync, () => soon(1500));
  LS.leads = LD.mix([]).filter(l => l.ws);
}
const lNum = l => tel(l.num) || key(l.num), lAt = l => l.day ? +new Date(l.day + 'T' + (l.at || '00:00')) || 0 : 0;
export const stepOf = k => LD.step(k);
export const leadSts = () => LD.sts().map(([k]) => [k, LD.stT(k)]), leadStT = k => LD.stT(k), leadWait = () => LD.n;
// ---------- लीड का छोटा फ़ॉर्म: किसके लिए, उद्देश्य, ज़िला, नोट ----------
/* पहले इसी फ़ोन में (kv leadf), फिर उसी कतार से शीट में; इंटरनेट या खाता न हो तो pend रहता है और अगली बार जाता है */
export const LWHO = ['फ़िज़िकल', 'कोचिंग', 'कॉम्बो', 'हॉस्टल'], LAIM = ['होमगार्ड', 'सिपाही', 'दरोगा', 'SSC', 'अग्निवीर', 'रेलवे'], LZILA = ['किशनगंज', 'अररिया', 'पूर्णिया', 'कटिहार'];
export const whoT = w => LG.en ? { 'फ़िज़िकल': 'Physical', 'कोचिंग': 'Coaching', 'कॉम्बो': 'Combo', 'हॉस्टल': 'Hostel' }[w] || w : w;
const lf = () => kv('leadf', {});
/** '' = बन सकती है; वरना वजह */
export function leadNo(num) { const k = key(num), p = G.by.get(k); return !/^[6-9]\d{9}$/.test(k) ? T('10 अंक का सही मोबाइल नंबर लिखिए', 'Enter a correct 10-digit mobile number') : p && p.x ? p.x.name + T(' पहले से छात्र हैं, इनकी लीड नहीं बनेगी', ' is already a student, so no lead is made') : p && p.of || (Y ? Y.list : []).some(x => guards(x).some(g => key(g) === k)) ? T('यह नंबर एक छात्र के अभिभावक का है, इसलिए लीड नहीं बनेगी। नए बच्चे का अपना नंबर लिखिए।', "This number belongs to a student's guardian, so no lead is made. Enter the new child's own number.") : ''; }
export function leadForm(num) {
  const k = key(num), l = G.leads.find(z => z.num === k), f = lf()[k] || {}, m = G.db.meta[k] || {}, p = G.by.get(k), r = G.db.note[k] || {}, nt = /^(\d{1,2}) [^\s:]+: (.+)$/.exec(String(r.txt || '').split('\n')[0]);
  return { num: k, name: l && l.name || m.name || (p && p.cid ? p.name : ''), zila: l && l.zila && !noVal(l.zila) ? l.zila : f.zila || '', who: (f.who || []).slice(), aim: short(l && l.exam || f.aim), note: !l && nt && +nt[1] === new Date().getDate() && iso(new Date(r.at || 0)) === iso() ? nt[2].trim() : '', old: l ? 1 : 0 };      // कार्ड में अभी लिखा नोट दोबारा न लिखना पड़े
}
export function leadPut(f) {
  const k = key(f.num), c = s => window.ALFASync.no12(String(s || '').replace(/\s+/g, ' ').trim()), a = lf(), was = a[k] || {}, who = LWHO.filter(w => f.who.includes(w)), nw = who.join(', ');
  const line = [was.pend && was.line, nw && nw !== (was.who || []).join(', ') && 'किसके लिए: ' + nw, c(f.note)].filter(Boolean).join('; ');
  a[k] = { name: c(f.name), zila: c(f.zila), who, aim: c(f.aim), at: Date.now(), line, pend: 1 }; kvs('leadf', a);
  const st = kv('leadst', {}); if ((st[k] || {}).off) { delete st[k].off; kvs('leadst', st); }
  if ((G.db.meta[k] || {}).kind !== 'नया छात्र') A.metaSet(k, 'kind', 'नया छात्र'); if (a[k].name) A.metaSet(k, 'name', a[k].name);
  draftDel(k); readDb(); leadfPush(); G.leads = leadAll(); build(); G.redraw(); soon(1500);
}
/** शीट की कतार में: नई हो तो पंक्ति, पुरानी हो तो केवल बदले खाने। कतार तैयार न हो तो रुका रहता है, खोता नहीं */
function leadfPush() {
  if (!LD || !CFG.leadsId) return; const a = lf(), find = k => LS.leads.find(z => lNum(z) === k); let ch = 0;
  for (const k in a) {
    const f = a[k]; if (!f.pend || priv({ nums: [k] }) || stuNums().has(k)) continue; let l = find(k);
    if (!l) {
      const t = window.ALFASync.ist(f.at), ad = coLeads(new Set(), new Set()).some(z => z.num === k);
      LD.mix([{ id: 'lf' + k + f.at, num: k, name: f.name || k, want: f.aim, src: ad ? 'wa' : 'call', step: LD.step('Call kiya'), st: 'Call kiya', next: '', day: t.slice(0, 10), at: t.slice(11, 16), note: f.line }]);
      LS.leads = LD.mix([]).filter(z => z.ws); l = find(k); if (!l) continue; if (f.zila) LD.set(l, { zila: f.zila });
    } else { const c = {}; if (f.name) c.name = f.name; if (f.zila) c.zila = f.zila; if (f.aim) c.want = LD.exT(f.aim); if (f.line) c.note = f.line; if (l.st === 'Naya') c.st = 'Call kiya'; LD.set(l, c); }
    LS.leads = LS.leads.filter(z => z.ws); f.pend = 0; f.line = ''; ch = 1;
  }
  if (ch) { mxF = 1; kvs('leadf', a); }
}
/** जिन्हें कॉल के बाद "नया छात्र" चुना और जो अभी शीट में नहीं हैं */
function ownLeads(has, nums) {
  const st = kv('leadst', {}), F = lf(), o = [];
  for (const k in G.db.meta) { const m = G.db.meta[k], s = st[k] || {}; if (m.kind === 'नया छात्र' && !s.off && !has.has(k) && !nums.has(k) && /^[6-9]\d{9}$/.test(k)) o.push({ num: k, name: m.name || '', exam: (F[k] || {}).aim || '', zila: (F[k] || {}).zila || '', src: '', first: m.at || 0, called: 0, st: s.st || 'Call kiya', next: '', note: (F[k] || {}).line || '', own: 1 }); }
  if (o.length) for (const c of coLeads(has, nums)) { const l = o.find(z => z.num === c.num); if (l) Object.assign(l, { first: c.first, src: c.src, exam: l.exam || c.exam, ad: 1 }); }      // WhatsApp से आई थी, कॉल से नहीं
  return o;
}
const stuNums = () => { const s = new Set(); for (const x of Y ? Y.list : []) { s.add(stuNum(x)); s.add(tel(x.wa)); } return s; };
/** सब पूछताछ, बंद वाली भी (shut)। दाख़िला हो चुके बाहर */
export function leadAll() {
  if (!LD) return []; const nums = stuNums(), st = kv('leadst', {}), m = new Map();
  for (const l of LS.leads) { const n = lNum(l); if (!n || nums.has(n) || priv({ nums: [n] }) || (st[n] || {}).off) continue; m.set(n, { num: n, name: l.nn ? '' : l.name, exam: l.want, zila: l.zila, src: l.src, first: lAt(l), called: l.called ? Date.parse(l.called) || 0 : 0, st: l.st, next: l.fu || '', note: String(l.note || '').split(' ⏎ ').join(' '), ask: l.ask || '', ws: l.id }); }
  for (const l of ownLeads(m, nums)) m.set(l.num, l);
  for (const l of coLeads(m, nums)) if (!m.has(l.num)) m.set(l.num, l);
  const F = lf(); for (const l of m.values()) if (F[l.num] && F[l.num].who) l.who = F[l.num].who;
  return [...m.values()].map(l => Object.assign(l, { step: LD.step(l.st) })).map(l => Object.assign(l, { shut: l.step >= 5 ? 1 : 0 })).sort((a, b) => b.first - a.first);
}
export const leadList = () => leadAll().filter(l => !l.shut);
/** c = { st } या { next }: पहले फ़ोन में, फिर शीट में */
export function leadSet(num, c) {
  const l = LS.leads.find(z => lNum(z) === num); if (l) LD.set(l, c); else if (c.st) { if (G.leads.some(z => z.num === num && z.co)) { A.metaSet(num, 'kind', 'नया छात्र'); readDb(); } const s = kv('leadst', {}); s[num] = Object.assign({}, s[num], { st: c.st }); kvs('leadst', s); }
  LS.leads = LS.leads.filter(z => z.ws); G.leads = leadAll(); build(); G.redraw(); soon(1500);
}
// ---------- कॉल की लिखाई से मसौदा ("जाँचें") ----------
/* फ़ोन की रिकॉर्डिंग लिखी जाकर एक शीट में आती है। यहाँ वह केवल पढ़ी जाती है; पूरी लिखाई फ़ोन में नहीं रखी जाती, केवल निकले हुए खाने।
   Boss के छुए बिना लीड या शीट में कुछ नहीं जाता। निजी, छात्र और अभिभावक के नंबर छूट जाते हैं। */
let cAt = 0; let drM = null; const DR = () => drM || (drM = jget('cdr', {})), drPut = o => { drM = o; A.storePut('cdr', JSON.stringify(o)); };
async function callPull(full) {
  if (!CFG.callsId || Date.now() - cAt < 24e4 && !full) return; const C = jget('cdn', { n: 0, id: '' }), inc = !full && C.n > 1, from = inc ? C.n : 2, get = rs => Y.http(API + encodeURIComponent(CFG.callsId) + '/values:batchGet?majorDimension=ROWS&valueRenderOption=FORMATTED_VALUE&' + rs.map(r => 'ranges=' + r).join('&'));
  try {
    const v = ((await get(['D1:F1', 'D' + from + ':D'])).valueRanges || []).map(z => z.values || []), h = ((v[0] || [])[0] || []).map(z => String(z).trim()); if (h[0] !== 'File' || h[1] !== 'Transcript') throw Object.assign(new Error(), { code: 'CHEAD' });
    const f = (v[1] || []).map(r => String(r[0] || '')); if (inc && f[0] !== C.id) return callPull(1); cAt = Date.now();
    const lim = Date.now() - 7 * 864e5, dn = kv('cdone', {}), rows = f.map((z, i) => ({ r: from + i, z, c: i || !inc ? callFile(z) : null })).filter(x => x.c && x.c.at > lim && x.c.at > (dn[x.c.num] || 0)).slice(-60), dr = DR();
    for (let i = 0; i < rows.length; i += 20) { const b = rows.slice(i, i + 20), t = ((await get(b.map(x => 'E' + x.r))).valueRanges || []).map(z => ((z.values || [])[0] || [])[0] || ''); b.forEach((x, j) => { const d = callDraft(t[j]), o = dr[x.c.num] || {}, c = { at: x.c.at }; for (const k of ['name', 'zila', 'to', 'hos', 'want', 'note']) c[k] = d[k] || o[k] || ''; c.sg = Math.max(d.sg, o.sg || 0); c.note = noteClean(c.note); if (c.sg || c.name) dr[x.c.num] = c; }); }
    for (const k in dr) if (dr[k].at < Date.now() - 30 * 864e5) delete dr[k]; drPut(dr); if (f.length) A.storePut('cdn', JSON.stringify({ n: from + f.length - 1, id: f[f.length - 1] })); G.callErr = '';
  } catch (e) { if (['OFFLINE', 'NEED_CONSENT', 'AUTH', 'HTTP401'].includes(e.code)) throw e; G.callErr = /HTTP40[34]/.test(e.code) ? T('कॉल की लिखाई वाली शीट इस Google खाते से नहीं खुली।', 'The call transcript sheet did not open with this Google account.') : T('कॉल की लिखाई अभी नहीं पढ़ी जा सकी।', 'Call transcripts could not be read just now.'); }
}
export const callNow = async () => { cAt = 0; await callPull(); build(); G.redraw(); };
/** इस नंबर का मसौदा, अगर लीड में कुछ नया जोड़ता हो: जो लीड में पहले से है वह नहीं बदलता। q = कौन-से खाने कॉल से आए */
export function draftOf(num) {
  const d = DR()[num]; if (!d || priv({ nums: [num] }) || leadNo(num)) return null; const p = who(num); if (['सप्लायर', 'अभिभावक', 'छात्र'].includes(p.kind)) return null;
  const l = G.leads.find(z => z.num === num); if (l ? l.shut : d.sg < 3) return null; const f = leadForm(num), q = {}, w = [d.to, d.hos ? 'हॉस्टल' : ''].filter(Boolean);
  if (d.name && !f.name) { f.name = d.name; q.name = 1; } if (d.zila && !f.zila) { f.zila = d.zila; q.zila = 1; } if (d.want && !f.aim) { f.aim = short(d.want); q.aim = 1; } if (w.length && !f.who.length) { f.who = w; q.who = 1; } if (d.note) { f.note = [f.note, d.note].filter(Boolean).join('; '); q.note = 1; }
  return Object.keys(q).length ? Object.assign(f, { q, say: d.note, at: d.at, neu: l ? 0 : 1 }) : null;
}
export const drafts = () => Object.keys(DR()).map(draftOf).filter(Boolean).sort((a, b) => b.at - a.at);
export function draftDel(num) { const d = DR(); if (!d[num]) return; const n = kv('cdone', {}); n[num] = d[num].at; kvs('cdone', n); delete d[num]; drPut(d); }
export const leadJoin = (...n) => { LD.join(...n.filter(Boolean)); G.leads = leadAll(); };
/** 1.0.0 में स्थिति केवल इसी फ़ोन में थी: एक बार शीट में पहुँचाना, पर शीट में कोई आगे बढ़ा चुका हो तो नहीं */
function leadsOld() {
  const s = kv('leadst', {}); let ch = 0;
  for (const n in s) { const o = s[n], l = LS.leads.find(z => lNum(z) === n); if (!('step' in o)) continue; const to = ['', 'Call kiya', 'Demo aaya'][o.step] || ''; if (l) { if (to && l.step < LD.step(to) && !priv({ nums: [n] })) LD.set(l, { st: to }); } else if (to) o.st = to; delete o.step; delete o.adm; ch = 1; }
  if (ch) kvs('leadst', s);
}
async function leadsPull() {
  if (!CFG.leadsId) return; readDb();
  const q = lStore.get('ld_q', []), ok = q.filter(o => o.sent || !priv({ nums: [key(o.k)] })); if (ok.length !== q.length) { lStore.put('ld_q', ok); leadsInit(); }        // भेजने से पहले निजी चुना गया
  try {
    await LD.sync(1); LS.leads = LD.mix([]).filter(l => l.ws); if (LD.err) { G.leadErr = LD.err; return; }
    leadsOld(); leadfPush(); const has = new Set(LS.leads.map(lNum)), no12 = window.ALFASync.no12;
    const own = ownLeads(has, stuNums()).filter(l => Date.now() - l.first > 120e3 && !priv({ nums: [l.num] }));                                             // कॉल के बाद "निजी" चुनने का समय
    LD.mix(own.map(l => { const t = window.ALFASync.ist(l.first || Date.now()); return { id: 'dl' + l.num, num: l.num, name: no12(l.name) || l.num, want: l.exam || '', src: l.ad ? 'wa' : 'call', step: LD.step(l.st), st: l.st, next: '', day: t.slice(0, 10), at: t.slice(11, 16), note: l.note || '' }; }));
    LS.leads = LD.mix([]).filter(l => l.ws); const from = kv('diary0', 0) || Date.now();
    for (const l of LS.leads) { const n = lNum(l); if (l.step >= 5 || !n || priv({ nums: [n] })) continue; const c = G.calls.find(z => z.d > 0 && key(z.n) === n); if (c && c.at >= from && c.at > (l.called ? Date.parse(l.called) + 60e3 : 0)) { clkAt = c.at; try { LD.set(l, { call: 1 }); } finally { clkAt = 0; } } }      // फ़ोन हो चुका: लीड्स और अकादमी ऐप को भी पता चले
    if (LD.n) await LD.sync(1); LS.leads = LD.mix([]).filter(l => l.ws); G.leadErr = LD.err; G.leadAt = Date.now(); G.leads = leadAll();
  } catch (e) { G.leadErr = why(e); throw e; }
}

// ================= लीड का पूरा ब्योरा और WhatsApp की बातचीत; छात्र की रसीदें, हाज़िरी, अंक (more.js; केवल पढ़ना) =================
let MX = null, stuAt = 0, mxF = 0;
/** चैट में हैं, लीड्स की सूची में नहीं। छात्र, अभिभावक, निजी, पहचान चुने हुए, और विज्ञापन के बिना आए सहेजे कॉन्टैक्ट बाहर */
function coLeads(has, nums) {
  if (!MX) return []; const gd = new Set(), ph = new Set(), st = kv('leadst', {}); for (const x of Y ? Y.list : []) guards(x).forEach(g => gd.add(key(g))); for (const c of G.phone) c.nums.forEach(n => ph.add(key(n)));
  return MX.only().filter(o => !has.has(o.num) && !nums.has(o.num) && !gd.has(o.num) && !(st[o.num] || {}).off && ['', 'नया छात्र'].includes((G.db.meta[o.num] || {}).kind || '') && !(ph.has(o.num) && !o.ad)).map(o => ({ num: o.num, name: '', exam: o.exam, zila: '', src: o.src, first: o.first, called: 0, st: 'Naya', next: '', note: '', co: 1 }));
}
/** नंबर के बिना, केवल WhatsApp का नाम: कॉन्टैक्ट या कॉल में नहीं जुड़ते, केवल पूछताछ की सूची में */
export function leadNamed() { return !MX ? [] : MX.named().map(o => { const l = LS.leads.find(z => z.ws === 'ws:' + o.row || z.id === 'ws:' + o.row), st = (l && l.st !== 'Naya' ? l.st : '') || o.st || 'Naya', step = LD.step(st); return Object.assign(o, { st, step, shut: step >= 5 ? 1 : 0, exam: '', called: 0, next: '', note: '', nn: 1 }); }).sort((a, b) => b.first - a.first); }
/** नंबर वाली हो या केवल नाम वाली: लेवल उसी App_Actions पंक्ति में */
export function lvlSet(l, st) {
  if (!l.row) return leadSet(l.num, { st }); const o = LS.leads.find(z => z.id === 'ws:' + l.row) || { ws: l.row, st: l.st, fu: '', name: l.name, want: '', fc: 0 };
  mxF = 1; LD.set(o, { st }); LS.leads = LS.leads.filter(z => z.ws); G.redraw(); soon(1500);
}
export function leadNote(l, note) { const o = LS.leads.find(z => l.row ? z.id === 'ws:' + l.row : lNum(z) === l.num) || (l.row && { ws: l.row, st: l.st, fu: '', name: l.name, want: '', fc: 0 }); if (!o) return false; mxF = 1; LD.set(o, { note }); LS.leads = LS.leads.filter(z => z.ws); G.leads = leadAll(); build(); G.redraw(); soon(1500); return true; }
export const det = l => MX ? MX.det(l) : {}, leadCalls = l => MX ? MX.calls(l) : [], chatOf = p => MX && !priv(p) ? MX.chat(p.nums) : [], chatL = l => MX ? MX.chatL(l) : [], isAd = l => !!(MX && MX.ad(l)), chatFrom = () => MX ? MX.chatFrom() : 0, chatOn = () => !!(MX && MX.chatOn()), chatErr = () => MX ? MX.cerr || MX.err : '', hasLeads = () => !!MX, noVal = s => MX.none(s);
export const scoreOf = l => score(l, det(l));
/** सब नोट, नए ऊपर: शीट के और जो अभी भेजने बाकी हैं */
export function leadNotes(l) {
  const o = LS.leads.find(z => l.row ? z.id === 'ws:' + l.row : lNum(z) === l.num), a = [...new Set((det(l).nts || []).concat(o && o.nt || []))];
  return a.map((s, i) => { const m = /^\[([^\]]+)\]\s*([\s\S]*)$/.exec(s), t = (m ? m[2] : s).split(' ⏎ ').join('\n'); return { at: m ? tsOf(m[1]) : 0, w: m ? m[1] : '', t: noteClean(t), i }; }).sort((x, y) => y.at - x.at || y.i - x.i);
}
export async function chatPull(force) { if (!MX) return; const f = mxF, c = await MX.pull(force === true || !!f); if (c) { MX.flush(); G.leads = leadAll(); build(); G.redraw(); if (f) mxF = 0; } }
/** व्यक्ति खोलते ही ताज़ा; इंटरनेट न हो तो फ़ोन में रखा हुआ ही चलता है */
export const chatNow = () => { if (MX && linked()) chatPull(true).catch(() => { }); };
/** फ़ीस, हाज़िरी और ऐप_डेटा; हाज़िरी की पिछली 8000 पंक्तियाँ (बढ़ती जाती है), बाकी पूरे */
async function stuPull() {
  const t = fees.t || []; if (Date.now() - stuAt < 3e5 || !t.includes('ऐप_डेटा')) return; const old = jget('stux', {}), from = Math.max(2, (old.n || 0) - 8000), f = t.includes('फ़ीस'), h = t.includes('हाज़िरी');
  const rd = a => Y.read(["'ऐप_डेटा'!A1:F", f && "'फ़ीस'!A1:K", h && `'हाज़िरी'!A${a}:J`].filter(Boolean)); let r = await rd(from), fr = from; if (h && from > 2 && !r[r.length - 1].length) { fr = 2; r = await rd(2); }
  const doc = r.shift(), fee = f ? r.shift() : [[]], att = h ? r.shift() : [], n = fr - 1 + att.length, s = students(fee, [[]].concat(att), doc), lim = addD(iso(), -45);
  for (const k in s) { const x = s[k]; x.att = x.att.filter(a => a[0] >= lim); for (const z of x.nt) z[2] = noteClean(z[2]); }
  G.stu = s; stuAt = Date.now(); A.storePut('stux', JSON.stringify({ n, s }));
}
export const stuX = x => (G.stu || {})[x.key] || null;

// ================= रोजनामचा (नियम §9): केवल छात्र, अभिभावक और पूछताछ की कॉल =================
async function diary() {
  if (!(fees.t || []).includes('रोजनामचा')) return;                       // टैब अकादमी ऐप बनाता है; न हो तो चुप
  readDb();                                                             // पॉपअप में अभी चुना "निजी" और अभी लिखा नोट
  const from = kv('diary0', 0) || (kvs('diary0', Date.now()), Date.now()), sent = new Set(kv('diaryS', [])), ist = window.ALFASync.ist, C = ['id', 'समय', 'ऐप', 'प्रकार', 'key', 'नंबर', 'नाम', 'विवरण', 'रकम', 'अवधि', 'नोट', 'बदला'], ev = [];
  for (const c of G.calls) {
    const k = key(c.n), p = G.by.get(k); if (c.at < from || !p || !(p.x || p.of || p.lead) || priv(p) || priv({ nums: [k] })) continue;
    if (Date.now() - c.at < 120e3) continue;                             // कॉल के बाद का नोट लिखने का समय
    const id = 'call:' + k + ':' + Math.floor(c.at / 1000); if (sent.has(id)) continue;
    const s = p.x || (p.of && p.of[0]), nt = noteOf(p).split('\n')[0], nm = p.x ? p.x.name : p.of ? s.name + ' के अभिभावक' : p.lead.name;    // फ़ोन में रखा अपना नाम शीट में नहीं
    ev.push({ id, 'समय': ist(c.at), 'ऐप': 'डायलर', 'प्रकार': c.t === 2 ? 'कॉल की' : c.t === 1 ? 'कॉल आई' : 'छूटी कॉल', key: s ? s.key : '', 'नंबर': k, 'नाम': nm, 'विवरण': p.x ? 'छात्र' : p.of ? 'अभिभावक, ' + s.name : 'पूछताछ', 'अवधि': String(c.d || 0), 'नोट': nt });
  }
  for (const l of leadList()) { const id = 'lead:' + l.num; if (l.co || l.first < from || sent.has(id)) continue; ev.push({ id, 'समय': ist(l.first), 'ऐप': 'डायलर', 'प्रकार': 'नई पूछताछ', 'नंबर': l.num, 'नाम': l.name, 'विवरण': [l.exam, l.src].filter(Boolean).join(', ') }); }
  for (const e of ev) for (const c of ['नाम', 'विवरण', 'नोट']) e[c] = window.ALFASync.no12(e[c]);
  if (!ev.length) return;
  const [a] = await Y.read(["'रोजनामचा'!A1:Z"]), h = (a[0] || []).map(s => s.trim()); if (C.some(c => !h.includes(c))) return;
  const have = new Set(a.slice(1).map(r => r[h.indexOf('id')])), go = ev.filter(e => !have.has(e.id)).sort((x, y) => x['समय'] < y['समय'] ? -1 : 1);
  if (go.length) await Y.append('रोजनामचा', go.map(e => h.map(c => e[c] || '')), h.length);
  ev.forEach(e => sent.add(e.id)); kvs('diaryS', [...sent].slice(-3000));
}

// ================= बैकअप (केवल अपनी Drive) =================
const BN = 'ALFA फ़ोन बैकअप ';
export const backData = () => JSON.stringify({ app: 'ALFA फ़ोन', v: 1, at: new Date().toISOString(), phone: G.phone.map(c => ({ name: window.ALFASync.no12(c.name), nums: c.nums.map(n => /^\s*(\+|00)/.test(n) ? n : noteClean(n, true).trim()).filter(Boolean) })), note: Object.values(G.db.note), meta: Object.values(G.db.meta), sch: Object.values(G.db.sch), kv: Object.fromEntries(['look', 'lang', 'tplx', 'leadst', 'leadf', 'rules', 'meet', 'sim', 'links', 'linkx', 'rpl'].map(k => [k, A.kvGet(k)])) });
export async function backup(force) {
  readDb(); const b = G.back; if (!b.on || !linked()) return; if (!force && b.at && iso(new Date(b.at)) === iso()) return;
  if (!G.phone.length && !Object.keys(G.db.note).length) return;             // ख़ाली ऐप कभी पुराने बैकअप की जगह न ले
  try {
    const nm = BN + iso() + '.json', body = backData(), l = await backups(), old = l.find(f => f.name === nm);
    let dir = b.dir; if (!dir) { const q = "name='ALFA फ़ोन बैकअप' and mimeType='application/vnd.google-apps.folder' and trashed=false"; dir = (((await Y.http(DRV + '?spaces=drive&fields=files(id)&q=' + encodeURIComponent(q))).files || [])[0] || await Y.http(DRV + '?fields=id', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ name: 'ALFA फ़ोन बैकअप', mimeType: 'application/vnd.google-apps.folder' }) })).id; b.dir = dir; }
    const mp = m => ({ headers: { 'Content-Type': 'multipart/related; boundary=alfa_bk' }, body: `--alfa_bk\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${JSON.stringify(m)}\r\n--alfa_bk\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n${body}\r\n--alfa_bk--` });
    if (old) await Y.http(UPL + '/' + old.id + '?uploadType=multipart&fields=id', Object.assign({ method: 'PATCH' }, mp({}))); else await Y.http(UPL + '?uploadType=multipart&fields=id', Object.assign({ method: 'POST', once: 1 }, mp({ name: nm, parents: [dir] })));
    b.at = Date.now(); b.err = ''; b.n = G.phone.length;
  } catch (e) { b.err = why(e); if (e.code === 'HTTP404') b.dir = ''; kvs('back', b); throw e; }
  kvs('back', b); G.redraw();
}
export async function backups() { return ((await Y.http(DRV + '?spaces=drive&orderBy=name desc&pageSize=60&fields=files(id,name)&q=' + encodeURIComponent("name contains '" + BN.trim() + "' and mimeType!='application/vnd.google-apps.folder' and trashed=false"))).files || []); }
/** वापस लाना: जो फ़ोन में है वह नहीं बदलता, केवल जो नहीं है वह जुड़ता है */
export async function restore(id) {
  const j = await Y.http(DRV + '/' + id + '?alt=media'); if (!j || j.app !== 'ALFA फ़ोन') throw new Error(T('यह फ़ाइल इस ऐप का बैकअप नहीं है', 'Not a backup of this app'));
  const o = { c: 0, n: 0 }, have = new Set(G.phone.flatMap(p => p.nums.map(key))), add = (j.phone || []).filter(p => p.nums.length && !p.nums.some(n => have.has(key(n))));
  if (add.length) { const r = await nb('saveContacts', JSON.stringify(add), Y.st.email || ''); if (!r.ok) throw er(r); o.c = add.length; }
  for (const r of j.note || []) if (!G.db.note[r.num]) { A.noteSet(r.num, r.txt); o.n++; }
  for (const r of j.meta || []) if (!G.db.meta[r.num]) { if (r.kind) A.metaSet(r.num, 'kind', r.kind); if (r.name) A.metaSet(r.num, 'name', r.name); if (r.fav) A.metaSet(r.num, 'fav', '1'); }
  for (const r of j.sch || []) if (!G.db.sch[r.num] && r.at > Date.now()) A.schSet(r.tel || r.num, r.name, String(r.at));
  for (const k in j.kv || {}) if (j.kv[k] && !A.kvGet(k)) A.kvSet(k, j.kv[k]);
  tplPush(); await reload('phone', 'db'); return o;
}

// ================= खाता जोड़ना =================
export async function link(same) {
  let em = Y.st.email; if (!same || !em) { const p = await nb('pickAccount'); if (!p.ok) throw er(p); em = p.email; }
  const was = Y.st.email, wl = Y.st.linked; TOK.t = ''; Y.st.email = em;
  try { await gTok(true); await Y.pull(); } catch (e) { Y.st.email = was; Y.st.linked = was === em ? 0 : wl; TOK.t = ''; Y.saveSt(); throw e; }
  Y.st.linked = Date.now(); Y.st.err = ''; Y.st.code = ''; if (was !== em) Y.st.dir = ''; Y.saveSt(); return sync(true);
}

// ================= फ़ॉर्म सहेजना =================
/** all: पूरा फ़ॉर्म, जब f में केवल बदले हुए खाने हों */
export function check(f, all = f) {
  const S = window.ALFASync, bad = [];
  for (const [k, , , , ty] of FL) { const v = String(f[k] || '').trim(); if (!v) continue; if (ty === 'tel' && !S.tel(v)) bad.push(fl(k) + T(' (10 अंक)', ' (10 digits)')); else if (ty === 'pin' && !/^[1-9]\d{5}$/.test(v)) bad.push(fl(k) + T(' (6 अंक)', ' (6 digits)')); else if (ty === 'email' && !/^\S+@\S+\.\S+$/.test(v)) bad.push(fl(k)); else if (!ty && S.no12(v) !== v) bad.push(fl(k) + T(' (12 अंक का नंबर हटाइए)', ' (remove the 12-digit number)')); }
  if (f.dob) { const y = (Date.now() - Date.parse(f.dob)) / 31557600000; if (!(y >= 10 && y <= 60)) bad.push(fl('dob')); }
  if ((f.mobile || f.pmobile) && tel(all.mobile) && tel(all.mobile) === tel(all.pmobile)) bad.push(T('मोबाइल और अभिभावक का नंबर एक ही है', 'Student and guardian numbers are the same'));
  return bad;
}
/** same: undefined = पहले मिलान पूछो; key = उसी में; '' = अलग छात्र। लौटाता है { ask } या { x } */
export function saveForm(f, same) {
  const v = {}; for (const [k, , , , ty] of FL) v[k] = ty === 'tel' ? tel(f[k]) : String(f[k] || '').trim();
  if (f.key) { const x = Y.list.find(z => z.key === f.key); Y.fill(x, v, true); if (!done(x)) mark(x); Y.save(); return { x }; }
  let hits = []; if (same === undefined) { const m = window.ALFASync.match(v, Y.list); hits = m.same ? [m.same] : m.ask || []; if (hits.length) return { ask: hits }; }
  let x; if (same) { x = Y.list.find(z => z.key === same); Y.fill(x, v, true); if (!done(x)) mark(x); }
  else { x = Y.add(v); if (same === '') { const m = window.ALFASync.match(Object.assign({}, v), Y.list.filter(z => z !== x)); x._not = (m.same ? [m.same] : m.ask || []).map(h => h.key); x._sib = 1; } }
  Y.save(); return { x };
}
/** "बदलें" से: केवल बदले खाने। अधूरा फ़ॉर्म अधूरा ही रहे, रोल नंबर यहाँ से नहीं माँगा जाता */
export function stuEdit(x, ch) { const v = {}; for (const [k, , , , ty] of FL) if (k in ch) v[k] = ty === 'tel' ? tel(ch[k]) : ch[k]; Y.fill(x, v, true); Y.save(); if (done(x) && (v.mobile || v.pmobile || v.wa)) leadJoin(tel(x.mobile), tel(x.pmobile), tel(x.wa)); soon(); }
function mark(x) { x._nr = Date.now(); x.at = Date.now(); Y.fill(x, { form_at: window.ALFASync.ist(Date.now()), status: 'सक्रिय' }, true); }

// ================= Excel (फ़ोन पर ही) =================
export const XC = [['Student Name', 'छात्र का नाम', 'Student name'], ['Father Name', 'पिता का नाम', "Father's name"], ['WhatsApp Number', 'मोबाइल और WhatsApp', 'Mobile and WhatsApp'], ['Text Number', 'अभिभावक का नंबर', 'Guardian number'], ['Mother Name', 'अभिभावक का नंबर या माँ का नाम', 'Guardian number or mother'], ['Address', 'पता', 'Address'], ['Date Of Birth', 'जन्मतिथि', 'Date of birth'], ['Gender', 'लिंग', 'Gender'], ['Caste', 'श्रेणी', 'Category'], ['Roll Number', 'पुराना रोल', 'Old roll'], ['Standard', 'बैच', 'Batch'], ['School Name', 'बैच का दूसरा नाम', 'Batch (second)'], ['status', 'अभी के / पुराने', 'Active / old'], ['', 'छोड़ दें', 'Skip']];
export function xlMap(rows) {
  const h = [...new Set(rows.flatMap(r => Object.keys(r)))], lo = s => s.toLowerCase().replace(/[^a-z]/g, ''), m = {}, used = new Set();
  for (const k of h) { const c = XC.find(x => x[0] && lo(x[0]) === lo(k) && !used.has(x[0])); m[k] = c ? c[0] : ''; if (c) used.add(c[0]); }
  return h.filter(k => rows.some(r => r[k])).map(k => ({ x: k, e: (rows.find(r => r[k]) || {})[k], f: m[k] }));
}
export function xlPlan(rows, map) {
  const R = rows.map(r => { const o = {}; for (const c of XC) if (c[0]) o[c[0]] = ''; for (const m of map) if (m.f && r[m.x]) o[m.f] = r[m.x]; return o; }), act = r => /^active$/i.test((r.status || '').trim()), S = window.ALFASync;
  const get = (rs, st) => { const { list, info } = window.ALFAXL.active(rs.map(r => Object.assign({}, r, { status: 'Active' })), { bc: 1, tn: 'g', hg: 1 }); for (const v of list) { const r = rs[v._row], w = tel(r['WhatsApp Number']), t = tel(r['Text Number']), g = tel(r['Mother Name']); if (g && t && t !== w && t !== g) v.pmobile2 = t; v.status = st; delete v._t; } return { list, info }; };
  const a = get(R.filter(act), 'सक्रिय'), c = get(R.filter(r => !act(r)), 'पुराना'), P = { fill: [], fresh: [], ask: [], wait: 0, cut: a.info.cut.length + c.info.cut.length, total: R.length };
  const pool = Y.list.slice();
  for (const v of a.list.concat(c.list)) {
    const m = window.ALFAXL.again(S.match(v, pool), v), hits = m.same ? [m.same] : m.ask || [], old = v.status === 'पुराना';
    const t = m.same || hits.find(h => nameKey(h.name) === nameKey(v.name) && (!h.father || !v.father || nameKey(h.father) === nameKey(v.father)));
    if (t && t.key) { P.fill.push([v, t]); continue; } if (t) continue;       // इसी फ़ाइल में वही छात्र दो बार
    if (!old) { P.wait++; continue; }                                    // अभी के छात्र का रोल जनरेटर ही देता है
    if (hits.length) v._sibs = hits; P.fresh.push(v); pool.push(v);
  }
  return P;
}
export function xlDo(P) {
  let n = 0;
  for (const [v, x] of P.fill) { const o = Object.assign({}, v); delete o.source; delete o.status; delete o._row; if (x.dob) delete o.dob_check; if (Y.fill(x, o, false)) n++; }
  let t = Date.now();
  for (const v of P.fresh) { const o = Object.assign({}, v), s = o._sibs; delete o._row; delete o._sibs; const x = Y.add(o); delete x._nr; x.form_at = ''; x.at = t--; v.key = x.key; if (s) { x._not = s.map(h => h.key).filter(Boolean); x._sib = 1; } }
  Y.save(); build(); soon(100); return { n, add: P.fresh.length };
}

// ================= आज किसे फ़ोन करना है =================
export function today() {
  const m = new Map(), now = Date.now(), t0 = +new Date(iso() + 'T00:00'), put = (num, why, o) => { const k = key(num), n = full(num); if (k && !m.has(k)) m.set(k, Object.assign({ p: who(n), why, k, n }, o)); };
  Object.values(G.db.sch).filter(s => s.at < t0 + 864e5).sort((a, b) => a.at - b.at).forEach(s => put(s.tel || s.num, T('शेड्यूल: ', 'Scheduled: ') + when(s.at)));
  const seen = new Set(), out = G.calls.filter(c => c.at >= t0);
  for (const c of out) { const k = key(c.n); if (!k || seen.has(k)) continue; seen.add(k); const p = G.by.get(k); if ((c.t === 3 || c.t === 5) && p && (p.x || p.of || p.lead)) put(c.n, T('आज छूटी कॉल, ', 'Missed today, ') + clk(c.at)); }
  for (const x of Y ? Y.list : []) { const f = G.fees[x.key]; if (active(x) && f && f.due > 0 && f.next && f.next <= iso() && stuNum(x)) put(guards(x)[0] || stuNum(x), T('फ़ीस की याद: ', 'Fee due: ') + x.name + ', ₹' + f.due.toLocaleString('en-IN')); }
  for (const l of leadList()) { if (l.next && l.next <= iso()) { put(l.num, T('पूछताछ, आज फ़ोन करना तय है', 'Enquiry, call due')); continue; } if (l.next || now - l.first > 21 * 864e5) continue; const lc = lastTalk(l.num, l.called); if (!lc) put(l.num, T('नई पूछताछ, अभी बात नहीं हुई', 'New enquiry, not called yet')); else if (now - lc > 3 * 864e5 && l.step < 2) put(l.num, Math.floor((now - lc) / 864e5) + T(' दिन से बात नहीं हुई', ' days since last talk')); }
  for (const k in G.db.done) if (!m.has(k)) put(k, T('आज बात हो गई', 'Talked today'));
  return [...m.values()].map(r => Object.assign(r, { done: !!G.db.done[r.k] })).sort((a, b) => a.done - b.done);
}
export function lastTalk(num, base) { const k = key(num), c = G.calls.find(z => key(z.n) === k && z.d > 0); return Math.max(base || 0, c ? c.at : 0); }

// ================= औज़ार =================
const BL = [['किशनगंज', 'Kishanganj', 'kishanganj|किशनगंज'], ['कोचाधामन', 'Kochadhaman', 'koch?adh?ama[nm]|कोचाधाम'], ['बहादुरगंज', 'Bahadurganj', 'bah?adur\\s*ganj|बहादुरगंज'], ['ठाकुरगंज', 'Thakurganj', 'th?akur\\s*ganj|ठाकुरगंज'], ['पोठिया', 'Pothia', 'poth?ia|pothiya|पोठिया'], ['दिघलबैंक', 'Dighalbank', 'digh?al\\s*ban?k|दिघलबैंक'], ['टेढ़ागाछ', 'Terhagachh', 'te[r]?h?a\\s*gach+h?|टेढ़ागाछ'], ['अमौर', 'Amour', 'amour|amaur|अमौर'], ['बायसी', 'Baisi', 'baisi|बायसी'], ['बैसा', 'Baisa', 'baisa|बैसा'], ['डगरुआ', 'Dagarua', 'dagarua|dagrua|डगरुआ'], ['कसबा', 'Kasba', 'kasba|कसबा'], ['जोकीहाट', 'Jokihat', 'jokihat|जोकीहाट'], ['पलासी', 'Palasi', 'palasi|पलासी'], ['सिकटी', 'Sikti', 'sikti|सिकटी'], ['अररिया', 'Araria', 'araria|अररिया'], ['पूर्णिया', 'Purnia', 'purn[ie]a|purnea|पूर्णिया'], ['कटिहार', 'Katihar', 'katihar|कटिहार']].map(b => [b[0], b[1], new RegExp('(?:^|[^a-z])(?:' + b[2] + ')', 'i')]);
export function villages() {
  const m = new Map(), blk = BL.slice(1).concat([BL[0]]);                    // प्रखंड का नाम ज़िले से पहले देखें
  for (const x of Y.list.filter(active)) { const a = (x.addr || '') + ' ' + (x.dist || ''); const b = blk.slice(0, 14).find(z => z[2].test(x.addr || '')) || blk.find(z => z[2].test(a)); const k = b ? T(b[0], b[1]) : a.trim() ? T('बाकी जगहें', 'Other places') : T('पता दर्ज नहीं', 'No address'); if (!m.has(k)) m.set(k, []); m.get(k).push(x); }
  for (const b of BL.slice(0, 7)) { const k = T(b[0], b[1]); if (!m.has(k)) m.set(k, []); }
  return [...m].sort((a, b) => b[1].length - a[1].length);
}
export function bdays() { const t = new Date(iso() + 'T00:00'); return Y.list.filter(x => active(x) && /^\d{4}-\d\d-\d\d$/.test(x.dob || '')).map(x => { let d = new Date(t.getFullYear() + x.dob.slice(4) + 'T00:00'); if (d < t) d = new Date(t.getFullYear() + 1 + x.dob.slice(4) + 'T00:00'); return { x, d, n: Math.round((d - t) / 864e5) }; }).sort((a, b) => a.n - b.n); }
export function week() {
  const d = new Date(iso() + 'T00:00'); d.setDate(d.getDate() - (d.getDay() + 6) % 7); const t = +d, L = new Map(); for (const l of G.leads.concat(leadList())) if (l.first >= t) L.set(l.num, l); for (const l of leadNamed()) if (l.first >= t) L.set(l.row, l);
  const ans = [...L.values()].filter(l => l.num && lastTalk(l.num, l.called) || l.step > 0 || l.shut).length, adm = Y.list.filter(x => done(x) && x.source !== 'Excel' && Date.parse(x.form_at) >= t).length;
  return { all: L.size, ans, adm };
}
