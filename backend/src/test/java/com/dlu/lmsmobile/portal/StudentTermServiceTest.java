package com.dlu.lmsmobile.portal;

import com.dlu.lmsmobile.portal.StudentTermService.LmsCourse;
import com.dlu.lmsmobile.portal.StudentTermService.Warning;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/** HỌC KỲ: ghép bảng điểm Portal với khóa LMS theo học kỳ. Mọi mã và tên ở đây là dữ liệu bịa. */
class StudentTermServiceTest {
    static final String HEADER = "hoc_ky,ma_hp,ten_hp,so_tc,diem_10,diem_4,diem_chu,tinh_gpa";

    static List<PortalModels.Term> portal(String... rows) {
        List<String> lines = new ArrayList<>(List.of(HEADER));
        lines.addAll(List.of(rows));
        return LocalTranscriptService.parse(lines).terms();
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> terms(Map<String, Object> out) {
        return (List<Map<String, Object>>) out.get("terms");
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> courses(Map<String, Object> term) {
        return (List<Map<String, Object>>) term.get("courses");
    }

    static Map<String, Object> term(Map<String, Object> out, String key) {
        return terms(out).stream().filter(t -> key.equals(t.get("key"))).findFirst().orElseThrow();
    }

    @Test
    void portalAndLmsMergeByCodeOrExactNameWithinTheSameTermOneRowEach() {
        var p = portal(
            "HK1 2025-2026,20CT2102,Kiến trúc máy tính,3,8,3.5,B+,1",
            "HK1 2025-2026,20CT3102,Phát triển ứng dụng di động,3,7,3,B,1",
            "HK1 2025-2026,20TA0001,Tiếng Anh 1,3,6,2,C,1",
            "HK1 2025-2026,20GD0001,Giáo dục thể chất 1,1,8,3,B,0");
        var lms = List.of(
            new LmsCourse(1, "Kiến trúc máy tính-CTK49A", "20CT2102", "HK1 2025-2026", false),
            new LmsCourse(2, "Phát triển ứng dụng di động - CTK46PM", null, "HK1 2025-2026", false),
            new LmsCourse(3, "Lập trình Web - CTK48", null, "HK1 2025-2026", false));
        var out = StudentTermService.merge(p, true, lms, Map.of(), Map.of());
        var rows = courses(term(out, "HK1 2025-2026"));
        assertEquals(5, rows.size(), "4 dòng Portal + 1 khóa chỉ có trên LMS, không trùng");
        assertEquals("BOTH", rows.get(0).get("source"));
        assertEquals(1L, rows.get(0).get("lmsCourseId"));
        assertEquals("BOTH", rows.get(1).get("source"), "tên trùng khớp sau khi bỏ hậu tố lớp");
        assertEquals("PORTAL_ONLY", rows.get(2).get("source"));
        assertEquals("NOT_GPA", rows.get(3).get("status"));
        assertEquals("LMS_ONLY", rows.get(4).get("source"));
        assertEquals(true, rows.get(4).get("notInPortal"));
        assertEquals(true, out.get("complete"));
    }

    @Test
    void otherFacultyClassesAreListedButNeverOpenTheTargetScreen() {
        // v2 only: a class of another faculty (course info + enrolment, no grades in the export).
        var p = portal(
            "HK1 2025-2026,20TR0001,Triết học Mác - Lênin,3,7,3,B,1",
            "HK1 2025-2026,20CT2102,Kiến trúc máy tính,3,8,3.5,B+,1");
        var lms = List.of(
            new LmsCourse(1, "Kiến trúc máy tính-CTK49A", "20CT2102", "HK1 2025-2026", false),
            new LmsCourse(900, "Triết học Mác - Lênin - K49", "20TR0001", "HK1 2025-2026", false, true),
            new LmsCourse(901, "Giáo dục quốc phòng - K49", null, "HK1 2025-2026", false, true, true));
        var rows = courses(term(StudentTermService.merge(p, true, lms, Map.of(), Map.of()), "HK1 2025-2026"));
        assertEquals(3, rows.size());
        Map<String, Object> matched = rows.get(0);
        assertEquals("BOTH", matched.get("source"), "ghép theo mã học phần như mọi lớp");
        assertEquals(true, matched.get("lmsNoGrades"));
        assertNull(matched.get("lmsCourseId"), "không mở Điểm cần đạt");
        assertEquals("SCORED", matched.get("status"), "điểm Portal vẫn giữ");
        assertEquals(false, rows.get(1).get("lmsNoGrades"));
        assertEquals(1L, rows.get(1).get("lmsCourseId"));
        Map<String, Object> only = rows.get(2);
        assertEquals("LMS_ONLY", only.get("source"));
        assertEquals("LMS_NO_GRADES", only.get("status"));
        assertEquals(true, only.get("termFromStartDate"), "học kỳ suy từ ngày bắt đầu: ứng dụng ghi nhãn");
        assertNull(matched.get("termFromStartDate"), "dòng ghép với Portal lấy học kỳ của Portal");
        assertEquals(false, courses(term(StudentTermService.merge(List.of(), false,
            List.of(new LmsCourse(5, "Lập trình Web", null, "HK1 2025-2026", false)), Map.of(), Map.of()), "HK1 2025-2026"))
            .get(0).get("termFromStartDate"), "lớp CNTT có học kỳ từ danh mục");
        assertEquals(true, only.get("lmsNoGrades"));
        assertNull(only.get("lmsCourseId"));
    }

    @Test
    void retakeInTwoTermsShowsEachAttemptInItsOwnTermAndSummerIsKept() {
        var p = portal(
            "HK1 2024-2025,20CT1201,Cấu trúc dữ liệu,3,3,0,F,1",
            "HK3 2024-2025,20CT1201,Cấu trúc dữ liệu,3,7,3,B,1",
            "HK1 2025-2026,20CT2202,Đồ án,4,,,,1");
        var out = StudentTermService.merge(p, true, List.of(), Map.of(), Map.of());
        assertEquals(List.of("HK1 2025-2026", "HK3 2024-2025", "HK1 2024-2025"),
            terms(out).stream().map(t -> t.get("key")).toList(), "mới nhất trước, HK3 sau HK2 cùng năm");
        assertEquals("FAILED", courses(term(out, "HK1 2024-2025")).get(0).get("status"));
        assertEquals("SCORED", courses(term(out, "HK3 2024-2025")).get(0).get("status"));
        assertEquals("HK1 2025-2026", out.get("currentTerm"), "học kỳ có học phần đang học");
        Map<?, ?> sum = (Map<?, ?>) term(out, "HK1 2025-2026").get("summary");
        assertEquals(1, sum.get("courses"));
        assertEquals(4, sum.get("credits"));
        assertEquals(1L, sum.get("inProgress"));
        assertNull(sum.get("gpa4"), "chưa đủ điểm thì không có GPA học kỳ");
        assertNotNull(((Map<?, ?>) term(out, "HK3 2024-2025").get("summary")).get("gpa4"));
    }

    @Test
    void withoutPortalOnlyLmsCoursesAreListedAndFlaggedIncompleteUnknownTermIsGrouped() {
        var lms = List.of(
            new LmsCourse(1, "Lập trình Web - CTK48", null, "HK1 2026-2027", true),
            new LmsCourse(2, "Khóa cũ", null, null, false));
        var warn = Map.of(1L, new Warning("RED", "3 bài quá hạn (≥3 bài)"));
        var out = StudentTermService.merge(List.of(), false, lms, Map.of(), warn);
        assertEquals(false, out.get("complete"));
        assertTrue(String.valueOf(out.get("note")).contains("Danh sách đầy đủ cần bảng điểm Portal"));
        assertEquals("HK1 2026-2027", out.get("currentTerm"));
        var row = courses(term(out, "HK1 2026-2027")).get(0);
        assertEquals("RED", row.get("level"));
        assertEquals("3 bài quá hạn (≥3 bài)", row.get("reason"));
        assertEquals(false, row.get("notInPortal"));
        var unknown = term(out, StudentTermService.UNKNOWN);
        assertEquals("Chưa xác định học kỳ", unknown.get("label"));
        assertEquals(StudentTermService.UNKNOWN, terms(out).get(terms(out).size() - 1).get("key"));
    }

    @Test
    void manualMapWinsAndAmbiguousNamesNeverMatch() {
        var p = portal("HK2 2025-2026,20CT9999,Chuyên đề,3,,,,1", "HK2 2025-2026,20CT8888,Thực hành,2,,,,1");
        var lms = List.of(
            new LmsCourse(7, "Chuyên đề A", null, "HK2 2025-2026", true),
            new LmsCourse(8, "Thực hành - CTK47A", null, "HK2 2025-2026", true),
            new LmsCourse(9, "Thực hành - CTK47B", null, "HK2 2025-2026", true));
        var out = StudentTermService.merge(p, true, lms, Map.of("20CT9999", 7L), Map.of());
        var rows = courses(term(out, "HK2 2025-2026"));
        assertEquals(7L, rows.get(0).get("lmsCourseId"), "bảng ghép tay");
        assertEquals("PORTAL_ONLY", rows.get(1).get("source"), "hai lớp cùng tên: không đoán");
        assertEquals(4, rows.size());
    }

    @Test
    void nameKeyDropsClassSuffixYearsAndAccents() {
        assertEquals("lap trinh web", StudentTermService.nameKey("Lập trình Web - CTK49A"));
        assertEquals("bao tri may tinh", StudentTermService.nameKey("Bảo trì máy tính - 2026 - CTK49C"));
        assertEquals("lap trinh game nang cao", StudentTermService.nameKey("Lập trình Game nâng cao (CTK47)"));
    }
}
