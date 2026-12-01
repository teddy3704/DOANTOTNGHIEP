package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Map;

/**
 * 27/11 (C3, C5) — đọc schema moodle_ext của lms_mobile_group_real_v4 (bản xuất LMS 12/11/2026): hoạt động trên LMS từ
 * nhật ký và nhóm sinh viên. Mọi phương thức chỉ dùng khi {@link SchemaFeatures#moodleExt()}; v3 không có schema này.
 * Mốc thời gian = moodle_ext.reference_time (thời điểm xuất dữ liệu), không phải giờ thực.
 */
@Repository
public class LmsActivityRepository {
    private final JdbcTemplate jdbc;

    public LmsActivityRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public Long asOf() {
        return jdbc.queryForObject("SELECT as_of FROM moodle_ext.reference_time", Long.class);
    }

    /** Hoạt động của (sinh viên, học phần); rỗng = không có sự kiện nào trong nhật ký. */
    public Map<String, Object> studentCourse(long userId, long courseId) {
        List<Map<String, Object>> rows = jdbc.queryForList("""
            SELECT last_access, active_days_14, resource_views, assignment_views, events
            FROM moodle_ext.student_course_activity WHERE userid = ? AND courseid = ?
            """, userId, courseId);
        return rows.isEmpty() ? null : rows.get(0);
    }

    public List<Map<String, Object>> weekly(long userId, long courseId) {
        return jdbc.queryForList("""
            SELECT week_start, events FROM moodle_ext.student_course_weekly
            WHERE userid = ? AND courseid = ? ORDER BY week_start
            """, userId, courseId);
    }

    /**
     * 01/12 — số sự kiện theo NGÀY (giờ Việt Nam) của (sinh viên, học phần), cùng nguồn và cùng điều kiện với
     * {@link #weekly}: chỉ hành động của chính sinh viên (không đăng nhập thay, không ẩn danh). Kèm giờ thao tác đầu và
     * cuối trong ngày. Chỉ những ngày có sự kiện; dùng chỉ mục log_user_course_time.
     */
    public List<Map<String, Object>> daily(long userId, long courseId) {
        return jdbc.queryForList("""
            SELECT t::date AS day, count(*) AS events,
                   to_char(min(t), 'HH24:MI') AS first_at, to_char(max(t), 'HH24:MI') AS last_at
            FROM (SELECT to_timestamp(l.timecreated) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS t
                  FROM moodle_ext.log l
                  WHERE l.userid = ? AND l.courseid = ? AND l.realuserid IS NULL AND l.anonymous = 0) x
            GROUP BY 1 ORDER BY 1
            """, userId, courseId);
    }

    /** Toàn lớp (danh sách lớp đã loại tài khoản thử): số SV, chưa có dữ liệu, không vào ≥ 14 ngày tính tới mốc. */
    public Map<String, Object> classSummary(long courseId) {
        return jdbc.queryForMap("""
            WITH r AS (SELECT DISTINCT userid FROM derived.class_roster WHERE courseid = ?),
            ref AS (SELECT as_of FROM moodle_ext.reference_time)
            SELECT count(*) AS students,
                   count(*) FILTER (WHERE a.userid IS NULL) AS no_data,
                   count(*) FILTER (WHERE a.last_access <= ref.as_of - 14 * 86400) AS inactive_14
            FROM r CROSS JOIN ref
            LEFT JOIN moodle_ext.student_course_activity a ON a.userid = r.userid AND a.courseid = ?
            """, courseId, courseId);
    }

    /** Tên các nhóm LMS của sinh viên trong học phần (tên nhóm, không phải dữ liệu cá nhân). */
    public List<String> groupsOf(long userId, long courseId) {
        return jdbc.queryForList("""
            SELECT g.name FROM moodle_ext.groups_members gm JOIN moodle_ext.groups g ON g.id = gm.groupid
            WHERE gm.userid = ? AND g.courseid = ? ORDER BY g.name
            """, String.class, userId, courseId);
    }

    public boolean courseHasGroups(long courseId) {
        return Boolean.TRUE.equals(jdbc.queryForObject(
            "SELECT EXISTS (SELECT 1 FROM moodle_ext.groups WHERE courseid = ?)", Boolean.class, courseId));
    }

    public boolean inRoster(long courseId, long userId) {
        return Boolean.TRUE.equals(jdbc.queryForObject(
            "SELECT EXISTS (SELECT 1 FROM derived.class_roster WHERE courseid = ? AND userid = ?)", Boolean.class, courseId, userId));
    }
}
