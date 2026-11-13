package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;

/** TINH-GON C3/C4: "Cần hỗ trợ" gộp các khóa học kỳ hiện tại, mỗi sinh viên một dòng, xếp đúng thứ tự. */
class TeacherSupportServiceTest {
    static final long NOW = 1_800_000_000L;

    static Map<String, Object> row(long id, Integer days, long overdue, double progress, long events) {
        Map<String, Object> m = new HashMap<>();
        m.put("userid", id);
        m.put("fullname", "1000000");
        m.put("student_code", "1000000");
        m.put("days_since_last_activity", days);
        m.put("overdue_tasks", overdue);
        m.put("progress", progress);
        m.put("events_last_7_days", events);
        m.put("completed_activities", 5L);
        m.put("total_tracked_activities", 10L);
        return m;
    }

    static TeacherSupportService service(TeacherRepository repo) {
        return new TeacherSupportService(repo, new DataProfile("real"), Clock.fixed(Instant.ofEpochSecond(NOW), ZoneOffset.UTC));
    }

    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> students(Map<String, Object> out) {
        return (List<Map<String, Object>>) out.get("students");
    }

    @Test
    void mergesCurrentTermCoursesOneRowPerStudentWorstCourseFirst() {
        TeacherRepository repo = mock(TeacherRepository.class);
        when(repo.findCoursesByTeacherId(7L)).thenReturn(List.of(
            Map.of("courseid", 1L, "course_name", "A", "course_shortname", "A1"),
            Map.of("courseid", 2L, "course_name", "B", "course_shortname", "B1"),
            Map.of("courseid", 3L, "course_name", "Khóa năm học cũ")));
        when(repo.findCurrentTermCourseIds()).thenReturn(List.of(1L, 2L));
        when(repo.findStudents(7L, 1L)).thenReturn(List.of(
            row(11, 2, 3, 80, 1),      // 30 → Vàng
            row(12, 1, 0, 90, 2),      // 0 → không giữ
            row(21, 2, 3, 80, 1)));    // 30 → Vàng ở khóa A
        when(repo.findStudents(7L, 2L)).thenReturn(List.of(
            row(21, 20, 3, 50, 0)));   // 40 + 30 + 10 + 10 = 90 → Đỏ ở khóa B
        when(repo.findOpenTasks(eq(7L), anyLong())).thenReturn(List.of(
            Map.of("userid", 21L, "task_type", "assignment", "title", "Bài 1", "due_time", NOW - 3 * 86400,
                "task_status", "overdue")));
        Map<String, Object> out = service(repo).support(7L);
        List<Map<String, Object>> students = students(out);
        assertEquals(List.of(21L, 11L), students.stream().map(s -> s.get("userid")).toList());
        Map<String, Object> worst = students.get(0);
        assertEquals(90, worst.get("score"));
        assertEquals("RED", worst.get("level"));
        assertEquals(2L, worst.get("courseId"));
        assertEquals("B1", worst.get("courseShortname"));
        assertEquals(2, worst.get("courseCount"));
        @SuppressWarnings("unchecked") var tasks = (List<Map<String, Object>>) worst.get("tasks");
        assertEquals(3L, tasks.get(0).get("overdueDays"));
        assertEquals("OVERDUE", tasks.get(0).get("status"));
        assertFalse(((List<?>) worst.get("suggestions")).isEmpty());
        verify(repo, never()).findStudents(7L, 3L);
        @SuppressWarnings("unchecked") List<Map<String, Object>> courses = (List<Map<String, Object>>) out.get("courses");
        assertEquals(2, courses.get(0).get("flagged"));
        assertEquals(3, courses.get(0).get("studentCount"));
    }

    @Test
    void equalScoreSortsByMoreOverdueFirst() {
        TeacherRepository repo = mock(TeacherRepository.class);
        when(repo.findCoursesByTeacherId(7L)).thenReturn(List.of(Map.of("courseid", 1L, "course_name", "A")));
        when(repo.findCurrentTermCourseIds()).thenReturn(List.of(1L));
        // Cả hai 30 điểm: 31 có 1 bài quá hạn (15) + tiến độ dưới 30% … chọn số để bằng điểm.
        when(repo.findStudents(7L, 1L)).thenReturn(List.of(
            row(31, 2, 1, 50, 1),      // 15 + 10 = 25 → không giữ
            row(32, 2, 3, 80, 1),      // 30, 3 bài quá hạn
            row(33, 2, 1, 20, 1)));    // 15 + 25 = 40
        when(repo.findOpenTasks(anyLong(), anyLong())).thenReturn(List.of());
        assertEquals(List.of(33L, 32L), students(service(repo).support(7L)).stream().map(s -> s.get("userid")).toList());
        // Bằng điểm: nhiều bài quá hạn hơn đứng trước.
        Map<String, Object> a = Map.of("userid", 1L, "score", 40, "metrics", Map.of("overdueTasks", 1L));
        Map<String, Object> b = Map.of("userid", 2L, "score", 40, "metrics", Map.of("overdueTasks", 4L));
        assertEquals(List.of(b, a), java.util.stream.Stream.of(a, b).sorted(TeacherSupportService.ORDER).toList());
    }

    @Test
    void suggestionsAreRuleBasedPerReason() {
        var s = TeacherSupportService.suggestions(RiskScore.breakdown(null, 3, 20.0, 0, true), true);
        assertEquals(List.of("CONTACT", "REMIND_OVERDUE", "GUIDE_REMAINING"), s.stream().map(m -> m.get("code")).toList());
        assertTrue(String.valueOf(s.get(0).get("text")).contains("lâu không nộp bài"));
        assertFalse(String.valueOf(s).contains("đăng nhập"));
    }
}
