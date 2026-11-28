-- Hoàn tác 2026-11-27_moodle_ext.sql (+ 2026-11-27_exclusion_and_activity.sql): bỏ schema moodle_ext trên real_v4.
-- Chỉ chạy trên lms_mobile_group_real_v4; v3 không có schema này.
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v4' THEN
        RAISE EXCEPTION 'GUARD: only on lms_mobile_group_real_v4, not %', current_database();
    END IF;
END
$$;
DROP SCHEMA IF EXISTS moodle_ext CASCADE;
