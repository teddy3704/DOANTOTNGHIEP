-- 01/12/2026 (chủ dự án): ĐIỂM DANH LẤY TỪ PORTAL ĐÀO TẠO — DỮ LIỆU GIẢ LẬP.
-- Điểm danh thật làm trên Portal; app (sinh viên, giảng viên) CHỈ XEM. Chưa có quyền đọc Portal nên nhóm sinh dữ liệu
-- giả lập cho các học phần đang học tại mốc dữ liệu (derived.real_courses_in_progress):
--   * một buổi mỗi tuần, cùng thứ với ngày mở lớp, từ ngày mở lớp đến mốc dữ liệu (12/11/2026), không quá ngày kết thúc;
--   * mỗi sinh viên trong danh sách lớp có một trạng thái mỗi buổi; xác suất vắng gắn với hoạt động LMS THẬT tại mốc
--     (lâu không vào học phần thì vắng nhiều hơn), ngẫu nhiên có định (md5) nên chạy lại ra đúng cùng kết quả.
-- Đánh dấu nguồn: created_by = -1 ("Portal"), is_test = false, status FINAL. Gỡ: 2026-12-01_portal_attendance_simulated_rollback.sql.
-- Chạy dưới role postgres (cần INSERT; idempotent: xóa bản giả lập cũ rồi sinh lại).
BEGIN;

DELETE FROM app.attendance_records WHERE session_id IN (SELECT id FROM app.attendance_sessions WHERE created_by = -1);
DELETE FROM app.attendance_audit   WHERE session_id IN (SELECT id FROM app.attendance_sessions WHERE created_by = -1);
DELETE FROM app.attendance_sessions WHERE created_by = -1;

CREATE TEMP TABLE sim_sessions ON COMMIT DROP AS
WITH ref AS (SELECT (to_timestamp(as_of) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS as_of_date FROM moodle_ext.reference_time),
c AS (
    SELECT p.courseid,
           (to_timestamp(lc.startdate) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS start_date,
           CASE WHEN lc.enddate > 0 THEN (to_timestamp(lc.enddate) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date END AS end_date
    FROM (SELECT DISTINCT courseid FROM derived.real_courses_in_progress) p
    JOIN lms.course lc ON lc.id = p.courseid
    WHERE lc.startdate > 0
)
SELECT c.courseid, d::date AS session_date,
       row_number() OVER (PARTITION BY c.courseid ORDER BY d) AS n
FROM c CROSS JOIN ref
CROSS JOIN LATERAL generate_series(c.start_date, LEAST(ref.as_of_date, COALESCE(c.end_date, ref.as_of_date)), interval '7 days') d;

INSERT INTO app.attendance_sessions (request_id, courseid, title, session_date, start_time, status, version, is_test,
                                     created_by, created_at, updated_by, updated_at, finalized_by, finalized_at)
SELECT md5('portal-sim:' || courseid || ':' || session_date)::uuid, courseid, 'Buổi ' || n, session_date, time '07:30',
       'FINAL', 1, false, -1, session_date + time '11:00', -1, session_date + time '11:00', -1, session_date + time '11:00'
FROM sim_sessions;

-- Xác suất theo hoạt động LMS tại mốc: chưa vào / ≥ 14 ngày không vào: vắng 30%; 7–13 ngày: 14%; còn lại: 4%.
-- Đi trễ 6%, vắng có phép 3% (trên phần không vắng). Ngẫu nhiên có định từ md5(lớp, sinh viên, ngày).
INSERT INTO app.attendance_records (session_id, userid, student_code, status, updated_by, updated_at)
SELECT s.id, r.userid, r.student_code,
       CASE
           WHEN x.u < x.p_absent THEN 'ABSENT'
           WHEN x.u < x.p_absent + 0.03 THEN 'EXCUSED'
           WHEN x.u < x.p_absent + 0.09 THEN 'LATE'
           ELSE 'PRESENT'
       END,
       -1, s.finalized_at
FROM app.attendance_sessions s
JOIN (SELECT DISTINCT ON (courseid, userid) courseid, userid, student_code FROM derived.class_roster ORDER BY courseid, userid) r
  ON r.courseid = s.courseid
LEFT JOIN moodle_ext.student_course_activity a ON a.userid = r.userid AND a.courseid = r.courseid
CROSS JOIN moodle_ext.reference_time ref
CROSS JOIN LATERAL (
    SELECT ('x' || substr(md5(s.courseid || ':' || r.userid || ':' || s.session_date), 1, 8))::bit(32)::bigint / 4294967296.0 AS u,
           CASE
               WHEN a.last_access IS NULL OR a.last_access <= ref.as_of - 14 * 86400 THEN 0.30
               WHEN a.last_access <= ref.as_of - 7 * 86400 THEN 0.14
               ELSE 0.04
           END AS p_absent
) x
WHERE s.created_by = -1;

SELECT count(*) AS buoi_gia_lap, count(DISTINCT courseid) AS hoc_phan,
       (SELECT count(*) FROM app.attendance_records r JOIN app.attendance_sessions s ON s.id = r.session_id WHERE s.created_by = -1) AS dong_diem_danh
FROM app.attendance_sessions WHERE created_by = -1;
COMMIT;
