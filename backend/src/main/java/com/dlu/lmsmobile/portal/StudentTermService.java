package com.dlu.lmsmobile.portal;

import com.dlu.lmsmobile.portal.PortalModels.CourseResult;
import com.dlu.lmsmobile.portal.PortalModels.Term;
import com.dlu.lmsmobile.service.LearningHealthService;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;

/**
 * HỌC KỲ (owner 13/11): mỗi học kỳ có những học phần nào, ghép hai nguồn ở máy chủ.
 * <ul>
 *   <li>Portal (bảng điểm sinh viên tự nhập, chỉ dữ liệu thật): mọi học phần đã đăng ký theo học kỳ, kể cả đang học.</li>
 *   <li>LMS: khóa sinh viên ghi danh; học kỳ và mã học phần từ view derived.course_terms (danh mục khóa học).</li>
 * </ul>
 * Ghép trong CÙNG học kỳ: bảng ghép tay (RealData) trước, rồi mã học phần, rồi tên trùng khớp sau khi bỏ hậu tố lớp.
 * Không ghép mơ hồ (nhiều ứng viên thì để riêng). Không bịa học phần, điểm hay học kỳ: thiếu thì ghi thiếu.
 */
@Service
public class StudentTermService {
    public static final String UNKNOWN = "UNKNOWN";

    private final LocalTranscriptService local;
    private final JdbcTemplate jdbc;
    private final LearningHealthService health;
    private volatile Boolean hasView;
    private volatile Boolean hasOtherFaculty;

    public StudentTermService(LocalTranscriptService local, JdbcTemplate jdbc, LearningHealthService health) {
        this.local = local;
        this.jdbc = jdbc;
        this.health = health;
    }

    /**
     * One enrolled LMS course with its term (null = unknown) and course code (null = none). {@code noGradeData}: a course
     * of another faculty (lms_mobile_group_real_v2 only) - the class exists on the LMS but the export has no grades for it,
     * so the app says "Có lớp trên LMS, chưa có điểm trong dữ liệu" and does not open Điểm cần đạt.
     */
    public record LmsCourse(long courseId, String name, String code, String termKey, boolean inProgress, boolean noGradeData,
                            boolean termFromStartDate) {
        public LmsCourse(long courseId, String name, String code, String termKey, boolean inProgress) {
            this(courseId, name, code, termKey, inProgress, false, false);
        }

        public LmsCourse(long courseId, String name, String code, String termKey, boolean inProgress, boolean noGradeData) {
            this(courseId, name, code, termKey, inProgress, noGradeData, false);
        }
    }

    /** Short warning of a course (current term only): level RED/YELLOW/GREEN and the heaviest reason. */
    public record Warning(String level, String reason) {
    }

    // ------------------------------------------------------------------ data access

    boolean view() {
        Boolean v = hasView;
        if (v == null) {
            try {
                v = Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass('derived.course_terms') IS NOT NULL", Boolean.class));
            } catch (RuntimeException e) {
                v = false;
            }
            hasView = v;
        }
        return v;
    }

    /** derived.other_faculty_enrolments exists only on lms_mobile_group_real_v2 (database/real/70_other_faculty.sql). */
    boolean otherFacultyView() {
        Boolean v = hasOtherFaculty;
        if (v == null) {
            try {
                v = Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass('derived.other_faculty_enrolments') IS NOT NULL", Boolean.class));
            } catch (RuntimeException e) {
                v = false;
            }
            hasOtherFaculty = v;
        }
        return v;
    }

    /** Other-faculty classes of this student (v2 only): course info and enrolment, never grades. */
    List<LmsCourse> otherFacultyCourses(Long userId) {
        if (!otherFacultyView()) return List.of();
        List<LmsCourse> out = new ArrayList<>();
        for (Map<String, Object> r : jdbc.queryForList("""
                SELECT courseid, course_name, course_code, term_key, term_source FROM derived.other_faculty_enrolments
                WHERE userid = ? ORDER BY courseid""", userId)) {
            out.add(new LmsCourse(((Number) r.get("courseid")).longValue(), Objects.toString(r.get("course_name"), "Khóa học"),
                (String) r.get("course_code"), (String) r.get("term_key"), false, true,
                "NGAY_BAT_DAU".equals(r.get("term_source"))));
        }
        return out;
    }

    List<LmsCourse> lmsCourses(Long userId) {
        String sql = view() ? """
            SELECT o.courseid, o.course_name, t.course_code, t.term_key, COALESCE(t.in_progress, false) AS in_progress
            FROM derived.student_course_overview o LEFT JOIN derived.course_terms t ON t.courseid = o.courseid
            WHERE o.userid = ? ORDER BY o.courseid""" : """
            SELECT o.courseid, o.course_name, NULL::text AS course_code, NULL::text AS term_key, false AS in_progress
            FROM derived.student_course_overview o WHERE o.userid = ? ORDER BY o.courseid""";
        List<LmsCourse> out = new ArrayList<>();
        for (Map<String, Object> r : jdbc.queryForList(sql, userId)) {
            out.add(new LmsCourse(((Number) r.get("courseid")).longValue(), Objects.toString(r.get("course_name"), "Khóa học"),
                (String) r.get("course_code"), (String) r.get("term_key"), Boolean.TRUE.equals(r.get("in_progress"))));
        }
        return out;
    }

