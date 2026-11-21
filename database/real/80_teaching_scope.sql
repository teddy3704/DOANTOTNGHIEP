-- 21/11 — lms_mobile_group_real_v3 ONLY: phạm vi giảng dạy đầy đủ cho "Lớp tôi dạy" và điểm danh trên app.
-- Run by tools\Build-RealV3.ps1 as postgres:
--   psql -v datadir=D:/.../Data_11-2026 -v userfile=D:/.../dlu_user_noemail.csv -f 80_teaching_scope.sql
-- userfile = dlu_user.csv WITHOUT the email column (tools/real-import/strip_user_email.py).
--
-- Vì sao: pipeline real chỉ giữ 173 lớp CNTT (dlu_course_cntt.csv). Bản xuất có đủ dlu_course.csv (toàn trường),
-- dlu_role_assignments.csv, dlu_context.csv, dlu_enrol.csv, dlu_user_enrolments.csv, nên giảng viên CNTT dạy lớp
-- ở khoa khác vẫn có nguồn phân công và danh sách ghi danh. Trước file này các lớp đó bị bỏ khi import.
--
-- Quy tắc (cùng quy tắc của view gốc derived.teacher_course_overview và realimport.student_enrolments):
--   * Giảng viên trong phạm vi = người có vai trò teacher/editingteacher (shortname hoặc archetype) ở ngữ cảnh
--     khóa (contextlevel 50) của ít nhất một trong 173 lớp CNTT.
--   * Lớp trong phạm vi = mọi khóa của dlu_course.csv mà một giảng viên trong phạm vi có vai trò đó (trừ khóa site id 1).
--   * Phân công = MỌI dòng vai trò teacher/editingteacher ở ngữ cảnh của các lớp trong phạm vi (giữ người đồng giảng),
--     gom theo (người, lớp) và giữ danh sách vai trò. Không suy từ tên môn, người chấm, log hay manager/coursecreator.
--   * Sinh viên của lớp = ghi danh đang bật (user_enrolments.status 0, enrol.status 0) VÀ vai trò student ở ngữ cảnh
--     lớp; khử trùng (người, lớp), giữ danh sách phương thức ghi danh.
--   * Lớp ngoài 173: chỉ thông tin lớp, phân công và ghi danh. Bản xuất không có course_modules/quiz/sổ điểm đã lọc
--     cho các lớp này nên data_scope = 'CHI_GHI_DANH' (app ghi rõ giới hạn, không dựng số 0).
--   * Học kỳ: 173 lớp CNTT theo danh mục "Học kỳ N" / "Năm học" (derived.course_terms, nguồn DANH_MUC). Lớp khác:
--     "HKn YYYY-YYYY" trong tên lớp (TEN_LOP); nếu không có thì ƯỚC theo ngày bắt đầu (NGAY_BAT_DAU: tháng 7–11 = HK1,
--     12 = HK2 cùng năm học, 1–5 = HK2, 6 = HK3 năm học trước). Đo 21/11 trên 171 lớp có học kỳ chứng minh được:
--     khớp 167/171. App ghi "ước tính" cho nguồn này. Không có ngày bắt đầu thì NULL ("Chưa xác định học kỳ").
-- Không nạp email, mật khẩu, họ tên. Không sửa bảng lms.*. Chỉ in số tổng.
\set ON_ERROR_STOP on
SELECT set_config('realimport.datadir', :'datadir', false);
SELECT set_config('realimport.userfile', :'userfile', false);
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v3' THEN
        RAISE EXCEPTION 'GUARD: teaching scope only on lms_mobile_group_real_v3, not %', current_database();
    END IF;
END
$$;

