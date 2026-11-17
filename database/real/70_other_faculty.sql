-- 14/11 — lms_mobile_group_real_v2 ONLY: khóa của khoa khác ở mức tối thiểu, cho màn Học kỳ.
-- Run by tools\Import-RealDataV2.ps1 (psql -v datadir=D:/.../Data_11-2026 -f 70_other_faculty.sql), as postgres.
-- Nạp CHỈ:
--   * khóa ngoài 173 khóa CNTT mà ít nhất một sinh viên đang có trong dữ liệu (realimport.student_enrolments) ghi danh;
--   * thông tin khóa: id, tên, tên ngắn, mã (idnumber), mã danh mục gốc, ngày bắt đầu/kết thúc, hiển thị;
--   * dòng ghi danh (user_enrolments + phương thức enrol) của CHÍNH các sinh viên đó trong các khóa đó.
-- KHÔNG nạp: điểm, bài nộp, bài kiểm tra, người dùng mới, giảng viên, phân quyền. Không đụng bảng lms.*:
-- dữ liệu nằm ở realimport.other_courses / realimport.other_enrolments (bản xuất không có danh mục của khoa khác,
-- nên không chèn được vào lms.course mà không bịa danh mục).
-- Học kỳ của khóa khoa khác (derived.other_faculty_terms):
--   1) chữ "HK1/HK2/HK3" + "YYYY-YYYY" trong tên/tên ngắn/mã khóa  -> nguồn TEN_KHOA
--   2) nếu không có: suy từ ngày bắt đầu (tháng 7–11 = HK1 Y-(Y+1); 12 = HK2 Y-(Y+1); 1–5 = HK2 (Y-1)-Y; 6 = HK3 (Y-1)-Y)
--      -> nguồn NGAY_BAT_DAU. Quy tắc này khớp 169/173 khóa CNTT có học kỳ từ danh mục (đo 14/11 trên bản sao).
--   3) không có ngày -> NULL ("Chưa xác định học kỳ").
-- Không in dữ liệu, chỉ số tổng.
\set ON_ERROR_STOP on
SELECT set_config('realimport.datadir', :'datadir', false);
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v2' THEN
        RAISE EXCEPTION 'GUARD: other-faculty load only on lms_mobile_group_real_v2, not %', current_database();
    END IF;
END
$$;

BEGIN;
DROP SCHEMA IF EXISTS stg2 CASCADE;   -- guarded above: only ever on _v2
CREATE SCHEMA stg2;
REVOKE ALL ON SCHEMA stg2 FROM PUBLIC;
DO $$
DECLARE
    d text := current_setting('realimport.datadir');
    cols text;
BEGIN
    SELECT string_agg(format('c%s text', i), ', ' ORDER BY i) INTO cols FROM generate_series(0, 35) i;
    EXECUTE format('CREATE TABLE stg2.course (%s)', cols);
    EXECUTE format($f$COPY stg2.course FROM %L WITH (FORMAT csv, NULL 'NULL', ENCODING 'UTF8')$f$, d || '/dlu_course.csv');
    SELECT string_agg(format('c%s text', i), ', ' ORDER BY i) INTO cols FROM generate_series(0, 34) i;
    EXECUTE format('CREATE TABLE stg2.enrol (%s)', cols);
    EXECUTE format($f$COPY stg2.enrol FROM %L WITH (FORMAT csv, NULL 'NULL', ENCODING 'UTF8')$f$, d || '/dlu_enrol.csv');
    SELECT string_agg(format('c%s text', i), ', ' ORDER BY i) INTO cols FROM generate_series(0, 8) i;
    EXECUTE format('CREATE TABLE stg2.user_enrolments (%s)', cols);
    EXECUTE format($f$COPY stg2.user_enrolments FROM %L WITH (FORMAT csv, NULL 'NULL', ENCODING 'UTF8')$f$, d || '/dlu_user_enrolments.csv');
END
$$;
CREATE FUNCTION stg2.b(v text) RETURNS bigint LANGUAGE sql IMMUTABLE AS $$ SELECT NULLIF(btrim(btrim(v), '"'), '')::numeric::bigint $$;

-- Sinh viên đang có trong dữ liệu = người có ít nhất một ghi danh sinh viên ở khóa CNTT.
CREATE TEMP TABLE k_students AS SELECT DISTINCT userid AS id FROM realimport.student_enrolments;
CREATE TEMP TABLE k_ue AS
SELECT stg2.b(ue.c0) AS id, stg2.b(ue.c3) AS userid, stg2.b(ue.c2) AS enrolid, stg2.b(e.c3) AS courseid,
       COALESCE(stg2.b(ue.c1), 0) AS ue_status, COALESCE(stg2.b(e.c2), 0) AS enrol_status, e.c1 AS method,
       COALESCE(stg2.b(ue.c4), 0) AS timestart, COALESCE(stg2.b(ue.c5), 0) AS timeend
