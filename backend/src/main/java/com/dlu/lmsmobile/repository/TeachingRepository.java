package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/**
 * 21/11 — "Lớp tôi dạy": phân công giảng viên và danh sách lớp.
 * <p>Nguồn chính (database có {@code derived.teaching_assignments}, dựng bởi database/real/80_teaching_scope.sql):
 * vai trò teacher/editingteacher ở ngữ cảnh khóa trong bản xuất, kể cả lớp ngoài 173 lớp CNTT (data_scope
 * CHI_GHI_DANH: chỉ thông tin lớp, phân công, ghi danh). Database cũ (dev/demo/real) không có view đó: dùng
 * {@code derived.teacher_course_overview} (cùng quy tắc vai trò) và danh sách sinh viên của view giám sát.</p>
 * Mọi truy vấn có điều kiện teacherid của principal; không có truy vấn theo từng lớp trong vòng lặp.
 */
@Repository
public class TeachingRepository {
    private final JdbcTemplate jdbc;
    private final SchemaFeatures features;

    public TeachingRepository(JdbcTemplate jdbc, SchemaFeatures features) {
        this.jdbc = jdbc;
        this.features = features;
    }

    public boolean fullScope() {
        return features.teachingScope();
    }

    public boolean teaches(long teacherId, long courseId) {
        String sql = fullScope()
            ? "SELECT EXISTS (SELECT 1 FROM derived.teaching_assignments WHERE teacherid = ? AND courseid = ?)"
            : "SELECT EXISTS (SELECT 1 FROM derived.teacher_course_overview WHERE teacherid = ? AND courseid = ?)";
        return Boolean.TRUE.equals(jdbc.queryForObject(sql, Boolean.class, teacherId, courseId));
    }

    /** Mọi lớp của giảng viên, mới nhất trước (một truy vấn). */
    public List<Map<String, Object>> classes(long teacherId) {
        if (fullScope()) {
            return jdbc.queryForList("""
                WITH mine AS (SELECT courseid, roles FROM derived.teaching_assignments WHERE teacherid = ?),
                counts AS (SELECT r.courseid, count(*) AS student_count FROM derived.class_roster r
                           WHERE r.courseid IN (SELECT courseid FROM mine) GROUP BY r.courseid),
                co AS (SELECT a.courseid, count(*) - 1 AS co_teachers FROM derived.teaching_assignments a
                       WHERE a.courseid IN (SELECT courseid FROM mine) GROUP BY a.courseid)
                SELECT m.courseid, array_to_string(m.roles, ',') AS roles, c.course_name, c.course_shortname,
                       c.course_code, c.term_key, c.term_source, c.startdate, c.enddate, c.data_scope, c.in_progress,
                       COALESCE(n.student_count, 0) AS student_count, COALESCE(co.co_teachers, 0) AS co_teachers
                FROM mine m JOIN derived.teaching_courses c ON c.courseid = m.courseid
                LEFT JOIN counts n ON n.courseid = m.courseid LEFT JOIN co ON co.courseid = m.courseid
                ORDER BY c.startdate DESC, m.courseid""", teacherId);
        }
        return jdbc.queryForList("""
            WITH mine AS (SELECT DISTINCT courseid FROM derived.teacher_course_overview WHERE teacherid = ?)
            SELECT m.courseid,
                   (SELECT string_agg(DISTINCT r.shortname, ',' ORDER BY r.shortname) FROM lms.role_assignments ra
                    JOIN lms.context x ON x.id = ra.contextid AND x.contextlevel = 50 AND x.instanceid = m.courseid
                    JOIN lms.role r ON r.id = ra.roleid
                    WHERE ra.userid = ? AND (r.shortname IN ('teacher', 'editingteacher')
                                             OR r.archetype IN ('teacher', 'editingteacher'))) AS roles,
                   c.fullname AS course_name, c.shortname AS course_shortname, NULL::text AS course_code,
                   NULL::text AS term_key, NULL::text AS term_source, c.startdate, c.enddate,
                   'DAY_DU' AS data_scope, false AS in_progress,
                   (SELECT count(DISTINCT s.studentid) FROM derived.teacher_student_monitoring s
                    WHERE s.courseid = m.courseid AND s.teacherid = ?) AS student_count,
                   (SELECT count(DISTINCT o.teacherid) - 1 FROM derived.teacher_course_overview o
                    WHERE o.courseid = m.courseid) AS co_teachers
            FROM mine m JOIN lms.course c ON c.id = m.courseid
            ORDER BY c.startdate DESC, m.courseid""", teacherId, teacherId, teacherId);
    }

    /**
     * Số sinh viên duy nhất theo từng nhóm và của cả tập (một truy vấn). keys[i] là nhóm của courseIds[i].
     * Kết quả: nhóm → số người; khóa "" = tổng duy nhất của mọi lớp truyền vào.
     */
    public Map<String, Long> uniqueStudents(long teacherId, List<Long> courseIds, List<String> keys) {
        if (courseIds.isEmpty()) return Map.of("", 0L);
        String ids = array(courseIds);
        String groups = keys.stream().map(k -> "\"" + k.replace("\\", "\\\\").replace("\"", "\\\"") + "\"")
            .collect(Collectors.joining(",", "{", "}"));
        String roster = fullScope()
            ? "SELECT courseid, userid FROM derived.class_roster"
            : "SELECT courseid, studentid AS userid FROM derived.teacher_student_monitoring WHERE teacherid = " + teacherId;
        List<Map<String, Object>> rows = jdbc.queryForList("""
            WITH k AS (SELECT * FROM unnest(?::bigint[], ?::text[]) AS k(courseid, g)),
            r AS (SELECT DISTINCT x.courseid, x.userid FROM (%s) x WHERE x.courseid IN (SELECT courseid FROM k))
            SELECT k.g, count(DISTINCT r.userid) AS n FROM k JOIN r ON r.courseid = k.courseid GROUP BY GROUPING SETS ((k.g), ())
            """.formatted(roster), ids, groups);
        Map<String, Long> out = new java.util.HashMap<>();
        for (Map<String, Object> row : rows) {
            Object g = row.get("g");
            out.put(g == null ? "" : g.toString(), ((Number) row.get("n")).longValue());
        }
        out.putIfAbsent("", 0L);
        return out;
    }

