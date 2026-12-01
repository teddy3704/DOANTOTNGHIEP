package com.dlu.lmsmobile.service;

import com.dlu.lmsmobile.exception.ConflictException;
import com.dlu.lmsmobile.exception.ForbiddenException;
import com.dlu.lmsmobile.exception.InvalidRequestException;
import com.dlu.lmsmobile.exception.ResourceNotFoundException;
import com.dlu.lmsmobile.repository.AttendanceRepository;
import com.dlu.lmsmobile.repository.TeachingRepository;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeParseException;
import java.util.*;
import java.util.regex.Pattern;

import static com.dlu.lmsmobile.service.Values.*;

/**
 * 21/11 — điểm danh hai nguồn.
 * <ul>
 *   <li><b>LMS (chỉ đọc):</b> bản xuất thật không có attendance_sessions/log; chỉ có điểm của mục điểm danh
 *       (grade item mod/attendance) → "Điểm chuyên cần từ LMS", không phải số buổi hay tỷ lệ có mặt.</li>
 *   <li><b>App:</b> buổi của một lớp học phần; chỉ giảng viên được phân công (derived.teaching_assignments) tạo và
 *       ghi; danh sách sinh viên là ảnh chụp ghi danh lúc tạo buổi. Mặc định "Chưa ghi nhận". Nháp → Chốt;
 *       sửa sau chốt cần lý do và có nhật ký. Hủy buổi = không tính.</li>
 *   <li><b>Cách tính:</b> buổi được tính = đã chốt, không hủy, ngày buổi ≤ hôm nay. Tỷ lệ có mặt =
 *       (Có mặt + Đi trễ) / (Có mặt + Đi trễ + Vắng); Vắng có phép và Chưa ghi nhận không vào mẫu số. Số của lớp
 *       là tổng gộp mọi lượt, không phải trung bình các tỷ lệ. Hai nguồn không bao giờ cộng thành một tỷ lệ.</li>
 *   <li><b>Ghi an toàn:</b> mỗi lệnh ghi mang requestId (retry trả lại kết quả cũ, không ghi hai lần) và version
 *       (lệch → 409 VERSION_CONFLICT, client tải lại và đối chiếu). Một transaction cho mỗi lệnh.</li>
 *   <li><b>Dữ liệu thử:</b> app.attendance.test-data=true → buổi tạo ra có is_test = true và tiến trình chỉ đọc
 *       dữ liệu thử; mặc định false → dữ liệu thử không xuất hiện ở bất kỳ số liệu nào.</li>
 * </ul>
 * Không ghi gì vào LMS, không đổi điểm chuyên cần/GPA. Không ghi payload điểm danh vào log.
 */
@Service
public class AttendanceService {
    public static final Set<String> STATUSES = Set.of("PRESENT", "LATE", "EXCUSED", "ABSENT");
    static final Pattern UUID_RE = Pattern.compile("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$");
    static final int MAX_MARKS = 1000;
    private final AttendanceRepository repo;
    private final TeachingRepository teaching;
    private final boolean test;
    private final Clock clock;
    private final ObjectMapper json = new ObjectMapper();

    public AttendanceService(AttendanceRepository repo, TeachingRepository teaching,
                             @Value("${app.attendance.test-data:false}") boolean test, Clock clock) {
        this.repo = repo;
        this.teaching = teaching;
        this.test = test;
        this.clock = clock;
    }

    public record Create(String requestId, String title, String date, String startTime) {
    }

    /**
     * One student's new status. {@code expected} (23/11) = the status the teacher saw when making the change
     * ("UNMARKED" for none); used by a merge save to detect that someone else changed the same student.
     */
    public record Mark(Long userId, String status, String expected) {
        public Mark(Long userId, String status) {
            this(userId, status, null);
        }
    }

    /**
     * {@code merge} (23/11): the client's version may be older. Each mark is then applied only if that
     * student's status on the server still equals {@code expected} (or already equals the new status);
     * otherwise nothing is written and 409 MARK_CONFLICT lists the students changed elsewhere.
     */
    public record Save(String requestId, Integer version, List<Mark> marks, String reason, Boolean merge) {
        public Save(String requestId, Integer version, List<Mark> marks, String reason) {
            this(requestId, version, marks, reason, null);
        }
    }

