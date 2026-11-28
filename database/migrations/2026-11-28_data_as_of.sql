-- 28/11/2026 (P1) — Đồng hồ dữ liệu: mọi chỉ số tính tại thời điểm của bản xuất dữ liệu, không theo giờ thực.
-- Sinh bởi tools/import_27_11/make_data_as_of_migration.py từ định nghĩa view đang chạy trên real_v4.
-- Nguồn thời gian duy nhất: app.data_as_of() = realimport.settings['data_as_of'] nếu có, ngược lại now()
-- (chạy với LMS trực tiếp sau này: không đặt khóa này -> giờ thực). Backend đọc app.data_as_of_fixed() để dựng Clock.
-- Chỉ thay CURRENT_TIMESTAMP -> app.data_as_of() trong 7 view derived + moodle_ext.reference_time đọc cùng nguồn.
-- Không sửa lược đồ lms. Rollback: 2026-11-28_data_as_of_rollback.sql.
\set ON_ERROR_STOP on
BEGIN;
DO $$ BEGIN
  IF current_database() NOT LIKE 'lms_mobile_group_real_v4%' THEN
    RAISE EXCEPTION 'migration này chỉ dành cho lms_mobile_group_real_v4 (hoặc bản sao thử của nó)';
  END IF;
END $$;

