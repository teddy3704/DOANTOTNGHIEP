[CmdletBinding()]
param(
    # Folder holding the dlu_*.csv export. Must be OUTSIDE the repository.
    [string]$DataDir = 'D:\DLU-LMS\RealData\Data_11-2026\Data_11-2026',
    # Drop and rebuild lms_mobile_group_real_v3 (ONLY that database; name is a constant below).
    [switch]$Recreate,
    # 55499 = the project's separate test cluster on D (local trust, 127.0.0.1 only). 55432 = the group cluster
    # (needs the postgres credential: PGPASSFILE / pgpass.conf / PGPASSWORD / hidden prompt; never printed).
    [int]$Port = 55499
)
$ErrorActionPreference = 'Stop'
# 21/11 — lms_mobile_group_real_v3 = bản sao của lms_mobile_group_real (pg_dump, chỉ ĐỌC bản gốc)
#   + database\real\80_teaching_scope.sql : phân công giảng viên + ghi danh của mọi lớp giảng viên CNTT dạy (CSV gốc)
#   + database\migrations\2026-11-21_attendance.sql : bảng điểm danh trên app (schema app)
# Không bao giờ ghi vào lms_mobile_group_real / _real_v2 / _demo / _dev. Chỉ in số tổng.
# Báo cáo: D:\DLU-LMS\RealData\import-v3-report-<time>.txt (ngoài Git).
# Quay lại: backend.json về real (tools\Set-LocalBackendDatabase.ps1 -Target real); v3 giữ nguyên hoặc DROP riêng.
$database = 'lms_mobile_group_real_v3'     # constant: the only DROP/CREATE target
$source = 'lms_mobile_group_real'          # read-only (pg_dump)
$root = Split-Path $PSScriptRoot
$pgBin = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin'
$psql = Join-Path $pgBin 'psql.exe'
$pgDump = Join-Path $pgBin 'pg_dump.exe'
$pgRestore = Join-Path $pgBin 'pg_restore.exe'
$workDir = 'D:\DLU-LMS\RealData\work'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$env:TEMP = 'D:\DLU-LMS\Temp'; $env:TMP = $env:TEMP
$conn = @('-X', '-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=terse', '-v', 'SHOW_CONTEXT=never')

function Step([string]$text) { Write-Host "[$(Get-Date -Format HH:mm:ss)] $text" -ForegroundColor Cyan }
function Fail([string]$text) { Write-Host "LỖI: $text" -ForegroundColor Red; exit 1 }
function Invoke-Native([string]$exe, [string[]]$arguments, [string]$log) {
    $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
    try { & $exe @arguments *> $log } finally { $ErrorActionPreference = $old }
    return $LASTEXITCODE
}

if ($database -ne 'lms_mobile_group_real_v3' -or $source -ne 'lms_mobile_group_real') { Fail 'database constants changed; stopping.' }
if ($Port -notin @(55432, 55499)) { Fail 'Port must be 55432 (group cluster) or 55499 (test cluster).' }
$full = [IO.Path]::GetFullPath($DataDir)
if ($full.StartsWith([IO.Path]::GetFullPath($root), [StringComparison]::OrdinalIgnoreCase)) { Fail 'DataDir is inside the repository.' }
foreach ($f in 'dlu_course.csv', 'dlu_enrol.csv', 'dlu_user_enrolments.csv', 'dlu_role_assignments.csv', 'dlu_context.csv', 'dlu_user.csv') {
    if (-not (Test-Path -LiteralPath (Join-Path $full $f))) { Fail "missing $f in $full" }
}
if (((Get-PSDrive C).Free / 1GB) -lt 15) { Fail 'C: has < 15 GiB free.' }
if (((Get-PSDrive D).Free / 1GB) -lt 3) { Fail 'D: has < 3 GiB free.' }
New-Item -ItemType Directory -Force $workDir | Out-Null

