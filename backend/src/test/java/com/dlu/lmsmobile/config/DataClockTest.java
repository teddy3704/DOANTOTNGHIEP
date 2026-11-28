package com.dlu.lmsmobile.config;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;

import static org.junit.jupiter.api.Assertions.*;

/** 28/11 (P1): đồng hồ dữ liệu cố định tại mốc bản xuất; đồng hồ chính vẫn là giờ thực. */
class DataClockTest {
    /** 12/11/2026 20:51:03 giờ Việt Nam = sự kiện cuối cùng của nhật ký trong bản xuất. */
    static final Instant AS_OF = Instant.parse("2026-11-12T13:51:03Z");

    @Test
    void fixedExportGivesTheSameNowWhateverDayItRuns() throws InterruptedException {
        ClockConfig config = new ClockConfig();
        Clock first = config.dataClock(DataAsOf.at(AS_OF));
        Thread.sleep(5);
        Clock later = config.dataClock(DataAsOf.at(AS_OF));
        assertEquals(AS_OF, first.instant());
        assertEquals(first.instant(), later.instant());
        assertEquals(LocalDate.of(2026, 11, 12), LocalDate.now(first));
        assertEquals(ClockConfig.ANALYTICS_ZONE, first.getZone());
    }

    @Test
    void liveDataFollowsTheSystemClock() {
        Clock live = new ClockConfig().dataClock(DataAsOf.live());
        Instant before = Instant.now();
        Instant t = live.instant();
        assertFalse(t.isBefore(before.minusSeconds(1)));
        assertTrue(DataAsOf.live().fixed().isEmpty());
    }

    @Test
    void wallClockIsNeverTheDataClock() {
        Clock wall = new ClockConfig().analyticsClock();
        assertNotEquals(AS_OF, wall.instant(), "giờ thực khác mốc dữ liệu");
        assertEquals(ClockConfig.ANALYTICS_ZONE, wall.getZone());
    }
}
