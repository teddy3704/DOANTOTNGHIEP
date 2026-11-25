-- 2026-11-24 — Số liệu tổng hợp để so trước/sau migration 2026-11-24_due_before_course_start (không dữ liệu cá nhân).
SET ROLE lms_group_app;
\pset footer off
\echo 'Trạng thái việc (unified_tasks)'
SELECT task_status, count(*) AS viec, count(DISTINCT userid) AS sinh_vien FROM derived.unified_tasks GROUP BY 1 ORDER BY 1;
\echo 'Tổng quá hạn / đang chờ theo student_task_summary'
SELECT sum(overdue_tasks) AS overdue, sum(pending_tasks) AS pending, count(*) FILTER (WHERE overdue_tasks > 0) AS cap_sv_lop_co_qua_han
FROM derived.student_task_summary;
\echo 'Phân bố mức rủi ro (student_risk_indicator)'
SELECT risk_level, count(*) AS cap_sv_lop FROM derived.student_risk_indicator GROUP BY 1 ORDER BY 1;
