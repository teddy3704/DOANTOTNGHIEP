package com.dlu.lmsmobile.repository;

import org.springframework.dao.DuplicateKeyException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.sql.Date;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;

/**
 * V2-N6: app.study_plan_items only (SELECT, INSERT, UPDATE, DELETE granted).
 *
 * <p>23/11 (D3): personal items. Migration 2026-11-23 adds {@code origin} ('auto' = written by generate,
 * 'manual' = added/edited by the student) and {@code note}. A database without that migration keeps the
 * earlier behaviour ({@link #supportsPersonalItems()} = false): every item is 'auto' and the personal-item
 * endpoints answer 409 PLAN_PERSONAL_UNAVAILABLE instead of writing rows a later generate would wipe.
 */
@Repository
public class StudyPlanRepository {
    private final JdbcTemplate jdbc;
    private final SchemaFeatures features;

    public StudyPlanRepository(JdbcTemplate jdbc, SchemaFeatures features) {
        this.jdbc = jdbc;
        this.features = features;
    }

    public record NewItem(Long courseId, LocalDate planDate, String sourceType, Long sourceId, String title,
                          int plannedMinutes) {
    }

    /** True when app.study_plan_items has the origin column (migration 2026-11-23 applied). Checked once. */
    public boolean supportsPersonalItems() {
        return features.personalPlan();
    }

    private String columns() {
        return supportsPersonalItems()
            ? "id, course_id, plan_date, source_type, source_id, title, planned_minutes, status, origin, note"
            : "id, course_id, plan_date, source_type, source_id, title, planned_minutes, status";
    }

    public List<Map<String, Object>> findRange(Long userId, LocalDate from, LocalDate to) {
        return jdbc.queryForList("SELECT " + columns() + """
             FROM app.study_plan_items
            WHERE user_id = ? AND plan_date BETWEEN ? AND ?
            ORDER BY plan_date, id
            """, userId, Date.valueOf(from), Date.valueOf(to));
    }

    /**
     * Replaces the open automatic items from {@code from} on with {@code items}, atomically. Done/skipped
     * items and the student's own (manual) items are never touched.
     */
    @Transactional
    public void replacePlanned(Long userId, LocalDate from, List<NewItem> items) {
        jdbc.update("DELETE FROM app.study_plan_items WHERE user_id = ? AND status = 'planned' AND plan_date >= ?"
                + (supportsPersonalItems() ? " AND origin = 'auto'" : ""),
            userId, Date.valueOf(from));
        for (NewItem i : items) {
            jdbc.update("""
                INSERT INTO app.study_plan_items (user_id, course_id, plan_date, source_type, source_id, title, planned_minutes)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """, userId, i.courseId(), Date.valueOf(i.planDate()), i.sourceType(), i.sourceId(), i.title(),
                i.plannedMinutes());
        }
    }

    /** Status change scoped to the owner; returns updated row count (0 = not found or not theirs). */
    public int updateStatus(Long userId, Long id, String status) {
        return jdbc.update("UPDATE app.study_plan_items SET status = ?, updated_at = now() WHERE id = ? AND user_id = ?",
            status, id, userId);
    }

    public List<Map<String, Object>> findOwned(Long userId, Long id) {
        return jdbc.queryForList("SELECT " + columns() + " FROM app.study_plan_items WHERE id = ? AND user_id = ?",
            id, userId);
    }

    /** Open (planned) manual items of one LMS task, from {@code from} on. */
    public List<Map<String, Object>> findOpenManualForSource(Long userId, String sourceType, Long sourceId,
                                                             LocalDate from) {
        return jdbc.queryForList("SELECT " + columns() + """
             FROM app.study_plan_items
            WHERE user_id = ? AND origin = 'manual' AND status = 'planned'
              AND source_type = ? AND source_id = ? AND plan_date >= ?
            ORDER BY plan_date, id
            """, userId, sourceType, sourceId, Date.valueOf(from));
    }

    /** Inserts a manual item; {@link DuplicateKeyException} when the same task is already on that day. */
    public long insertManual(Long userId, NewItem i, String note) {
        Long id = jdbc.queryForObject("""
            INSERT INTO app.study_plan_items
                (user_id, course_id, plan_date, source_type, source_id, title, planned_minutes, origin, note)
            VALUES (?, ?, ?, ?, ?, ?, ?, 'manual', ?) RETURNING id
            """, Long.class, userId, i.courseId(), Date.valueOf(i.planDate()), i.sourceType(), i.sourceId(),
            i.title(), i.plannedMinutes(), note);
        return id == null ? 0 : id;
    }

    /**
     * Owner-scoped edit of day, minutes, title and note. The item becomes 'manual' (the student's choice is
     * never replaced by a later generate). Returns the updated row count.
     */
    public int updateManual(Long userId, Long id, LocalDate date, int minutes, String title, String note) {
        return jdbc.update("""
            UPDATE app.study_plan_items
               SET plan_date = ?, planned_minutes = ?, title = ?, note = ?, origin = 'manual', updated_at = now()
             WHERE id = ? AND user_id = ?
            """, Date.valueOf(date), minutes, title, note, id, userId);
    }

    /** Deletes the student's own item (manual only). Returns the deleted row count. */
    public int deleteManual(Long userId, Long id) {
        return jdbc.update("DELETE FROM app.study_plan_items WHERE id = ? AND user_id = ? AND origin = 'manual'",
            id, userId);
    }
}
