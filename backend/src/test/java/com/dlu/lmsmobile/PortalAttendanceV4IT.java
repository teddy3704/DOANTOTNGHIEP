package com.dlu.lmsmobile;

import com.dlu.lmsmobile.repository.AttendanceRepository;
import com.dlu.lmsmobile.repository.SchemaFeatures;
import com.dlu.lmsmobile.repository.TeachingRepository;
import com.dlu.lmsmobile.service.AttendanceService;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.time.Clock;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 01/12 — điểm danh từ Portal đào tạo (dữ liệu giả lập, created_by = -1) trên real_v4: tổng hợp từng sinh viên của lớp
 * khớp số trong bảng điểm danh; mỗi sinh viên đúng một nhóm; số buổi = số buổi đã chốt của lớp. Chỉ đọc.
 */
@EnabledIfEnvironmentVariable(named = "V4_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real_v4")
class PortalAttendanceV4IT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static AttendanceService service;

    @BeforeAll
    static void load() {
        ds = new SingleConnectionDataSource(System.getenv("V4_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        SchemaFeatures f = new SchemaFeatures(jdbc);
        service = new AttendanceService(new AttendanceRepository(jdbc, f), new TeachingRepository(jdbc, f), false, Clock.systemUTC());
    }

    @AfterAll
    static void close() {
        if (ds != null) ds.destroy();
    }

    @Test
    @SuppressWarnings("unchecked")
    void summaryMatchesRecordsAndEveryStudentHasOneGroup() {
        Map<String, Object> k = jdbc.queryForMap("""
            SELECT s.courseid, min(t.teacherid) AS teacherid, count(DISTINCT s.id) AS sessions
            FROM app.attendance_sessions s JOIN derived.teaching_assignments t ON t.courseid = s.courseid
            WHERE s.created_by = -1 AND s.status = 'FINAL' GROUP BY s.courseid ORDER BY s.courseid LIMIT 1""");
        long course = ((Number) k.get("courseid")).longValue(), teacher = ((Number) k.get("teacherid")).longValue();
        Map<String, Object> out = service.summary(teacher, course);
        assertEquals(((Number) k.get("sessions")).longValue(), ((Number) out.get("countedSessions")).longValue());
        List<Map<String, Object>> students = (List<Map<String, Object>>) out.get("students");
        long roster = jdbc.queryForObject("SELECT count(DISTINCT userid) FROM derived.class_roster WHERE courseid = ?", Long.class, course);
        assertEquals(roster, students.size(), "mọi sinh viên trong danh sách lớp");
        Map<String, Long> groups = (Map<String, Long>) out.get("groups");
        assertEquals(roster, groups.values().stream().mapToLong(Long::longValue).sum(), "mỗi sinh viên đúng một nhóm");
        long absentDb = jdbc.queryForObject("""
            SELECT count(*) FROM app.attendance_records r JOIN app.attendance_sessions s ON s.id = r.session_id
            WHERE s.courseid = ? AND s.status = 'FINAL' AND r.status = 'ABSENT'""", Long.class, course);
        assertEquals(absentDb, students.stream().mapToLong(m -> ((Number) m.get("absent")).longValue()).sum(), "tổng vắng = CSDL");
    }
}
