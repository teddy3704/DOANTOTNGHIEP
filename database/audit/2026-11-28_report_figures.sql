-- 2026-11-28 — Bản chạy lại của 2026-11-27_report_figures.sql SAU đồng hồ dữ liệu (P1): ghi CSV *-28-11.csv, không đè bản 27/11.
-- psql -h 127.0.0.1 -p 55499 -U postgres -d lms_mobile_group_real_v4 -f database/audit/2026-11-27_report_figures.sql
-- Mỗi khối \copy ra một CSV trong thư mục :outdir (ngoài repo). Mốc = moodle_ext.reference_time (ngày xuất 12/11/2026).
\pset footer off
\set ON_ERROR_STOP on

-- Ghi danh học kỳ hiện tại (đã loại tài khoản thử) + mức cảnh báo hiện tại + nhóm ngày kể từ lần vào cuối.
CREATE TEMP VIEW e AS
SELECT se.userid, se.courseid,
       CASE s.risk_level WHEN 'HIGH' THEN 'Đỏ' WHEN 'MEDIUM' THEN 'Vàng' WHEN 'LOW' THEN 'Xanh' ELSE 'Chưa có' END AS muc,
       a.last_access,
       CASE WHEN a.userid IS NULL THEN 'chưa vào'
            WHEN (r.as_of - a.last_access) / 86400 < 7 THEN '0–6 ngày'
            WHEN (r.as_of - a.last_access) / 86400 < 14 THEN '7–13 ngày'
            ELSE '≥ 14 ngày' END AS nhom_ngay
FROM derived.real_student_enrolments se
CROSS JOIN moodle_ext.reference_time r
LEFT JOIN derived.student_risk_indicator s ON s.userid = se.userid AND s.courseid = se.courseid
LEFT JOIN moodle_ext.student_course_activity a ON a.userid = se.userid AND a.courseid = se.courseid
WHERE se.courseid IN (SELECT courseid FROM derived.real_courses_in_progress)
  AND NOT EXISTS (SELECT 1 FROM moodle_ext.excluded_users x WHERE x.userid = se.userid);

\echo '== Bảng chéo mức cảnh báo × số ngày kể từ lần vào học phần gần nhất'
SELECT muc, nhom_ngay, count(*) AS ghi_danh FROM e GROUP BY 1, 2 ORDER BY 1, 2;
\copy (SELECT muc AS muc_canh_bao, nhom_ngay, count(*) AS ghi_danh FROM e GROUP BY 1, 2 ORDER BY 1, 2) TO 'D:/DLU-LMS/RealData/bao-cao-27-11/bang-cheo-muc-x-truy-cap-28-11.csv' WITH (FORMAT csv, HEADER)

\echo '== Phân bố số ngày không truy cập (ghi danh học kỳ hiện tại)'
\copy (SELECT nhom_ngay, count(*) AS ghi_danh FROM e GROUP BY 1 ORDER BY 1) TO 'D:/DLU-LMS/RealData/bao-cao-27-11/phan-bo-ngay-khong-truy-cap-28-11.csv' WITH (FORMAT csv, HEADER)
SELECT nhom_ngay, count(*) FROM e GROUP BY 1 ORDER BY 1;

\echo '== Hoạt động theo tuần (học phần học kỳ hiện tại, chỉ hành động của chính sinh viên ghi danh)'
\copy (SELECT w.week_start AS tuan_bat_dau, sum(w.events) AS su_kien, count(DISTINCT w.userid) AS sinh_vien_hoat_dong FROM moodle_ext.student_course_weekly w JOIN e ON e.userid = w.userid AND e.courseid = w.courseid GROUP BY 1 ORDER BY 1) TO 'D:/DLU-LMS/RealData/bao-cao-27-11/hoat-dong-theo-tuan-28-11.csv' WITH (FORMAT csv, HEADER)
SELECT count(*) AS tuan FROM (SELECT DISTINCT week_start FROM moodle_ext.student_course_weekly) t;

\echo '== Chỉ số hoạt động tổng hợp'
SELECT count(*) AS ghi_danh, count(last_access) AS co_truy_cap,
       percentile_cont(0.5) WITHIN GROUP (ORDER BY (SELECT as_of FROM moodle_ext.reference_time) - last_access) / 86400.0 AS trung_vi_ngay_tu_lan_cuoi