    static final String UNMARKED = "UNMARKED";

    public record Finalize(String requestId, Integer version, Boolean allowUnmarked) {
    }

    public record Cancel(String requestId, Integer version, String reason) {
    }

    public record Bulk(String requestId, Integer version, String status) {
    }

    // ------------------------------------------------------------------ teacher: class overview

    public Map<String, Object> classAttendance(long teacherId, long courseId) {
        checkClass(teacherId, courseId);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("courseId", courseId);
        out.put("lms", lms(courseId));
        Map<String, Object> app = new LinkedHashMap<>();
        app.put("available", repo.available());
        app.put("testData", test);
        if (repo.available()) {
            List<Map<String, Object>> sessions = new ArrayList<>();
            for (Map<String, Object> s : repo.sessions(courseId, test)) sessions.add(sessionRow(s, teacherId));
            app.put("sessions", sessions);
            app.put("stats", stats(repo.classStats(courseId, test, today())));
        }
        out.put("app", app);
        return out;
    }

    /** 01/12 — ngưỡng nhóm chuyên cần (tỷ lệ có mặt = (có mặt + trễ) / (có mặt + trễ + vắng), như stats()). */
    static final double REGULAR_MIN_RATE = 90.0, FREQUENT_ABSENT_MAX_RATE = 80.0;
    static final long REGULAR_MAX_ABSENT = 1, FREQUENT_ABSENT_MIN = 3;

    static String attendanceGroup(Map<String, Object> st) {
        long absent = lng(st.get("absent"));
        Object rate = st.get("attendanceRate");
        if (lng(st.get("countedSessions")) == 0 || rate == null) return "NO_DATA";
        double r = ((Number) rate).doubleValue();
        if (absent >= FREQUENT_ABSENT_MIN || r < FREQUENT_ABSENT_MAX_RATE) return "FREQUENT_ABSENT";
        if (r >= REGULAR_MIN_RATE && absent <= REGULAR_MAX_ABSENT) return "REGULAR";
        return "NORMAL";
    }

    /**
     * 01/12 — tổng hợp chuyên cần của lớp (chỉ đọc; dữ liệu điểm danh từ Portal đào tạo): từng sinh viên với số buổi
     * có mặt/trễ/có phép/vắng, tỷ lệ có mặt và nhóm (đi học đều / vắng nhiều). Vắng nhiều xếp trước.
     */
    public Map<String, Object> summary(long teacherId, long courseId) {
        checkClass(teacherId, courseId);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("courseId", courseId);
        out.put("regularMinRate", REGULAR_MIN_RATE);
        out.put("regularMaxAbsent", REGULAR_MAX_ABSENT);
        out.put("frequentAbsentMin", FREQUENT_ABSENT_MIN);
        out.put("frequentAbsentMaxRate", FREQUENT_ABSENT_MAX_RATE);
        List<Map<String, Object>> students = new ArrayList<>();
        Map<String, Long> groups = new LinkedHashMap<>();
        for (String g : List.of("FREQUENT_ABSENT", "NORMAL", "REGULAR", "NO_DATA")) groups.put(g, 0L);
        long counted = 0;
        if (repo.available()) {
            for (Map<String, Object> r : repo.studentSummary(courseId, test, today())) {
                Map<String, Object> st = stats(r);
                counted = lng(r.get("counted_sessions"));
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("userId", lng(r.get("userid")));
                m.put("student_code", r.get("student_code"));
                m.putAll(st);
                String g = attendanceGroup(st);
                m.put("group", g);
                groups.merge(g, 1L, Long::sum);
                students.add(m);
            }
        }
        List<String> order = List.of("FREQUENT_ABSENT", "NORMAL", "REGULAR", "NO_DATA");
        students.sort(Comparator.comparing((Map<String, Object> m) -> order.indexOf(str(m.get("group"))))
            .thenComparing(m -> -lng(m.get("absent")))
            .thenComparing(m -> m.get("attendanceRate") == null ? 101.0 : ((Number) m.get("attendanceRate")).doubleValue()));
        out.put("countedSessions", counted);
        out.put("groups", groups);
        out.put("students", students);
        return out;
    }

