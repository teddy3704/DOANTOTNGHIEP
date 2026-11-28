-- 2026-11-27 — Schema moodle_ext cho 13 bảng xuất LMS ngày 12/11/2026 (gửi 27/11). CHỈ DDL, không có dữ liệu.
-- Chỉ chạy trên lms_mobile_group_real_v4 (bản sao của real_v3). Không sửa schema lms.
-- Chỉ những cột được phép (BAO_CAO_27-11 mục 2): không email, idnumber, ip, nội dung thông báo, questiontext,
-- responsesummary, rightanswer, enrolmentkey; nhật ký bỏ cột other (chỉ tách sessionid của mod_attendance).
-- Nạp dữ liệu: tools/import_27_11/import_v4.py (truncate rồi nạp lại, chạy nhiều lần cho cùng kết quả).
-- Hoàn tác: 2026-11-27_moodle_ext_rollback.sql
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real_v4' THEN
        RAISE EXCEPTION 'GUARD: moodle_ext only on lms_mobile_group_real_v4, not %', current_database();
    END IF;
END
$$;

BEGIN;
CREATE SCHEMA IF NOT EXISTS moodle_ext;

-- Thông tin tài khoản (chỉ người dùng đã có trong lms.user của v3).
CREATE TABLE IF NOT EXISTS moodle_ext.user_status (
    id bigint PRIMARY KEY,
    auth text,
    deleted smallint NOT NULL,
    suspended smallint NOT NULL,
    username text,
    firstname text,
    lastname text,
    firstaccess bigint,
    lastaccess bigint,
    lastlogin bigint,
    timecreated bigint
);

-- Nhật ký 13/09–12/11/2026 (mọi cột trừ ip và other; att_sessionid tách từ other của \mod_attendance\…).
CREATE TABLE IF NOT EXISTS moodle_ext.log (
    id bigint PRIMARY KEY,
    eventname text NOT NULL,
    component text NOT NULL,
    action text NOT NULL,
    target text NOT NULL,
    objecttable text,
    objectid bigint,
    crud char(1) NOT NULL,
    edulevel smallint NOT NULL,
    contextid bigint NOT NULL,
    contextlevel integer NOT NULL,
    contextinstanceid bigint NOT NULL,
    userid bigint NOT NULL,
    courseid bigint,
    relateduserid bigint,
    anonymous smallint NOT NULL,
    timecreated bigint NOT NULL,
    origin text,
    realuserid bigint,
    att_sessionid bigint
);
CREATE INDEX IF NOT EXISTS log_user_course_time ON moodle_ext.log (userid, courseid, timecreated);
CREATE INDEX IF NOT EXISTS log_course_event ON moodle_ext.log (courseid, eventname);

-- Thông báo LMS: chỉ siêu dữ liệu, không nội dung.
CREATE TABLE IF NOT EXISTS moodle_ext.notifications (
    id bigint PRIMARY KEY,
    useridfrom bigint NOT NULL,
    useridto bigint NOT NULL,
    component text,
    eventtype text,
    timeread bigint,
    timecreated bigint NOT NULL,
    cmid bigint
);

CREATE TABLE IF NOT EXISTS moodle_ext.groups (
    id bigint PRIMARY KEY,
    courseid bigint NOT NULL,
    name text NOT NULL,
    timecreated bigint
);
-- Chỉ thành viên của các nhóm có trong moodle_ext.groups.
CREATE TABLE IF NOT EXISTS moodle_ext.groups_members (
    id bigint PRIMARY KEY,
    groupid bigint NOT NULL REFERENCES moodle_ext.groups(id),
    userid bigint NOT NULL,
    timeadded bigint
);
CREATE INDEX IF NOT EXISTS groups_members_user ON moodle_ext.groups_members (userid);

CREATE TABLE IF NOT EXISTS moodle_ext.cohort (id bigint PRIMARY KEY, name text NOT NULL);
CREATE TABLE IF NOT EXISTS moodle_ext.cohort_members (
    id bigint PRIMARY KEY,
    cohortid bigint NOT NULL REFERENCES moodle_ext.cohort(id),
    userid bigint NOT NULL,
    timeadded bigint
);

CREATE TABLE IF NOT EXISTS moodle_ext.question (id bigint PRIMARY KEY, qtype text, defaultmark numeric);

CREATE TABLE IF NOT EXISTS moodle_ext.grade_categories (
    id bigint PRIMARY KEY,
    courseid bigint NOT NULL,
    parent bigint,
    depth integer,
    path text,
    aggregation integer NOT NULL,
    keephigh integer NOT NULL,
    droplow integer NOT NULL,
    aggregateonlygraded smallint NOT NULL,
    aggregateoutcomes smallint NOT NULL,
    timecreated bigint,
    timemodified bigint,
    hidden smallint
);

CREATE TABLE IF NOT EXISTS moodle_ext.scale (id bigint PRIMARY KEY, courseid bigint, name text);

-- Mốc tham chiếu của các chỉ số từ nhật ký = thời điểm xuất dữ liệu (sự kiện cuối cùng), không phải giờ thực:
-- nhật ký dừng ở 12/11/2026 nên tính theo giờ thực sẽ coi mọi sinh viên là "không vào" từ ngày xuất.
CREATE OR REPLACE VIEW moodle_ext.reference_time AS
SELECT max(timecreated) AS as_of FROM moodle_ext.log;

GRANT USAGE ON SCHEMA moodle_ext TO lms_group_app;
GRANT SELECT ON ALL TABLES IN SCHEMA moodle_ext TO lms_group_app;
COMMIT;
