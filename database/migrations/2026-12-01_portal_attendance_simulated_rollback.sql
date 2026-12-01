-- Gỡ dữ liệu điểm danh giả lập "từ Portal" (created_by = -1). Không đụng buổi khác. Chạy dưới role postgres.
BEGIN;
DELETE FROM app.attendance_records  WHERE session_id IN (SELECT id FROM app.attendance_sessions WHERE created_by = -1);
DELETE FROM app.attendance_audit    WHERE session_id IN (SELECT id FROM app.attendance_sessions WHERE created_by = -1);
DELETE FROM app.attendance_requests WHERE session_id IN (SELECT id FROM app.attendance_sessions WHERE created_by = -1);
DELETE FROM app.attendance_sessions WHERE created_by = -1;
COMMIT;
