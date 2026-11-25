-- 2026-11-24 — Việc có hạn trên LMS sớm hơn ngày bắt đầu lớp: trạng thái 'due_unclear' thay vì 'overdue'.
-- Nguyên nhân (database/audit/2026-11-24_old_deadlines.sql): lớp học kỳ hiện tại được sao chép từ lớp năm trước trên LMS
-- và giữ nguyên hạn cũ (CSV gốc dlu_assign.csv giống hệt). Không xóa/sửa bài, không đổi hạn; chỉ đổi cách phân loại.
-- Chỉ thay định nghĩa view dẫn xuất (CREATE OR REPLACE, giữ quyền); thêm cột course_start ở cuối.
-- Áp dụng: psql -h 127.0.0.1 -p 55499 -U postgres -d lms_mobile_group_real_v3 -v ON_ERROR_STOP=1 -f <file>
-- Hoàn tác: 2026-11-24_due_before_course_start_rollback.sql
BEGIN;
CREATE OR REPLACE VIEW derived.unified_tasks AS
WITH student_enrolments AS (
    SELECT se.userid, se.courseid FROM derived.real_student_enrolments se
    WHERE se.courseid IN (SELECT courseid FROM derived.real_courses_in_progress)
), latest_assignment_submission AS (
    SELECT DISTINCT ON (s.assignment, s.userid) s.id, s.assignment, s.userid, s.status, s.attemptnumber, s.latest,
           s.timecreated, s.timemodified
    FROM lms.assign_submission s
    ORDER BY s.assignment, s.userid, s.latest DESC, s.attemptnumber DESC, s.timemodified DESC
), latest_quiz_attempt AS (
    SELECT DISTINCT ON (qa.quiz, qa.userid) qa.id, qa.quiz, qa.userid, qa.attempt, qa.state, qa.timestart,
           qa.timefinish, qa.timemodified, qa.sumgrades
    FROM lms.quiz_attempts qa
    ORDER BY qa.quiz, qa.userid, qa.attempt DESC, qa.timemodified DESC
), visible_instances AS (
    -- group_only: Moodle access restriction by group/grouping. Groups are not in the export, so such an
    -- activity counts for a student only with evidence that they could reach it (see WHERE below).
    SELECT m.name AS modname, cm.instance,
           bool_and(COALESCE(cm.availability, '') ~ '"type":"(group|grouping)"') AS group_only
    FROM lms.course_modules cm JOIN lms.modules m ON m.id = cm.module
    WHERE cm.visible = 1 AND cm.deletioninprogress = 0 AND m.name IN ('assign', 'quiz')
    GROUP BY m.name, cm.instance
), graded AS (
    SELECT gi.itemmodule, gi.iteminstance, gg.userid FROM lms.grade_grades gg JOIN lms.grade_items gi ON gi.id = gg.itemid
    WHERE gi.itemtype = 'mod' AND gi.itemmodule IN ('assign', 'quiz') AND gg.finalgrade IS NOT NULL
)
SELECT se.userid, a.course AS courseid, c.fullname AS course_name, 'assignment'::character varying AS task_type,
       a.id AS source_id, a.name AS title, a.duedate AS due_time,
       CASE WHEN las.status::text = 'submitted'::text THEN 'completed'::text
            WHEN EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'assign' AND g.iteminstance = a.id AND g.userid = se.userid) THEN 'completed'::text
            WHEN a.duedate > 0 AND a.duedate < c.startdate THEN 'due_unclear'::text
            WHEN a.duedate > 0 AND a.duedate < EXTRACT(epoch FROM CURRENT_TIMESTAMP)::bigint THEN 'overdue'::text
            ELSE 'pending'::text END AS task_status,
       las.status AS source_status, las.attemptnumber, NULL::integer AS quiz_attempt, NULL::character varying AS quiz_state,
       c.startdate AS course_start
FROM student_enrolments se
JOIN lms.assign a ON a.course = se.courseid
JOIN lms.course c ON c.id = a.course
LEFT JOIN latest_assignment_submission las ON las.assignment = a.id AND las.userid = se.userid
WHERE EXISTS (SELECT 1 FROM visible_instances v WHERE v.modname = 'assign' AND v.instance = a.id
              AND (NOT v.group_only
                   OR las.id IS NOT NULL
                   OR EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'assign' AND g.iteminstance = a.id AND g.userid = se.userid)))
UNION ALL
SELECT se.userid, q.course AS courseid, c.fullname AS course_name, 'quiz'::character varying AS task_type,
       q.id AS source_id, q.name AS title, q.timeclose AS due_time,
       CASE WHEN lqa.state::text = 'finished'::text THEN 'completed'::text
            WHEN EXISTS (SELECT 1 FROM graded g WHERE g.itemmodule = 'quiz' AND g.iteminstance = q.id AND g.userid = se.userid) THEN 'completed'::text
            WHEN q.timeclose > 0 AND q.timeclose < c.startdate THEN 'due_unclear'::text
            WHEN q.timeclose > 0 AND q.timeclose < EXTRACT(epoch FROM CURRENT_TIMESTAMP)::bigint THEN 'overdue'::text
            ELSE 'pending'::text END AS task_status,
       lqa.state AS source_status, NULL::bigint AS attemptnumber, lqa.attempt AS quiz_attempt, lqa.state AS quiz_state,
       c.startdate AS course_start
FROM student_enrolments se
JOIN lms.quiz q ON q.course = se.courseid
JOIN lms.course c ON c.id = q.course
LEFT JOIN latest_quiz_attempt lqa ON lqa.quiz = q.id AND lqa.userid = se.userid
WHERE EXISTS (SELECT 1 FROM visible_instances v WHERE v.modname = 'quiz' AND v.instance = q.id
              AND (NOT v.group_only
                   OR lqa.id IS NOT NULL
                   OR EXISTS (SELECT 1 FROM lms.quiz_grades qg WHERE qg.quiz = q.id AND qg.userid = se.userid)));
COMMIT;