BEGIN;
DROP SCHEMA IF EXISTS stg3 CASCADE;   -- guarded above: only ever on _v3
CREATE SCHEMA stg3;
REVOKE ALL ON SCHEMA stg3 FROM PUBLIC;
DO $$
DECLARE
    d text := rtrim(replace(current_setting('realimport.datadir'), '\', '/'), '/');
    t record;
    cols text;
BEGIN
    FOR t IN SELECT * FROM (VALUES ('course', 'dlu_course.csv', 36), ('enrol', 'dlu_enrol.csv', 35),
                                   ('user_enrolments', 'dlu_user_enrolments.csv', 9),
                                   ('role_assignments', 'dlu_role_assignments.csv', 9),
                                   ('context', 'dlu_context.csv', 6), ('users', '<userfile>', 4)) v(name, file, n) LOOP
        SELECT string_agg(format('c%s text', i), ', ' ORDER BY i) INTO cols FROM generate_series(0, t.n - 1) i;
        EXECUTE format('CREATE TABLE stg3.%I (%s)', t.name, cols);
        EXECUTE format($f$COPY stg3.%I FROM %L WITH (FORMAT csv, NULL 'NULL', ENCODING 'UTF8')$f$, t.name,
                       CASE WHEN t.file = '<userfile>' THEN replace(current_setting('realimport.userfile'), '\', '/')
                            ELSE d || '/' || t.file END);
    END LOOP;
END
$$;
CREATE FUNCTION stg3.b(v text) RETURNS bigint LANGUAGE sql IMMUTABLE AS $$ SELECT NULLIF(btrim(btrim(v), '"'), '')::numeric::bigint $$;

CREATE TEMP TABLE c50 ON COMMIT DROP AS
SELECT stg3.b(c0) AS ctxid, stg3.b(c2) AS courseid FROM stg3.context WHERE stg3.b(c1) = 50;
CREATE INDEX ON c50 (ctxid);
CREATE TEMP TABLE teacher_roles ON COMMIT DROP AS
SELECT id, shortname FROM lms.role
WHERE shortname IN ('teacher', 'editingteacher') OR archetype IN ('teacher', 'editingteacher');
CREATE TEMP TABLE ra_teach ON COMMIT DROP AS
SELECT DISTINCT stg3.b(ra.c3) AS userid, c.courseid, r.shortname
FROM stg3.role_assignments ra JOIN c50 c ON c.ctxid = stg3.b(ra.c2) JOIN teacher_roles r ON r.id = stg3.b(ra.c1)
WHERE c.courseid <> 1;
CREATE INDEX ON ra_teach (userid);
CREATE INDEX ON ra_teach (courseid);

-- Giảng viên trong phạm vi: có vai trò giảng dạy ở ít nhất một lớp CNTT đã nạp đầy đủ.
CREATE TEMP TABLE k_teachers ON COMMIT DROP AS
SELECT DISTINCT userid AS id FROM ra_teach WHERE courseid IN (SELECT id FROM lms.course);
CREATE TEMP TABLE k_courses ON COMMIT DROP AS
SELECT DISTINCT r.courseid AS id FROM ra_teach r
WHERE r.userid IN (SELECT id FROM k_teachers)
  AND r.courseid IN (SELECT stg3.b(c0) FROM stg3.course);

DROP TABLE IF EXISTS realimport.scope_roster, realimport.scope_teaching, realimport.scope_courses, realimport.scope_users;
CREATE TABLE realimport.scope_courses AS
SELECT stg3.b(c.c0) AS id, c.c3 AS fullname, c.c4 AS shortname, COALESCE(c.c5, '') AS idnumber,
       stg3.b(c.c1) AS source_category,
       COALESCE(stg3.b(c.c11), 0) AS startdate, COALESCE(stg3.b(c.c12), 0) AS enddate, COALESCE(stg3.b(c.c18), 1) AS visible,
       (stg3.b(c.c0) IN (SELECT id FROM lms.course)) AS full_export
FROM stg3.course c WHERE stg3.b(c.c0) IN (SELECT id FROM k_courses);
ALTER TABLE realimport.scope_courses ADD PRIMARY KEY (id);

CREATE TABLE realimport.scope_teaching AS
SELECT userid AS teacherid, courseid, array_agg(DISTINCT shortname ORDER BY shortname) AS roles
FROM ra_teach WHERE courseid IN (SELECT id FROM realimport.scope_courses)
GROUP BY userid, courseid;
ALTER TABLE realimport.scope_teaching ADD PRIMARY KEY (teacherid, courseid);
CREATE INDEX ON realimport.scope_teaching (courseid);

-- Sinh viên: cùng quy tắc realimport.student_enrolments, đọc thẳng từ CSV cho mọi lớp trong phạm vi.
CREATE TEMP TABLE ra_student ON COMMIT DROP AS
SELECT DISTINCT stg3.b(ra.c3) AS userid, c.courseid
FROM stg3.role_assignments ra JOIN c50 c ON c.ctxid = stg3.b(ra.c2)
JOIN lms.role r ON r.id = stg3.b(ra.c1) AND (r.shortname = 'student' OR r.archetype = 'student')
WHERE c.courseid IN (SELECT id FROM realimport.scope_courses);
CREATE INDEX ON ra_student (userid, courseid);
CREATE TABLE realimport.scope_roster AS
SELECT stg3.b(ue.c3) AS userid, stg3.b(e.c3) AS courseid, array_agg(DISTINCT e.c1 ORDER BY e.c1) AS methods,
       count(*) AS enrolment_rows
FROM stg3.user_enrolments ue JOIN stg3.enrol e ON stg3.b(e.c0) = stg3.b(ue.c2)
WHERE stg3.b(e.c3) IN (SELECT id FROM realimport.scope_courses)
  AND COALESCE(stg3.b(ue.c1), 0) = 0 AND COALESCE(stg3.b(e.c2), 0) = 0
  AND EXISTS (SELECT 1 FROM ra_student s WHERE s.userid = stg3.b(ue.c3) AND s.courseid = stg3.b(e.c3))
GROUP BY 1, 2;
ALTER TABLE realimport.scope_roster ADD PRIMARY KEY (courseid, userid);
CREATE INDEX ON realimport.scope_roster (userid);

-- Mã đăng nhập (MSSV với sinh viên) của người chưa có trong lms."user"; người không có trong dlu_user.csv
-- (đã xóa, bản xuất chỉ có deleted=0) bị bỏ và được đếm trong báo cáo.
CREATE TABLE realimport.scope_users AS
SELECT DISTINCT stg3.b(u.c0) AS id, u.c3 AS username
FROM stg3.users u
WHERE stg3.b(u.c0) IN (SELECT userid FROM realimport.scope_roster UNION SELECT teacherid FROM realimport.scope_teaching)
  AND stg3.b(u.c0) NOT IN (SELECT id FROM lms."user");
ALTER TABLE realimport.scope_users ADD PRIMARY KEY (id);

DELETE FROM realimport.import_notes WHERE note LIKE '80_teaching_scope:%';
INSERT INTO realimport.import_notes (note, value) VALUES
    ('80_teaching_scope: giảng viên trong phạm vi', (SELECT count(*) FROM k_teachers)),
    ('80_teaching_scope: lớp trong phạm vi', (SELECT count(*) FROM realimport.scope_courses)),
    ('80_teaching_scope: lớp nạp đầy đủ (CNTT)', (SELECT count(*) FROM realimport.scope_courses WHERE full_export)),
    ('80_teaching_scope: dòng phân công (người, lớp)', (SELECT count(*) FROM realimport.scope_teaching)),
    ('80_teaching_scope: dòng ghi danh sinh viên (người, lớp)', (SELECT count(*) FROM realimport.scope_roster)),
    ('80_teaching_scope: ghi danh có nhiều phương thức', (SELECT count(*) FROM realimport.scope_roster WHERE enrolment_rows > 1)),
    ('80_teaching_scope: sinh viên ghi danh bị bỏ vì không có trong dlu_user.csv',
        (SELECT count(*) FROM realimport.scope_roster r WHERE r.userid NOT IN (SELECT id FROM lms."user")
            AND r.userid NOT IN (SELECT id FROM realimport.scope_users)));
DELETE FROM realimport.scope_roster r
WHERE r.userid NOT IN (SELECT id FROM lms."user") AND r.userid NOT IN (SELECT id FROM realimport.scope_users);
DROP SCHEMA stg3 CASCADE;

-- ------------------------------------------------------------------ read models
CREATE OR REPLACE VIEW derived.teaching_courses AS
WITH t AS (
    SELECT c.*, upper(c.fullname || ' ' || c.shortname || ' ' || c.idnumber) AS txt,
           to_timestamp(NULLIF(c.startdate, 0)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS s
    FROM realimport.scope_courses c)
SELECT t.id AS courseid, t.fullname AS course_name, t.shortname AS course_shortname,
       COALESCE(ct.course_code, substring(upper(t.idnumber || ' ' || t.shortname) FROM '\d{2}[A-Z]{2}\d{4}[A-Z]?')) AS course_code,
       CASE WHEN ct.term_key IS NOT NULL THEN ct.term_key
            WHEN t.txt ~ 'HK\s*[1-3]' AND t.txt ~ '20\d{2}\s*-\s*20\d{2}'
                THEN 'HK' || substring(t.txt FROM 'HK\s*([1-3])') || ' ' || regexp_replace(substring(t.txt FROM '20\d{2}\s*-\s*20\d{2}'), '\s', '', 'g')
            WHEN t.s IS NULL THEN NULL
            WHEN extract(month FROM t.s) BETWEEN 7 AND 11 THEN 'HK1 ' || extract(year FROM t.s)::int || '-' || (extract(year FROM t.s)::int + 1)
            WHEN extract(month FROM t.s) = 12 THEN 'HK2 ' || extract(year FROM t.s)::int || '-' || (extract(year FROM t.s)::int + 1)
            WHEN extract(month FROM t.s) <= 5 THEN 'HK2 ' || (extract(year FROM t.s)::int - 1) || '-' || extract(year FROM t.s)::int
            ELSE 'HK3 ' || (extract(year FROM t.s)::int - 1) || '-' || extract(year FROM t.s)::int
       END AS term_key,
       CASE WHEN ct.term_key IS NOT NULL THEN 'DANH_MUC'
            WHEN t.txt ~ 'HK\s*[1-3]' AND t.txt ~ '20\d{2}\s*-\s*20\d{2}' THEN 'TEN_LOP'
            WHEN t.s IS NOT NULL THEN 'NGAY_BAT_DAU' END AS term_source,
       t.startdate, t.enddate, t.visible,
       CASE WHEN t.full_export THEN 'DAY_DU' ELSE 'CHI_GHI_DANH' END AS data_scope,
       COALESCE(ct.in_progress, false) AS in_progress
FROM t LEFT JOIN derived.course_terms ct ON ct.courseid = t.id;

-- Roster: lớp đầy đủ dùng đúng tập của các màn hiện có (realimport.student_enrolments); lớp chỉ ghi danh dùng scope_roster.
-- MSSV (21/11 b, cùng migrations/2026-11-21_roster_student_code.sql): idnumber; nếu không có thì tên đăng nhập đúng
-- 7 chữ số; hoặc "<7 chữ số>@dlu.edu.vn" (phần trước @). Không đoán theo tên hay mẫu khác.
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

CREATE OR REPLACE VIEW derived.teaching_assignments AS
SELECT st.teacherid, st.courseid, st.roles FROM realimport.scope_teaching st;

GRANT USAGE ON SCHEMA realimport TO lms_group_app;
GRANT SELECT ON realimport.scope_courses, realimport.scope_teaching, realimport.scope_roster, realimport.scope_users,
    realimport.student_enrolments, realimport.import_notes TO lms_group_app;
GRANT SELECT ON derived.teaching_courses, derived.class_roster, derived.teaching_assignments TO lms_group_app;
COMMIT;
ANALYZE realimport.scope_courses;
ANALYZE realimport.scope_teaching;
ANALYZE realimport.scope_roster;
ANALYZE realimport.scope_users;

\echo '== Phạm vi giảng dạy (v3)'
SELECT note, value FROM realimport.import_notes WHERE note LIKE '80_teaching_scope:%' ORDER BY note;
SELECT data_scope, count(*) AS lop, count(term_key) AS co_hoc_ky FROM derived.teaching_courses GROUP BY 1 ORDER BY 1;
-- Đối chiếu: với 173 lớp CNTT, phân công từ CSV phải trùng view gốc (0 = khớp).
SELECT count(*) AS lech_phan_cong_cntt FROM (
    (SELECT teacherid, courseid FROM realimport.scope_teaching WHERE courseid IN (SELECT id FROM lms.course)
     EXCEPT SELECT teacherid, courseid FROM derived.teacher_course_overview)
    UNION ALL
    (SELECT teacherid, courseid FROM derived.teacher_course_overview
     EXCEPT SELECT teacherid, courseid FROM realimport.scope_teaching)) x;
SELECT count(*) AS lech_roster_cntt FROM (
    (SELECT userid, courseid FROM realimport.scope_roster WHERE courseid IN (SELECT id FROM lms.course)
     EXCEPT SELECT userid, courseid FROM realimport.student_enrolments)
    UNION ALL
    (SELECT userid, courseid FROM realimport.student_enrolments WHERE courseid IN (SELECT id FROM realimport.scope_courses)
     EXCEPT SELECT userid, courseid FROM realimport.scope_roster)) x;
-- Lớp CNTT không có giảng viên nào (ngoài phạm vi "Lớp tôi dạy"): số lớp, số ghi danh.
SELECT count(*) AS lop_cntt_khong_gv, (SELECT count(*) FROM realimport.student_enrolments
        WHERE courseid NOT IN (SELECT id FROM realimport.scope_courses)) AS ghi_danh
FROM lms.course WHERE id NOT IN (SELECT id FROM realimport.scope_courses);
SELECT term_source, count(*) AS lop FROM derived.teaching_courses GROUP BY 1 ORDER BY 1;
