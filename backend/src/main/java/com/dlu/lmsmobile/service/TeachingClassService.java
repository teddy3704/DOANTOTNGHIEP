package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.config.ClockConfig;
import com.dlu.lmsmobile.config.DataProfile;
import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.exception.InvalidRequestException;
import com.dlu.lmsmobile.repository.TeachingRepository;
import org.springframework.stereotype.Service;

import java.text.Normalizer;
import java.time.Instant;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

import static com.dlu.lmsmobile.service.Values.*;

/**
 * 21/11 — "Lớp tôi dạy": tổng quan nhẹ (nhóm thu gọn) + drill-down (lớp của một nhóm, sinh viên của một lớp).
 * <ul>
 *   <li>Đơn vị luôn là lớp học phần (courseid). Nhóm theo học kỳ (term_key) hoặc theo môn = mã học phần trong LMS
 *       (course_code). Lớp không có mã nằm ở nhóm "Chưa có mã môn trong LMS", không ghép theo tên.</li>
 *   <li>Mọi số tổng (lớp, lượt ghi danh, sinh viên duy nhất) tính trên CẢ tập đã lọc ở máy chủ, không phải trang
 *       đang hiển thị. Lượt ghi danh = số cặp (sinh viên, lớp); sinh viên duy nhất = số người khác nhau.</li>
 *   <li>Lọc/tìm/phân trang ở máy chủ, thứ tự ổn định (ngày bắt đầu giảm dần, rồi id lớp).</li>
 * </ul>
 */
@Service
public class TeachingClassService {
    public static final int MAX_LIMIT = 100;
    static final String NO_TERM = "_none", NO_CODE = "_nocode";
    private final TeachingRepository repo;
    private final boolean handInsOnly;

    public TeachingClassService(TeachingRepository repo, DataProfile profile) {
        this.repo = repo;
        this.handInsOnly = profile.handInsOnly();
    }

    // ------------------------------------------------------------------ 23/11 (E): so sánh tiến độ giữa các lớp

    /** Lớp có ít hơn tỷ lệ này sinh viên có số liệu tiến độ thì không xếp cùng nhóm với lớp đủ dữ liệu. */
    static final double MIN_COVERAGE = 0.5;