    @SuppressWarnings("unchecked")
    Map<Long, Warning> warnings(Long userId) {
        Map<Long, Warning> out = new HashMap<>();
        try {
            for (Map<String, Object> c : (List<Map<String, Object>>) health.overview(userId).get("courses")) {
                List<Map<String, Object>> reasons = new ArrayList<>((List<Map<String, Object>>) c.get("reasons"));
                reasons.sort(Comparator.comparingInt(r -> -((Number) r.get("points")).intValue()));
                out.put(((Number) c.get("courseId")).longValue(),
                    new Warning((String) c.get("level"), reasons.isEmpty() ? null : (String) reasons.get(0).get("label")));
            }
        } catch (RuntimeException e) {
            // no warning data: the list still shows every course
        }
        return out;
    }

    public Map<String, Object> terms(Long userId) {
        Optional<LocalTranscriptService.Parsed> parsed = local.parsed(userId);
        List<LmsCourse> lms = new ArrayList<>(lmsCourses(userId));
        lms.addAll(otherFacultyCourses(userId));
        return merge(parsed.map(LocalTranscriptService.Parsed::terms).orElse(List.of()), parsed.isPresent(),
            lms, parsed.isPresent() ? local.manualLinks(userId) : Map.of(), warnings(userId));
    }

    // ------------------------------------------------------------------ pure merge

    /** "HK1 2024-2025" for a standard Portal term; the raw text otherwise. */
    static String portalKey(Term t) {
        return t.termId() != null && t.termId().matches("HK[1-3]") && t.yearStudy() != null && t.yearStudy().matches("\\d{4}-\\d{4}")
            ? t.termId() + " " + t.yearStudy() : (t.termId() + " " + t.yearStudy()).trim();
    }

    /** Sort key: newest first; HK3 after HK2 of the same year; unknown last. */
    static long order(String key) {
        if (key == null || UNKNOWN.equals(key)) return Long.MIN_VALUE;
        java.util.regex.Matcher m = java.util.regex.Pattern.compile("HK([1-3]) (\\d{4})-\\d{4}").matcher(key);
        return m.matches() ? Long.parseLong(m.group(2)) * 10 + Long.parseLong(m.group(1)) : Long.MIN_VALUE + 1;
    }

    /** Course name without the class suffix, year and punctuation: "Lập trình Web - CTK49A" → "lap trinh web". */
    static String nameKey(String s) {
        String n = LocalTranscriptService.normalize(s == null ? "" : s.replaceAll("\\(.*?\\)", " "));
        n = n.replaceAll("\\b(ct|av|dk|vl|vt|qt|kt|ctk|k)\\s?\\d{2}[a-z]{0,3}\\b", " ").replaceAll("\\b20\\d\\d\\b", " ");
        return n.replaceAll("\\s+", " ").trim();
    }

