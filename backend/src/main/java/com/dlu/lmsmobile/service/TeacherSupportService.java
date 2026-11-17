package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.repository.TeacherRepository;
import org.springframework.stereotype.Service;

import java.time.Clock;
import java.util.*;

import static com.dlu.lmsmobile.service.Values.*;

/**
 * TINH-GON C3/C4: tab "Cần hỗ trợ" của giảng viên.
 * <ul>
 *   <li>Gộp mọi khóa giảng viên này dạy (vai trò giảng viên trong ngữ cảnh khóa, kiểm ở view
 *       teacher_student_monitoring; dữ liệu thật: chỉ khóa học kỳ hiện tại).</li>
 *   <li>Mỗi sinh viên một dòng: khóa nặng nhất (điểm theo dõi cao nhất, rồi nhiều bài quá hạn nhất), các khóa
 *       khác cũng có nguy cơ ghi kèm. Chỉ giữ từ ngưỡng Vàng.</li>
 *   <li>Lý do: {@link RiskScore#breakdown} trên cùng cột với ClassInsightsService; kịch bản lên mức:
 *       {@link RiskImprovement}; đề xuất hỗ trợ: quy tắc theo mã lý do (là gợi ý, không phải chẩn đoán).</li>
 * </ul>
 * Chỉ đọc. MSSV/ẩn danh do TeacherAnonymizer quyết định như mọi API giảng viên.
 */
@Service
public class TeacherSupportService {
    private final TeacherRepository teachers;
    private final boolean handInsOnly;
    private final Clock clock;

    public TeacherSupportService(TeacherRepository teachers, DataProfile profile, Clock clock) {
        this.teachers = teachers;
        this.handInsOnly = profile.handInsOnly();
        this.clock = clock;
    }

    public Map<String, Object> support(Long teacherId) {
        List<Map<String, Object>> courses = teachers.findCoursesByTeacherId(teacherId);
        if (handInsOnly) {
            Set<Long> current = new HashSet<>(teachers.findCurrentTermCourseIds());
            courses = courses.stream().filter(c -> current.contains(lng(c.get("courseid")))).toList();
        }
        long now = clock.instant().getEpochSecond();
        Map<Long, List<Map<String, Object>>> byStudent = new LinkedHashMap<>();
        List<Map<String, Object>> courseOut = new ArrayList<>();
        for (Map<String, Object> c : courses) {
            long courseId = lng(c.get("courseid"));
            String name = str(c.get("course_name")), shortName = str(c.get("course_shortname"));
            List<Map<String, Object>> rows = teachers.findStudents(teacherId, courseId);
            List<Map<String, Object>> flagged = new ArrayList<>();
            for (Map<String, Object> s : rows) {
                Map<String, Object> m = entry(s, courseId, name, shortName, handInsOnly);
                if (m != null) flagged.add(m);
            }
            if (!flagged.isEmpty()) {
                Map<Long, List<Map<String, Object>>> tasks = new HashMap<>();
                for (Map<String, Object> t : teachers.findOpenTasks(teacherId, courseId)) {
                    tasks.computeIfAbsent(lng(t.get("userid")), k -> new ArrayList<>()).add(task(t, now));
                }
                for (Map<String, Object> m : flagged) {
                    m.put("tasks", tasks.getOrDefault(lng(m.get("userid")), List.of()));
                    byStudent.computeIfAbsent(lng(m.get("userid")), k -> new ArrayList<>()).add(m);
                }
            }
            Map<String, Object> co = new LinkedHashMap<>();
            co.put("courseId", courseId);
            co.put("courseName", name);
            co.put("courseShortname", shortName);
            co.put("studentCount", rows.size());
            co.put("flagged", flagged.size());
            courseOut.add(co);
        }
        List<Map<String, Object>> students = new ArrayList<>();
        for (List<Map<String, Object>> perCourse : byStudent.values()) students.add(merge(perCourse));
        students.sort(ORDER);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("thresholds", RiskImprovement.thresholds());
        out.put("courses", courseOut);
        out.put("students", students);
        return out;
    }

    /** Điểm theo dõi giảm dần, rồi số bài quá hạn giảm dần, rồi id (ổn định). */
    static final Comparator<Map<String, Object>> ORDER = Comparator
        .comparingInt((Map<String, Object> m) -> -((Number) m.get("score")).intValue())
        .thenComparingLong(m -> -lng(((Map<?, ?>) m.get("metrics")).get("overdueTasks")))
        .thenComparingLong(m -> lng(m.get("userid")));

    /** Dòng của khóa nặng nhất, kèm danh sách mọi khóa có nguy cơ (khóa nặng nhất đứng đầu). */
    static Map<String, Object> merge(List<Map<String, Object>> perCourse) {
        List<Map<String, Object>> sorted = new ArrayList<>(perCourse);
        sorted.sort(ORDER);
        Map<String, Object> worst = new LinkedHashMap<>(sorted.get(0));
        worst.put("courseCount", sorted.size());
        worst.put("courseDetails", sorted);
        return worst;
    }

    static Map<String, Object> task(Map<String, Object> t, long now) {
        Map<String, Object> m = new LinkedHashMap<>();
        long due = lng(t.get("due_time"));
        boolean overdue = "overdue".equals(str(t.get("task_status")));
        m.put("title", t.get("title"));
        m.put("type", t.get("task_type"));
        m.put("dueTime", due > 0 ? due : null);
        m.put("status", overdue ? "OVERDUE" : "PENDING");
        m.put("submitted", false);
        m.put("overdueDays", overdue && due > 0 ? Math.max(0, (now - due) / 86400) : null);
        return m;
    }

    /** One watch-list row for one course, or null under the Vàng threshold. */
    static Map<String, Object> entry(Map<String, Object> s, long courseId, String courseName, String shortName,
                                     boolean handInsOnly) {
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
        m.put("courseShortname", shortName);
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
        m.put("suggestions", suggestions(reasons, handInsOnly));
        return m;
    }

    /** Gợi ý hỗ trợ theo quy tắc, theo thứ tự lý do nặng nhất trước. */
    static List<Map<String, Object>> suggestions(List<Map<String, Object>> reasons, boolean handInsOnly) {
        List<Map<String, Object>> sorted = new ArrayList<>(reasons);
        sorted.sort(Comparator.comparingInt(r -> -((Number) r.get("points")).intValue()));
        LinkedHashMap<String, String> out = new LinkedHashMap<>();
        for (Map<String, Object> r : sorted) {
            switch (String.valueOf(r.get("code"))) {
                case "OVERDUE" -> out.putIfAbsent("REMIND_OVERDUE",
                    "Nhắc sinh viên nộp các bài quá hạn; cân nhắc gia hạn nếu có lý do chính đáng.");
                case "INACTIVE", "NO_RECENT_EVENTS" -> out.putIfAbsent("CONTACT",
                    handInsOnly ? "Sinh viên lâu không nộp bài: liên hệ trực tiếp hoặc báo cố vấn học tập."
                        : "Sinh viên lâu không vào khóa học: liên hệ trực tiếp hoặc báo cố vấn học tập.");
                case "LOW_PROGRESS" -> out.putIfAbsent("GUIDE_REMAINING",
                    "Tiến độ thấp: hướng dẫn sinh viên làm các bài còn lại theo thứ tự hạn nộp.");
                default -> {
                }
            }
        }
        List<Map<String, Object>> list = new ArrayList<>();
        out.forEach((code, text) -> list.add(Map.of("code", code, "text", text)));
        return list;
    }
}
