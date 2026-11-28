-- 2026-11-28 (P1) — Số liệu tại mốc dữ liệu: phân bố mức cảnh báo và bảng chéo mức × số ngày không vào LMS.
-- Chỉ số đếm theo nhóm, không có dòng cá nhân. Chỉ đọc (TEMP VIEW trong phiên).
-- psql -h 127.0.0.1 -p 55499 -U postgres -d <CSDL> -X -f database/audit/2026-11-28_data_as_of_figures.sql
-- Trên CSDL đã áp 2026-11-28_data_as_of.sql: mọi view tính tại app.data_as_of(). Chưa áp: tính tại giờ thực
-- (dùng để so "trước/sau"); khi đó số ngày không vào LMS vẫn tính tại moodle_ext.reference_time như ngày 27/11.
\pset footer off
\set ON_ERROR_STOP on

\echo '== Mốc tính'
SELECT to_regprocedure('app.data_as_of()') IS NOT NULL AS has_clock \gset
\if :has_clock
SELECT to_char(now() AT TIME ZONE 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY HH24:MI') AS gio_chay,
       to_char(app.data_as_of() AT TIME ZONE 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY HH24:MI:SS') AS moc_view,
       to_char(to_timestamp((SELECT max(timecreated) FROM moodle_ext.log)) AT TIME ZONE 'Asia/Ho_Chi_Minh',
               'DD/MM/YYYY HH24:MI:SS') AS su_kien_cuoi_nhat_ky;
\else
SELECT to_char(now() AT TIME ZONE 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY HH24:MI') AS gio_chay,
       'giờ thực (chưa có app.data_as_of)' AS moc_view,
       to_char(to_timestamp((SELECT max(timecreated) FROM moodle_ext.log)) AT TIME ZONE 'Asia/Ho_Chi_Minh',
               'DD/MM/YYYY HH24:MI:SS') AS su_kien_cuoi_nhat_ky;
\endif

CREATE TEMP VIEW e_all AS
SELECT se.userid, se.courseid,
       CASE s.risk_level WHEN 'HIGH' THEN 'Đỏ' WHEN 'MEDIUM' THEN 'Vàng' WHEN 'LOW' THEN 'Xanh' ELSE 'Chưa có' END AS muc,
       CASE WHEN a.userid IS NULL THEN 'chưa vào'
            WHEN (r.as_of - a.last_access) / 86400 < 7 THEN '0–6 ngày'
            WHEN (r.as_of - a.last_access) / 86400 < 14 THEN '7–13 ngày'
            ELSE '≥ 14 ngày' END AS nhom_ngay,
       EXISTS (SELECT 1 FROM moodle_ext.excluded_users x WHERE x.userid = se.userid) AS bi_loai
FROM derived.real_student_enrolments se
CROSS JOIN moodle_ext.reference_time r
LEFT JOIN derived.student_risk_indicator s ON s.userid = se.userid AND s.courseid = se.courseid
LEFT JOIN moodle_ext.student_course_activity a ON a.userid = se.userid AND a.courseid = se.courseid
WHERE se.courseid IN (SELECT courseid FROM derived.real_courses_in_progress);
CREATE TEMP VIEW e AS SELECT * FROM e_all WHERE NOT bi_loai;

\echo '== Học phần "đang học" tại mốc (real_courses_in_progress) và ghi danh sinh viên'
SELECT (SELECT count(*) FROM derived.real_courses_in_progress) AS hoc_phan,
       (SELECT count(*) FROM e) AS ghi_danh_da_loai_tk_thu,
       (SELECT count(*) FROM e_all) AS ghi_danh_chua_loai;

\echo '== Phân bố mức cảnh báo (ghi danh, đã loại tài khoản thử)'
SELECT muc, count(*) AS ghi_danh, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS phan_tram
FROM e GROUP BY 1 ORDER BY array_position(ARRAY['Đỏ','Vàng','Xanh','Chưa có'], muc);

\echo '== Phân bố mức cảnh báo (chưa loại tài khoản thử — cùng phạm vi với số 24/11)'
SELECT muc, count(*) AS ghi_danh FROM e_all GROUP BY 1 ORDER BY array_position(ARRAY['Đỏ','Vàng','Xanh','Chưa có'], muc);

\echo '== Bảng chéo mức × số ngày kể từ lần vào học phần gần nhất'
SELECT muc,
       count(*) FILTER (WHERE nhom_ngay = '0–6 ngày') AS "0–6",
       count(*) FILTER (WHERE nhom_ngay = '7–13 ngày') AS "7–13",
       count(*) FILTER (WHERE nhom_ngay = '≥ 14 ngày') AS "≥14",
       count(*) FILTER (WHERE nhom_ngay = 'chưa vào') AS chua_vao,
       count(*) AS tong,
       round(100.0 * count(*) FILTER (WHERE nhom_ngay IN ('≥ 14 ngày', 'chưa vào')) / count(*), 1) AS lau_khong_vao_pct
FROM e GROUP BY 1 ORDER BY array_position(ARRAY['Đỏ','Vàng','Xanh','Chưa có'], muc);