    Map<String, Object> lms(long courseId) {
        Map<String, Object> g = teaching.lmsAttendanceGrade(courseId);
        Map<String, Object> m = new LinkedHashMap<>();
        long sessions = lng(g.get("lms_sessions"));
        long graded = lng(g.get("students_with_grade"));
        m.put("kind", sessions > 0 ? "SESSIONS" : graded > 0 ? "GRADE_ONLY" : "NONE");
        m.put("studentsWithGrade", graded);
        m.put("meanPercent", num(g.get("mean_percent")));
        m.put("lmsSessions", sessions);
        m.put("source", "Bản xuất LMS 11/2026 (chỉ đọc)");
        return m;
    }

    // ------------------------------------------------------------------ teacher: create

    @Transactional
    public Map<String, Object> create(long teacherId, long courseId, Create req) {
        requireApp();
        checkClass(teacherId, courseId);
        String requestId = uuid(req.requestId());
        LocalDate date = parseDate(req.date());
        String time = parseTime(req.startTime());
        String title = req.title() == null || req.title().isBlank() ? null : req.title().trim();
        if (title != null && title.length() > 120) throw new InvalidRequestException("TITLE_TOO_LONG");
        Optional<Map<String, Object>> existing = repo.sessionByRequest(requestId);
        if (existing.isPresent()) return replayCreate(existing.get(), teacherId, courseId);
        long id;
        try {
            id = repo.insertSession(requestId, courseId, title, date.toString(), time, test, teacherId);
        } catch (DuplicateKeyException race) {
            // Cùng requestId được gửi đồng thời: lệnh kia đã tạo buổi; transaction này rollback, client retry nhận replay.
            throw new ConflictException("RETRY", Map.of());
        }
        int roster = repo.snapshotRoster(id, courseId, teacherId);
        repo.audit(id, teacherId, "CREATE", null, 1, "[]");
        Map<String, Object> out = new LinkedHashMap<>(sessionRow(repo.session(id, test).orElseThrow(), teacherId));
        out.put("roster", roster);
        out.put("replayed", false);
        return out;
    }

    private Map<String, Object> replayCreate(Map<String, Object> s, long teacherId, long courseId) {
        if (lng(s.get("courseid")) != courseId || lng(s.get("created_by")) != teacherId
            || Boolean.TRUE.equals(s.get("is_test")) != test) {
            throw new ConflictException("REQUEST_ID_REUSED", Map.of());
        }
        Map<String, Object> out = new LinkedHashMap<>(sessionRow(s, teacherId));
        out.put("roster", lng(repo.counts(lng(s.get("id"))).get("total")));
        out.put("replayed", true);
        return out;
    }

    // ------------------------------------------------------------------ teacher: read one session

