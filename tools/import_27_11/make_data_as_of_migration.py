"""28/11 (P1) — Sinh migration "đồng hồ dữ liệu" từ định nghĩa view ĐANG CHẠY trên real_v4.

Mỗi view dùng CURRENT_TIMESTAMP được tạo lại (CREATE OR REPLACE VIEW, cùng cột, cùng kiểu) với
CURRENT_TIMESTAMP -> app.data_as_of(). Rollback = định nghĩa gốc. Không đọc/ghi dữ liệu người dùng.

Chạy: python tools/import_27_11/make_data_as_of_migration.py   (cần PG 55499, psql ở DLU_PSQL hoặc mặc định)
"""
import os
import re
import subprocess
from pathlib import Path

PSQL = os.environ.get("DLU_PSQL", r"D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe")
DB = os.environ.get("DLU_DB", "lms_mobile_group_real_v4")
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "database" / "migrations"

# Thứ tự: view gốc trước, view phụ thuộc sau (CREATE OR REPLACE giữ cột nên thứ tự chỉ để dễ đọc).
VIEWS = [
    "derived.real_courses_in_progress",
    "derived.unified_tasks",
    "derived.student_task_summary",
    "derived.student_engagement",
    "derived.teacher_assignment_monitoring",
    "derived.teacher_quiz_monitoring",
    "derived.teacher_course_overview",
]


def viewdef(name):
    out = subprocess.run([PSQL, "-h", "127.0.0.1", "-p", "55499", "-U", "postgres", "-d", DB, "-X", "-At", "-c",
                          f"select pg_get_viewdef('{name}'::regclass, true)"],
                         check=True, capture_output=True, text=True, encoding="utf-8")
    body = out.stdout.strip().rstrip(";")
    if not body.upper().lstrip().startswith("SELECT") and not body.upper().lstrip().startswith("WITH"):
        raise SystemExit(f"định nghĩa lạ: {name}")
    return body


def main():
    fwd, back = [], []
    for v in VIEWS:
        body = viewdef(v)
        n = len(re.findall(r"CURRENT_TIMESTAMP", body))
        if n == 0:
            raise SystemExit(f"{v}: không có CURRENT_TIMESTAMP (đã áp dụng?)")
        fwd.append(f"-- {v}: {n} chỗ CURRENT_TIMESTAMP -> app.data_as_of()\n"
                   f"CREATE OR REPLACE VIEW {v} AS\n{body.replace('CURRENT_TIMESTAMP', 'app.data_as_of()')};\n")
        back.append(f"CREATE OR REPLACE VIEW {v} AS\n{body};\n")
    ref = viewdef("moodle_ext.reference_time")
    (OUT / "2026-11-28_data_as_of.sql").write_text(HEADER + "\n".join(fwd) + FOOTER, encoding="utf-8")
    (OUT / "2026-11-28_data_as_of_rollback.sql").write_text(
        RB_HEADER + "\n".join(back) + f"CREATE OR REPLACE VIEW moodle_ext.reference_time AS\n{ref};\n" + RB_FOOTER,
        encoding="utf-8")
    print("đã sinh 2 tệp; số view:", len(VIEWS) + 1)


HEADER = """-- 28/11/2026 (P1) — Đồng hồ dữ liệu: mọi chỉ số tính tại thời điểm của bản xuất dữ liệu, không theo giờ thực.
-- Sinh bởi tools/import_27_11/make_data_as_of_migration.py từ định nghĩa view đang chạy trên real_v4.
-- Nguồn thời gian duy nhất: app.data_as_of() = realimport.settings['data_as_of'] nếu có, ngược lại now()
-- (chạy với LMS trực tiếp sau này: không đặt khóa này -> giờ thực). Backend đọc app.data_as_of_fixed() để dựng Clock.
-- Chỉ thay CURRENT_TIMESTAMP -> app.data_as_of() trong 7 view derived + moodle_ext.reference_time đọc cùng nguồn.
-- Không sửa lược đồ lms. Rollback: 2026-11-28_data_as_of_rollback.sql.
\\set ON_ERROR_STOP on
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

"""

FOOTER = """
-- moodle_ext (27/11): chỉ số hoạt động LMS đọc cùng nguồn (trước đây = max(timecreated) của nhật ký: cùng giá trị).
CREATE OR REPLACE VIEW moodle_ext.reference_time AS
SELECT EXTRACT(epoch FROM app.data_as_of())::bigint AS as_of;

COMMIT;
"""

RB_HEADER = """-- Rollback của 2026-11-28_data_as_of.sql: trả 7 view derived + moodle_ext.reference_time về định nghĩa trước 28/11.
\\set ON_ERROR_STOP on
BEGIN;
"""

RB_FOOTER = """REVOKE SELECT ON realimport.settings FROM lms_group_app;
DROP FUNCTION app.data_as_of();
DROP FUNCTION app.data_as_of_fixed();
DELETE FROM realimport.settings WHERE key = 'data_as_of';
COMMIT;
"""

if __name__ == "__main__":
    main()
