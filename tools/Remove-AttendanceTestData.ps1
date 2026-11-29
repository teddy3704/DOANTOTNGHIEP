[CmdletBinding()]
param(
    [ValidateSet('lms_mobile_group_real_v3', 'lms_mobile_group_real_v4')][string]$Database = 'lms_mobile_group_real_v4',
    [ValidateSet(55432, 55499)][int]$Port = 55499,
    # Without -Apply only counts are shown.
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
# 21/11 — dọn ĐÚNG dữ liệu điểm danh thử (app.attendance_sessions.is_test = true) và các dòng phụ thuộc
# (records/audit/requests của chính các buổi đó). Không đụng buổi thật (is_test = false), không đụng schema lms.
# Chạy dưới role postgres (runtime role lms_group_app không có quyền DELETE). Một transaction. Chỉ in số đếm.
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$env:TEMP = 'D:\DLU-LMS\Temp'; $env:TMP = $env:TEMP
. (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
$cred = $null
if ($Port -eq 55432) { $cred = Enter-PgAdminCredential "Mật khẩu role postgres (cụm 127.0.0.1:$Port)" }
$count = @'
SELECT (SELECT count(*) FROM app.attendance_sessions WHERE is_test) AS test_sessions,
       (SELECT count(*) FROM app.attendance_records r JOIN app.attendance_sessions s ON s.id = r.session_id WHERE s.is_test) AS test_records,
       (SELECT count(*) FROM app.attendance_sessions WHERE NOT is_test) AS real_sessions_untouched;
'@
$delete = @'
BEGIN;
CREATE TEMP TABLE t AS SELECT id FROM app.attendance_sessions WHERE is_test;
DELETE FROM app.attendance_requests WHERE session_id IN (SELECT id FROM t);
DELETE FROM app.attendance_audit WHERE session_id IN (SELECT id FROM t);
DELETE FROM app.attendance_records WHERE session_id IN (SELECT id FROM t);
DELETE FROM app.attendance_sessions WHERE id IN (SELECT id FROM t) AND is_test;
COMMIT;
'@
try {
    $conn = @('-X', '-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-d', $Database, '-v', 'ON_ERROR_STOP=1')
    & $psql @conn -c $count
    if ($LASTEXITCODE -ne 0) { throw "psql exit $LASTEXITCODE" }
    if ($Apply) {
        & $psql @conn -q -c $delete
        if ($LASTEXITCODE -ne 0) { throw "psql exit $LASTEXITCODE (nothing deleted: one transaction)" }
        & $psql @conn -c $count
        Write-Host 'Đã xóa dữ liệu điểm danh thử.' -ForegroundColor Green
    } else {
        Write-Host 'Chỉ đếm. Thêm -Apply để xóa các buổi thử (is_test = true).' -ForegroundColor Yellow
    }
} finally {
    Exit-PgAdminCredential $cred
}
