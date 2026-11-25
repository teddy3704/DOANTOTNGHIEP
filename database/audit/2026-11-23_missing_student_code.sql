-- 2026-11-23 — Đối soát "tài khoản trong danh sách lớp chưa có MSSV" (chỉ số đếm, không in dòng dữ liệu).
-- Chạy: psql -h 127.0.0.1 -p 55499 -d lms_mobile_group_real_v3 -f database/audit/2026-11-23_missing_student_code.sql
-- Phân biệt: lượt ghi danh (dòng class_roster) · tài khoản (userid duy nhất) · sinh viên duy nhất (không xác định được khi
-- chưa có MSSV/quy tắc — một người có thể có nhiều tài khoản; không ghép theo tên).
SET ROLE lms_group_app;
\pset footer off

\echo '1) Quy mô danh sách lớp (lớp của các giảng viên trong phạm vi)'
SELECT count(*)                                   AS luot_ghi_danh,
       count(DISTINCT userid)                     AS tai_khoan,
       count(DISTINCT userid) FILTER (WHERE student_code IS NOT NULL) AS tai_khoan_co_mssv,
       count(DISTINCT userid) FILTER (WHERE student_code IS NULL)     AS tai_khoan_chua_mssv,
       count(*) FILTER (WHERE student_code IS NULL) AS luot_chua_mssv
FROM derived.class_roster;

\echo '2) Một tài khoản có lúc có MSSV, lúc không? (phải bằng 0 nếu MSSV là thuộc tính của tài khoản)'
SELECT count(*) AS tai_khoan_khong_nhat_quan
FROM (SELECT userid FROM derived.class_roster GROUP BY userid
      HAVING count(*) FILTER (WHERE student_code IS NULL) > 0
         AND count(*) FILTER (WHERE student_code IS NOT NULL) > 0) x;

\echo '3) Phân hoạch ĐẦY ĐỦ các tài khoản chưa có MSSV (mỗi tài khoản đúng một nhóm, theo thứ tự ưu tiên)'
WITH missing AS (
    SELECT DISTINCT userid FROM derived.class_roster WHERE student_code IS NULL
), facts AS (
    SELECT m.userid,
           EXISTS (SELECT 1 FROM derived.teaching_assignments a WHERE a.teacherid = m.userid)      AS teaches,
           EXISTS (SELECT 1 FROM derived.class_roster r JOIN derived.teaching_courses c ON c.courseid = r.courseid
                   WHERE r.userid = m.userid AND c.data_scope = 'DAY_DU')                           AS in_full,
           EXISTS (SELECT 1 FROM derived.class_roster r JOIN derived.teaching_courses c ON c.courseid = r.courseid
                   WHERE r.userid = m.userid AND c.data_scope IS DISTINCT FROM 'DAY_DU')            AS in_roster_only,
           EXISTS (SELECT 1 FROM derived.class_roster r
                   WHERE r.userid = m.userid
                     AND NOT EXISTS (SELECT 1 FROM derived.teaching_courses c WHERE c.courseid = r.courseid)) AS in_unlisted
    FROM missing m
)
SELECT CASE
         WHEN teaches                       THEN 'A. có vai trò giảng dạy ở lớp nào đó'
         WHEN in_full                       THEN 'C. không dạy, có trong ít nhất một lớp đủ dữ liệu'
         WHEN in_roster_only                THEN 'B. không dạy, chỉ ở lớp chỉ có ghi danh'
         WHEN in_unlisted                   THEN 'D. không dạy, chỉ ở lớp không có trong danh mục lớp giảng dạy'
         ELSE                                    'E. khác (không khớp nhóm nào)'
       END AS nhom,
       count(*) AS tai_khoan
FROM facts GROUP BY 1 ORDER BY 1;

\echo '4) Cách nhóm đếm theo định nghĩa cũ (21/11) — để thấy chênh lệch đến từ đâu'
WITH missing AS (
    SELECT DISTINCT userid FROM derived.class_roster WHERE student_code IS NULL
), facts AS (
    SELECT m.userid,
           EXISTS (SELECT 1 FROM derived.teaching_assignments a WHERE a.teacherid = m.userid) AS teaches,
           EXISTS (SELECT 1 FROM derived.class_roster r JOIN derived.teaching_courses c ON c.courseid = r.courseid
                   WHERE r.userid = m.userid AND c.data_scope = 'DAY_DU')                     AS in_full,
           EXISTS (SELECT 1 FROM derived.class_roster r JOIN derived.teaching_courses c ON c.courseid = r.courseid
                   WHERE r.userid = m.userid AND c.data_scope = 'CHI_GHI_DANH')               AS in_roster_only_named
    FROM missing m
)
SELECT count(*) FILTER (WHERE teaches)                                              AS a_giang_day,
       count(*) FILTER (WHERE NOT teaches AND in_roster_only_named AND NOT in_full) AS b_chi_ghi_danh_ten_nhom_cu,
       count(*) FILTER (WHERE NOT teaches AND in_full)                              AS c_lop_day_du,
       count(*) FILTER (WHERE NOT teaches AND NOT in_full AND NOT in_roster_only_named) AS con_lai
FROM facts;

\echo '5) Giá trị data_scope của các lớp có tài khoản chưa MSSV (tên nhãn thật trong dữ liệu)'
SELECT coalesce(c.data_scope, '(NULL / không có trong teaching_courses)') AS data_scope,
       count(DISTINCT r.courseid) AS lop, count(DISTINCT r.userid) AS tai_khoan_chua_mssv
FROM derived.class_roster r LEFT JOIN derived.teaching_courses c ON c.courseid = r.courseid
WHERE r.student_code IS NULL GROUP BY 1 ORDER BY 1;

\echo '6) Hình dạng tên đăng nhập của tài khoản chưa MSSV (không in tên)'
SELECT CASE
         WHEN r.username ~ '^[0-9]+$'                    THEN 'chỉ chữ số (không đúng 7 số)'
         WHEN r.username ~ '^[a-zA-Z]{2}[0-9]{7}$'       THEN '2 chữ + 7 số'
         WHEN r.username ~ '@'                           THEN 'dạng email'
         WHEN r.username ~ '[0-9]'                       THEN 'chữ + số khác'
         ELSE                                                 'chỉ chữ'
       END AS dang, count(DISTINCT r.userid) AS tai_khoan
FROM derived.class_roster r WHERE r.student_code IS NULL GROUP BY 1 ORDER BY 2 DESC;