    /**
     * Tiến độ của các lớp trong một phạm vi (học kỳ và/hoặc mã môn), tách ba nhóm để không so sánh các lớp có mức
     * bao phủ khác nhau như nhau:
     * <ul>
     *   <li>comparable: có hoạt động có chấm điểm và ≥ 50% sinh viên của lớp có số liệu;</li>
     *   <li>lowCoverage: có số liệu nhưng < 50% sinh viên (con số chỉ đại diện phần nhỏ của lớp);</li>
     *   <li>noData: lớp chỉ có ghi danh, hoặc không có hoạt động có chấm điểm / không sinh viên nào có số liệu.</li>
     * </ul>
     * Mỗi lớp mang mẫu số (withProgress/roster), số hoạt động và phân bố (đủ, ≥ 50%, < 50%).
     */
    public Map<String, Object> comparison(long teacherId, String term, String subject) {
        List<Map<String, Object>> all = repo.classes(teacherId).stream().map(TeachingClassService::item).toList();
        Map<Long, Map<String, Object>> progress = new HashMap<>();
        for (Map<String, Object> r : repo.progressByClass(teacherId)) progress.put(lng(r.get("courseid")), r);
        List<Map<String, Object>> comparable = new ArrayList<>(), low = new ArrayList<>(), none = new ArrayList<>();
        Map<String, Integer> terms = new LinkedHashMap<>(), subjects = new LinkedHashMap<>();
        for (Map<String, Object> c : all) {
            terms.merge(keyOf(c, "term"), 1, Integer::sum);
            if (!inTerm(c, term)) continue;
            subjects.merge(keyOf(c, "subject"), 1, Integer::sum);
            if (subject != null && !subject.isBlank() && !"all".equals(subject) && !subject.equals(keyOf(c, "subject"))) {
                continue;
            }
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("courseId", c.get("courseId"));
            row.put("courseName", c.get("courseName"));
            row.put("courseCode", c.get("courseCode"));
            row.put("termLabel", c.get("termLabel"));
            row.put("termEstimated", c.get("termEstimated"));
            row.put("dataScope", c.get("dataScope"));
            long roster = lng(c.get("studentCount"));
            row.put("roster", roster);
            Map<String, Object> p = progress.get(lng(c.get("courseId")));
            long with = p == null ? 0 : lng(p.get("with_progress"));
            long tracked = p == null ? 0 : lng(p.get("tracked"));
            row.put("withProgress", with);
            row.put("trackedActivities", tracked);
            boolean full = "DAY_DU".equals(c.get("dataScope"));
            if (!full || tracked == 0 || with == 0) {
                row.put("reason", !full ? "ROSTER_ONLY" : tracked == 0 ? "NO_GRADED_ACTIVITY" : "NO_STUDENT_DATA");
                none.add(row);
                continue;
            }
            double avg = ((Number) p.get("avg_progress")).doubleValue();
            row.put("averageProgress", Math.round(avg * 10) / 10.0);
            row.put("allDone", lng(p.get("all_done")));
            row.put("atLeastHalf", lng(p.get("half")));
            row.put("belowHalf", lng(p.get("below_half")));
            double coverage = roster == 0 ? 0 : (double) with / roster;
            row.put("coverage", Math.round(coverage * 1000) / 10.0);
            (coverage >= MIN_COVERAGE ? comparable : low).add(row);
        }
        Comparator<Map<String, Object>> byProgress = Comparator.comparingDouble(
            (Map<String, Object> r) -> ((Number) r.get("averageProgress")).doubleValue()).reversed();
        comparable.sort(byProgress);
        low.sort(byProgress);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("term", term == null || term.isBlank() ? "all" : term);
        out.put("subject", subject == null || subject.isBlank() ? "all" : subject);
        out.put("terms", terms.entrySet().stream().map(e -> Map.<String, Object>of(
            "key", e.getKey(), "label", termLabel(e.getKey()), "classes", e.getValue())).toList());
        out.put("subjects", subjects.entrySet().stream().map(e -> Map.<String, Object>of(
            "key", e.getKey(), "label", NO_CODE.equals(e.getKey()) ? "Chưa có mã môn" : e.getKey(),
            "classes", e.getValue())).toList());
        out.put("minCoverage", (int) (MIN_COVERAGE * 100));
        out.put("dataAsOf", repo.latestLmsActivity());
        out.put("basis", handInsOnly
            ? "Tiến độ của một sinh viên = % hoạt động có chấm điểm đã nộp bài hoặc làm bài kiểm tra; tiến độ lớp = trung bình của các sinh viên có số liệu."
            : "Tiến độ của một sinh viên = % hoạt động được theo dõi đã hoàn thành; tiến độ lớp = trung bình của các sinh viên có số liệu.");
        out.put("comparable", comparable);
        out.put("lowCoverage", low);
        out.put("noData", none);
        return out;
    }

    // ------------------------------------------------------------------ summary + classes