-- Giá trị: thời điểm sự kiện cuối cùng trong nhật ký của bản xuất (12/11/2026 20:51:03 giờ Việt Nam).
INSERT INTO realimport.settings (key, value)
SELECT 'data_as_of', to_char(to_timestamp(max(timecreated)) AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
FROM moodle_ext.log
ON CONFLICT (key) DO UPDATE SET value = EXCLUDED.value;

CREATE OR REPLACE FUNCTION app.data_as_of_fixed() RETURNS timestamptz
LANGUAGE sql STABLE
AS $f$ SELECT value::timestamptz FROM realimport.settings WHERE key = 'data_as_of' $f$;
COMMENT ON FUNCTION app.data_as_of_fixed() IS 'Mốc dữ liệu cố định (bản xuất); NULL = dùng giờ thực';

CREATE OR REPLACE FUNCTION app.data_as_of() RETURNS timestamptz
LANGUAGE sql STABLE
AS $f$ SELECT coalesce(app.data_as_of_fixed(), now()) $f$;
COMMENT ON FUNCTION app.data_as_of() IS 'Thời điểm tính mọi chỉ số (thay cho now()/CURRENT_TIMESTAMP trong derived)';

GRANT SELECT ON realimport.settings TO lms_group_app;
GRANT EXECUTE ON FUNCTION app.data_as_of_fixed(), app.data_as_of() TO lms_group_app;

-- derived.real_courses_in_progress: 1 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.real_courses_in_progress AS
SELECT id AS courseid
   FROM lms.course c
  WHERE startdate >= EXTRACT(epoch FROM (( SELECT settings.value
           FROM realimport.settings
          WHERE settings.key = 'term_start'::text))::timestamp with time zone)::bigint AND (enddate = 0 OR enddate >= EXTRACT(epoch FROM app.data_as_of())::bigint);

-- derived.unified_tasks: 2 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.unified_tasks AS
WITH student_enrolments AS (
         SELECT se.userid,
            se.courseid
           FROM derived.real_student_enrolments se
          WHERE (se.courseid IN ( SELECT real_courses_in_progress.courseid
                   FROM derived.real_courses_in_progress))
        ), latest_assignment_submission AS (
         SELECT DISTINCT ON (s.assignment, s.userid) s.id,
            s.assignment,
            s.userid,
            s.status,
            s.attemptnumber,
            s.latest,
            s.timecreated,
            s.timemodified
           FROM lms.assign_submission s
          ORDER BY s.assignment, s.userid, s.latest DESC, s.attemptnumber DESC, s.timemodified DESC
        ), latest_quiz_attempt AS (
         SELECT DISTINCT ON (qa.quiz, qa.userid) qa.id,
            qa.quiz,
            qa.userid,
            qa.attempt,
            qa.state,
            qa.timestart,
            qa.timefinish,
            qa.timemodified,
            qa.sumgrades
           FROM lms.quiz_attempts qa
          ORDER BY qa.quiz, qa.userid, qa.attempt DESC, qa.timemodified DESC
        ), visible_instances AS (
         SELECT m.name AS modname,
            cm.instance,
            bool_and(COALESCE(cm.availability, ''::text) ~ '"type":"(group|grouping)"'::text) AS group_only
           FROM lms.course_modules cm
             JOIN lms.modules m ON m.id = cm.module
          WHERE cm.visible = 1 AND cm.deletioninprogress = 0 AND (m.name::text = ANY (ARRAY['assign'::character varying::text, 'quiz'::character varying::text]))
          GROUP BY m.name, cm.instance
        ), graded AS (
         SELECT gi.itemmodule,
            gi.iteminstance,
            gg.userid
           FROM lms.grade_grades gg
             JOIN lms.grade_items gi ON gi.id = gg.itemid
          WHERE gi.itemtype::text = 'mod'::text AND (gi.itemmodule::text = ANY (ARRAY['assign'::character varying::text, 'quiz'::character varying::text])) AND gg.finalgrade IS NOT NULL
        )
 SELECT se.userid,
    a.course AS courseid,
    c.fullname AS course_name,
    'assignment'::character varying AS task_type,
    a.id AS source_id,
    a.name AS title,
    a.duedate AS due_time,
        CASE
            WHEN las.status::text = 'submitted'::text THEN 'completed'::text
            WHEN (EXISTS ( SELECT 1
               FROM graded g
              WHERE g.itemmodule::text = 'assign'::text AND g.iteminstance = a.id AND g.userid = se.userid)) THEN 'completed'::text
            WHEN a.duedate > 0 AND a.duedate < c.startdate THEN 'due_unclear'::text
            WHEN a.duedate > 0 AND a.duedate < EXTRACT(epoch FROM app.data_as_of())::bigint THEN 'overdue'::text
            ELSE 'pending'::text
        END AS task_status,
    las.status AS source_status,
    las.attemptnumber,
    NULL::integer AS quiz_attempt,
    NULL::character varying AS quiz_state,
    c.startdate AS course_start
   FROM student_enrolments se
     JOIN lms.assign a ON a.course = se.courseid
     JOIN lms.course c ON c.id = a.course
     LEFT JOIN latest_assignment_submission las ON las.assignment = a.id AND las.userid = se.userid
  WHERE (EXISTS ( SELECT 1
           FROM visible_instances v
          WHERE v.modname::text = 'assign'::text AND v.instance = a.id AND (NOT v.group_only OR las.id IS NOT NULL OR (EXISTS ( SELECT 1
                   FROM graded g
                  WHERE g.itemmodule::text = 'assign'::text AND g.iteminstance = a.id AND g.userid = se.userid)))))
UNION ALL
 SELECT se.userid,
    q.course AS courseid,
    c.fullname AS course_name,
    'quiz'::character varying AS task_type,
    q.id AS source_id,
    q.name AS title,
    q.timeclose AS due_time,
        CASE
            WHEN lqa.state::text = 'finished'::text THEN 'completed'::text
            WHEN (EXISTS ( SELECT 1
               FROM graded g
              WHERE g.itemmodule::text = 'quiz'::text AND g.iteminstance = q.id AND g.userid = se.userid)) THEN 'completed'::text
            WHEN q.timeclose > 0 AND q.timeclose < c.startdate THEN 'due_unclear'::text
            WHEN q.timeclose > 0 AND q.timeclose < EXTRACT(epoch FROM app.data_as_of())::bigint THEN 'overdue'::text
            ELSE 'pending'::text
        END AS task_status,
    lqa.state AS source_status,
    NULL::bigint AS attemptnumber,
    lqa.attempt AS quiz_attempt,
    lqa.state AS quiz_state,
    c.startdate AS course_start
   FROM student_enrolments se
     JOIN lms.quiz q ON q.course = se.courseid
     JOIN lms.course c ON c.id = q.course
     LEFT JOIN latest_quiz_attempt lqa ON lqa.quiz = q.id AND lqa.userid = se.userid
  WHERE (EXISTS ( SELECT 1
           FROM visible_instances v
          WHERE v.modname::text = 'quiz'::text AND v.instance = q.id AND (NOT v.group_only OR lqa.id IS NOT NULL OR (EXISTS ( SELECT 1
                   FROM lms.quiz_grades qg
                  WHERE qg.quiz = q.id AND qg.userid = se.userid)))));

-- derived.student_task_summary: 2 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.student_task_summary AS
SELECT userid,
    courseid,
    count(*) AS total_tasks,
    count(*) FILTER (WHERE task_status = 'completed'::text) AS completed_tasks,
    count(*) FILTER (WHERE task_status = 'pending'::text) AS pending_tasks,
    count(*) FILTER (WHERE task_status = 'overdue'::text) AS overdue_tasks,
    count(*) FILTER (WHERE task_status <> 'completed'::text AND due_time > 0 AND due_time >= EXTRACT(epoch FROM app.data_as_of())::bigint AND due_time <= (EXTRACT(epoch FROM app.data_as_of())::bigint + 604800)) AS upcoming_7_days
   FROM derived.unified_tasks
  GROUP BY userid, courseid;

-- derived.student_engagement: 4 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.student_engagement AS
SELECT se.userid,
    se.courseid,
    ula.timeaccess AS last_course_access,
    max(l.timecreated) AS last_log_activity,
    count(l.id) FILTER (WHERE l.timecreated >= (EXTRACT(epoch FROM app.data_as_of())::bigint - 604800)) AS events_last_7_days,
    count(DISTINCT date(to_timestamp(l.timecreated::double precision))) FILTER (WHERE l.timecreated >= (EXTRACT(epoch FROM app.data_as_of())::bigint - 604800)) AS active_days_last_7_days,
        CASE
            WHEN max(l.timecreated) IS NOT NULL THEN floor((EXTRACT(epoch FROM app.data_as_of())::bigint - max(l.timecreated))::numeric / 86400.0)::integer
            WHEN ula.timeaccess > 0 THEN floor((EXTRACT(epoch FROM app.data_as_of())::bigint - ula.timeaccess)::numeric / 86400.0)::integer
            ELSE NULL::integer
        END AS days_since_last_activity
   FROM derived.real_student_enrolments se
     LEFT JOIN lms.user_lastaccess ula ON ula.userid = se.userid AND ula.courseid = se.courseid
     LEFT JOIN lms.logstore_standard_log l ON l.userid = se.userid AND l.courseid = se.courseid AND l.anonymous = 0
  GROUP BY se.userid, se.courseid, ula.timeaccess;

-- derived.teacher_assignment_monitoring: 1 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.teacher_assignment_monitoring AS
WITH teacher_courses AS (
         SELECT DISTINCT teacher_course_overview.teacherid,
            teacher_course_overview.courseid
           FROM derived.teacher_course_overview
        ), course_students AS (
         SELECT DISTINCT student_course_progress.courseid,
            student_course_progress.userid
           FROM derived.student_course_progress
        ), latest_submission AS (
         SELECT DISTINCT ON (assign_submission.assignment, assign_submission.userid) assign_submission.assignment,
            assign_submission.userid,
            assign_submission.status,
            assign_submission.attemptnumber,
            assign_submission.timemodified
           FROM lms.assign_submission
          ORDER BY assign_submission.assignment, assign_submission.userid, assign_submission.latest DESC, assign_submission.attemptnumber DESC, assign_submission.timemodified DESC
        )
 SELECT tc.teacherid,
    a.course AS courseid,
    c.fullname AS course_name,
    a.id AS assignment_id,
    a.name AS assignment_name,
    a.allowsubmissionsfromdate,
    a.duedate,
    a.cutoffdate,
    a.gradingduedate,
    count(cs.userid) AS student_count,
    count(cs.userid) FILTER (WHERE ls.status::text = 'submitted'::text) AS submitted_count,
    count(cs.userid) FILTER (WHERE ls.userid IS NULL OR ls.status::text <> 'submitted'::text) AS not_submitted_count,
    count(cs.userid) FILTER (WHERE ls.status::text = 'submitted'::text AND (ag.id IS NULL OR ag.grade IS NULL)) AS needs_grading_count,
    count(cs.userid) FILTER (WHERE a.duedate > 0 AND a.duedate < EXTRACT(epoch FROM app.data_as_of())::bigint AND (ls.userid IS NULL OR ls.status::text <> 'submitted'::text)) AS overdue_missing_count
   FROM teacher_courses tc
     JOIN lms.assign a ON a.course = tc.courseid
     JOIN lms.course c ON c.id = a.course
     JOIN course_students cs ON cs.courseid = a.course
     LEFT JOIN latest_submission ls ON ls.assignment = a.id AND ls.userid = cs.userid
     LEFT JOIN lms.assign_grades ag ON ag.assignment = a.id AND ag.userid = cs.userid AND ag.attemptnumber = ls.attemptnumber
  GROUP BY tc.teacherid, a.course, c.fullname, a.id, a.name, a.allowsubmissionsfromdate, a.duedate, a.cutoffdate, a.gradingduedate;

-- derived.teacher_quiz_monitoring: 1 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.teacher_quiz_monitoring AS
WITH teacher_courses AS (
         SELECT DISTINCT teacher_course_overview.teacherid,
            teacher_course_overview.courseid
           FROM derived.teacher_course_overview
        ), course_students AS (
         SELECT DISTINCT student_course_progress.courseid,
            student_course_progress.userid
           FROM derived.student_course_progress
        ), latest_attempt AS (
         SELECT DISTINCT ON (quiz_attempts.quiz, quiz_attempts.userid) quiz_attempts.quiz,
            quiz_attempts.userid,
            quiz_attempts.attempt,
            quiz_attempts.state,
            quiz_attempts.timestart,
            quiz_attempts.timefinish,
            quiz_attempts.sumgrades
           FROM lms.quiz_attempts
          ORDER BY quiz_attempts.quiz, quiz_attempts.userid, quiz_attempts.attempt DESC, quiz_attempts.timemodified DESC
        )
 SELECT tc.teacherid,
    q.course AS courseid,
    c.fullname AS course_name,
    q.id AS quiz_id,
    q.name AS quiz_name,
    q.timeopen,
    q.timeclose,
    q.timelimit,
    q.attempts AS max_attempts,
    count(cs.userid) AS student_count,
    count(cs.userid) FILTER (WHERE la.state::text = 'finished'::text) AS finished_count,
    count(cs.userid) FILTER (WHERE la.state::text = 'inprogress'::text) AS inprogress_count,
    count(cs.userid) FILTER (WHERE la.userid IS NULL) AS not_attempted_count,
    count(cs.userid) FILTER (WHERE q.timeclose > 0 AND q.timeclose < EXTRACT(epoch FROM app.data_as_of())::bigint AND la.userid IS NULL) AS missed_quiz_count,
    round(avg(qg.grade), 2) AS average_grade,
    min(qg.grade) AS minimum_grade,
    max(qg.grade) AS maximum_grade
   FROM teacher_courses tc
     JOIN lms.quiz q ON q.course = tc.courseid
     JOIN lms.course c ON c.id = q.course
     JOIN course_students cs ON cs.courseid = q.course
     LEFT JOIN latest_attempt la ON la.quiz = q.id AND la.userid = cs.userid
     LEFT JOIN lms.quiz_grades qg ON qg.quiz = q.id AND qg.userid = cs.userid
  GROUP BY tc.teacherid, q.course, c.fullname, q.id, q.name, q.timeopen, q.timeclose, q.timelimit, q.attempts;

-- derived.teacher_course_overview: 2 chỗ CURRENT_TIMESTAMP -> app.data_as_of()
CREATE OR REPLACE VIEW derived.teacher_course_overview AS
WITH teacher_courses AS (
         SELECT DISTINCT ra.userid AS teacherid,
            ctx.instanceid AS courseid
           FROM lms.role_assignments ra
             JOIN lms.role r ON r.id = ra.roleid
             JOIN lms.context ctx ON ctx.id = ra.contextid
          WHERE ctx.contextlevel = 50 AND ((r.shortname::text = ANY (ARRAY['teacher'::character varying::text, 'editingteacher'::character varying::text])) OR (r.archetype::text = ANY (ARRAY['teacher'::character varying::text, 'editingteacher'::character varying::text])))
        ), student_metrics AS (
         SELECT student_course_progress.courseid,
            count(DISTINCT student_course_progress.userid) AS student_count,
            round(avg(student_course_progress.progress_percentage), 2) AS average_progress
           FROM derived.student_course_progress
          GROUP BY student_course_progress.courseid
        ), risk_metrics AS (
         SELECT student_risk_indicator.courseid,
            count(*) FILTER (WHERE student_risk_indicator.risk_level = 'HIGH'::text) AS high_risk_students,
            count(*) FILTER (WHERE student_risk_indicator.risk_level = 'MEDIUM'::text) AS medium_risk_students,
            count(*) FILTER (WHERE student_risk_indicator.risk_level = ANY (ARRAY['MEDIUM'::text, 'HIGH'::text])) AS students_need_attention
           FROM derived.student_risk_indicator
          GROUP BY student_risk_indicator.courseid
        ), deadline_source AS (
         SELECT assign.course AS courseid,
            assign.duedate AS deadline
           FROM lms.assign
          WHERE assign.duedate > 0
        UNION ALL
         SELECT quiz.course AS courseid,
            quiz.timeclose AS deadline
           FROM lms.quiz
          WHERE quiz.timeclose > 0
        ), deadline_metrics AS (
         SELECT deadline_source.courseid,
            count(*) FILTER (WHERE deadline_source.deadline >= EXTRACT(epoch FROM app.data_as_of())::bigint AND deadline_source.deadline <= (EXTRACT(epoch FROM app.data_as_of())::bigint + 604800)) AS upcoming_deadlines_7_days
           FROM deadline_source
          GROUP BY deadline_source.courseid
        ), latest_submissions AS (
         SELECT DISTINCT ON (assign_submission.assignment, assign_submission.userid) assign_submission.assignment,
            assign_submission.userid,
            assign_submission.status,
            assign_submission.attemptnumber,
            assign_submission.latest,
            assign_submission.timemodified
           FROM lms.assign_submission
          ORDER BY assign_submission.assignment, assign_submission.userid, assign_submission.latest DESC, assign_submission.attemptnumber DESC, assign_submission.timemodified DESC
        ), grading_metrics AS (
         SELECT a.course AS courseid,
            count(*) FILTER (WHERE ls.status::text = 'submitted'::text AND (ag.id IS NULL OR ag.grade IS NULL)) AS needs_grading_count
           FROM latest_submissions ls
             JOIN lms.assign a ON a.id = ls.assignment
             LEFT JOIN lms.assign_grades ag ON ag.assignment = ls.assignment AND ag.userid = ls.userid AND ag.attemptnumber = ls.attemptnumber
          GROUP BY a.course
        )
 SELECT c.id AS courseid,
    c.fullname AS course_name,
    c.shortname AS course_shortname,
    COALESCE(sm.student_count, 0::bigint) AS student_count,
    COALESCE(sm.average_progress, 0::numeric) AS average_progress,
    COALESCE(rm.high_risk_students, 0::bigint) AS high_risk_students,
    COALESCE(rm.medium_risk_students, 0::bigint) AS medium_risk_students,
    COALESCE(rm.students_need_attention, 0::bigint) AS students_need_attention,
    COALESCE(dm.upcoming_deadlines_7_days, 0::bigint) AS upcoming_deadlines_7_days,
    COALESCE(gm.needs_grading_count, 0::bigint) AS needs_grading_count,
    tc.teacherid
   FROM teacher_courses tc
     JOIN lms.course c ON c.id = tc.courseid
     LEFT JOIN student_metrics sm ON sm.courseid = c.id
     LEFT JOIN risk_metrics rm ON rm.courseid = c.id
     LEFT JOIN deadline_metrics dm ON dm.courseid = c.id
     LEFT JOIN grading_metrics gm ON gm.courseid = c.id;

-- moodle_ext (27/11): chỉ số hoạt động LMS đọc cùng nguồn (trước đây = max(timecreated) của nhật ký: cùng giá trị).
CREATE OR REPLACE VIEW moodle_ext.reference_time AS
SELECT EXTRACT(epoch FROM app.data_as_of())::bigint AS as_of;

COMMIT;