. (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
$cred = $null
if ($Port -eq 55432) { $cred = Enter-PgAdminCredential "Mật khẩu role postgres (cụm 127.0.0.1:$Port)" }
$dumpFile = Join-Path 'D:\DLU-LMS\Temp' "real-for-v3-$stamp.dump"
$userFile = Join-Path $workDir "dlu_user_noemail-v3-$stamp.csv"
try {
    $logBase = Join-Path $workDir "import-v3-$stamp"
    $exists = (& $psql @conn -d postgres -tA -c "SELECT count(*) FROM pg_database WHERE datname = 'lms_mobile_group_real_v3'" 2>$null)
    if ($LASTEXITCODE -ne 0) { Fail 'Không kết nối được. Không thay đổi gì.' }
    if ("$exists".Trim() -ne '0') {
        if (-not $Recreate) { Fail "$database đã tồn tại. Chạy lại với -Recreate để dựng lại (chỉ xóa $database)." }
        Step "Xóa $database (-Recreate)"
        $code = Invoke-Native $psql ($conn + @('-d', 'postgres', '-c', 'DROP DATABASE IF EXISTS lms_mobile_group_real_v3')) "$logBase-drop.log"
        if ($code -ne 0) { Fail "DROP lms_mobile_group_real_v3 lỗi (backend còn kết nối?); xem $logBase-drop.log." }
    }
    Step 'Bỏ cột email của dlu_user.csv (email không vào PostgreSQL)'
    $python = (Get-Command python -ErrorAction Stop).Source
    $code = Invoke-Native $python @('-I', (Join-Path $PSScriptRoot 'real-import\strip_user_email.py'), (Join-Path $full 'dlu_user.csv'), $userFile) "$logBase-strip.log"
    if ($code -ne 0) { Fail "strip_user_email.py exit $code" }
    Step "Đọc $source (pg_dump, chỉ đọc)"
    $code = Invoke-Native $pgDump @('-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-d', $source, '-Fc', '-f', $dumpFile) "$logBase-dump.log"
    if ($code -ne 0) { Fail "pg_dump lỗi; xem $logBase-dump.log." }
    Step "Tạo $database"
    $code = Invoke-Native $psql ($conn + @('-d', 'postgres', '-c', "CREATE DATABASE lms_mobile_group_real_v3 OWNER postgres TEMPLATE template0 ENCODING 'UTF8'")) "$logBase-create.log"
    if ($code -ne 0) { Fail "CREATE DATABASE lỗi; xem $logBase-create.log." }
    $code = Invoke-Native $pgRestore @('-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-d', $database, '--exit-on-error', $dumpFile) "$logBase-restore.log"
    if ($code -ne 0) { Fail "pg_restore lỗi; xem $logBase-restore.log." }
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-f', (Join-Path $root 'database\grants_lms_group_app.sql'))) "$logBase-grants.log"
    if ($code -ne 0) { Fail "Cấp quyền lms_group_app lỗi; xem $logBase-grants.log." }
    Step 'Phạm vi giảng dạy từ CSV gốc (80_teaching_scope.sql)'
    $report = Join-Path 'D:\DLU-LMS\RealData' "import-v3-report-$stamp.txt"
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-v', "datadir=$($full -replace '\\', '/')", '-v', "userfile=$($userFile -replace '\\', '/')",
            '-f', (Join-Path $root 'database\real\80_teaching_scope.sql'))) $report
    if ($code -ne 0) { Select-String -LiteralPath $report -Pattern 'ERROR|GUARD' | Select-Object -First 3 | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Yellow }; Fail '80_teaching_scope lỗi.' }
    Step 'Migration điểm danh trên app (2026-11-21_attendance.sql)'
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-f', (Join-Path $root 'database\migrations\2026-11-21_attendance.sql'))) "$logBase-attendance.log"
    if ($code -ne 0) { Fail "Migration điểm danh lỗi; xem $logBase-attendance.log." }
    Step 'Migration kế hoạch cá nhân + phiên học không trùng (2026-11-23_personal_plan_and_session_idempotency.sql)'
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-v', 'ON_ERROR_STOP=1', '-f', (Join-Path $root 'database\migrations\2026-11-23_personal_plan_and_session_idempotency.sql'))) "$logBase-personal-plan.log"
    if ($code -ne 0) { Fail "Migration kế hoạch cá nhân lỗi; xem $logBase-personal-plan.log." }
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-c', 'VACUUM ANALYZE')) "$logBase-vacuum.log"
    Get-Content -LiteralPath $report
    Write-Host "XONG: $database trên cổng $Port. Báo cáo: $report. backend.json không đổi." -ForegroundColor Green
} finally {
    Exit-PgAdminCredential $cred
    foreach ($f in $dumpFile, $userFile) { if (Test-Path -LiteralPath $f) { Remove-Item -LiteralPath $f -Force } }
}
