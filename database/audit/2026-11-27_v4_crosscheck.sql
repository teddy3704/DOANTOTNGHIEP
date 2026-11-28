-- 2026-11-27 — Đối chiếu dữ liệu xuất 12/11/2026 (moodle_ext) với dữ liệu v3 trong lms_mobile_group_real_v4. CHỈ ĐỌC, chỉ số đếm.
-- psql -h 127.0.0.1 -p 55499 -U postgres -d lms_mobile_group_real_v4 -f database/audit/2026-11-27_v4_crosscheck.sql
\pset footer off
\echo '== 1. Người dùng'
SELECT (SELECT count(DISTINCT userid) FROM moodle_ext.log) AS nguoi_dung_trong_nhat_ky,
       (SELECT count(DISTINCT l.userid) FROM moodle_ext.log l JOIN lms."user" u ON u.id = l.userid) AS trong_do_co_o_v3,
       (SELECT count(*) FROM lms."user") AS nguoi_dung_v3,
       (SELECT count(*) FROM moodle_ext.user_status) AS v3_co_trong_dlu_user_moi,
       (SELECT count(*) FROM moodle_ext.user_status WHERE deleted = 1) AS v3_deleted,
       (SELECT count(*) FROM moodle_ext.user_status WHERE suspended = 1) AS v3_suspended;

\echo '== 2. Học phần: giao với v3 (lms.course)'
SELECT 'nhat_ky' AS nguon, count(DISTINCT courseid) AS hoc_phan,
       count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT id FROM lms.course)) AS co_o_v3,
       count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT courseid FROM derived.real_courses_in_progress)) AS hoc_ky_hien_tai
FROM moodle_ext.log WHERE courseid > 1
UNION ALL
SELECT 'nhom', count(DISTINCT courseid), count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT id FROM lms.course)),
       count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT courseid FROM derived.real_courses_in_progress))
FROM moodle_ext.groups
UNION ALL
SELECT 'grade_categories', count(DISTINCT courseid), count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT id FROM lms.course)),
       count(DISTINCT courseid) FILTER (WHERE courseid IN (SELECT courseid FROM derived.real_courses_in_progress))
FROM moodle_ext.grade_categories;
SELECT count(*) AS hoc_phan_hoc_ky_hien_tai,
       count(*) FILTER (WHERE courseid IN (SELECT courseid FROM moodle_ext.log)) AS co_nhat_ky
FROM derived.real_courses_in_progress;

\echo '== 3. Cổng C3: ghi danh SV học kỳ hiện tại (đã loại tài khoản thử) thuộc học phần có nhật ký'
WITH e AS (
    SELECT se.userid, se.courseid FROM derived.real_student_enrolments se
    WHERE se.courseid IN (SELECT courseid FROM derived.real_courses_in_progress)
      AND NOT EXISTS (SELECT 1 FROM moodle_ext.excluded_users x WHERE x.userid = se.userid)
)
SELECT count(*) AS ghi_danh,
       count(*) FILTER (WHERE courseid IN (SELECT DISTINCT courseid FROM moodle_ext.log)) AS thuoc_hp_co_nhat_ky,
       round(100.0 * count(*) FILTER (WHERE courseid IN (SELECT DISTINCT courseid FROM moodle_ext.log)) / NULLIF(count(*), 0), 1) AS ty_le_pct,
       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM moodle_ext.student_course_activity a WHERE a.userid = e.userid AND a.courseid = e.courseid)) AS co_hoat_dong_rieng
FROM e;

\echo '== 4. Cohort: ghi danh trong v3'
SELECT c.name, count(DISTINCT cm.userid) AS thanh_vien,
       count(se.*) AS ghi_danh_sv_realimport,
       count(DISTINCT r.courseid) AS lop_trong_class_roster_goc
FROM moodle_ext.cohort c JOIN moodle_ext.cohort_members cm ON cm.cohortid = c.id
LEFT JOIN realimport.student_enrolments se ON se.userid = cm.userid
LEFT JOIN realimport.scope_roster r ON r.userid = cm.userid
GROUP BY c.name;

\echo '== 5. Nhóm: trong 81 học phần có nhóm, tỷ lệ ghi danh SV thuộc ít nhất một nhóm'
WITH gc AS (SELECT DISTINCT courseid FROM moodle_ext.groups),
e AS (SELECT r.courseid, r.userid FROM derived.class_roster r WHERE r.courseid IN (SELECT courseid FROM gc)),
m AS (SELECT DISTINCT g.courseid, gm.userid FROM moodle_ext.groups_members gm JOIN moodle_ext.groups g ON g.id = gm.groupid)
SELECT (SELECT count(*) FROM gc) AS hoc_phan_co_nhom, count(*) AS ghi_danh,
       count(m.userid) AS thuoc_nhom, round(100.0 * count(m.userid) / NULLIF(count(*), 0), 1) AS ty_le_pct,
       (SELECT count(*) FROM (SELECT e2.courseid FROM e e2 LEFT JOIN m m2 ON m2.courseid = e2.courseid AND m2.userid = e2.userid
            GROUP BY e2.courseid HAVING count(m2.userid) >= 0.5 * count(*)) z) AS hoc_phan_tu_50pct
FROM e LEFT JOIN m ON m.courseid = e.courseid AND m.userid = e.userid;

\echo '== 6. Thang điểm: mục điểm dùng thang (gradetype = 2) trong v3'
SELECT count(*) AS muc_diem_thang, count(DISTINCT courseid) AS hoc_phan,
       count(*) FILTER (WHERE itemtype = 'mod') AS muc_hoat_dong,
       count(*) FILTER (WHERE COALESCE(aggregationcoef, 0) <> 0 OR COALESCE(aggregationcoef2, 0) <> 0) AS co_he_so
FROM lms.grade_items WHERE gradetype = 2;

\echo '== 7. Thiết lập tổng hợp điểm (grade_categories)'
SELECT aggregation, aggregateonlygraded, droplow, keephigh, count(*) AS hoc_phan
FROM moodle_ext.grade_categories GROUP BY 1, 2, 3, 4;

\echo '== 8. Nhật ký: nguồn, thời gian, điểm danh'
SELECT origin, count(*) FROM moodle_ext.log GROUP BY 1 ORDER BY 2 DESC;
SELECT to_timestamp(min(timecreated)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS tu, to_timestamp(max(timecreated)) AT TIME ZONE 'Asia/Ho_Chi_Minh' AS den,
       count(*) FILTER (WHERE realuserid IS NOT NULL) AS dang_nhap_thay
FROM moodle_ext.log;
SELECT eventname, count(*) FROM moodle_ext.log WHERE component = 'mod_attendance' GROUP BY 1 ORDER BY 2 DESC;
