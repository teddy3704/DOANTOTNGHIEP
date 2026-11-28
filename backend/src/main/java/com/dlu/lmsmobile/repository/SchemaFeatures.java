package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * 21/11 — which reviewed migrations / read models the connected database has. Checked lazily once per
 * process (a successful answer is cached; a failed query is NOT turned into "absent": it propagates as an error).
 * <ul>
 *   <li>{@link #teachingScope()}: derived.teaching_assignments (database/real/80_teaching_scope.sql, real_v3).</li>
 *   <li>{@link #appAttendance()}: app.attendance_sessions (database/migrations/2026-11-21_attendance.sql).</li>
 *   <li>{@link #personalPlan()}: app.study_plan_items.origin (database/migrations/2026-11-23_personal_plan_and_session_idempotency.sql).</li>
 * </ul>
 */
@Component
public class SchemaFeatures {
    private final JdbcTemplate jdbc;
    private volatile Boolean teaching;
    private volatile Boolean attendance;
    private volatile Boolean personalPlan;
    private volatile Boolean moodleExt;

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

    public boolean personalPlan() {
        Boolean v = personalPlan;
        if (v == null) {
            personalPlan = v = Boolean.TRUE.equals(jdbc.queryForObject("""
                SELECT EXISTS (SELECT 1 FROM information_schema.columns
                WHERE table_schema = 'app' AND table_name = 'study_plan_items' AND column_name = 'origin')
                """, Boolean.class));
        }
        return v;
    }

    /** 27/11: lms_mobile_group_real_v4 — bảng của bản xuất 12/11/2026 (nhật ký, nhóm, thiết lập tổng hợp điểm…). */
    public boolean moodleExt() {
        Boolean v = moodleExt;
        if (v == null) moodleExt = v = exists("moodle_ext.grade_categories");
        return v;
    }

    private boolean exists(String relation) {
        return Boolean.TRUE.equals(jdbc.queryForObject("SELECT to_regclass(?) IS NOT NULL", Boolean.class, relation));
    }
}