    public Map<String, Object> summary(long teacherId, String term, String q, String groupBy) {
        String by = groupBy(groupBy);
        List<Map<String, Object>> all = repo.classes(teacherId).stream().map(TeachingClassService::item).toList();
        List<Map<String, Object>> searched = all.stream().filter(c -> matches(c, q)).toList();
        List<Map<String, Object>> filtered = searched.stream().filter(c -> inTerm(c, term)).toList();

        Map<String, List<Map<String, Object>>> grouped = group(filtered, by);
        List<Long> ids = new ArrayList<>();
        List<String> keys = new ArrayList<>();
        grouped.forEach((k, list) -> list.forEach(c -> {
            ids.add(lng(c.get("courseId")));
            keys.add(k);
        }));
        Map<String, Long> unique = repo.uniqueStudents(teacherId, ids, keys);

        List<Map<String, Object>> groups = new ArrayList<>();
        grouped.forEach((k, list) -> {
            Map<String, Object> g = new LinkedHashMap<>();
            g.put("key", k);
            g.put("label", groupLabel(by, k, list));
            g.put("classes", list.size());
            g.put("enrolments", list.stream().mapToLong(c -> lng(c.get("studentCount"))).sum());
            g.put("uniqueStudents", unique.getOrDefault(k, 0L));
            g.put("rosterOnly", list.stream().filter(c -> "CHI_GHI_DANH".equals(c.get("dataScope"))).count());
            g.put("estimatedTerm", list.stream().anyMatch(c -> Boolean.TRUE.equals(c.get("termEstimated"))));
            groups.add(g);
        });

        // Chip học kỳ: đếm trên tập đã tìm kiếm (chưa lọc học kỳ) để người dùng thấy mỗi học kỳ còn bao nhiêu lớp.
        List<Map<String, Object>> terms = new ArrayList<>();
        group(searched, "term").forEach((k, list) -> terms.add(Map.of("key", k, "label", termLabel(k),
            "classes", list.size())));

        Map<String, Object> totals = new LinkedHashMap<>();
        totals.put("classes", filtered.size());
        totals.put("enrolments", filtered.stream().mapToLong(c -> lng(c.get("studentCount"))).sum());
        totals.put("uniqueStudents", unique.getOrDefault("", 0L));
        totals.put("fullData", filtered.stream().filter(c -> "DAY_DU".equals(c.get("dataScope"))).count());
        totals.put("rosterOnly", filtered.stream().filter(c -> "CHI_GHI_DANH".equals(c.get("dataScope"))).count());
        totals.put("allClasses", all.size());

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("groupBy", by);
        out.put("term", term == null || term.isBlank() ? null : term);
        out.put("q", q == null || q.isBlank() ? null : q.trim());
        out.put("fullScope", repo.fullScope());
        out.put("totals", totals);
        out.put("terms", terms);
        out.put("groups", groups);
        return out;
    }

    public Map<String, Object> classes(long teacherId, String term, String q, String groupBy, String groupKey,
                                       int offset, int limit) {
        String by = groupBy(groupBy);
        checkPage(offset, limit);
        List<Map<String, Object>> rows = repo.classes(teacherId).stream().map(TeachingClassService::item)
            .filter(c -> matches(c, q)).filter(c -> inTerm(c, term))
            .filter(c -> groupKey == null || groupKey.isBlank() || groupKey.equals(keyOf(c, by)))
            .toList();
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("total", rows.size());
        out.put("offset", offset);
        out.put("limit", limit);
        out.put("items", rows.subList(Math.min(offset, rows.size()), Math.min(rows.size(), offset + limit)));
        return out;
    }

    public Map<String, Object> classDetail(long teacherId, long courseId) {
        check(teacherId, courseId);
        Map<String, Object> row = repo.oneClass(teacherId, courseId);
        if (row == null) throw new ForbiddenException("NOT_YOUR_CLASS");
        Map<String, Object> out = new LinkedHashMap<>(item(row));
        Map<String, Object> lms = new LinkedHashMap<>(repo.lmsAttendanceGrade(courseId));
        out.put("lmsAttendance", lms);
        return out;
    }

    public void check(long teacherId, long courseId) {
        if (!repo.teaches(teacherId, courseId)) throw new ForbiddenException("NOT_YOUR_CLASS");
    }

    // ------------------------------------------------------------------ students of one class

