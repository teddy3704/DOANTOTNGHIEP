-- Rollback of 2026-11-21_attendance.sql (run as postgres on the same, explicitly named database).
-- Refuses when real (non-test) attendance exists: that is user data and needs an owner decision first.
\set ON_ERROR_STOP on
BEGIN;
DO $$
BEGIN
    IF to_regclass('app.attendance_sessions') IS NULL THEN
        RAISE EXCEPTION 'attendance tables not present on %', current_database();
    END IF;
    IF EXISTS (SELECT 1 FROM app.attendance_sessions WHERE NOT is_test) THEN
        RAISE EXCEPTION 'non-test attendance sessions exist on %; export and get owner approval before rollback', current_database();
    END IF;
END
$$;
DROP TABLE app.attendance_requests;
DROP TABLE app.attendance_audit;
DROP TABLE app.attendance_records;
DROP TABLE app.attendance_sessions;
COMMIT;
