"""केवल परख वाली APK: रिकॉर्डिंग के 60वें सेकंड पर main की क़तार पर एक छूटी हुई रोक (असली गड़बड़ी की नक़ल)।"""
import sys
d = sys.argv[1]
def sub(f, a, b):
    s = open(f"{d}/{f}", encoding="utf8").read(); assert s.count(a) == 1, a
    open(f"{d}/{f}", "w", encoding="utf8").write(s.replace(a, b))
sub("RecordService.kt", "            if (!running || stopping) return\n", """            if (!running || stopping) return
            if (!qaDone && activeUs() > 60_000_000L && File("/data/local/tmp/qa_barrier").exists()) {
                qaDone = true
                val t = android.os.MessageQueue::class.java.getDeclaredMethod("postSyncBarrier").apply { isAccessible = true }.invoke(android.os.Looper.myQueue())
                android.util.Log.w("OPrepRec", "QA barrier $t")
            }
""")
sub("RecordService.kt", "    private var spaceAt = 0L\n", "    private var spaceAt = 0L\n    private var qaDone = false\n")
sub("RecordService.kt", "if (isPaused || stopping) queue.rest()", 'if (isPaused || stopping || File("/data/local/tmp/qa_noguard").exists()) queue.rest()')
sub("RecordService.kt", "                android.util.Log.w(\"OPrepRec\", \"QA barrier $t\")\n            }\n", """                android.util.Log.w("OPrepRec", "QA barrier $t")
            }
            if (!qaDone && activeUs() > 60_000_000L && File("/data/local/tmp/qa_flood").exists()) {
                qaDone = true
                android.util.Log.w("OPrepRec", "QA flood")
                val h = Handler(android.os.Looper.getMainLooper())
                Thread { while (running && !stopping) { val b = ByteArray(3000); h.post { Thread.sleep(60); b[0] = 1 }; Thread.sleep(25) } }.start()
            }
""")
sub("RecordService.kt", "                queueAudio(enc, out, due, pts, bytes, false)\n", "                if (qaSlow) Thread.sleep(40)\n                queueAudio(enc, out, due, pts, bytes, false)\n")
sub("RecordService.kt", "    private var qaDone = false\n", "    private var qaDone = false\n    private val qaSlow = File(\"/data/local/tmp/qa_slowaac\").exists()\n")
