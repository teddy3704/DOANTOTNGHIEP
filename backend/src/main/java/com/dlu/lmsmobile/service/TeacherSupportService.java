package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.springframework.stereotype.Service;

import java.util.*;

import static com.dlu.lmsmobile.service.Values.*;

/**
 * TINH-GON 2.3: tab "Cần hỗ trợ" của giảng viên. Gộp mọi khóa đang dạy (dữ liệu thật: chỉ khóa học kỳ hiện tại),
 * giữ sinh viên có điểm theo dõi từ ngưỡng Vàng, kèm lý do ({@link RiskScore#breakdown}, cùng cột với
 * ClassInsightsService) và kịch bản lên mức tốt hơn ({@link RiskImprovement}). Chỉ đọc; tên được ẩn danh
 * bởi TeacherAnonymizer trên dữ liệu thật như mọi API giảng viên khác.
 */
@Service
public class TeacherSupportService {
    private final TeacherRepository teachers;
    private final boolean handInsOnly;

    public TeacherSupportService(TeacherRepository teachers, DataProfile profile) {
        this.teachers = teachers;
        this.handInsOnly = profile.handInsOnly();
    }

    public Map<String, Object> support(Long teacherId) {
        List<Map<String, Object>> courses = teachers.findCoursesByTeacherId(teacherId);
        if (handInsOnly) {
            Set<Long> current = new HashSet<>(teachers.findCurrentTermCourseIds());
            courses = courses.stream().filter(c -> current.contains(lng(c.get("courseid")))).toList();
        }
        List<Map<String, Object>> students = new ArrayList<>();
        List<Map<String, Object>> courseOut = new ArrayList<>();
        for (Map<String, Object> c : courses) {
            long courseId = lng(c.get("courseid"));
            List<Map<String, Object>> rows = teachers.findStudents(teacherId, courseId);
            int flagged = 0;
            for (Map<String, Object> s : rows) {
                Map<String, Object> m = entry(s, courseId, str(c.get("course_name")), handInsOnly);
                if (m == null) continue;
                students.add(m);
                flagged++;
            }
            Map<String, Object> co = new LinkedHashMap<>();
            co.put("courseId", courseId);
            co.put("courseName", str(c.get("course_name")));
            co.put("courseShortname", str(c.get("course_shortname")));
            co.put("studentCount", rows.size());
            co.put("flagged", flagged);
            courseOut.add(co);
        }
        students.sort(Comparator.comparingInt((Map<String, Object> m) -> -((Number) m.get("score")).intValue())
            .thenComparing(m -> lng(m.get("courseId")))
            .thenComparing(m -> lng(m.get("userid"))));
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("thresholds", RiskImprovement.thresholds());
        out.put("courses", courseOut);
        out.put("students", students);
        return out;
    }

    /** One watch-list row, or null under the Vàng threshold. */
    static Map<String, Object> entry(Map<String, Object> s, long courseId, String courseName, boolean handInsOnly) {
        Object inactive = s.get("days_since_last_activity");
        long overdue = lng(s.get("overdue_tasks"));
        Double progress = num(s.get("progress"));
        long events = lng(s.get("events_last_7_days"));
        List<Map<String, Object>> reasons = RiskScore.breakdown(inactive, overdue, progress, events, handInsOnly);
        int score = RiskScore.total(reasons);
        if (score < RiskScore.WATCH) return null;
        long completed = lng(s.get("completed_activities")), total = lng(s.get("total_tracked_activities"));
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("userid", s.get("userid"));
        m.put("fullname", s.get("fullname"));
        m.put("student_code", s.get("student_code"));
        m.put("courseId", courseId);
        m.put("courseName", courseName);
        m.put("score", score);
        m.put("level", LearningHealthService.level(score));
        m.put("reasons", reasons);
        Map<String, Object> metrics = new LinkedHashMap<>();
        metrics.put("daysSinceLastActivity", inactive);
        metrics.put("overdueTasks", overdue);
        metrics.put("progress", round1(progress));
        metrics.put("eventsLast7Days", events);
        metrics.put("completedActivities", completed);
        metrics.put("totalActivities", total);
        metrics.put("averageGrade", round1(num(s.get("average_grade"))));
        m.put("metrics", metrics);
        m.put("improvements", RiskImprovement.improvements(inactive, overdue, progress, events, completed, total, handInsOnly));
        return m;
    }
}
