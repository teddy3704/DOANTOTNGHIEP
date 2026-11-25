-- Rollback of 2026-11-23_personal_plan_and_session_idempotency.sql (database owner).
-- Manual plan items stay as rows (they become ordinary items that a later "generate" may replace
-- while planned); the note text is dropped with its column.
BEGIN;
DROP INDEX IF EXISTS app.study_sessions_user_started_uq;
DROP INDEX IF EXISTS app.study_plan_items_manual_task_day_uq;
ALTER TABLE app.study_plan_items DROP CONSTRAINT IF EXISTS study_plan_items_origin_ck;
ALTER TABLE app.study_plan_items DROP COLUMN IF EXISTS note;
ALTER TABLE app.study_plan_items DROP COLUMN IF EXISTS origin;
COMMIT;