    public Map<String, Object> session(long teacherId, long sessionId, String q, String status, int offset, int limit,
                                       boolean presenting) {
        requireApp();
        Map<String, Object> s = repo.session(sessionId, test).orElseThrow(() -> new ResourceNotFoundException("SESSION_NOT_FOUND"));
        long courseId = lng(s.get("courseid"));
        checkClass(teacherId, courseId);
        TeachingClassService.checkPage(offset, limit);
        if (status != null && !status.isBlank() && !"UNMARKED".equals(status) && !STATUSES.contains(status)) {
            throw new InvalidRequestException("UNKNOWN_STATUS");
        }
        String prefix = presenting || q == null ? null : q.replaceAll("\\D", "");
        AttendanceRepository.Page page = repo.records(sessionId, prefix, status == null || status.isBlank() ? null : status,
            offset, limit);
        List<Map<String, Object>> items = new ArrayList<>();
        for (Map<String, Object> r : page.items()) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("userId", lng(r.get("userid")));
            m.put("student_code", r.get("student_code"));
            m.put("status", r.get("status"));
            items.add(m);
        }
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("session", sessionRow(s, teacherId));
        out.put("counts", counts(repo.counts(sessionId)));
        out.put("rosterDrift", repo.rosterDrift(sessionId, courseId));
        out.put("total", page.total());
        out.put("offset", offset);
        out.put("limit", limit);
        out.put("searchDisabled", presenting);
        out.put("items", items);
        return out;
    }

    public List<Map<String, Object>> audit(long teacherId, long sessionId) {
        requireApp();
        Map<String, Object> s = repo.session(sessionId, test).orElseThrow(() -> new ResourceNotFoundException("SESSION_NOT_FOUND"));
        checkClass(teacherId, lng(s.get("courseid")));
        List<Map<String, Object>> out = new ArrayList<>();
        for (Map<String, Object> a : repo.auditLog(sessionId)) {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", a.get("id"));
            m.put("at", instantText(a.get("at")));
            m.put("action", a.get("action"));
            m.put("byMe", lng(a.get("actor")) == teacherId);
            m.put("reason", a.get("reason"));
            m.put("version", a.get("version"));
            try {
                m.put("changes", json.readValue(str(a.get("changes")), List.class));
            } catch (JsonProcessingException e) {
                throw new IllegalStateException("audit changes unreadable", e);
            }
            out.add(m);
        }
        return out;
    }

    // ------------------------------------------------------------------ teacher: writes

    @Transactional
    public Map<String, Object> save(long teacherId, long sessionId, Save req) {
        boolean merge = Boolean.TRUE.equals(req.merge());
        Write w = begin(teacherId, sessionId, req.requestId(), req.version(), merge);
        if (w.replay != null) return w.replay;
        if ("CANCELLED".equals(w.status)) throw new ConflictException("SESSION_CANCELLED", Map.of());
        List<Mark> marks = req.marks() == null ? List.of() : req.marks();
        if (marks.isEmpty()) throw new InvalidRequestException("NO_MARKS");
        if (marks.size() > MAX_MARKS) throw new InvalidRequestException("TOO_MANY_MARKS");
        boolean finalEdit = "FINAL".equals(w.status);
        String reason = reason(req.reason());
        if (finalEdit && reason == null) throw new InvalidRequestException("REASON_REQUIRED");
        Map<Long, String> wanted = new LinkedHashMap<>();
        Map<Long, String> expected = new HashMap<>();
        for (Mark m : marks) {
            if (m == null || m.userId() == null) throw new InvalidRequestException("USER_REQUIRED");
            if (m.status() != null && !STATUSES.contains(m.status())) throw new InvalidRequestException("UNKNOWN_STATUS");
            if (m.expected() != null && !UNMARKED.equals(m.expected()) && !STATUSES.contains(m.expected())) {
                throw new InvalidRequestException("UNKNOWN_STATUS");
            }
            if (merge && m.expected() == null) throw new InvalidRequestException("EXPECTED_REQUIRED");
            wanted.put(m.userId(), m.status());
            if (m.expected() != null) expected.put(m.userId(), UNMARKED.equals(m.expected()) ? null : m.expected());
        }
        Map<Long, String> before = repo.statuses(sessionId, new ArrayList<>(wanted.keySet()));
        if (before.size() != wanted.size()) throw new InvalidRequestException("NOT_IN_SESSION");
        // Per-student compare-and-set: a student changed elsewhere since the teacher saw them is never
        // overwritten silently (same new value from both sides is not a conflict).
        List<Map<String, Object>> conflicts = new ArrayList<>();
        for (Map.Entry<Long, String> e : wanted.entrySet()) {
            if (!expected.containsKey(e.getKey())) continue;
            String now = before.get(e.getKey());
            if (!Objects.equals(now, expected.get(e.getKey())) && !Objects.equals(now, e.getValue())) {
                Map<String, Object> c = new LinkedHashMap<>();
                c.put("userId", e.getKey());
                c.put("expected", expected.get(e.getKey()) == null ? UNMARKED : expected.get(e.getKey()));
                c.put("current", now == null ? UNMARKED : now);
                c.put("mine", e.getValue() == null ? UNMARKED : e.getValue());
                conflicts.add(c);
            }
        }
        if (!conflicts.isEmpty()) {
            throw new ConflictException("MARK_CONFLICT", Map.of("currentVersion", w.version(), "sessionStatus", w.status(),
                "conflicts", conflicts));
        }
        List<Map<String, Object>> changes = new ArrayList<>();
        for (Map.Entry<Long, String> e : wanted.entrySet()) {
            String old = before.get(e.getKey());
            if (Objects.equals(old, e.getValue())) continue;
            repo.setStatus(sessionId, e.getKey(), e.getValue(), teacherId);
            changes.add(change(e.getKey(), old, e.getValue()));
        }
        return commit(w, teacherId, finalEdit ? "EDIT_FINAL" : "SAVE", null, reason, changes, req.requestId());
    }

    @Transactional
    public Map<String, Object> bulk(long teacherId, long sessionId, Bulk req) {
        Write w = begin(teacherId, sessionId, req.requestId(), req.version());
        if (w.replay != null) return w.replay;
        if (!"DRAFT".equals(w.status)) throw new ConflictException("NOT_DRAFT", Map.of("sessionStatus", w.status));
        if (req.status() == null || !STATUSES.contains(req.status())) throw new InvalidRequestException("UNKNOWN_STATUS");
        List<Map<String, Object>> changes = new ArrayList<>();
        for (Long u : repo.unmarked(sessionId)) {
            repo.setStatus(sessionId, u, req.status(), teacherId);
            changes.add(change(u, null, req.status()));
        }
        return commit(w, teacherId, "BULK", null, null, changes, req.requestId());
    }

    @Transactional
    public Map<String, Object> finalizeSession(long teacherId, long sessionId, Finalize req) {
        Write w = begin(teacherId, sessionId, req.requestId(), req.version());
        if (w.replay != null) return w.replay;
        if (!"DRAFT".equals(w.status)) throw new ConflictException("NOT_DRAFT", Map.of("sessionStatus", w.status));
        long unmarked = lng(repo.counts(sessionId).get("unmarked"));
        if (unmarked > 0 && !Boolean.TRUE.equals(req.allowUnmarked())) {
            throw new ConflictException("UNMARKED_REMAINING", Map.of("unmarked", unmarked));
        }
        return commit(w, teacherId, "FINALIZE", "FINAL", null, List.of(), req.requestId());
    }

    @Transactional
    public Map<String, Object> cancel(long teacherId, long sessionId, Cancel req) {
        Write w = begin(teacherId, sessionId, req.requestId(), req.version());
        if (w.replay != null) return w.replay;
        if ("CANCELLED".equals(w.status)) throw new ConflictException("SESSION_CANCELLED", Map.of());
        String reason = reason(req.reason());
        if (reason == null) throw new InvalidRequestException("REASON_REQUIRED");
        Map<String, Object> out = commit(w, teacherId, "CANCEL", "CANCELLED", reason, List.of(), req.requestId());
        repo.setCancelReason(sessionId, reason);
        return out;
    }

    private record Write(long sessionId, int version, String status, Map<String, Object> replay) {
    }

    /** Khóa buổi, kiểm quyền, xử lý retry (requestId đã xử lý → trả trạng thái hiện tại) và version. */
    private Write begin(long teacherId, long sessionId, String requestId, Integer version) {
        return begin(teacherId, sessionId, requestId, version, false);
    }

    /** {@code staleAllowed}: a merge save checks each student instead of the whole-session version. */
    private Write begin(long teacherId, long sessionId, String requestId, Integer version, boolean staleAllowed) {
        requireApp();
        String rid = uuid(requestId);
        Map<String, Object> s = repo.lockSession(sessionId, test).orElseThrow(() -> new ResourceNotFoundException("SESSION_NOT_FOUND"));
        checkClass(teacherId, lng(s.get("courseid")));
        Optional<Map<String, Object>> done = repo.request(rid);
        if (done.isPresent()) {
            if (lng(done.get().get("session_id")) != sessionId || lng(done.get().get("actor")) != teacherId) {
                throw new ConflictException("REQUEST_ID_REUSED", Map.of());
            }
            Map<String, Object> out = result(s, teacherId);
            out.put("replayed", true);
            return new Write(sessionId, ((Number) s.get("version")).intValue(), str(s.get("status")), out);
        }
        if (version == null) throw new InvalidRequestException("VERSION_REQUIRED");
        int current = ((Number) s.get("version")).intValue();
        if (current != version && !staleAllowed) {
            throw new ConflictException("VERSION_CONFLICT", Map.of("currentVersion", current, "sessionStatus", str(s.get("status"))));
        }
        return new Write(sessionId, current, str(s.get("status")), null);
    }

    private Map<String, Object> commit(Write w, long teacherId, String action, String newStatus, String reason,
                                       List<Map<String, Object>> changes, String requestId) {
        Integer v = repo.bump(w.sessionId(), w.version(), teacherId, newStatus);
        if (v == null) throw new ConflictException("VERSION_CONFLICT", Map.of());
        try {
            repo.audit(w.sessionId(), teacherId, action, reason, v, json.writeValueAsString(changes));
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("audit serialisation", e);
        }
        repo.recordRequest(uuid(requestId), w.sessionId(), teacherId, action, v);
        Map<String, Object> out = result(repo.session(w.sessionId(), test).orElseThrow(), teacherId);
        out.put("changed", changes.size());
        out.put("replayed", false);
        return out;
    }

    private Map<String, Object> result(Map<String, Object> s, long teacherId) {
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("session", sessionRow(s, teacherId));
        out.put("counts", counts(repo.counts(lng(s.get("id")))));
        return out;
    }

    // ------------------------------------------------------------------ student: own attendance only

    public Map<String, Object> student(long userId) {
        Map<Long, Map<String, Object>> courses = new LinkedHashMap<>();
        if (repo.available()) {
            String today = today();
            for (Map<String, Object> r : repo.studentSessions(userId, test)) {
                long c = lng(r.get("courseid"));
                Map<String, Object> course = courses.computeIfAbsent(c, AttendanceService::emptyCourse);
                @SuppressWarnings("unchecked") List<Map<String, Object>> list = (List<Map<String, Object>>) course.get("sessions");
                Map<String, Object> s = new LinkedHashMap<>();
                s.put("sessionId", lng(r.get("session_id")));
                s.put("title", r.get("title"));
                s.put("date", str(r.get("session_date")));
                s.put("startTime", time(r.get("start_time")));
                s.put("timezone", r.get("timezone"));
                s.put("status", r.get("status"));
                boolean counted = str(r.get("session_date")).compareTo(today) <= 0;
                s.put("counted", counted);
                list.add(s);
            }
            for (Map<String, Object> c : courses.values()) {
                @SuppressWarnings("unchecked") List<Map<String, Object>> list = (List<Map<String, Object>>) c.get("sessions");
                long p = 0, l = 0, e = 0, a = 0, u = 0, n = 0;
                for (Map<String, Object> s : list) {
                    if (!Boolean.TRUE.equals(s.get("counted"))) continue;
                    n++;
                    String st = str(s.get("status"));
                    if (st == null) u++;
                    else switch (st) {
                        case "PRESENT" -> p++;
                        case "LATE" -> l++;
                        case "EXCUSED" -> e++;
                        default -> a++;
                    }
                }
                c.put("stats", stats(Map.of("counted_sessions", n, "present", p, "late", l, "excused", e, "absent", a,
                    "unmarked", u)));
            }
        }
        for (Map<String, Object> g : repo.studentLmsGrades(userId)) {
            Map<String, Object> course = courses.computeIfAbsent(lng(g.get("courseid")), AttendanceService::emptyCourse);
            Map<String, Object> lms = new LinkedHashMap<>();
            lms.put("kind", "GRADE_ONLY");
            lms.put("itemName", g.get("attendance_name"));
            lms.put("percent", num(g.get("attendance_percentage")));
            lms.put("source", "Bản xuất LMS 11/2026 (chỉ đọc)");
            course.put("lms", lms);
        }
        Map<Long, String> names = repo.courseNames(new ArrayList<>(courses.keySet()));
        List<Map<String, Object>> list = new ArrayList<>();
        courses.forEach((id, c) -> {
            c.put("courseId", id);
            c.put("courseName", names.get(id));
            list.add(c);
        });
        list.sort(Comparator.comparing((Map<String, Object> c) -> Objects.toString(c.get("courseName"), "")));
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("appAvailable", repo.available());
        out.put("testData", test);
        out.put("courses", list);
        return out;
    }

    private static Map<String, Object> emptyCourse(Long id) {
        Map<String, Object> c = new LinkedHashMap<>();
        c.put("sessions", new ArrayList<Map<String, Object>>());
        c.put("lms", null);
        c.put("stats", null);
        return c;
    }

    // ------------------------------------------------------------------ pure helpers (tested)

    /** Tỷ lệ có mặt = (Có mặt + Đi trễ) / (Có mặt + Đi trễ + Vắng); null khi mẫu số 0. */
    static Map<String, Object> stats(Map<String, Object> r) {
        long p = lng(r.get("present")), l = lng(r.get("late")), e = lng(r.get("excused")), a = lng(r.get("absent"));
        long u = lng(r.get("unmarked"));
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("countedSessions", lng(r.get("counted_sessions")));
        m.put("present", p);
        m.put("late", l);
        m.put("excused", e);
        m.put("absent", a);
        m.put("unmarked", u);
        long denominator = p + l + a;
        m.put("rateNumerator", p + l);
        m.put("rateDenominator", denominator);
        m.put("attendanceRate", denominator == 0 ? null : Math.round((p + l) * 1000.0 / denominator) / 10.0);
        return m;
    }

    static Map<String, Object> counts(Map<String, Object> r) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (String k : List.of("total", "present", "late", "excused", "absent", "unmarked")) m.put(k, lng(r.get(k)));
        return m;
    }

    Map<String, Object> sessionRow(Map<String, Object> s, long teacherId) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("sessionId", lng(s.get("id")));
        m.put("courseId", lng(s.get("courseid")));
        m.put("title", s.get("title"));
        m.put("date", str(s.get("session_date")));
        m.put("startTime", time(s.get("start_time")));
        m.put("timezone", s.get("timezone"));
        m.put("status", s.get("status"));
        m.put("version", s.get("version"));
        m.put("isTest", s.get("is_test"));
        m.put("createdByMe", lng(s.get("created_by")) == teacherId);
        m.put("future", str(s.get("session_date")).compareTo(today()) > 0);
        m.put("cancelReason", s.get("cancel_reason"));
        if (s.containsKey("roster")) {
            m.put("roster", lng(s.get("roster")));
            m.put("marked", lng(s.get("marked")));
            m.put("unmarked", lng(s.get("roster")) - lng(s.get("marked")));
            // 01/12: số theo trạng thái của buổi (danh sách buổi chỉ xem).
            for (String k : List.of("present", "late", "excused", "absent")) if (s.containsKey(k)) m.put(k, lng(s.get(k)));
        }
        return m;
    }

    static Map<String, Object> change(long userId, String before, String after) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("userid", userId);
        m.put("before", before);
        m.put("after", after);
        return m;
    }

    static String time(Object t) {
        if (t == null) return null;
        String s = t.toString();
        return s.length() >= 5 ? s.substring(0, 5) : s;
    }

    static String uuid(String v) {
        if (v == null || !UUID_RE.matcher(v).matches()) throw new InvalidRequestException("REQUEST_ID_REQUIRED");
        return v.toLowerCase(Locale.ROOT);
    }

    static String reason(String r) {
        if (r == null || r.isBlank()) return null;
        String t = r.trim();
        if (t.length() > 300) throw new InvalidRequestException("REASON_TOO_LONG");
        return t;
    }

    static LocalDate parseDate(String d) {
        try {
            LocalDate x = LocalDate.parse(d == null ? "" : d);
            if (x.getYear() < 2000 || x.getYear() > 2100) throw new InvalidRequestException("DATE_OUT_OF_RANGE");
            return x;
        } catch (DateTimeParseException e) {
            throw new InvalidRequestException("DATE_REQUIRED");
        }
    }

    static String parseTime(String t) {
        if (t == null || t.isBlank()) return null;
        try {
            return LocalTime.parse(t).toString();
        } catch (DateTimeParseException e) {
            throw new InvalidRequestException("TIME_INVALID");
        }
    }

    private String today() {
        return LocalDate.now(clock.withZone(com.dlu.lmsmobile.config.ClockConfig.ANALYTICS_ZONE)).toString();
    }

    private void requireApp() {
        if (!repo.available()) throw new ConflictException("APP_ATTENDANCE_NOT_INSTALLED", Map.of());
    }

    private void checkClass(long teacherId, long courseId) {
        if (!teaching.teaches(teacherId, courseId)) throw new ForbiddenException("NOT_YOUR_CLASS");
    }

    private static String instantText(Object v) {
        if (v instanceof java.sql.Timestamp ts) return ts.toInstant().toString();
        if (v instanceof java.time.OffsetDateTime o) return o.toInstant().toString();
        return v == null ? null : v.toString();
    }
}
