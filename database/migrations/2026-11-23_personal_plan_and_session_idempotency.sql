-- 2026-11-23 — personal study plan items (D3) and idempotent focus sessions (C5).
-- Reviewed migration, run by the database owner. Rollback: 2026-11-23_personal_plan_and_session_idempotency_rollback.sql
-- No data is deleted. Applied on lms_mobile_group_real_v3 (test cluster 127.0.0.1:55499) only.
BEGIN;

-- D3: who put the item in the plan.
--   auto   = written by "Lập kế hoạch tự động" (POST .../study-plan/generate); regenerating replaces open auto items.
--   manual = added or edited by the student (from a task, or a personal study item); never replaced by generate.
ALTER TABLE app.study_plan_items
    ADD COLUMN IF NOT EXISTS origin varchar(10) NOT NULL DEFAULT 'auto';
ALTER TABLE app.study_plan_items
    DROP CONSTRAINT IF EXISTS study_plan_items_origin_ck;
ALTER TABLE app.study_plan_items
    ADD CONSTRAINT study_plan_items_origin_ck CHECK (origin IN ('auto', 'manual'));

-- Optional note of a personal item (what to study), max 500 characters.
ALTER TABLE app.study_plan_items
    ADD COLUMN IF NOT EXISTS note varchar(500);

-- No accidental duplicate: one manual item per task per day (the same task on another day is allowed,
-- e.g. a long assignment split over two evenings; the API asks before adding a second day).
CREATE UNIQUE INDEX IF NOT EXISTS study_plan_items_manual_task_day_uq
    ON app.study_plan_items (user_id, source_type, source_id, plan_date)
    WHERE origin = 'manual' AND source_id IS NOT NULL;

-- C5: one focus session per student and start instant. A retried save after a lost response
-- (the server saved, the phone did not hear back) returns the saved row instead of a second one.
CREATE UNIQUE INDEX IF NOT EXISTS study_sessions_user_started_uq
    ON app.study_sessions (user_id, started_at);

COMMIT;