    public Map<String, Object> students(long teacherId, long courseId, String q, String groupBy, String groupKey,
                                        int offset, int limit, boolean presenting) {
        check(teacherId, courseId);
        checkPage(offset, limit);
        // 27/11 (C5): "lmsgroup" = nhóm sinh viên trên LMS, chỉ khi CSDL có moodle_ext và học phần có nhóm.
        boolean lmsGroups = repo.lmsGroupsAvailable(courseId);
        String by = "major".equals(groupBy) ? "major" : "lmsgroup".equals(groupBy) && lmsGroups ? "lmsgroup" : "cohort";
        // Chế độ trình chiếu: không tìm theo MSSV (tránh dò danh tính qua kết quả tìm).
        String prefix = presenting || q == null ? null : q.trim().replaceAll("\\D", "");
        Map<String, Object> cls = repo.oneClass(teacherId, courseId);
        boolean current = cls != null && Boolean.TRUE.equals(cls.get("in_progress"))
            && "DAY_DU".equals(cls.get("data_scope"));
        TeachingRepository.RosterPage page = repo.roster(teacherId, courseId, prefix, by,
            groupKey == null || groupKey.isBlank() ? null : groupKey, offset, limit);

        Map<Long, Map<String, Object>> metrics = new HashMap<>();
        if (current) {
            List<Long> ids = page.items().stream().map(r -> lng(r.get("userid"))).toList();
            for (Map<String, Object> m : repo.monitoring(teacherId, courseId, ids)) metrics.put(lng(m.get("userid")), m);
        }
        List<Map<String, Object>> items = new ArrayList<>();
        for (Map<String, Object> r : page.items()) {
            Map<String, Object> s = new LinkedHashMap<>();
            long id = lng(r.get("userid"));
            s.put("userId", id);
            s.put("student_code", r.get("student_code"));
            String methods = str(r.get("enrol_methods"));
            s.put("enrolMethods", methods == null || methods.isBlank() ? List.of() : List.of(methods.split(",")));
            s.put("group", r.get("grp"));
            Map<String, Object> m = metrics.get(id);
            if (m != null) {
                List<Map<String, Object>> reasons = RiskScore.breakdown(m.get("days_since_last_activity"),
                    lng(m.get("overdue_tasks")), num(m.get("progress")), lng(m.get("events_last_7_days")), handInsOnly);
                int score = RiskScore.total(reasons);
                s.put("level", LearningHealthService.level(score));
                s.put("score", score);
                s.put("topReason", reasons.isEmpty() ? null : reasons.stream()
                    .max(Comparator.comparingInt(x -> ((Number) x.get("points")).intValue())).get().get("label"));
                s.put("overdueTasks", lng(m.get("overdue_tasks")));
                s.put("progress", round1(num(m.get("progress"))));
            }
            items.add(s);
        }
        List<Map<String, Object>> groups = new ArrayList<>();
        for (Map<String, Object> g : page.groups()) {
            Object key = g.get("key");
            String k = key == null ? NO_TERM : key.toString();
            String none = "lmsgroup".equals(by) ? "Chưa vào nhóm" : "Chưa xác định";
            String many = "lmsgroup".equals(by) ? "Nhiều nhóm" : "Nhiều giá trị";
            groups.add(Map.of("key", k, "label", key == null ? none : "*".equals(k) ? many : k,
                "students", lng(g.get("n"))));
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("courseId", courseId);
        out.put("groupBy", by);
        out.put("lmsGroups", lmsGroups);
        out.put("classTotal", page.classTotal());
        out.put("total", page.total());
        out.put("offset", offset);
        out.put("limit", limit);
        out.put("levelsComputed", current);
        out.put("searchDisabled", presenting);
        out.put("groups", groups);
        out.put("items", items);
        return out;
    }

    // ------------------------------------------------------------------ pure helpers (tested)

    static String groupBy(String v) {
        if (v == null || v.isBlank() || "term".equals(v)) return "term";
        if ("subject".equals(v)) return "subject";
        throw new InvalidRequestException("groupBy must be term or subject");
    }

    static void checkPage(int offset, int limit) {
        if (offset < 0 || limit < 1 || limit > MAX_LIMIT) throw new InvalidRequestException("offset/limit out of range");
    }

    static Map<String, Object> item(Map<String, Object> r) {
        Map<String, Object> c = new LinkedHashMap<>();
        c.put("courseId", lng(r.get("courseid")));
        c.put("courseName", r.get("course_name"));
        c.put("courseShortname", r.get("course_shortname"));
        c.put("courseCode", r.get("course_code"));
        String termKey = str(r.get("term_key"));
        String source = str(r.get("term_source"));
        c.put("termKey", termKey);
        c.put("termLabel", termLabel(termKey == null ? NO_TERM : termKey));
        c.put("termSource", source);
        c.put("termEstimated", "NGAY_BAT_DAU".equals(source));
        c.put("startDate", day(r.get("startdate")));
        c.put("endDate", day(r.get("enddate")));
        c.put("dataScope", r.get("data_scope"));
        c.put("inProgress", Boolean.TRUE.equals(r.get("in_progress")));
        String roles = str(r.get("roles"));
        c.put("roles", roles == null || roles.isBlank() ? List.of() : List.of(roles.split(",")));
        c.put("studentCount", lng(r.get("student_count")));
        c.put("coTeachers", Math.max(0, lng(r.get("co_teachers"))));
        return c;
    }

    static String day(Object epoch) {
        long s = lng(epoch);
        return s <= 0 ? null : Instant.ofEpochSecond(s).atZone(ClockConfig.ANALYTICS_ZONE).toLocalDate().toString();
    }

    static String keyOf(Map<String, Object> c, String by) {
        if ("subject".equals(by)) {
            String code = str(c.get("courseCode"));
            return code == null || code.isBlank() ? NO_CODE : code;
        }
        String t = str(c.get("termKey"));
        return t == null ? NO_TERM : t;
    }

    static boolean inTerm(Map<String, Object> c, String term) {
        return term == null || term.isBlank() || "all".equals(term) || term.equals(keyOf(c, "term"));
    }

    /** Tìm không dấu, không phân biệt hoa thường, trên tên lớp, tên ngắn, mã môn và id lớp. */
    static boolean matches(Map<String, Object> c, String q) {
        if (q == null || q.isBlank()) return true;
        String needle = fold(q);
        String hay = fold(String.join(" ", Objects.toString(c.get("courseName"), ""),
            Objects.toString(c.get("courseShortname"), ""), Objects.toString(c.get("courseCode"), ""),
            String.valueOf(c.get("courseId"))));
        return Arrays.stream(needle.split("\\s+")).allMatch(hay::contains);
    }

    static String fold(String s) {
        String n = Normalizer.normalize(s.toLowerCase(Locale.ROOT).replace('đ', 'd'), Normalizer.Form.NFD);
        return n.replaceAll("\\p{M}+", "").trim();
    }

    /** Nhóm giữ thứ tự: học kỳ mới nhất trước, "Chưa xác định" cuối; môn theo mã, "Chưa có mã" cuối. */
    static Map<String, List<Map<String, Object>>> group(List<Map<String, Object>> rows, String by) {
        Map<String, List<Map<String, Object>>> m = rows.stream()
            .collect(Collectors.groupingBy(c -> keyOf(c, by), LinkedHashMap::new, Collectors.toList()));
        List<String> keys = new ArrayList<>(m.keySet());
        Comparator<String> order = "subject".equals(by)
            ? Comparator.comparing((String k) -> NO_CODE.equals(k)).thenComparing(Function.identity())
            : Comparator.comparing((String k) -> NO_TERM.equals(k)).thenComparing(TeachingClassService::termOrder);
        keys.sort(order);
        Map<String, List<Map<String, Object>>> out = new LinkedHashMap<>();
        for (String k : keys) out.put(k, m.get(k));
        return out;
    }

    /** "HK2 2025-2026" → sắp giảm dần theo năm rồi học kỳ. */
    static String termOrder(String key) {
        java.util.regex.Matcher x = java.util.regex.Pattern.compile("HK(\\d) (\\d{4})-(\\d{4})").matcher(key);
        if (!x.matches()) return "~" + key;
        return String.format("%04d%d", 9999 - Integer.parseInt(x.group(2)), 9 - Integer.parseInt(x.group(1)));
    }

    static String termLabel(String key) {
        return key == null || NO_TERM.equals(key) ? "Chưa xác định học kỳ" : key;
    }

    static String groupLabel(String by, String key, List<Map<String, Object>> list) {
        if (!"subject".equals(by)) return termLabel(key);
        if (NO_CODE.equals(key)) return "Chưa có mã môn trong LMS";
        // Tên hiển thị: tên lớp ngắn nhất của nhóm (chỉ để đọc; nhóm được xác định bằng mã).
        String name = list.stream().map(c -> Objects.toString(c.get("courseName"), ""))
            .min(Comparator.comparingInt(String::length)).orElse("");
        return key + (name.isBlank() ? "" : " · " + name);
    }
}
