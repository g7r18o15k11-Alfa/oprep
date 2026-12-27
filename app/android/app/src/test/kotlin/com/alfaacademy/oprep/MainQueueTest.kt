package com.alfaacademy.oprep

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MainQueueTest {
    /** 1 सेकंड के क़दम; [sync]/[async] = संदेश पहुँचते हैं? पहली बार अटका मिलने का समय, नहीं तो -1 */
    private fun drive(sec: Int, sync: (Long) -> Boolean, async: (Long) -> Boolean): Long {
        val w = QueueWatch()
        var open = 0
        for (s in 0L..sec) {
            val t = s * 1000
            val r = w.next(t)
            if (r > 0) open = r
            if (sync(t)) w.served(open, false, t)
            if ((r > 0 || w.probe(t) > 0) && async(t)) w.served(open, true, t)
            if (w.stuck(t)) return t
        }
        return -1
    }

    @Test fun healthyNeverStuck() = assertEquals(-1, drive(3600, { true }, { true }))

    @Test fun barrierFound() {
        val at = drive(120, { it < 60_000 }, { true })
        assertTrue("$at", at in 60_000..70_000)
    }

    @Test fun busyMainIsNotABarrier() = assertEquals(-1, drive(120, { it < 60_000 }, { it < 60_000 }))

    @Test fun shortBarrierIsNormal() = assertEquals(-1, drive(300, { it % 20_000 > 4_000 }, { true }))

    @Test fun resetForgetsOldRound() {
        val w = QueueWatch()
        val r = w.next(0)
        w.reset()
        w.served(r, true, 5_000)
        assertFalse(w.stuck(60_000))
        assertTrue(w.next(60_000) > r)
    }
}
