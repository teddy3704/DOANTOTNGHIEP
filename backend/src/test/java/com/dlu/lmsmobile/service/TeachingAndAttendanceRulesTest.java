package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.exception.InvalidRequestException;
import org.junit.jupiter.api.Test;

import java.util.*;

import static org.junit.jupiter.api.Assertions.*;

/** 21/11 — quy tắc thuần của "Lớp tôi dạy" và điểm danh (dữ liệu tổng hợp). */
class TeachingAndAttendanceRulesTest {
    static Map<String, Object> cls(long id, String name, String code, String term, String source) {
        Map<String, Object> r = new HashMap<>();
        r.put("courseid", id);
        r.put("course_name", name);
        r.put("course_shortname", name);
        r.put("course_code", code);
        r.put("term_key", term);
        r.put("term_source", source);
        r.put("startdate", 1_790_000_000L);
        r.put("enddate", 0L);
        r.put("data_scope", "DAY_DU");
        r.put("roles", "editingteacher");
        r.put("student_count", 10L);
        r.put("co_teachers", 1L);
        return TeachingClassService.item(r);
    }

    @Test
    void sameNameDifferentTermsStaySeparateClassesAndSubjectsGroupOnlyByCode() {
        List<Map<String, Object>> rows = List.of(
            cls(1, "Cơ sở dữ liệu - CTK48A", "20CT2204", "HK2 2025-2026", "DANH_MUC"),
            cls(2, "Cơ sở dữ liệu - CTK48A", null, "HK2 2024-2025", "DANH_MUC"),
            cls(3, "Hệ điều hành - CTK47C", "20CT2204", "HK1 2026-2027", "NGAY_BAT_DAU"),
            cls(4, "Tin học cơ sở", null, null, null));
        Map<String, List<Map<String, Object>>> byTerm = TeachingClassService.group(rows, "term");
        assertEquals(List.of("HK1 2026-2027", "HK2 2025-2026", "HK2 2024-2025", "_none"), new ArrayList<>(byTerm.keySet()));
        Map<String, List<Map<String, Object>>> bySubject = TeachingClassService.group(rows, "subject");
        assertEquals(List.of("20CT2204", "_nocode"), new ArrayList<>(bySubject.keySet()));
        assertEquals(2, bySubject.get("20CT2204").size());
        // Trùng tên nhưng không có mã: không ghép với lớp có mã, vẫn là 2 lớp riêng.
        assertEquals(2, bySubject.get("_nocode").size());
        assertTrue((Boolean) rows.get(2).get("termEstimated"));
        assertFalse((Boolean) rows.get(0).get("termEstimated"));
        assertEquals("Chưa xác định học kỳ", rows.get(3).get("termLabel"));
    }

    @Test
    void searchIsAccentAndCaseInsensitiveOnNameCodeAndId() {
        Map<String, Object> c = cls(12658, "Cấu trúc dữ liệu và thuật giải - CTK48B", "20CT1201", "HK1 2025-2026", "DANH_MUC");
        assertTrue(TeachingClassService.matches(c, "cau truc"));
        assertTrue(TeachingClassService.matches(c, "CTK48B"));
        assertTrue(TeachingClassService.matches(c, "20ct1201"));
        assertTrue(TeachingClassService.matches(c, "12658"));
        assertTrue(TeachingClassService.matches(c, "giải ctk48"));
        assertFalse(TeachingClassService.matches(c, "hệ điều hành"));
        assertEquals("do an", TeachingClassService.fold("Đồ Án"));
    }

    @Test
    void groupByAndPagingAreValidated() {
        assertEquals("term", TeachingClassService.groupBy(null));
        assertEquals("subject", TeachingClassService.groupBy("subject"));
        assertThrows(InvalidRequestException.class, () -> TeachingClassService.groupBy("major"));
        assertThrows(InvalidRequestException.class, () -> TeachingClassService.checkPage(0, 0));
        assertThrows(InvalidRequestException.class, () -> TeachingClassService.checkPage(-1, 10));
        assertThrows(InvalidRequestException.class, () -> TeachingClassService.checkPage(0, 101));
    }

    @Test
    void attendanceRateExcludesExcusedAndUnmarkedAndIsPooled() {
        Map<String, Object> s = AttendanceService.stats(Map.of("counted_sessions", 2L, "present", 6L, "late", 2L,
            "excused", 3L, "absent", 2L, "unmarked", 5L));
        assertEquals(8L, s.get("rateNumerator"));
        assertEquals(10L, s.get("rateDenominator"));
        assertEquals(80.0, s.get("attendanceRate"));
        Map<String, Object> none = AttendanceService.stats(Map.of("counted_sessions", 1L, "present", 0L, "late", 0L,
            "excused", 2L, "absent", 0L, "unmarked", 4L));
        assertNull(none.get("attendanceRate"), "không có lượt tính được thì không có tỷ lệ (không phải 0%)");
    }

    @Test
    void requestIdsDatesTimesAndReasonsAreValidated() {
        assertEquals("0f8fad5b-d9cb-469f-a165-70867728950e", AttendanceService.uuid("0F8FAD5B-D9CB-469F-A165-70867728950E"));
        assertThrows(InvalidRequestException.class, () -> AttendanceService.uuid("1"));
        assertThrows(InvalidRequestException.class, () -> AttendanceService.uuid(null));
        assertEquals("2026-11-21", AttendanceService.parseDate("2026-11-21").toString());
        assertThrows(InvalidRequestException.class, () -> AttendanceService.parseDate("21/11/2026"));
        assertEquals("07:30", AttendanceService.parseTime("07:30"));
        assertNull(AttendanceService.parseTime(""));
        assertThrows(InvalidRequestException.class, () -> AttendanceService.parseTime("7h30"));
        assertNull(AttendanceService.reason("  "));
        assertThrows(InvalidRequestException.class, () -> AttendanceService.reason("x".repeat(301)));
    }
}