    public static Map<String, Object> merge(List<Term> portalTerms, boolean portalAvailable, List<LmsCourse> lms,
                                            Map<String, Long> manual, Map<Long, Warning> warnings) {
        Map<String, List<Map<String, Object>>> byTerm = new LinkedHashMap<>();
        Map<String, Term> termOf = new HashMap<>();
        Set<Long> used = new HashSet<>();
        for (Term t : portalTerms) {
            String key = portalKey(t);
            termOf.put(key, t);
            List<LmsCourse> candidates = lms.stream().filter(c -> key.equals(c.termKey())).toList();
            List<Map<String, Object>> rows = byTerm.computeIfAbsent(key, k -> new ArrayList<>());
            for (CourseResult c : t.courses()) {
                LmsCourse match = matchOne(c, candidates, manual, used);
                if (match != null) used.add(match.courseId());
                rows.add(portalRow(c, match, warnings));
            }
        }
        for (LmsCourse c : lms) {
            if (used.contains(c.courseId())) continue;
            String key = c.termKey() == null ? UNKNOWN : c.termKey();
            byTerm.computeIfAbsent(key, k -> new ArrayList<>()).add(lmsRow(c, portalAvailable && termOf.containsKey(key), warnings));
        }
        List<String> keys = new ArrayList<>(byTerm.keySet());
        keys.sort(Comparator.comparingLong(StudentTermService::order).reversed().thenComparing(Comparator.naturalOrder()));
        String current = null;
        for (String k : keys) {
            boolean active = byTerm.get(k).stream().anyMatch(r -> Boolean.TRUE.equals(r.get("inProgress")));
            if (active && !UNKNOWN.equals(k)) {
                current = k;
                break;
            }
        }
        List<Map<String, Object>> terms = new ArrayList<>();
        for (String k : keys) {
            List<Map<String, Object>> rows = byTerm.get(k);
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("key", k);
            m.put("label", UNKNOWN.equals(k) ? "Chưa xác định học kỳ" : k);
            m.put("current", k.equals(current));
            m.put("summary", summary(rows, termOf.get(k)));
            m.put("courses", rows);
            terms.add(m);
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("complete", portalAvailable);
        out.put("note", portalAvailable ? null
            : "Chỉ gồm học phần có lớp trên LMS. Danh sách đầy đủ cần bảng điểm Portal.");
        out.put("currentTerm", current);
        out.put("terms", terms);
        return out;
    }

    /** Manual map → course code → exact name key; ambiguous (several) never matches. */
    static LmsCourse matchOne(CourseResult c, List<LmsCourse> candidates, Map<String, Long> manual, Set<Long> used) {
        String code = c.courseId() == null ? null : c.courseId().toUpperCase(Locale.ROOT);
        List<LmsCourse> free = candidates.stream().filter(x -> !used.contains(x.courseId())).toList();
        Long linked = code == null ? null : manual.get(code);
        if (linked != null) {
            for (LmsCourse x : free) if (x.courseId() == linked) return x;
        }
        if (code != null) {
            List<LmsCourse> byCode = free.stream().filter(x -> code.equalsIgnoreCase(x.code())).toList();
            if (byCode.size() == 1) return byCode.get(0);
        }
        String key = nameKey(c.name());
        if (key.isEmpty()) return null;
        List<LmsCourse> byName = free.stream().filter(x -> key.equals(nameKey(x.name()))).toList();
        return byName.size() == 1 ? byName.get(0) : null;
    }

    static Map<String, Object> portalRow(CourseResult c, LmsCourse lms, Map<Long, Warning> warnings) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("code", c.courseId());
        m.put("name", c.name());
        m.put("credits", c.credits());
        boolean scored = c.scored();
        String status = !scored ? "IN_PROGRESS" : !c.gather() ? "NOT_GPA" : !c.passed() ? "FAILED" : "SCORED";
        m.put("status", status);
        m.put("inProgress", !scored);
        m.put("score10", n2(c.score10()));
        m.put("score4", n2(c.score4()));
        m.put("letter", c.letter());
        m.put("source", lms == null ? "PORTAL_ONLY" : "BOTH");
        putLms(m, lms, warnings);
        return m;
    }

    static Map<String, Object> lmsRow(LmsCourse c, boolean termHasPortal, Map<Long, Warning> warnings) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("code", c.code());
        m.put("name", c.name());
        m.put("credits", null);
        m.put("status", c.inProgress() ? "IN_PROGRESS" : c.noGradeData() ? "LMS_NO_GRADES" : "LMS_ONLY");
        m.put("inProgress", c.inProgress());
        m.put("score10", null);
        m.put("score4", null);
        m.put("letter", null);
        m.put("source", "LMS_ONLY");
        m.put("notInPortal", termHasPortal);
        // The term of this row comes from the LMS side; say so when it was guessed from the start date (v2 only).
        m.put("termFromStartDate", c.termFromStartDate());
        putLms(m, c, warnings);
        return m;
    }

    static void putLms(Map<String, Object> m, LmsCourse lms, Map<Long, Warning> warnings) {
        // A class of another faculty has no grade data: no lmsCourseId, so nothing opens Điểm cần đạt for it.
        boolean noGrades = lms != null && lms.noGradeData();
        m.put("lmsCourseId", lms == null || noGrades ? null : lms.courseId());
        m.put("lmsNoGrades", noGrades);
        Warning w = lms == null ? null : warnings.get(lms.courseId());
        m.put("level", w == null ? null : w.level());
        m.put("reason", w == null || "GREEN".equals(w.level()) ? null : w.reason());
    }

    /** Học phần đã đăng ký, tổng tín chỉ (chỉ dòng có tín chỉ), số đang học, GPA học kỳ khi đã có đủ điểm. */
    static Map<String, Object> summary(List<Map<String, Object>> rows, Term portal) {
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("courses", rows.size());
        s.put("credits", rows.stream().filter(r -> r.get("credits") instanceof Integer).mapToInt(r -> (Integer) r.get("credits")).sum());
        long inProgress = rows.stream().filter(r -> Boolean.TRUE.equals(r.get("inProgress"))).count();
        s.put("inProgress", inProgress);
        s.put("lmsOnly", rows.stream().filter(r -> "LMS_ONLY".equals(r.get("source"))).count());
        boolean allScored = portal != null && portal.courses().stream().filter(CourseResult::gather).allMatch(CourseResult::scored);
        s.put("gpa4", allScored ? n2(portal.gpa4()) : null);
        s.put("gpa10", allScored ? n2(portal.gpa10()) : null);
        return s;
    }

    static BigDecimal n2(BigDecimal v) {
        return v == null ? null : v.setScale(2, RoundingMode.HALF_UP);
    }
}
