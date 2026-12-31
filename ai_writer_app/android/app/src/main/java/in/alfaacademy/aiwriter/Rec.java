package in.alfaacademy.aiwriter;

import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.AudioRecordingConfiguration;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaRecorder;
import android.os.Handler;
import android.os.Looper;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.ByteBuffer;

/** माइक → छोटी AAC आवाज़, केवल RAM में। कोई फ़ाइल नहीं बनती। */
final class Rec {
    /** भेजने लायक आवाज़ */
    static final class Clip { byte[] aac; double sec, voiced; long at = android.os.SystemClock.elapsedRealtime(); boolean fresh() { return android.os.SystemClock.elapsedRealtime() - at < 600000; } }
    interface Cb { void tick(double sec, double level, double quiet, boolean spoke, boolean silenced); void end(Clip c, String err); }
    static java.util.function.Supplier<InputStream> fake;       // केवल जाँच वाले बिल्ड में: माइक की जगह PCM

    private volatile boolean go = true, drop;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private final Cb cb;
    Rec(Cb cb) { this.cb = cb; new Thread(this::run, "bolo-mic").start(); }
    void stop() { go = false; }
    void cancel() { drop = true; go = false; }

    private void run() {
        AudioRecord mic = null; MediaCodec enc = null; Clip clip = new Clip(); String err = null;
        try {
            InputStream f = fake == null ? null : fake.get();
            if (f == null) {
                int min = AudioRecord.getMinBufferSize(Core.RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT);
                mic = new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION, Core.RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT, Math.max(min, Core.RATE * 2));
                mic.startRecording();
                if (mic.getRecordingState() != AudioRecord.RECORDSTATE_RECORDING) throw new IllegalStateException("mic");
            }
            MediaFormat fmt = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, Core.RATE, 1);
            fmt.setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC);
            fmt.setInteger(MediaFormat.KEY_BIT_RATE, 32000); fmt.setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 8192);
            enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC);
            enc.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE); enc.start();
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            Core.Ear ear = new Core.Ear(); short[] a = new short[Core.Ear.F * 4]; long samples = 0; int k = 0;
            while (go && ear.sec() < Core.MAX_SEC) {
                int n = 0;
                if (f != null) {                                         // असली समय की चाल से; फ़ाइल ख़त्म हो तो चुप्पी
                    byte[] b = new byte[a.length * 2]; int g = 0; for (int q; g < b.length && (q = f.read(b, g, b.length - g)) > 0; ) g += q;
                    for (n = 0; n < a.length; n++) a[n] = n * 2 + 1 < g ? (short) (b[n * 2] & 255 | b[n * 2 + 1] << 8) : 0;
                    Thread.sleep(80);
                } else while (n < a.length && go) { int r = mic.read(a, n, a.length - n); if (r <= 0) throw new IllegalStateException("mic"); n += r; }
                if (n < a.length) break;
                ear.add(a, n); feed(enc, a, n, samples, false, out); samples += n;
                if (++k % 2 == 0) {
                    AudioRecordingConfiguration rc = mic == null || android.os.Build.VERSION.SDK_INT < 29 ? null : mic.getActiveRecordingConfiguration();
                    boolean mute = android.os.Build.VERSION.SDK_INT >= 29 && rc != null && rc.isClientSilenced(); double s = ear.sec(), l = ear.level, q = ear.quietSec(); boolean sp = ear.spoke();
                    ui.post(() -> { if (!drop) cb.tick(s, l, q, sp, mute); });
                }
            }
            if (mic != null) { mic.stop(); mic.release(); mic = null; }    // माइक पहले छूटे, फिर बाकी काम
            if (!drop) { feed(enc, a, 0, samples, true, out); clip.aac = out.toByteArray(); clip.sec = ear.sec(); clip.voiced = ear.spoke() ? ear.voicedSec() : 0; }
        } catch (Exception e) { err = "mic"; }
        finally {
            try { if (mic != null) mic.release(); } catch (Exception ignored) {}
            try { if (enc != null) { enc.stop(); enc.release(); } } catch (Exception ignored) {}
        }
        String x = err; ui.post(() -> { if (!drop) cb.end(x == null ? clip : null, x); });
    }

    private static void feed(MediaCodec c, short[] a, int n, long at, boolean end, ByteArrayOutputStream out) {
        long us = at * 1000000 / Core.RATE;
        for (int tries = 0; tries < 200; tries++) {
            int i = c.dequeueInputBuffer(10000);
            if (i < 0) { drain(c, out, false); continue; }
            ByteBuffer b = c.getInputBuffer(i); b.clear(); b.order(java.nio.ByteOrder.nativeOrder()).asShortBuffer().put(a, 0, n);
            c.queueInputBuffer(i, 0, n * 2, us, end ? MediaCodec.BUFFER_FLAG_END_OF_STREAM : 0);
            drain(c, out, end); return;
        }
        throw new IllegalStateException("aac");
    }
    private static void drain(MediaCodec c, ByteArrayOutputStream out, boolean end) {
        MediaCodec.BufferInfo f = new MediaCodec.BufferInfo();
        for (int idle = 0; idle < 200; ) {
            int o = c.dequeueOutputBuffer(f, end ? 10000 : 0);
            if (o == MediaCodec.INFO_TRY_AGAIN_LATER) { if (!end) return; idle++; continue; }
            if (o < 0) continue;
            if (f.size > 0 && (f.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                byte[] d = new byte[f.size]; ByteBuffer b = c.getOutputBuffer(o); b.position(f.offset); b.get(d);
                out.write(Core.adts(d.length), 0, 7); out.write(d, 0, d.length);
            }
            c.releaseOutputBuffer(o, false);
            if ((f.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return;
        }
        throw new IllegalStateException("aac");
    }
}
