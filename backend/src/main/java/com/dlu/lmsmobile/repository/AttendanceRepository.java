package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/**
 * 21/11 — điểm danh trên app (schema app, database/migrations/2026-11-21_attendance.sql). Mọi truy vấn đọc lọc
 * theo is_test của tiến trình (mặc định false: dữ liệu thử không bao giờ vào số liệu thật). Không có DELETE.
 * Kiểm quyền (giảng viên dạy lớp, sinh viên là chính mình) do AttendanceService làm trước khi gọi.
 */
@Repository
public class AttendanceRepository {
    /** Buổi được tính thống kê: đã chốt, không hủy, ngày buổi không ở tương lai. */
    static final String COUNTED = "s.status = 'FINAL' AND s.session_date <= ?::date";
    private final JdbcTemplate jdbc;
    private final SchemaFeatures features;

    public AttendanceRepository(JdbcTemplate jdbc, SchemaFeatures features) {
        this.jdbc = jdbc;
        this.features = features;
    }

    public boolean available() {
        return features.appAttendance();
    }

    public Optional<Map<String, Object>> sessionByRequest(String requestId) {
        return jdbc.queryForList("SELECT * FROM app.attendance_sessions WHERE request_id = ?::uuid", requestId)
            .stream().findFirst();
    }

    public long insertSession(String requestId, long courseId, String title, String date, String time, boolean test,
                              long actor) {
        return jdbc.queryForObject("""
            INSERT INTO app.attendance_sessions (request_id, courseid, title, session_date, start_time, is_test,
                                                 created_by, updated_by)
            VALUES (?::uuid, ?, ?, ?::date, ?::time, ?, ?, ?) RETURNING id""", Long.class,
            requestId, courseId, title, date, time, test, actor, actor);
    }

    /** Ảnh chụp danh sách lớp lúc tạo buổi; trả số sinh viên. */
    public int snapshotRoster(long sessionId, long courseId, long teacherId) {
        if (features.teachingScope()) {
            return jdbc.update("""
                INSERT INTO app.attendance_records (session_id, userid, student_code)
                SELECT ?, r.userid, r.student_code FROM derived.class_roster r WHERE r.courseid = ?""", sessionId, courseId);
        }
        return jdbc.update("""
            INSERT INTO app.attendance_records (session_id, userid, student_code)
            SELECT DISTINCT ?, s.studentid, NULLIF(u.idnumber, '') FROM derived.teacher_student_monitoring s
            JOIN lms."user" u ON u.id = s.studentid WHERE s.courseid = ? AND s.teacherid = ?""", sessionId, courseId, teacherId);
    }

    public Optional<Map<String, Object>> session(long sessionId, boolean test) {
        return jdbc.queryForList("SELECT * FROM app.attendance_sessions WHERE id = ? AND is_test = ?", sessionId, test)
            .stream().findFirst();
    }

    public Optional<Map<String, Object>> lockSession(long sessionId, boolean test) {
        return jdbc.queryForList("SELECT * FROM app.attendance_sessions WHERE id = ? AND is_test = ? FOR UPDATE",
            sessionId, test).stream().findFirst();
    }

    public List<Map<String, Object>> sessions(long courseId, boolean test) {
        return jdbc.queryForList("""
            SELECT s.id, s.title, s.session_date, s.start_time, s.timezone, s.status, s.version, s.created_by,
                   s.created_at, s.finalized_at, s.cancelled_at, s.cancel_reason, s.is_test,
                   count(r.userid) AS roster, count(r.status) AS marked,
                   count(*) FILTER (WHERE r.status = 'PRESENT') AS present, count(*) FILTER (WHERE r.status = 'LATE') AS late,
                   count(*) FILTER (WHERE r.status = 'EXCUSED') AS excused, count(*) FILTER (WHERE r.status = 'ABSENT') AS absent
            FROM app.attendance_sessions s LEFT JOIN app.attendance_records r ON r.session_id = s.id
            WHERE s.courseid = ? AND s.is_test = ?
            GROUP BY s.id ORDER BY s.session_date DESC, s.start_time DESC NULLS LAST, s.id DESC""", courseId, test);
    }

    public Map<String, Object> counts(long sessionId) {
        return jdbc.queryForMap("""
            SELECT count(*) AS total, count(*) FILTER (WHERE status = 'PRESENT') AS present,
                   count(*) FILTER (WHERE status = 'LATE') AS late, count(*) FILTER (WHERE status = 'EXCUSED') AS excused,
                   count(*) FILTER (WHERE status = 'ABSENT') AS absent, count(*) FILTER (WHERE status IS NULL) AS unmarked
            FROM app.attendance_records WHERE session_id = ?""", sessionId);
    }

    public record Page(long total, List<Map<String, Object>> items) {
    }

