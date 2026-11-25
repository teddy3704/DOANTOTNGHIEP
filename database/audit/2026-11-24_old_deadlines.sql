-- 2026-11-24 — Đối soát bài quá hạn rất cũ trong lớp "học kỳ hiện tại" (chỉ thông tin lớp/bài, không dữ liệu cá nhân).
-- psql -h 127.0.0.1 -p 55499 -d lms_mobile_group_real_v3 -f database/audit/2026-11-24_old_deadlines.sql
-- Phần 1–2 đọc lms.assign (vai trò runtime không có quyền): chạy bằng vai trò quản trị, CHỈ ĐỌC. Phần 3–4 dưới quyền runtime.
\pset footer off
\echo '1) Hai bài trong ảnh final2: lớp, ngày lớp, nguồn học kỳ, hạn/ngày tạo/ngày mở nộp của bài'
SELECT c.id AS courseid, left(c.fullname, 45) AS course, to_timestamp(c.startdate)::date AS course_start,
       CASE WHEN c.enddate = 0 THEN NULL ELSE to_timestamp(c.enddate)::date END AS course_end,
       t.term_key,
       a.id AS assign_id, cm.id AS cmid, left(a.name, 40) AS assignment,
       CASE WHEN a.duedate = 0 THEN NULL ELSE to_timestamp(a.duedate)::date END AS due,
       CASE WHEN a.allowsubmissionsfromdate = 0 THEN NULL ELSE to_timestamp(a.allowsubmissionsfromdate)::date END AS opens,
       to_timestamp(a.timemodified)::date AS assign_modified
FROM lms.assign a
JOIN lms.course c ON c.id = a.course
JOIN lms.course_modules cm ON cm.instance = a.id AND cm.course = a.course
JOIN lms.modules m ON m.id = cm.module AND m.name = 'assign'
LEFT JOIN derived.course_terms t ON t.courseid = c.id
WHERE a.name ILIKE 'Nộp đường dẫn huy hiệu Bagde%' OR a.name ILIKE 'Tìm hiểu và so sánh FTP Active mode%'
ORDER BY c.id;

\echo '2) Toàn bộ bài trong lớp học kỳ hiện tại có hạn TRƯỚC ngày bắt đầu lớp (dấu hiệu lớp dùng lại nội dung cũ)'
SELECT count(*) AS bai, count(DISTINCT a.course) AS lop,
       count(*) FILTER (WHERE a.duedate < c.startdate - 86400 * 30) AS bai_han_truoc_bat_dau_hon_30_ngay
FROM lms.assign a JOIN lms.course c ON c.id = a.course
WHERE a.course IN (SELECT courseid FROM derived.real_courses_in_progress)
  AND a.duedate > 0 AND a.duedate < c.startdate;

SET ROLE lms_group_app;
\echo '3) Trong danh sách việc (unified_tasks): số việc chưa xong có hạn trước ngày bắt đầu lớp'
SELECT count(*) AS viec, count(DISTINCT ut.userid) AS sinh_vien, count(DISTINCT ut.courseid) AS lop
FROM derived.unified_tasks ut JOIN lms.course c ON c.id = ut.courseid
WHERE ut.task_status IN ('pending', 'overdue') AND ut.due_time > 0 AND ut.due_time < c.startdate;

\echo '4) Bài quiz tương tự (timeclose trước ngày bắt đầu lớp)'
SELECT count(*) AS quiz FROM lms.quiz q JOIN lms.course c ON c.id = q.course
WHERE q.course IN (SELECT courseid FROM derived.real_courses_in_progress) AND q.timeclose > 0 AND q.timeclose < c.startdate;
