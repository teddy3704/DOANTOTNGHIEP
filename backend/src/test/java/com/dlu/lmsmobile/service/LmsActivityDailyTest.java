package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** 01/12 — chi tiết hoạt động theo ngày trong thẻ hoạt động LMS phía giảng viên. */
class LmsActivityDailyTest {
    static final long AS_OF = 1_762_955_463L; // 12/11/2026 20:51:03 (+07)

    @Test
    void dailyIsMappedWithDateEventsAndFirstLastTime() {
        Map<String, Object> row = Map.of("last_access", AS_OF - 3600, "active_days_14", 2L, "resource_views", 5L,
            "assignment_views", 3L, "events", 12L);
        List<Map<String, Object>> daily = List.of(
            Map.of("day", LocalDate.of(2026, 11, 3), "events", 9L, "first_at", "08:12", "last_at", "10:45"),
            Map.of("day", LocalDate.of(2026, 11, 12), "events", 3L, "first_at", "19:50", "last_at", "19:50"));
        Map<String, Object> out = LmsActivityService.card(AS_OF, row, List.of(), List.of(), daily);
        @SuppressWarnings("unchecked") List<Map<String, Object>> d = (List<Map<String, Object>>) out.get("daily");
        assertEquals(2, d.size());
        assertEquals(Map.of("date", "2026-11-03", "events", 9L, "firstAt", "08:12", "lastAt", "10:45"), d.get(0));
        assertEquals("2026-11-12", d.get(1).get("date"));
    }

    @Test
    void studentCardHasNoDaily() {
        Map<String, Object> out = LmsActivityService.card(AS_OF, null, null, null);
        assertFalse(out.containsKey("daily"));
        assertFalse(out.containsKey("weekly"));
    }
}
