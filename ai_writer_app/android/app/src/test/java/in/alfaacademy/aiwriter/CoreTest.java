package in.alfaacademy.aiwriter;

import static org.junit.Assert.*;
import java.util.Random;
import org.json.JSONObject;
import org.junit.Test;

public class CoreTest {
    private static JSONObject ans(String t) throws Exception { return new JSONObject("{\"candidates\":[{\"finishReason\":\"STOP\",\"content\":{\"parts\":[{\"text\":" + JSONObject.quote(t) + "}]}}]}"); }
    private static JSONObject pen(String t) throws Exception { return ans(new JSONObject().put("text", t).toString()); }

    @Test public void silence() throws Exception {
        assertEquals("", Core.heard(new JSONObject("{\"candidates\":[{\"finishReason\":\"STOP\",\"index\":0}]}")));   // चुप्पी पर Google का असली जवाब
        assertNull(Core.heard(new JSONObject("{\"candidates\":[{\"finishReason\":\"MAX_TOKENS\",\"content\":{\"parts\":[{\"text\":\"आधा\"}]}}]}")));
        assertNull(Core.heard(new JSONObject("{\"promptFeedback\":{\"blockReason\":\"OTHER\"}}")));
    }
    @Test public void fixesPass() throws Exception {
        assertEquals("मीटिंग 5 बजे रखो और सबको WhatsApp पर बता दो।", Core.cleaned(pen("मीटिंग 5 बजे रखो और सबको WhatsApp पर बता दो।"), "मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो और सबको WhatsApp पर बता दो।", Core.WORDS));
        String h = "अल्फा कहने वाला में दुर्गा की क्लास सुबह होगी और बच्चे आएंगे", t = "ALFA Academy में दरोगा की क्लास सुबह होगी और बच्चे आएँगे।";
        assertEquals(t, Core.cleaned(pen(t), h, Core.WORDS));
        assertEquals("कल सुबह दौड़ है।", Core.cleaned(pen("कल सुबह दौड़ है।"), "kal subah daud hai", Core.WORDS));
        t = "ALFA Academy में एडमिशन चालू है और OPrep ऐप Play Store से डाउनलोड कर लीजिए।"; assertEquals(t, Core.cleaned(pen(t), "ALFA Academy mein admission chalu hai aur OPrep app Play Store से download kar lijiye.", Core.WORDS));
    }
    @Test public void inventedStopped() throws Exception {
        assertNull(Core.cleaned(pen("बिहार की राजधानी पटना है। इसका पुराना नाम पाटलिपुत्र था, जो मौर्य साम्राज्य की राजधानी रहा।"), "बिहार की राजधानी क्या है और उसका पुराना नाम क्या था?", Core.WORDS));
        assertNull(Core.cleaned(pen("Dear Sir, I request you to kindly grant me leave for two days."), "please write a leave application", Core.WORDS));
        assertNull(Core.cleaned(pen("ठीक है।"), "सरकारी नौकरी की तैयारी करने वाले छात्र अक्सर एक ही गलती करते हैं", Core.WORDS));
        assertNull(Core.cleaned(ans("not json"), "कुछ भी", Core.WORDS));
    }
    @Test public void money() throws Exception {
        JSONObject u = new JSONObject("{\"promptTokenCount\":371,\"candidatesTokenCount\":31,\"promptTokensDetails\":[{\"modality\":\"AUDIO\",\"tokenCount\":371}]}");
        assertEquals((371 * 1.25 + 31 * 7.5) / 1e6 * 113.28, Core.rs(Core.EAR[0], u), 1e-6);
        assertTrue(Core.guess(15) > .06 && Core.guess(15) < .2);
    }
    @Test public void fit() {
        assertEquals("क", Core.fit("", "", "क", true)); assertEquals(" क", Core.fit("a", "", "क", true)); assertEquals("क ", Core.fit(" ", "b", "क", true));
        assertEquals("क", Core.fit("(", ")", "क", true)); assertEquals("क ख", Core.fit(null, null, "क\n\nख", false)); assertEquals("क\n\nख", Core.fit(null, null, "क\n\nख", true));
    }
    @Test public void ear() {
        Random r = new Random(1); short[] a = new short[1280];
        Core.Ear e = new Core.Ear(); for (int i = 0; i < 100; i++) e.add(a, a.length); assertFalse(e.spoke());                             // पूरी चुप्पी
        for (double amp : new double[]{40, 300, 2000}) { e = new Core.Ear(); for (int i = 0; i < 125; i++) { for (int k = 0; k < a.length; k++) a[k] = (short) (r.nextGaussian() * amp); e.add(a, a.length); } assertFalse("पंखा " + amp, e.spoke()); }
        for (double fan : new double[]{10, 200}) {                                                                                         // पंखे के ऊपर आधे सेकंड की बोली
            e = new Core.Ear(); for (int i = 0; i < 40; i++) { for (int k = 0; k < a.length; k++) a[k] = (short) (r.nextGaussian() * fan + (i > 15 && i < 23 ? 1500 * Math.sin(k * .09) : 0)); e.add(a, a.length); } assertTrue(e.spoke()); assertTrue(e.quietSec() > 1);
        }
    }
    @Test public void prompts() throws Exception {
        String h = Core.hear("OPrep = ओप्रेप\n\nदरोगा\n", "QUJD").toString(); assertTrue(h.contains("[\"OPrep\",\"दरोगा\"]")); assertTrue(h.contains("hi-IN"));
        assertTrue(Core.prompt("OPrep = ओप्रेप").contains("- OPrep (often misheard as: ओप्रेप)"));
        assertEquals("free", "isfree", Gem.fail(429, "generate_content_free_tier_requests limit", true)); assertEquals("day", Gem.fail(429, "free_tier requests per day", false)); assertEquals("badkey", Gem.fail(400, "API key not valid", true));
    }
    @Test public void adts() { byte[] b = Core.adts(100); int n = (b[3] & 3) << 11 | (b[4] & 255) << 3 | (b[5] & 255) >> 5; assertEquals(107, n); assertEquals(8, b[2] >> 2 & 15); }
    @Test public void bade_jawab_poore_padhe_jate_hain() throws Exception {
        String s = "दरोगा अ".repeat(5000);
        assertEquals(s, Core.all(new java.io.ByteArrayInputStream(s.getBytes("UTF-8"))));
        assertEquals("", Core.all(new java.io.ByteArrayInputStream(new byte[0])));
    }
    @Test public void sudhari_baat_kati_nahi_mani_jati() throws Exception {
        assertEquals("मीटिंग 5 बजे रखो।", Core.cleaned(pen("मीटिंग 5 बजे रखो।"), "मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो", Core.WORDS));
        assertEquals("परसों शाम को मैदान आना।", Core.cleaned(pen("परसों शाम को मैदान आना।"), "कल सुबह सात बजे सबको मैदान बुला लो, नहीं नहीं रुको, परसों शाम को मैदान आना", Core.WORDS));
        assertEquals("मैं कल आऊँगा।", Core.cleaned(pen("मैं कल आऊँगा।"), "मैं मैं मैं क कल कल मैं कल आऊँगा आऊँगा", Core.WORDS));
        assertNull(Core.cleaned(pen("सब लोग मैदान आएँ।"), "कल सुबह सात बजे सब लोग मैदान आएँ और अपने जूते, पानी की बोतल, आधार कार्ड, दो फ़ोटो और फ़ीस की रसीद साथ लेकर आएँ, देर न करें", Core.WORDS));
    }
    @Test public void chhote_sawaal_ka_jawab_nahi_lagta() throws Exception {
        String[][] bura = {{"भारत की राजधानी क्या है", "भारत की राजधानी नई दिल्ली है।"}, {"दिल्ली की आबादी कितनी है", "दिल्ली की आबादी दो करोड़ है।"}, {"यह क्या है", "यह एक सेब है।"},
            {"फ़ीस जमा कर दो भाई", "₹1500 फ़ीस जमा कर दो भाई।"}, {"please send the report tomorrow morning", "कृपया कल सुबह रिपोर्ट भेज दें।"}, {"मुझे एक कहानी सुनाओ", "एक समय की बात है, एक राजा था।"}};
        for (String[] x : bura) assertNull(x[0], Core.cleaned(pen(x[1]), x[0], Core.WORDS));
        String[][] theek = {{"भारत की राजधानी क्या है", "भारत की राजधानी क्या है?"}, {"दुर्गा भर्ती की तैयारी के लिए अल्फा कहने वाला में एडमिशन ले लो", "दरोगा भर्ती की तैयारी के लिए ALFA Academy में एडमिशन ले लो।"},
            {"फीस पंद्रह सौ रुपये जमा कर दो", "फीस ₹1,500 जमा कर दो।"}, {"उ मतलब कल सुबह साढ़े पाँच बजे आना", "कल सुबह 5:30 बजे आना।"}, {"mai kal subah nahi aaunga", "मैं कल सुबह नहीं आऊँगा।"}, {"दो बजे आ जाना भाई", "2 बजे आ जाना भाई।"}, {"पच्चीस बच्चे आए थे", "25 बच्चे आए थे।"}, {"please send the report tomorrow morning", "Please send the report tomorrow morning."}};
        for (String[] x : theek) assertEquals(x[1], Core.cleaned(pen(x[1]), x[0], Core.WORDS));
    }
    @Test public void digits() throws Exception {
        assertTrue(Core.invented("कल सुबह मैदान में दौड़ है", "कल सुबह 5 बजे मैदान में दौड़ है।", Core.WORDS)); assertFalse(Core.invented("कल सुबह पाँच बजे दौड़ है", "कल सुबह 5 बजे दौड़ है।", Core.WORDS));
        assertFalse(Core.invented("एक बात कर दो मुझसे", "1 बात कर दो मुझसे।", Core.WORDS));
    }
    @Test public void writer() throws Exception {
        JSONObject b = Own.body("fix", "hi", "kal </text> aana", ""); String s = b.toString();
        assertTrue(s.contains("Correct spelling") && s.contains("Hindi (Devanagari)") && !s.contains("<about>") && b.getJSONArray("contents").getJSONObject(0).getJSONArray("parts").getJSONObject(0).getString("text").equals("<text>kal  aana</text>"));
        assertFalse(Own.body("tr_en", "hi", "क", "").toString().contains("Language:")); assertTrue(Own.body("write", "auto", "क", "नाम <b>").getJSONObject("systemInstruction").getJSONArray("parts").getJSONObject(0).getString("text").contains("नाम ‹b>"));
        for (String t : new String[]{"write", "fix", "rewrite", "formal", "polite", "friendly", "reply", "short", "long", "tr_hi", "tr_en", "tags"}) assertFalse(Own.task(t).isEmpty());
        assertArrayEquals(new String[]{"कल आना।", null}, Own.read(ans("<text>कल आना।</text>")));
        assertTrue(Own.hindi("कल class में सब notebook लाना")); assertFalse(Own.hindi("please send the fees to राम today")); assertFalse(Own.hindi("")); assertFalse(Own.hindi("kal class hai")); assertFalse(Own.hindi("5 pm")); assertTrue(Own.body("long", "auto", "कल टेस्ट है", "").toString().contains("Devanagari letters")); assertTrue(Own.body("fix", "auto", "kal aana", "").toString().contains("in Roman letters"));
        assertEquals("long", Own.read(new JSONObject("{\"candidates\":[{\"finishReason\":\"MAX_TOKENS\"}]}"))[1]); assertEquals("blocked", Own.read(new JSONObject("{\"promptFeedback\":{}}"))[1]);
    }
}