FROM e;
SELECT round(avg(a.active_days_14), 2) AS tb_ngay_hd_14, round(avg(a.resource_views), 1) AS tb_xem_tai_lieu,
       round(avg(a.assignment_views), 1) AS tb_xem_bai_tap
FROM e JOIN moodle_ext.student_course_activity a ON a.userid = e.userid AND a.courseid = e.courseid;

\echo '== C8 Thông báo LMS'
SELECT count(*) AS tong, count(timeread) AS co_timeread, round(100.0 * count(timeread) / count(*), 1) AS pct_da_doc,
       count(DISTINCT useridto) AS nguoi_nhan,
       round(count(*)::numeric / NULLIF(count(DISTINCT useridto), 0), 1) AS tb_moi_nguoi_nhan,
       to_timestamp(min(timecreated)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS tu,
       to_timestamp(max(timecreated)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS den
FROM moodle_ext.notifications;
SELECT component, count(*) AS tong, count(timeread) AS co_timeread, round(100.0 * count(timeread) / count(*), 1) AS pct_da_doc
FROM moodle_ext.notifications GROUP BY 1 ORDER BY 2 DESC;
SELECT count(DISTINCT n.useridto) AS nguoi_nhan_la_sv_ghi_danh,
       round(count(*)::numeric / NULLIF(count(DISTINCT n.useridto), 0), 1) AS tb_thong_bao_moi_sv
FROM moodle_ext.notifications n
WHERE n.useridto IN (SELECT userid FROM realimport.student_enrolments)
  AND n.useridto NOT IN (SELECT userid FROM moodle_ext.excluded_users);
\copy (SELECT date_trunc('week', to_timestamp(timecreated) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS tuan_bat_dau, count(*) AS thong_bao, count(timeread) AS co_timeread FROM moodle_ext.notifications GROUP BY 1 ORDER BY 1) TO 'D:/DLU-LMS/RealData/bao-cao-27-11/thong-bao-theo-tuan-28-11.csv' WITH (FORMAT csv, HEADER)

\echo '== C4 Điểm danh trên LMS (nhật ký)'
SELECT count(DISTINCT courseid) AS hoc_phan_co_buoi,
       count(DISTINCT (courseid, att_sessionid)) FILTER (WHERE eventname IN ('\mod_attendance\event\attendance_taken', '\mod_attendance\event\session_added')) AS buoi_co_su_kien
FROM moodle_ext.log WHERE eventname IN ('\mod_attendance\event\attendance_taken', '\mod_attendance\event\session_added');
SELECT count(*) AS lan_tu_diem_danh, count(DISTINCT userid) AS sinh_vien, count(DISTINCT courseid) AS hoc_phan
FROM moodle_ext.log WHERE eventname = '\mod_attendance\event\attendance_taken_by_student'
  AND userid NOT IN (SELECT userid FROM moodle_ext.excluded_users);

\echo '== C9 Câu hỏi, groupings, nhóm'
SELECT count(*) AS cau_hoi, count(DISTINCT qtype) AS loai FROM moodle_ext.question;
SELECT qtype, count(*) FROM moodle_ext.question GROUP BY 1 ORDER BY 2 DESC;
SELECT count(*) AS nhom, count(DISTINCT courseid) AS hoc_phan FROM moodle_ext.groups;
SELECT count(*) AS thanh_vien_nhom, count(DISTINCT userid) AS sinh_vien FROM moodle_ext.groups_members;

\echo '== MSSV (chỉ đếm): sinh viên ghi danh ở học phần CNTT theo dạng tên đăng nhập'
SELECT CASE WHEN u.username ~ '^[0-9]{7}$' THEN '7 chữ số'
            WHEN u.username ~ '^[A-Za-z]+[0-9]{7}$' THEN 'chữ cái + 7 chữ số'
            ELSE 'dạng khác' END AS dang, count(DISTINCT u.id) AS tai_khoan
FROM realimport.student_enrolments se JOIN lms."user" u ON u.id = se.userid
WHERE u.id NOT IN (SELECT userid FROM moodle_ext.excluded_users)
GROUP BY 1 ORDER BY 1;
