package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.*;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;

/**
 * 21/11 — lỗi góp ý: lọc "Cần hỗ trợ" theo học phần B vẫn hiện mức/lý do của học phần A.
 * Dữ liệu tổng hợp (không phải dữ liệu thật): sinh viên 1 Đỏ ở lớp A (10), Vàng ở lớp B (20); sinh viên 2 chỉ Vàng ở A.
 */
class SupportCourseScopeTest {
    static final long T = 7, A = 10, B = 20;
    TeacherRepository repo;
    TeacherSupportService service;

    static Map<String, Object> row(long user, String code, Object inactive, long overdue, double progress, long events) {
        Map<String, Object> m = new HashMap<>();
        m.put("userid", user);
        m.put("fullname", code);
        m.put("student_code", code);
        m.put("days_since_last_activity", inactive);
        m.put("overdue_tasks", overdue);
        m.put("progress", progress);
        m.put("events_last_7_days", events);
        m.put("completed_activities", 1L);
        m.put("total_tracked_activities", 10L);
        m.put("average_grade", null);
        return m;
    }

    @BeforeEach
    void setUp() {
        repo = mock(TeacherRepository.class);
        when(repo.findCoursesByTeacherId(T)).thenReturn(List.of(
            Map.of("courseid", A, "course_name", "Lop A", "course_shortname", "A"),
            Map.of("courseid", B, "course_name", "Lop B", "course_shortname", "B")));
        when(repo.findCurrentTermCourseIds()).thenReturn(List.of(A, B));
        // SV 1 ở A: chưa nộp, 3 bài quá hạn, tiến độ 20%, 0 sự kiện → 100 điểm (Đỏ).
        // SV 1 ở B: nộp 3 ngày trước, 1 bài quá hạn, tiến độ 20%, 1 sự kiện → 40 điểm (Vàng).
        // SV 2 ở A: 1 bài quá hạn, tiến độ 20% → 40 (Vàng).
        when(repo.findStudents(T, A)).thenReturn(List.of(row(1, "1000001", null, 3, 20, 0), row(2, "1000002", 3L, 1, 20, 1)));
        when(repo.findStudents(T, B)).thenReturn(List.of(row(1, "1000001", 3L, 1, 20, 1)));
        when(repo.findOpenTasks(eq(T), anyLong())).thenReturn(List.of());
        when(repo.hasCourse(T, A)).thenReturn(true);
        when(repo.hasCourse(T, B)).thenReturn(true);
        service = new TeacherSupportService(repo, DataProfile.real(), Clock.fixed(Instant.parse("2026-11-21T00:00:00Z"), ZoneOffset.UTC));
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> students(Map<String, Object> out) {
        return (List<Map<String, Object>>) out.get("students");
    }

    @SuppressWarnings("unchecked")
    static Map<String, Object> totals(Map<String, Object> out) {
        return (Map<String, Object>) out.get("totals");
    }

    @Test
    void filteringCourseBShowsTheLevelAndReasonOfCourseBOnly() {
        Map<String, Object> out = service.support(T, B, null, null, false, 0, null);
        assertEquals("COURSE", out.get("scope"));
        List<Map<String, Object>> rows = students(out);
        assertEquals(1, rows.size());
        Map<String, Object> s = rows.get(0);
        assertEquals(B, s.get("courseId"));
        assertEquals("YELLOW", s.get("level"), "mức phải là của lớp B, không phải Đỏ của lớp A");
        assertEquals(40, s.get("score"));
        assertEquals(1L, ((Map<?, ?>) s.get("metrics")).get("overdueTasks"));
        assertEquals(1, s.get("courseCount"));
        assertEquals(1, ((List<?>) s.get("courseDetails")).size());
        assertEquals(1, totals(out).get("students"));
        assertEquals(0L, totals(out).get("red"));
        assertEquals(1L, totals(out).get("yellow"));
        // Lớp A không bị tải khi đang xem lớp B.
        verify(repo, never()).findStudents(T, A);
    }

    @Test
    void filteringCourseAShowsRedAndBothStudents() {
        Map<String, Object> out = service.support(T, A, null, null, false, 0, null);
        List<Map<String, Object>> rows = students(out);
        assertEquals(2, rows.size());
        assertEquals("RED", rows.get(0).get("level"));
        assertEquals(A, rows.get(0).get("courseId"));
        assertEquals(1L, totals(out).get("red"));
        assertEquals(1L, totals(out).get("yellow"));
    }

    @Test
    void allCoursesIsTheCrossCourseAggregateWithWorstCourseFirst() {
        Map<String, Object> out = service.support(T, null, null, null, false, 0, null);
        assertEquals("ALL", out.get("scope"));
        List<Map<String, Object>> rows = students(out);
        assertEquals(2, rows.size(), "mỗi sinh viên một dòng");
        Map<String, Object> s1 = rows.stream().filter(r -> Long.valueOf(1).equals(((Number) r.get("userid")).longValue())).findFirst().orElseThrow();
        assertEquals("RED", s1.get("level"));
        assertEquals(2, s1.get("courseCount"));
        assertEquals(2L, totals(out).get("courses"));
    }

    @Test
    void levelSearchAndPagingAreServerSideAndTotalsComeFromTheWholeScope() {
        Map<String, Object> out = service.support(T, null, "YELLOW", null, false, 0, 1);
        assertEquals(1, out.get("total"));
        assertEquals(1, students(out).size());
        assertEquals(2, totals(out).get("students"), "tổng của phạm vi, không phải của trang");
        Map<String, Object> byCode = service.support(T, null, null, "1000002", false, 0, 10);
        assertEquals(1, byCode.get("total"));
        // Chế độ trình chiếu: không tìm theo MSSV.
        Map<String, Object> presenting = service.support(T, null, null, "1000002", true, 0, 10);
        assertEquals(2, presenting.get("total"));
    }

    @Test
    void aCourseTheTeacherDoesNotTeachIsForbidden() {
        when(repo.hasCourse(T, 99L)).thenReturn(false);
        assertThrows(ForbiddenException.class, () -> service.support(T, 99L, null, null, false, 0, null));
    }
}