    /** Một lớp (đã kiểm quyền ở service): như {@link #classes} nhưng chỉ dòng của lớp đó. */
    public Map<String, Object> oneClass(long teacherId, long courseId) {
        return classes(teacherId).stream().filter(c -> ((Number) c.get("courseid")).longValue() == courseId)
            .findFirst().orElse(null);
    }

    /**
     * Danh sách sinh viên của lớp, lọc/nhóm/phân trang ở máy chủ. Nhóm theo hồ sơ học vụ của TỪNG sinh viên
     * (derived.student_academic_profile): không có giá trị → NULL ("Chưa xác định"); nhiều giá trị khác nhau → "*".
     * Thứ tự ổn định: MSSV rồi id.
     */
    public RosterPage roster(long teacherId, long courseId, String codePrefix, String groupBy, String group,
                             int offset, int limit) {
        String rosterSql = fullScope()
            ? "SELECT r.userid, r.student_code, array_to_string(r.enrol_methods, ',') AS enrol_methods FROM derived.class_roster r WHERE r.courseid = ?"
            : """
              SELECT DISTINCT s.studentid AS userid, NULLIF(u.idnumber, '') AS student_code, NULL::text AS enrol_methods
              FROM derived.teacher_student_monitoring s JOIN lms."user" u ON u.id = s.studentid
              WHERE s.courseid = ? AND s.teacherid = %d""".formatted(teacherId);
        String col = "major".equals(groupBy) ? "major_name" : "cohort_code";
        String base = """
            WITH base AS (
                SELECT b.userid, b.student_code, b.enrol_methods,
                       (SELECT CASE WHEN count(DISTINCT p.%1$s) = 0 THEN NULL
                                    WHEN count(DISTINCT p.%1$s) = 1 THEN min(p.%1$s) ELSE '*' END
                        FROM derived.student_academic_profile p WHERE p.userid = b.userid) AS grp
                FROM (%2$s) b)
            """.formatted(col, rosterSql);
        List<Object> params = new ArrayList<>(List.of(courseId));
        StringBuilder where = new StringBuilder(" WHERE TRUE");
        if (codePrefix != null && !codePrefix.isBlank()) {
            where.append(" AND b2.student_code LIKE ?");
            params.add(codePrefix.replace("\\", "").replace("%", "").replace("_", "") + "%");
        }
        List<Map<String, Object>> groups = jdbc.queryForList(base
            + "SELECT b2.grp AS key, count(*) AS n FROM base b2" + where + " GROUP BY b2.grp ORDER BY b2.grp NULLS LAST",
            params.toArray());
        long totalAll = jdbc.queryForObject(base + "SELECT count(*) FROM base b2", Long.class, courseId);
        if (group != null) {
            if ("_none".equals(group)) where.append(" AND b2.grp IS NULL");
            else {
                where.append(" AND b2.grp = ?");
                params.add(group);
            }
        }
        long total = jdbc.queryForObject(base + "SELECT count(*) FROM base b2" + where, Long.class, params.toArray());
        List<Object> pageParams = new ArrayList<>(params);
        pageParams.add(limit);
        pageParams.add(offset);
        List<Map<String, Object>> items = jdbc.queryForList(base + "SELECT b2.* FROM base b2" + where
            + " ORDER BY b2.student_code NULLS LAST, b2.userid LIMIT ? OFFSET ?", pageParams.toArray());
        return new RosterPage(totalAll, total, groups, items);
    }

    public record RosterPage(long classTotal, long total, List<Map<String, Object>> groups,
                             List<Map<String, Object>> items) {
    }

    /** Chỉ số giám sát (cùng view của "Cần hỗ trợ") cho các sinh viên của một trang, một truy vấn. */
    public List<Map<String, Object>> monitoring(long teacherId, long courseId, Collection<Long> userIds) {
        if (userIds.isEmpty()) return List.of();
        return jdbc.queryForList("""
            SELECT m.studentid AS userid, m.progress_percentage AS progress, m.overdue_tasks,
                   m.days_since_last_activity, m.events_last_7_days
            FROM derived.teacher_student_monitoring m
            WHERE m.teacherid = ? AND m.courseid = ? AND m.studentid = ANY (?::bigint[])""",
            teacherId, courseId, array(userIds));
    }

    /** Điểm chuyên cần LMS (chỉ có điểm grade item mod/attendance; không có buổi): số SV có điểm, % gộp. */
    public Map<String, Object> lmsAttendanceGrade(long courseId) {
        return jdbc.queryForMap("""
            SELECT count(*) AS students_with_grade, round(sum(pct) / NULLIF(count(*), 0), 1) AS mean_percent,
                   (SELECT count(*) FROM lms.attendance_sessions s JOIN lms.attendance a ON a.id = s.attendanceid
                    WHERE a.course = ?) AS lms_sessions
            FROM (SELECT attendance_percentage AS pct FROM derived.student_attendance_summary
                  WHERE courseid = ? AND attendance_percentage IS NOT NULL) x""", courseId, courseId);
    }

    static String array(Collection<Long> ids) {
        return ids.stream().map(String::valueOf).collect(Collectors.joining(",", "{", "}"));
    }
}
