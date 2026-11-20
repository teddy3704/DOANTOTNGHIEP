package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 21/11 — which reviewed migrations / read models the connected database has. Checked lazily once per
 * process (a successful answer is cached; a failed query is NOT turned into "absent": it propagates as an error).
 * <ul>
 *   <li>{@link #teachingScope()}: derived.teaching_assignments (database/real/80_teaching_scope.sql, real_v3).</li>
 *   <li>{@link #appAttendance()}: app.attendance_sessions (database/migrations/2026-11-21_attendance.sql).</li>
 * </ul>
 */
@Component
public class SchemaFeatures {
    private final JdbcTemplate jdbc;
    private volatile Boolean teaching;
    private volatile Boolean attendance;

    public SchemaFeatures(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public boolean teachingScope() {
        Boolean v = teaching;
        if (v == null) teaching = v = exists("derived.teaching_assignments");
        return v;
    }

    public boolean appAttendance() {
        Boolean v = attendance;
        if (v == null) attendance = v = exists("app.attendance_sessions");
        return v;
    }

    private boolean exists(String relation) {
        return Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass(?) IS NOT NULL", Boolean.class, relation));
    }
}
