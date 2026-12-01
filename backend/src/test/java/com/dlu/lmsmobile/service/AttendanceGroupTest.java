package com.dlu.lmsmobile.service;

import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

/** 01/12 — nhóm chuyên cần: đi học đều / vắng nhiều (tỷ lệ = (có mặt + trễ) / (có mặt + trễ + vắng)). */
class AttendanceGroupTest {
    static String group(long present, long late, long excused, long absent) {
        Map<String, Object> st = AttendanceService.stats(Map.of("counted_sessions", present + late + excused + absent,
            "present", present, "late", late, "excused", excused, "absent", absent, "unmarked", 0L));
        return AttendanceService.attendanceGroup(st);
    }

    @Test
    void thresholds() {
        assertEquals("REGULAR", group(10, 0, 0, 0));
        assertEquals("REGULAR", group(9, 0, 0, 1), "90% và vắng 1 buổi vẫn là đi học đều");
        assertEquals("NORMAL", group(8, 0, 0, 2), "vắng 2 buổi: bình thường");
        assertEquals("FREQUENT_ABSENT", group(7, 0, 0, 3), "vắng từ 3 buổi");
        assertEquals("FREQUENT_ABSENT", group(3, 0, 0, 1), "75% < 80%");
        assertEquals("REGULAR", group(8, 1, 1, 0), "vắng có phép không vào mẫu số");
        assertEquals("NO_DATA", group(0, 0, 0, 0));
    }
}
