package com.dlu.lmsmobile;

import com.dlu.lmsmobile.config.ClockConfig;
import com.dlu.lmsmobile.config.DataAsOf;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.SingleConnectionDataSource;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 28/11 (P1) — đồng hồ dữ liệu trên lms_mobile_group_real_v4 (cụm thử 55499), dưới quyền runtime lms_group_app:
 * mốc = sự kiện cuối của nhật ký; không view nào còn dùng giờ thực; Java (dataClock) và view tính cùng một mốc.
 * Chỉ in số đếm.
 */
@EnabledIfEnvironmentVariable(named = "V4_TEST_DB_URL", matches = "jdbc:postgresql://127\\.0\\.0\\.1:(?!55432)\\d+/lms_mobile_group_real_v4")
class DataAsOfV4IT {
    static SingleConnectionDataSource ds;
    static JdbcTemplate jdbc;
    static Clock dataClock;

    @BeforeAll
    static void load() {
        ds = new SingleConnectionDataSource(System.getenv("V4_TEST_DB_URL"), "postgres", "", true);
        jdbc = new JdbcTemplate(ds);
        jdbc.execute("SET ROLE lms_group_app");
        dataClock = new ClockConfig().dataClock(new DataAsOf(jdbc));
    }

    @AfterAll
    static void close() {
        if (ds != null) ds.destroy();
    }

    @Test
    void asOfIsTheLastLogEventOfTheExport() {
        long lastLog = jdbc.queryForObject("SELECT max(timecreated) FROM moodle_ext.log", Long.class);
        long sql = jdbc.queryForObject("SELECT EXTRACT(epoch FROM app.data_as_of())::bigint", Long.class);
        assertEquals(lastLog, sql);
        assertEquals(Instant.ofEpochSecond(lastLog), dataClock.instant(), "Java đọc đúng mốc của CSDL");
        assertEquals(Instant.parse("2026-11-12T13:51:03Z"), dataClock.instant(), "12/11/2026 20:51:03 giờ VN");
        assertEquals(lastLog, jdbc.queryForObject("SELECT as_of FROM moodle_ext.reference_time", Long.class));
    }

    @Test
    void noDerivedViewReadsTheWallClock() {
        assertEquals(0, jdbc.queryForObject("""
            SELECT count(*) FROM pg_views WHERE schemaname IN ('derived', 'moodle_ext')
              AND definition ~* 'current_timestamp|now\\(\\)|localtimestamp|current_date'""", Long.class));
    }

    @Test
    void daysWithoutHandInMatchJavaAtTheDataClock() {
        long now = dataClock.instant().getEpochSecond();
        long rows = 0, mismatch = 0;
        // Vai trò runtime không đọc thẳng view này (ứng dụng đọc qua student_risk_indicator): đọc bằng quyền chủ CSDL.
        jdbc.execute("RESET ROLE");
        List<Map<String, Object>> all = jdbc.queryForList("""
                SELECT last_log_activity, last_course_access, days_since_last_activity FROM derived.student_engagement""");
        jdbc.execute("SET ROLE lms_group_app");
        for (Map<String, Object> r : all) {
            Number log = (Number) r.get("last_log_activity"), access = (Number) r.get("last_course_access");
            Integer expected = null;
            if (log != null) expected = Math.toIntExact(Math.floorDiv(now - log.longValue(), 86400));
            else if (access != null && access.longValue() > 0) expected = Math.toIntExact(Math.floorDiv(now - access.longValue(), 86400));
            Number actual = (Number) r.get("days_since_last_activity");
            rows++;
            if (!java.util.Objects.equals(expected, actual == null ? null : actual.intValue())) mismatch++;
        }
        assertTrue(rows > 0);
        assertEquals(0, mismatch, "số ngày chưa nộp: view và Java lệch " + mismatch + "/" + rows);
    }

    @Test
    void nothingIsOverdueAfterTheDataClock() {
        long late = jdbc.queryForObject("""
            SELECT count(*) FROM derived.unified_tasks
            WHERE task_status = 'overdue' AND due_time >= EXTRACT(epoch FROM app.data_as_of())""", Long.class);
        assertEquals(0, late, "bài có hạn sau mốc dữ liệu không được tính là quá hạn");
        long overdue = jdbc.queryForObject("SELECT count(*) FROM derived.unified_tasks WHERE task_status = 'overdue'", Long.class);
        assertTrue(overdue > 0);
    }
}
