-- TINH-GON (owner duyệt 13/11): trọng số Moodle của từng mục điểm cho dự báo (GradeForecastService).
-- Chỉ tạo một view chỉ đọc trong schema derived và cấp SELECT cho role ứng dụng. Không sửa vùng lms, không đổi dữ liệu.
-- Chỉ chạy trên lms_mobile_group_real. Chạy lại nhiều lần được (CREATE OR REPLACE).
\set ON_ERROR_STOP on
DO $$
BEGIN
    IF current_database() <> 'lms_mobile_group_real' THEN
        RAISE EXCEPTION 'GUARD: grade weights only on lms_mobile_group_real, not %', current_database();
    END IF;
END
$$;

BEGIN;
-- aggregationcoef2 = trọng số Natural của mục trong danh mục (khớp grade_grades.aggregationweight 99,82% sau khi
-- chuẩn hóa trên các mục đã có điểm; docs/DANH_GIA_DO_CHINH_XAC.md). NULL hoặc 0 thì ứng dụng chia đều như trước.
CREATE OR REPLACE VIEW derived.grade_item_weights AS
SELECT gi.id AS grade_item_id, gi.courseid, gi.aggregationcoef2 AS weight
FROM lms.grade_items gi
WHERE gi.itemtype = 'mod';
GRANT SELECT ON derived.grade_item_weights TO lms_group_app;
COMMIT;
