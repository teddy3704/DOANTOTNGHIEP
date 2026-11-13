package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.junit.jupiter.api.Test;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

/** TINH-GON 2.3: "Cần hỗ trợ" gộp các khóa học kỳ hiện tại, chỉ giữ từ mức Vàng, xếp theo điểm theo dõi. */
class TeacherSupportServiceTest {
    static Map<String, Object> row(long id, Integer days, long overdue, double progress, long events) {
        Map<String, Object> m = new HashMap<>();
        m.put("userid", id);
        m.put("fullname", "Sinh viên " + id);
        m.put("days_since_last_activity", days);
        m.put("overdue_tasks", overdue);
        m.put("progress", progress);
        m.put("events_last_7_days", events);
        m.put("completed_activities", 5L);
        m.put("total_tracked_activities", 10L);
        return m;
    }

    @Test
    void mergesCurrentTermCoursesKeepsWatchAndAboveSortedByScore() {
        TeacherRepository repo = mock(TeacherRepository.class);
        when(repo.findCoursesByTeacherId(7L)).thenReturn(List.of(
            Map.of("courseid", 1L, "course_name", "A"), Map.of("courseid", 2L, "course_name", "B"),
            Map.of("courseid", 3L, "course_name", "Khóa cũ")));
        when(repo.findCurrentTermCourseIds()).thenReturn(List.of(1L, 2L));
        when(repo.findStudents(7L, 1L)).thenReturn(List.of(
            row(11, 2, 3, 80, 1),      // 30 → Vàng
            row(12, 1, 0, 90, 2)));    // 0 → không giữ
        when(repo.findStudents(7L, 2L)).thenReturn(List.of(
            row(21, 20, 3, 50, 0)));   // 40 + 30 + 10 + 10 = 90 → Đỏ
        Map<String, Object> out = new TeacherSupportService(repo, new DataProfile("real")).support(7L);
        @SuppressWarnings("unchecked") List<Map<String, Object>> students = (List<Map<String, Object>>) out.get("students");
        assertEquals(List.of(21L, 11L), students.stream().map(s -> s.get("userid")).toList());
        assertEquals(90, students.get(0).get("score"));
        assertEquals("RED", students.get(0).get("level"));
        assertEquals("YELLOW", students.get(1).get("level"));
        assertFalse(((List<?>) students.get(0).get("improvements")).isEmpty());
        verify(repo, never()).findStudents(7L, 3L);
        @SuppressWarnings("unchecked") List<Map<String, Object>> courses = (List<Map<String, Object>>) out.get("courses");
        assertEquals(1, courses.get(0).get("flagged"));
        assertEquals(2, courses.get(0).get("studentCount"));
    }
}
