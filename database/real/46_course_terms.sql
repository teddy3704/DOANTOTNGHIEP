-- HỌC KỲ (owner 13/11): học kỳ và mã học phần của từng khóa LMS, cho màn "Học kỳ" (LocalTranscriptService.terms).
-- Học kỳ lấy từ danh mục khóa học: danh mục "Học kỳ N" nằm trong danh mục "Năm học YYYY - YYYY" (bản xuất 11/2026:
-- 173/173 khóa). Không khớp mẫu đó thì term_key NULL ("Chưa xác định học kỳ"), không đoán theo ngày.
-- Mã học phần: mẫu 20CT2202 (2 chữ số, 2 chữ cái, 4 chữ số, có thể thêm 1 chữ cái) trong idnumber hoặc shortname; không có thì NULL.
-- Chỉ tạo view + GRANT SELECT cho lms_group_app. Không sửa vùng lms. Chỉ chạy trên lms_mobile_group_real.
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real' THEN
        RAISE EXCEPTION 'GUARD: course terms only on lms_mobile_group_real, not %', current_database();
    END IF;
END
$$;

BEGIN;
CREATE OR REPLACE VIEW derived.course_terms AS
SELECT c.id AS courseid, c.fullname AS course_name, c.shortname AS course_shortname,
       substring(upper(coalesce(c.idnumber, '') || ' ' || coalesce(c.shortname, '')) FROM '\d{2}[A-Z]{2}\d{4}[A-Z]?') AS course_code,
       -- Danh mục con "Học kỳ N" (so theo số cuối tên, vì dấu tiếng Việt có thể được mã hóa khác nhau) trong
       -- danh mục cha "Năm học YYYY - YYYY".
       CASE WHEN t.name ~ '[1-3]\s*$' AND t.name !~ '\d{4}' AND y.name ~ '\d{4}\s*-\s*\d{4}'
            THEN 'HK' || substring(t.name FROM '([1-3])\s*$') || ' ' || regexp_replace(substring(y.name FROM '\d{4}\s*-\s*\d{4}'), '\s', '', 'g')
       END AS term_key,
       (c.id IN (SELECT courseid FROM derived.real_courses_in_progress)) AS in_progress
FROM lms.course c
LEFT JOIN lms.course_categories t ON t.id = c.category
LEFT JOIN lms.course_categories y ON y.id = t.parent;
GRANT SELECT ON derived.course_terms TO lms_group_app;
COMMIT;
