-- 21/11 (b): MSSV của danh sách lớp — một quy tắc cho cả hai nhánh của derived.class_roster.
-- Run manually (never at startup), as the database owner, only on lms_mobile_group_real_v3:
--   psql -X -w -h 127.0.0.1 -p 55499 -U postgres -d lms_mobile_group_real_v3 -v ON_ERROR_STOP=1 -f this-file
-- Rollback: 2026-11-21_roster_student_code_rollback.sql (restores the 21/11 (a) definition).
--
-- Why: the view gave lớp đầy đủ only lms."user".idnumber and lớp chỉ ghi danh only a username of exactly 7 digits.
-- Measured 21/11 (counts only): 9 students whose login is "<7 digits>@dlu.edu.vn" had no MSSV although the code is
-- literally their login. dlu_user.csv has no idnumber column (id, auth, deleted, username, email), so for students
-- outside lms."user" the login is the only source.
-- Rule (no guessing from names, no other patterns): idnumber if present; else the login when it is exactly 7 digits;
-- else the local part when the login is exactly "<7 digits>@dlu.edu.vn"; else NULL ("không có MSSV").
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v3' THEN
        RAISE EXCEPTION 'GUARD: only on lms_mobile_group_real_v3, not %', current_database();
    END IF;
END
$$;

BEGIN;
CREATE OR REPLACE FUNCTION derived.student_code_of(idnumber text, login text) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT COALESCE(
        NULLIF(btrim(idnumber), ''),
        CASE WHEN login ~ '^\d{7}$' THEN login END,
        CASE WHEN lower(login) ~ '^\d{7}@dlu\.edu\.vn$' THEN substring(login FROM 1 FOR 7) END)
$$;
GRANT EXECUTE ON FUNCTION derived.student_code_of(text, text) TO lms_group_app;

CREATE OR REPLACE VIEW derived.class_roster AS
SELECT se.courseid, se.userid, u.username, derived.student_code_of(u.idnumber, u.username) AS student_code,
       COALESCE(r.methods, ARRAY[]::text[]) AS enrol_methods
FROM realimport.student_enrolments se JOIN lms."user" u ON u.id = se.userid
LEFT JOIN realimport.scope_roster r ON r.courseid = se.courseid AND r.userid = se.userid
UNION ALL
SELECT r.courseid, r.userid, COALESCE(u.username, su.username) AS username,
       derived.student_code_of(u.idnumber, COALESCE(u.username, su.username)) AS student_code,
       r.methods
FROM realimport.scope_roster r
JOIN realimport.scope_courses c ON c.id = r.courseid AND NOT c.full_export
LEFT JOIN lms."user" u ON u.id = r.userid
LEFT JOIN realimport.scope_users su ON su.id = r.userid;
COMMIT;

SELECT 'roster users with MSSV: ' || count(DISTINCT userid) FILTER (WHERE student_code IS NOT NULL)
       || ' / ' || count(DISTINCT userid) AS result
FROM derived.class_roster;