    /** status: null = mọi trạng thái, "UNMARKED" = chưa ghi nhận, hoặc một trạng thái. */
    public Page records(long sessionId, String codePrefix, String status, int offset, int limit) {
        StringBuilder where = new StringBuilder(" WHERE r.session_id = ?");
        List<Object> params = new ArrayList<>(List.of(sessionId));
        if (codePrefix != null && !codePrefix.isBlank()) {
            where.append(" AND r.student_code LIKE ?");
            params.add(codePrefix + "%");
        }
        if ("UNMARKED".equals(status)) where.append(" AND r.status IS NULL");
        else if (status != null) {
            where.append(" AND r.status = ?");
            params.add(status);
        }
        long total = jdbc.queryForObject("SELECT count(*) FROM app.attendance_records r" + where, Long.class, params.toArray());
        params.add(limit);
        params.add(offset);
        List<Map<String, Object>> items = jdbc.queryForList("""
            SELECT r.userid, r.student_code, r.status, r.updated_at FROM app.attendance_records r""" + where
            + " ORDER BY r.student_code NULLS LAST, r.userid LIMIT ? OFFSET ?", params.toArray());
        return new Page(total, items);
    }

    public Map<Long, String> statuses(long sessionId, List<Long> userIds) {
        Map<Long, String> out = new java.util.HashMap<>();
        if (userIds.isEmpty()) return out;
        jdbc.query("SELECT userid, status FROM app.attendance_records WHERE session_id = ? AND userid = ANY (?::bigint[])",
            rs -> { out.put(rs.getLong(1), rs.getString(2)); }, sessionId, TeachingRepository.array(userIds));
        return out;
    }

    public List<Long> unmarked(long sessionId) {
        return jdbc.queryForList("SELECT userid FROM app.attendance_records WHERE session_id = ? AND status IS NULL ORDER BY userid",
            Long.class, sessionId);
    }

    public void setStatus(long sessionId, long userId, String status, long actor) {
        jdbc.update("""
            UPDATE app.attendance_records SET status = ?, updated_by = ?, updated_at = now()
            WHERE session_id = ? AND userid = ?""", status, actor, sessionId, userId);
    }

    /** Khóa lạc quan: chỉ tăng version khi client đang giữ đúng version. Trả version mới hoặc null nếu lệch. */
    public Integer bump(long sessionId, int expected, long actor, String newStatus) {
        List<Integer> v = jdbc.queryForList("""
            UPDATE app.attendance_sessions SET version = version + 1, updated_by = ?, updated_at = now(),
                   status = COALESCE(?, status),
                   finalized_by = CASE WHEN ? = 'FINAL' AND status <> 'FINAL' THEN ? ELSE finalized_by END,
                   finalized_at = CASE WHEN ? = 'FINAL' AND status <> 'FINAL' THEN now() ELSE finalized_at END,
                   cancelled_at = CASE WHEN ? = 'CANCELLED' THEN now() ELSE cancelled_at END
            WHERE id = ? AND version = ? RETURNING version""", Integer.class,
            actor, newStatus, newStatus, actor, newStatus, newStatus, sessionId, expected);
        return v.isEmpty() ? null : v.get(0);
    }

    public void setCancelReason(long sessionId, String reason) {
        jdbc.update("UPDATE app.attendance_sessions SET cancel_reason = ? WHERE id = ?", reason, sessionId);
    }

    public void audit(long sessionId, long actor, String action, String reason, int version, String changesJson) {
        jdbc.update("""
            INSERT INTO app.attendance_audit (session_id, actor, action, reason, version, changes)
            VALUES (?, ?, ?, ?, ?, ?::jsonb)""", sessionId, actor, action, reason, version, changesJson);
    }

    public Optional<Map<String, Object>> request(String requestId) {
        return jdbc.queryForList("SELECT * FROM app.attendance_requests WHERE request_id = ?::uuid", requestId)
            .stream().findFirst();
    }

    public void recordRequest(String requestId, long sessionId, long actor, String action, int version) {
        jdbc.update("""
            INSERT INTO app.attendance_requests (request_id, session_id, actor, action, version)
            VALUES (?::uuid, ?, ?, ?, ?)""", requestId, sessionId, actor, action, version);
    }

    public List<Map<String, Object>> auditLog(long sessionId) {
        return jdbc.queryForList("""
            SELECT a.id, a.actor, a.at, a.action, a.reason, a.version,
                   COALESCE((SELECT jsonb_agg(jsonb_build_object('userId', c.userid, 'student_code', r.student_code,
                                    'before', c.before, 'after', c.after) ORDER BY r.student_code NULLS LAST, c.userid)
                             FROM jsonb_to_recordset(a.changes) AS c(userid bigint, before text, after text)
                             LEFT JOIN app.attendance_records r ON r.session_id = a.session_id AND r.userid = c.userid),
                            '[]'::jsonb)::text AS changes
            FROM app.attendance_audit a WHERE a.session_id = ? ORDER BY a.id DESC LIMIT 100""", sessionId);
    }

