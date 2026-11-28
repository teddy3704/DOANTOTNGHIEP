package com.dlu.lmsmobile.repository;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Map;

/**
 * Read-only grade data for the V2 forecast, recommendation and peer-comparison features.
 * Everything comes from derived views the runtime role can already SELECT; nothing touches
 * lms.grade_* directly.
 */
@Repository
public class ForecastRepository {
    private final JdbcTemplate jdbc;

    public ForecastRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * 27/11 (C7): thiết lập tổng hợp điểm của mọi mục loại điểm của học phần (moodle_ext.grade_categories, chỉ có trên
     * real_v4). Rỗng khi không có dữ liệu thiết lập — khi đó giữ giả định cũ.
     */
    public List<Map<String, Object>> findAggregationSettings(Long courseId) {
        return jdbc.queryForList("""
            SELECT aggregation, aggregateonlygraded, droplow, keephigh
            FROM moodle_ext.grade_categories WHERE courseid = ?
            """, courseId);
    }

    /**
     * Every gradable activity of the course (any student's row defines the item), with its
     * category pair and the visible course module that links it. module_visible = false means the
     * activity has no visible module, which the forecast treats as hidden.
     */
    public List<Map<String, Object>> findCourseGradeItems(Long courseId) {
        // TINH-GON (owner duyệt): trọng số Moodle khi view derived.grade_item_weights có (dữ liệu thật,
        // database/real/45_grade_weights.sql); không có thì coef NULL = chia đều như trước (demo, dev).
        boolean weights = hasWeights();
        return jdbc.queryForList("""
            SELECT i.grade_item_id, i.activity_type, i.source_id, i.activity_name, i.category_id,
                   i.category_name, i.parent_category_id, i.grademax, i.gradepass,
            """ + (weights ? "(SELECT w.weight FROM derived.grade_item_weights w WHERE w.grade_item_id = i.grade_item_id) AS coef,"
                           : "NULL::numeric AS coef,") + """
                   li.due_time, li.moodle_path, li.coursemoduleid, (li.coursemoduleid IS NOT NULL) AS module_visible
            FROM (SELECT DISTINCT ON (g.grade_item_id) g.grade_item_id, g.activity_type, g.source_id,
                         g.activity_name, g.category_id, g.category_name, g.parent_category_id, g.grademax, g.gradepass
                  FROM derived.student_grade_overview g WHERE g.courseid = ? ORDER BY g.grade_item_id) i
            LEFT JOIN LATERAL (SELECT l.due_time, l.moodle_path, l.coursemoduleid
                  FROM derived.student_course_learning_items l
                  WHERE l.courseid = ? AND l.activity_type = i.activity_type AND l.source_id = i.source_id
                  ORDER BY l.coursemoduleid LIMIT 1) li ON TRUE
            ORDER BY i.grade_item_id
            """, courseId, courseId);
    }

    private volatile Boolean weights;

    /** Có view trọng số không (kiểm một lần; không cần quyền trên view để hỏi to_regclass). */
    boolean hasWeights() {
        Boolean w = weights;
        if (w == null) {
            try {
                w = Boolean.TRUE.equals(jdbc.queryForObject(
                    "SELECT to_regclass('derived.grade_item_weights') IS NOT NULL", Boolean.class));
            } catch (RuntimeException e) {
                w = false;
            }
            weights = w;
        }
        return w;
    }

    /** V2-N3: (is it me, progress %) for every enrolled student; no identifiers leave the query. */
    public List<Map<String, Object>> findClassProgress(Long userId, Long courseId) {
        return jdbc.queryForList("""
            SELECT (userid = ?) AS mine, progress_percentage
            FROM derived.student_course_progress WHERE courseid = ?
            """, userId, courseId);
    }

    /** V2-N3: (is it me, mean graded %) per student with at least one graded activity. */
    public List<Map<String, Object>> findClassAverageGrades(Long userId, Long courseId) {
        return jdbc.queryForList("""
            SELECT bool_or(userid = ?) AS mine, avg(grade_percentage) AS average_percentage
            FROM derived.student_grade_overview
            WHERE courseid = ? AND grade_percentage IS NOT NULL
            GROUP BY userid
            """, userId, courseId);
    }

    /** Per graded activity: class mean and how many students have a grade (never individual rows). */
    public List<Map<String, Object>> findClassItemStats(Long courseId) {
        return jdbc.queryForList("""
            SELECT activity_type, source_id, avg(grade_percentage) AS average_percentage, count(*) AS graded_count
            FROM derived.student_grade_overview
            WHERE courseid = ? AND grade_percentage IS NOT NULL
            GROUP BY activity_type, source_id
            """, courseId);
    }

    /** Graded rows of one student (userId given) or of the whole course (userId null). */
    public List<Map<String, Object>> findCourseGrades(Long courseId, Long userId) {
        if (userId == null) {
            return jdbc.queryForList("""
                SELECT userid, grade_item_id, grade_percentage FROM derived.student_grade_overview
                WHERE courseid = ? AND grade_percentage IS NOT NULL
                """, courseId);
        }
        return jdbc.queryForList("""
            SELECT userid, grade_item_id, grade_percentage FROM derived.student_grade_overview
            WHERE courseid = ? AND userid = ? AND grade_percentage IS NOT NULL
            """, courseId, userId);
    }
}
