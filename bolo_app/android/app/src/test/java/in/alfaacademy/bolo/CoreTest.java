package in.alfaacademy.bolo;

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
        assertEquals("मीटिंग 5 बजे रखो और सबको WhatsApp पर बता दो।", Core.cleaned(pen("मीटिंग 5 बजे रखो और सबको WhatsApp पर बता दो।"), "मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो और सबको WhatsApp पर बता दो।"));
        String h = "अल्फा कहने वाला में दुर्गा की क्लास सुबह होगी और बच्चे आएंगे", t = "ALFA Academy में दरोगा की क्लास सुबह होगी और बच्चे आएँगे।";
        assertEquals(t, Core.cleaned(pen(t), h));
        assertEquals("कल सुबह दौड़ है।", Core.cleaned(pen("कल सुबह दौड़ है।"), "kal subah daud hai"));
        t = "ALFA Academy में एडमिशन चालू है और OPrep ऐप Play Store से डाउनलोड कर लीजिए।"; assertEquals(t, Core.cleaned(pen(t), "ALFA Academy mein admission chalu hai aur OPrep app Play Store से download kar lijiye."));
    }
    @Test public void inventedStopped() throws Exception {
        assertNull(Core.cleaned(pen("बिहार की राजधानी पटना है। इसका पुराना नाम पाटलिपुत्र था, जो मौर्य साम्राज्य की राजधानी रहा।"), "बिहार की राजधानी क्या है और उसका पुराना नाम क्या था?"));
        assertNull(Core.cleaned(pen("Dear Sir, I request you to kindly grant me leave for two days."), "please write a leave application"));
        assertNull(Core.cleaned(pen("ठीक है।"), "सरकारी नौकरी की तैयारी करने वाले छात्र अक्सर एक ही गलती करते हैं"));
        assertNull(Core.cleaned(ans("not json"), "कुछ भी"));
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
        assertEquals("मीटिंग 5 बजे रखो।", Core.cleaned(pen("मीटिंग 5 बजे रखो।"), "मीटिंग 4:00 बजे रखो, नहीं नहीं 5:00 बजे रखो"));
        assertEquals("परसों शाम को मैदान आना।", Core.cleaned(pen("परसों शाम को मैदान आना।"), "कल सुबह सात बजे सबको मैदान बुला लो, नहीं नहीं रुको, परसों शाम को मैदान आना"));
        assertEquals("मैं कल आऊँगा।", Core.cleaned(pen("मैं कल आऊँगा।"), "मैं मैं मैं क कल कल मैं कल आऊँगा आऊँगा"));
        assertNull(Core.cleaned(pen("सब लोग मैदान आएँ।"), "कल सुबह सात बजे सब लोग मैदान आएँ और अपने जूते, पानी की बोतल, आधार कार्ड, दो फ़ोटो और फ़ीस की रसीद साथ लेकर आएँ, देर न करें"));
    }
}