    /** Thay đổi danh sách lớp so với ảnh chụp của buổi (chỉ để báo, không sửa buổi cũ). */
    public Map<String, Object> rosterDrift(long sessionId, long courseId) {
        if (!features.teachingScope()) return Map.of("added", 0, "removed", 0);
        return jdbc.queryForMap("""
            SELECT (SELECT count(*) FROM derived.class_roster c WHERE c.courseid = ?
                      AND NOT EXISTS (SELECT 1 FROM app.attendance_records a WHERE a.session_id = ? AND a.userid = c.userid)) AS added,
                   (SELECT count(*) FROM app.attendance_records a WHERE a.session_id = ?
                      AND NOT EXISTS (SELECT 1 FROM derived.class_roster c WHERE c.courseid = ? AND c.userid = a.userid)) AS removed""",
            courseId, sessionId, sessionId, courseId);
    }

    /** Số liệu gộp của lớp trên các buổi được tính. */
    public Map<String, Object> classStats(long courseId, boolean test, String today) {
        return jdbc.queryForMap("""
            SELECT count(DISTINCT s.id) AS counted_sessions,
                   count(r.userid) FILTER (WHERE r.status = 'PRESENT') AS present,
                   count(r.userid) FILTER (WHERE r.status = 'LATE') AS late,
                   count(r.userid) FILTER (WHERE r.status = 'EXCUSED') AS excused,
                   count(r.userid) FILTER (WHERE r.status = 'ABSENT') AS absent,
                   count(r.userid) FILTER (WHERE r.status IS NULL) AS unmarked
            FROM app.attendance_sessions s LEFT JOIN app.attendance_records r ON r.session_id = s.id
            WHERE s.courseid = ? AND s.is_test = ?""" + " AND " + COUNTED, courseId, test, today);
    }

    /**
     * 01/12 — tổng hợp chuyên cần theo từng sinh viên trong danh sách lớp, trên các buổi đã chốt đã diễn ra
     * (cùng điều kiện COUNTED với classStats). Sinh viên chưa có dòng nào vẫn có mặt trong kết quả (số 0).
     */
    public List<Map<String, Object>> studentSummary(long courseId, boolean test, String today) {
        return jdbc.queryForList("""
            WITH s AS (SELECT s.id FROM app.attendance_sessions s WHERE s.courseid = ? AND s.is_test = ?""" + " AND " + COUNTED + """
            ),
            roster AS (SELECT DISTINCT ON (userid) userid, student_code FROM derived.class_roster WHERE courseid = ? ORDER BY userid)
            SELECT ro.userid, ro.student_code, (SELECT count(*) FROM s) AS counted_sessions,
                   count(r.userid) FILTER (WHERE r.status = 'PRESENT') AS present,
                   count(r.userid) FILTER (WHERE r.status = 'LATE') AS late,
                   count(r.userid) FILTER (WHERE r.status = 'EXCUSED') AS excused,
                   count(r.userid) FILTER (WHERE r.status = 'ABSENT') AS absent,
                   count(r.userid) FILTER (WHERE r.status IS NULL) AS unmarked
            FROM roster ro LEFT JOIN app.attendance_records r ON r.userid = ro.userid AND r.session_id IN (SELECT id FROM s)
            GROUP BY ro.userid, ro.student_code ORDER BY ro.student_code NULLS LAST, ro.userid""",
            courseId, test, today, courseId);
    }

    /** Buổi của chính sinh viên (đã chốt, không hủy), mọi lớp. */
    public List<Map<String, Object>> studentSessions(long userId, boolean test) {
        return jdbc.queryForList("""
            SELECT s.courseid, s.id AS session_id, s.title, s.session_date, s.start_time, s.timezone, r.status
            FROM app.attendance_records r JOIN app.attendance_sessions s ON s.id = r.session_id
            WHERE r.userid = ? AND s.is_test = ? AND s.status = 'FINAL'
            ORDER BY s.courseid, s.session_date DESC, s.start_time DESC NULLS LAST, s.id DESC""", userId, test);
    }

    public List<Map<String, Object>> studentLmsGrades(long userId) {
        return jdbc.queryForList("""
            SELECT a.courseid, a.attendance_name, a.attendance_percentage FROM derived.student_attendance_summary a
            WHERE a.userid = ? AND a.attendance_percentage IS NOT NULL""", userId);
    }

    public Map<Long, String> courseNames(List<Long> courseIds) {
        Map<Long, String> out = new java.util.HashMap<>();
        if (courseIds.isEmpty()) return out;
        String sql = features.teachingScope()
            ? "SELECT courseid, course_name FROM derived.teaching_courses WHERE courseid = ANY (?::bigint[]) UNION SELECT id, fullname FROM lms.course WHERE id = ANY (?::bigint[])"
            : "SELECT id, fullname FROM lms.course WHERE id = ANY (?::bigint[]) UNION SELECT id, fullname FROM lms.course WHERE id = ANY (?::bigint[])";
        String ids = TeachingRepository.array(courseIds);
        jdbc.query(sql, rs -> { out.putIfAbsent(rs.getLong(1), rs.getString(2)); }, ids, ids);
        return out;
    }
}
