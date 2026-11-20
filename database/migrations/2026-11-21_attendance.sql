-- 21/11 — Điểm danh trên app (dữ liệu do ứng dụng quản lý). Reviewed migration, run once as postgres by
-- tools\Apply-AttendanceMigration.ps1 on an explicitly named database. Never run at application startup.
-- Không đụng schema lms (điểm danh LMS chỉ đọc). Rollback: 2026-11-21_attendance_rollback.sql.
--
-- Mô hình:
--   attendance_sessions : một buổi của MỘT lớp học phần (courseid). request_id duy nhất = chống tạo lặp khi bấm hai lần
--                         hoặc retry. version tăng mỗi lần ghi (khóa lạc quan: hai thiết bị không âm thầm ghi đè).
--                         status DRAFT (nháp) | FINAL (đã chốt) | CANCELLED (đã hủy, không tính thống kê).
--                         is_test = dữ liệu nghiệm thu: backend mặc định loại khỏi mọi số liệu thật.
--   attendance_records  : ảnh chụp danh sách lớp lúc tạo buổi (một dòng / sinh viên, khóa (session_id, userid)).
--                         status NULL = "Chưa ghi nhận" (mặc định, không bao giờ tự thành vắng/có mặt).
--   attendance_audit    : ai, lúc nào, làm gì, lý do, trước/sau (chỉ userid + trạng thái).
--   attendance_requests : request_id của mỗi lần ghi đã xử lý, để retry trả lại đúng kết quả cũ.
\set ON_ERROR_STOP on
BEGIN;
DO $$
BEGIN
    IF to_regclass('app.attendance_sessions') IS NOT NULL THEN
        RAISE EXCEPTION 'attendance migration already applied on %', current_database();
    END IF;
END
$$;

CREATE TABLE app.attendance_sessions (
    id            bigserial PRIMARY KEY,
    request_id    uuid        NOT NULL UNIQUE,
    courseid      bigint      NOT NULL,
    title         text        CHECK (title IS NULL OR length(title) BETWEEN 1 AND 120),
    session_date  date        NOT NULL,
    start_time    time,
    timezone      text        NOT NULL DEFAULT 'Asia/Ho_Chi_Minh',
    status        text        NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT', 'FINAL', 'CANCELLED')),
    version       integer     NOT NULL DEFAULT 1 CHECK (version >= 1),
    is_test       boolean     NOT NULL DEFAULT false,
    created_by    bigint      NOT NULL,
    created_at    timestamptz NOT NULL DEFAULT now(),
    updated_by    bigint      NOT NULL,
    updated_at    timestamptz NOT NULL DEFAULT now(),
    finalized_by  bigint,
    finalized_at  timestamptz,
    cancelled_at  timestamptz,
    cancel_reason text        CHECK (cancel_reason IS NULL OR length(cancel_reason) <= 300),
    CHECK ((status = 'CANCELLED') = (cancelled_at IS NOT NULL))
);
CREATE INDEX attendance_sessions_course_idx ON app.attendance_sessions (courseid, is_test, session_date DESC, id DESC);

CREATE TABLE app.attendance_records (
    session_id   bigint      NOT NULL REFERENCES app.attendance_sessions (id),
    userid       bigint      NOT NULL,
    student_code text,
    status       text        CHECK (status IN ('PRESENT', 'LATE', 'EXCUSED', 'ABSENT')),
    updated_by   bigint,
    updated_at   timestamptz,
    PRIMARY KEY (session_id, userid)
);
CREATE INDEX attendance_records_user_idx ON app.attendance_records (userid, session_id);

CREATE TABLE app.attendance_audit (
    id         bigserial PRIMARY KEY,
    session_id bigint      NOT NULL REFERENCES app.attendance_sessions (id),
    actor      bigint      NOT NULL,
    at         timestamptz NOT NULL DEFAULT now(),
    action     text        NOT NULL CHECK (action IN ('CREATE', 'SAVE', 'FINALIZE', 'EDIT_FINAL', 'CANCEL', 'BULK')),
    reason     text        CHECK (reason IS NULL OR length(reason) <= 300),
    version    integer     NOT NULL,
    changes    jsonb       NOT NULL DEFAULT '[]'::jsonb
);
CREATE INDEX attendance_audit_session_idx ON app.attendance_audit (session_id, id);

CREATE TABLE app.attendance_requests (
    request_id uuid        PRIMARY KEY,
    session_id bigint      NOT NULL REFERENCES app.attendance_sessions (id),
    actor      bigint      NOT NULL,
    action     text        NOT NULL,
    version    integer     NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now()
);

-- Runtime role: đọc/ghi, không DELETE (dọn dữ liệu thử bằng tools\Remove-AttendanceTestData.ps1 dưới quyền postgres).
GRANT SELECT, INSERT, UPDATE ON app.attendance_sessions, app.attendance_records TO lms_group_app;
GRANT SELECT, INSERT ON app.attendance_audit, app.attendance_requests TO lms_group_app;
GRANT USAGE, SELECT ON SEQUENCE app.attendance_sessions_id_seq, app.attendance_audit_id_seq TO lms_group_app;
COMMIT;
