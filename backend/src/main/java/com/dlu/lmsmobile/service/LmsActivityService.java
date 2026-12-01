package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.exception.ResourceNotFoundException;
import com.dlu.lmsmobile.repository.InsightsRepository;
import com.dlu.lmsmobile.repository.LmsActivityRepository;
import com.dlu.lmsmobile.repository.SchemaFeatures;
import org.springframework.stereotype.Service;

import java.time.Instant;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static com.dlu.lmsmobile.service.Values.lng;

/**
 * 27/11 (C3) — hoạt động trên LMS từ nhật ký (chỉ số THAM KHẢO, không tính vào mức cảnh báo/RiskScore: nhật ký chỉ có
 * học kỳ hiện tại, chưa có kết quả cuối kỳ để đánh giá khả năng dự báo). Mốc = thời điểm xuất dữ liệu.
 * Quyền: sinh viên chỉ học phần mình ghi danh; giảng viên chỉ lớp mình dạy và sinh viên trong danh sách lớp đó
 * (cùng cơ chế PathIdentity + kiểm lớp như các endpoint lớp học khác).
 */
@Service
public class LmsActivityService {
    static final String NOTE = "Chỉ số tham khảo, không tính vào mức cảnh báo";
    static final ZoneId VN = ZoneId.of("Asia/Ho_Chi_Minh");
    static final int INACTIVE_DAYS = 14;

    private final LmsActivityRepository repo;
    private final SchemaFeatures features;
    private final InsightsRepository insights;
    private final TeachingClassService classes;

    public LmsActivityService(LmsActivityRepository repo, SchemaFeatures features, InsightsRepository insights,
                              TeachingClassService classes) {
        this.repo = repo;
        this.features = features;
        this.insights = insights;
        this.classes = classes;
    }

    public Map<String, Object> forStudent(long userId, long courseId) {
        if (!insights.isEnrolled(userId, courseId)) throw new ResourceNotFoundException("Student course not found");
        if (!features.moodleExt()) return unavailable();
        return card(repo.asOf(), repo.studentCourse(userId, courseId), null, null);
    }

    public Map<String, Object> forTeacher(long teacherId, long courseId, long studentId) {
        classes.check(teacherId, courseId);
        if (!features.moodleExt()) return unavailable();
        if (!repo.inRoster(courseId, studentId)) throw new ForbiddenException("NOT_IN_YOUR_CLASS");
        return card(repo.asOf(), repo.studentCourse(studentId, courseId), repo.weekly(studentId, courseId),
            repo.groupsOf(studentId, courseId), repo.daily(studentId, courseId));
    }

    public Map<String, Object> classSummary(long teacherId, long courseId) {
        classes.check(teacherId, courseId);
        if (!features.moodleExt()) return unavailable();
        Map<String, Object> s = repo.classSummary(courseId);
        Map<String, Object> out = base(repo.asOf());
        out.put("students", lng(s.get("students")));
        out.put("noData", lng(s.get("no_data")));
        out.put("inactiveDays", INACTIVE_DAYS);
        out.put("inactive", lng(s.get("inactive_14")));
        out.put("hasGroups", repo.courseHasGroups(courseId));
        return out;
    }

    static Map<String, Object> unavailable() {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("available", false);
        return m;
    }

    static Map<String, Object> base(Long asOf) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("available", true);
        m.put("asOf", asOf == null ? null : Instant.ofEpochSecond(asOf).atZone(VN).toLocalDate().toString());
        m.put("note", NOTE);
        return m;
    }

    /** Một sinh viên × học phần. Không có sự kiện nào: hasData = false (ứng dụng hiện "Chưa có dữ liệu truy cập", không hiện 0). */
    static Map<String, Object> card(Long asOf, Map<String, Object> row, List<Map<String, Object>> weekly, List<String> groups) {
        return card(asOf, row, weekly, groups, null);
    }

    /** 01/12: daily = ngày có hoạt động (giảng viên bấm một cột tuần để xem sinh viên vào học ngày nào, mấy giờ). */
    static Map<String, Object> card(Long asOf, Map<String, Object> row, List<Map<String, Object>> weekly, List<String> groups,
                                    List<Map<String, Object>> daily) {
        Map<String, Object> out = base(asOf);
        out.put("hasData", row != null);
        if (row != null) {
            long last = lng(row.get("last_access"));
            out.put("lastAccess", Instant.ofEpochSecond(last).atZone(VN).toLocalDate().toString());
            out.put("daysSinceLastAccess", asOf == null ? null : daysBetween(last, asOf));
            out.put("activeDays14", lng(row.get("active_days_14")));
            out.put("resourceViews", lng(row.get("resource_views")));
            out.put("assignmentViews", lng(row.get("assignment_views")));
        }
        if (weekly != null) {
            List<Map<String, Object>> w = new ArrayList<>();
            for (Map<String, Object> r : weekly) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("weekStart", String.valueOf(r.get("week_start")));
                m.put("events", lng(r.get("events")));
                w.add(m);
            }
            out.put("weekly", w);
        }
        if (groups != null) out.put("groups", groups);
        if (daily != null) {
            List<Map<String, Object>> d = new ArrayList<>();
            for (Map<String, Object> r : daily) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("date", String.valueOf(r.get("day")));
                m.put("events", lng(r.get("events")));
                m.put("firstAt", r.get("first_at"));
                m.put("lastAt", r.get("last_at"));
                d.add(m);
            }
            out.put("daily", d);
        }
        return out;
    }

    /** Số ngày theo lịch Việt Nam giữa lần vào cuối và mốc (0 = cùng ngày). */
    static long daysBetween(long fromEpoch, long toEpoch) {
        return java.time.temporal.ChronoUnit.DAYS.between(
            Instant.ofEpochSecond(fromEpoch).atZone(VN).toLocalDate(), Instant.ofEpochSecond(toEpoch).atZone(VN).toLocalDate());
    }
}