FROM stg2.user_enrolments ue
JOIN stg2.enrol e ON stg2.b(e.c0) = stg2.b(ue.c2)
WHERE stg2.b(ue.c3) IN (SELECT id FROM k_students)
  AND stg2.b(e.c3) NOT IN (SELECT id FROM lms.course)
  AND stg2.b(e.c3) <> 1;   -- site course

DROP TABLE IF EXISTS realimport.other_enrolments;
DROP TABLE IF EXISTS realimport.other_courses;
CREATE TABLE realimport.other_courses AS
SELECT stg2.b(c.c0) AS id, stg2.b(c.c1) AS source_category, c.c3 AS fullname, c.c4 AS shortname, COALESCE(c.c5, '') AS idnumber,
       COALESCE(stg2.b(c.c11), 0) AS startdate, COALESCE(stg2.b(c.c12), 0) AS enddate, COALESCE(stg2.b(c.c18), 1) AS visible
FROM stg2.course c
WHERE stg2.b(c.c0) IN (SELECT courseid FROM k_ue);
ALTER TABLE realimport.other_courses ADD PRIMARY KEY (id);
CREATE TABLE realimport.other_enrolments AS
SELECT id, userid, courseid, enrolid, method, ue_status, enrol_status, timestart, timeend
FROM k_ue WHERE courseid IN (SELECT id FROM realimport.other_courses);
ALTER TABLE realimport.other_enrolments ADD PRIMARY KEY (id);
CREATE INDEX ON realimport.other_enrolments (userid);
CREATE INDEX ON realimport.other_enrolments (courseid);
DROP SCHEMA stg2 CASCADE;

CREATE OR REPLACE VIEW derived.other_faculty_terms AS
WITH t AS (
    SELECT c.*, upper(c.fullname || ' ' || c.shortname || ' ' || c.idnumber) AS txt,
           to_timestamp(NULLIF(c.startdate, 0)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS s
    FROM realimport.other_courses c)
SELECT t.id AS courseid, t.fullname AS course_name, t.shortname AS course_shortname,
       substring(upper(t.idnumber || ' ' || t.shortname) FROM '\d{2}[A-Z]{2}\d{4}[A-Z]?') AS course_code,
       CASE WHEN t.txt ~ 'HK\s*[1-3]' AND t.txt ~ '20\d{2}\s*-\s*20\d{2}'
                THEN 'HK' || substring(t.txt FROM 'HK\s*([1-3])') || ' ' || regexp_replace(substring(t.txt FROM '20\d{2}\s*-\s*20\d{2}'), '\s', '', 'g')
            WHEN t.s IS NULL THEN NULL
            WHEN extract(month FROM t.s) BETWEEN 7 AND 11 THEN 'HK1 ' || extract(year FROM t.s)::int || '-' || (extract(year FROM t.s)::int + 1)
            WHEN extract(month FROM t.s) = 12 THEN 'HK2 ' || extract(year FROM t.s)::int || '-' || (extract(year FROM t.s)::int + 1)
            WHEN extract(month FROM t.s) <= 5 THEN 'HK2 ' || (extract(year FROM t.s)::int - 1) || '-' || extract(year FROM t.s)::int
            ELSE 'HK3 ' || (extract(year FROM t.s)::int - 1) || '-' || extract(year FROM t.s)::int
       END AS term_key,
       CASE WHEN t.txt ~ 'HK\s*[1-3]' AND t.txt ~ '20\d{2}\s*-\s*20\d{2}' THEN 'TEN_KHOA'
            WHEN t.s IS NULL THEN NULL ELSE 'NGAY_BAT_DAU' END AS term_source
FROM t;

-- Một dòng cho mỗi (sinh viên, khóa khoa khác) đang ghi danh (ghi danh và phương thức đều đang bật).
CREATE OR REPLACE VIEW derived.other_faculty_enrolments AS
SELECT DISTINCT e.userid, e.courseid, t.course_name, t.course_code, t.term_key, t.term_source
FROM realimport.other_enrolments e JOIN derived.other_faculty_terms t ON t.courseid = e.courseid
WHERE e.ue_status = 0 AND e.enrol_status = 0;

GRANT SELECT ON derived.other_faculty_terms, derived.other_faculty_enrolments TO lms_group_app;
DELETE FROM realimport.import_notes WHERE note LIKE '70_other_faculty:%';
INSERT INTO realimport.import_notes (note, value) VALUES
    ('70_other_faculty: khóa khoa khác (chỉ thông tin khóa)', (SELECT count(*) FROM realimport.other_courses)),
    ('70_other_faculty: dòng ghi danh của sinh viên hiện có', (SELECT count(*) FROM realimport.other_enrolments));
COMMIT;

\echo '== Khoa khác (v2)'
SELECT (SELECT count(*) FROM realimport.other_courses) AS khoa_khac,
       (SELECT count(*) FROM realimport.other_enrolments) AS dong_ghi_danh,
       (SELECT count(DISTINCT userid) FROM realimport.other_enrolments) AS sinh_vien,
       (SELECT count(*) FROM derived.other_faculty_enrolments) AS ghi_danh_dang_bat;
SELECT term_source, count(*) AS khoa FROM derived.other_faculty_terms GROUP BY 1 ORDER BY 1;
