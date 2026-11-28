-- 2026-11-27 — Danh sách loại trừ dùng chung (C2) và chỉ số hoạt động LMS từ nhật ký (C3) trên real_v4. CHỈ DDL + view.
-- Cần 2026-11-27_moodle_ext.sql trước. Hoàn tác: 2026-11-27_moodle_ext_rollback.sql (bỏ cả schema moodle_ext).
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v4' THEN
        RAISE EXCEPTION 'GUARD: only on lms_mobile_group_real_v4, not %', current_database();
    END IF;
END
$$;

BEGIN;
-- C2. Tài khoản không tính vào bất kỳ số liệu tổng hợp nào: thành viên 2 cohort (tài khoản thử / ôn thi UDCNTT)
-- và tài khoản bị xóa hoặc đình chỉ trên LMS (theo bản xuất 12/11/2026). Một dòng mỗi tài khoản; reasons gộp lý do.
CREATE OR REPLACE VIEW moodle_ext.excluded_users AS
SELECT userid, string_agg(reason, ', ' ORDER BY reason) AS reasons
FROM (
    SELECT cm.userid, 'cohort' AS reason FROM moodle_ext.cohort_members cm
    UNION
    SELECT id, 'deleted' FROM moodle_ext.user_status WHERE deleted = 1
    UNION
    SELECT id, 'suspended' FROM moodle_ext.user_status WHERE suspended = 1
) x
GROUP BY userid;

-- C2 áp dụng MỘT chỗ: danh sách lớp (derived.class_roster) là nguồn của số lớp/sinh viên, Cần hỗ trợ theo lớp, so sánh lớp,
-- danh sách điểm danh. Trên v4 bỏ tài khoản bị loại khỏi danh sách lớp (vai trò sinh viên). Phân công giảng dạy giữ nguyên
-- (77 tài khoản ôn thi đứng tên giảng dạy ở 1 lớp có giảng viên thật khác: bỏ họ khỏi vai trò GV không đổi phạm vi của ai).
-- Ghi danh dùng cho mức rủi ro/backtest (realimport.student_enrolments) không có tài khoản nào bị loại (0 dòng, đã kiểm).
CREATE OR REPLACE VIEW derived.class_roster AS
SELECT se.courseid, se.userid, u.username,
       derived.student_code_of(u.idnumber::text, u.username::text) AS student_code,
       COALESCE(r.methods, ARRAY[]::text[]) AS enrol_methods
FROM realimport.student_enrolments se
JOIN lms."user" u ON u.id = se.userid
LEFT JOIN realimport.scope_roster r ON r.courseid = se.courseid AND r.userid = se.userid
WHERE NOT EXISTS (SELECT 1 FROM moodle_ext.excluded_users x WHERE x.userid = se.userid)
UNION ALL
SELECT r.courseid, r.userid,
       COALESCE(u.username, su.username::character varying) AS username,
       derived.student_code_of(u.idnumber::text, COALESCE(u.username, su.username::character varying)::text) AS student_code,
       r.methods AS enrol_methods
FROM realimport.scope_roster r
JOIN realimport.scope_courses c ON c.id = r.courseid AND NOT c.full_export
LEFT JOIN lms."user" u ON u.id = r.userid
LEFT JOIN realimport.scope_users su ON su.id = r.userid
WHERE NOT EXISTS (SELECT 1 FROM moodle_ext.excluded_users x WHERE x.userid = r.userid);

-- C3. Hoạt động trên LMS theo (học phần, sinh viên), tính tới thời điểm xuất dữ liệu (moodle_ext.reference_time).
-- Chỉ hành động của chính sinh viên: userid = sinh viên, không đăng nhập thay (realuserid rỗng), không ẩn danh.
-- Tài liệu: course_module_viewed của mod_resource/url/page/folder. Bài tập: course_module_viewed của mod_assign
-- và submission_status_viewed. Không có dòng = chưa có dữ liệu truy cập (ứng dụng không hiện 0).
CREATE OR REPLACE VIEW moodle_ext.student_course_activity AS
WITH ref AS (SELECT as_of FROM moodle_ext.reference_time),
own AS (
    SELECT l.userid, l.courseid, l.timecreated, l.component, l.eventname
    FROM moodle_ext.log l
    WHERE l.courseid IS NOT NULL AND l.courseid > 1 AND l.realuserid IS NULL AND l.anonymous = 0
)
SELECT o.userid, o.courseid,
       max(o.timecreated) AS last_access,
       count(DISTINCT (to_timestamp(o.timecreated) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date)
           FILTER (WHERE o.timecreated > ref.as_of - 14 * 86400) AS active_days_14,
       count(*) FILTER (WHERE o.eventname = '\mod_resource\event\course_module_viewed'
                          OR o.eventname = '\mod_url\event\course_module_viewed'
                          OR o.eventname = '\mod_page\event\course_module_viewed'
                          OR o.eventname = '\mod_folder\event\course_module_viewed') AS resource_views,
       count(*) FILTER (WHERE o.eventname = '\mod_assign\event\course_module_viewed'
                          OR o.eventname = '\mod_assign\event\submission_status_viewed') AS assignment_views,
       count(*) AS events,
       max(ref.as_of) AS as_of
FROM own o CROSS JOIN ref
GROUP BY o.userid, o.courseid;

-- Số sự kiện theo tuần (thứ Hai, giờ Việt Nam) của (học phần, sinh viên) — cho biểu đồ cột phía giảng viên.
CREATE OR REPLACE VIEW moodle_ext.student_course_weekly AS
SELECT l.userid, l.courseid,
       date_trunc('week', to_timestamp(l.timecreated) AT TIME ZONE 'Asia/Ho_Chi_Minh')::date AS week_start,
       count(*) AS events
FROM moodle_ext.log l
WHERE l.courseid IS NOT NULL AND l.courseid > 1 AND l.realuserid IS NULL AND l.anonymous = 0
GROUP BY 1, 2, 3;

GRANT SELECT ON ALL TABLES IN SCHEMA moodle_ext TO lms_group_app;
COMMIT;
