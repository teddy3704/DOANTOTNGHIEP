-- Rollback of 2026-11-21_roster_student_code.sql: restores the 21/11 (a) view definition
-- (database/real/80_teaching_scope.sql before 21/11 (b)). Manual, owner only, lms_mobile_group_real_v3 only.
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v3' THEN
        RAISE EXCEPTION 'GUARD: only on lms_mobile_group_real_v3, not %', current_database();
    END IF;
END
$$;

BEGIN;
CREATE OR REPLACE VIEW derived.class_roster AS
SELECT se.courseid, se.userid, u.username, NULLIF(u.idnumber, '') AS student_code,
       COALESCE(r.methods, ARRAY[]::text[]) AS enrol_methods
FROM realimport.student_enrolments se JOIN lms."user" u ON u.id = se.userid
LEFT JOIN realimport.scope_roster r ON r.courseid = se.courseid AND r.userid = se.userid
UNION ALL
SELECT r.courseid, r.userid, COALESCE(u.username, su.username) AS username,
       CASE WHEN COALESCE(u.username, su.username) ~ '^\d{7}$' THEN COALESCE(u.username, su.username) END AS student_code,
       r.methods
FROM realimport.scope_roster r
JOIN realimport.scope_courses c ON c.id = r.courseid AND NOT c.full_export
LEFT JOIN lms."user" u ON u.id = r.userid
LEFT JOIN realimport.scope_users su ON su.id = r.userid;
DROP FUNCTION IF EXISTS derived.student_code_of(text, text);
COMMIT;
