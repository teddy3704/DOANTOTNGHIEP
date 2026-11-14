[CmdletBinding()]
param(
    # Folder holding the dlu_*.csv export. Must be OUTSIDE the repository.
    [string]$DataDir = 'D:\DLU-LMS\RealData\Data_11-2026\Data_11-2026',
    # Drop and rebuild lms_mobile_group_real_v2 (ONLY that database; name is a constant below).
    [switch]$Recreate,
    # The group cluster is 55432 (owner types the postgres password). Agent runs: the throwaway copy 55499 with -NoPasswordPrompt.
    [int]$Port = 55432,
    [switch]$NoPasswordPrompt,
    # Automation on 55432: use a stored credential (PGPASSFILE / pgpass.conf / PGPASSWORD); never prompt.
    [switch]$NonInteractive
)
$ErrorActionPreference = 'Stop'
# 14/11 — tạo lms_mobile_group_real_v2 = bản sao của lms_mobile_group_real (pg_dump/pg_restore, chỉ ĐỌC bản gốc)
# + khóa của khoa khác ở mức tối thiểu (database\real\70_other_faculty.sql): thông tin khóa và ghi danh của sinh viên
# đang có trong dữ liệu. Không điểm, bài nộp, bài kiểm tra, người dùng mới, giảng viên. Ứng dụng KHÔNG chuyển sang v2.
# Không bao giờ ghi vào lms_mobile_group_real / _demo / _dev. Chỉ in số tổng. Báo cáo: D:\DLU-LMS\RealData\import-v2-report-<time>.txt
$database = 'lms_mobile_group_real_v2'     # constant: the only DROP/CREATE target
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

if ($database -ne 'lms_mobile_group_real_v2' -or $source -ne 'lms_mobile_group_real') { Fail 'database constants changed; stopping.' }
if ($NoPasswordPrompt -and $Port -eq 55432) { Fail '-NoPasswordPrompt is only for the throwaway copy, not 55432.' }
$full = [IO.Path]::GetFullPath($DataDir)
if ($full.StartsWith([IO.Path]::GetFullPath($root), [StringComparison]::OrdinalIgnoreCase)) { Fail 'DataDir is inside the repository.' }
foreach ($f in 'dlu_course.csv', 'dlu_enrol.csv', 'dlu_user_enrolments.csv') {
    if (-not (Test-Path -LiteralPath (Join-Path $full $f))) { Fail "missing $f in $full" }
}
if (((Get-PSDrive C).Free / 1GB) -lt 15) { Fail 'C: has < 15 GiB free.' }
if (((Get-PSDrive D).Free / 1GB) -lt 3) { Fail 'D: has < 3 GiB free.' }
New-Item -ItemType Directory -Force $workDir | Out-Null

. (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
$cred = $null
if (-not $NoPasswordPrompt) { $cred = Enter-PgAdminCredential "Mật khẩu role postgres (cụm 127.0.0.1:$Port)" -NonInteractive:$NonInteractive }
$dumpFile = Join-Path 'D:\DLU-LMS\Temp' "real-for-v2-$stamp.dump"   # own temp file, outside RealData
try {
    $logBase = Join-Path $workDir "import-v2-$stamp"
    $exists = (& $psql @conn -d postgres -tA -c "SELECT count(*) FROM pg_database WHERE datname = 'lms_mobile_group_real_v2'" 2>$null)
    if ($LASTEXITCODE -ne 0) { Fail 'Không kết nối được (sai mật khẩu?). Không thay đổi gì.' }
    if ("$exists".Trim() -ne '0') {
        if (-not $Recreate) { Fail "$database đã tồn tại. Chạy lại với -Recreate để dựng lại (chỉ xóa $database)." }
        Step "Xóa $database (-Recreate)"
        $code = Invoke-Native $psql ($conn + @('-d', 'postgres', '-c', 'DROP DATABASE IF EXISTS lms_mobile_group_real_v2')) "$logBase-drop.log"
        if ($code -ne 0) { Fail "DROP lms_mobile_group_real_v2 lỗi; xem $logBase-drop.log." }
    }
    Step "Đọc $source (pg_dump, chỉ đọc)"
    $code = Invoke-Native $pgDump @('-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-d', $source, '-Fc', '-f', $dumpFile) "$logBase-dump.log"
    if ($code -ne 0) { Fail "pg_dump lỗi; xem $logBase-dump.log." }
    Step "Tạo $database"
    $code = Invoke-Native $psql ($conn + @('-d', 'postgres', '-c', "CREATE DATABASE lms_mobile_group_real_v2 OWNER postgres TEMPLATE template0 ENCODING 'UTF8'")) "$logBase-create.log"
    if ($code -ne 0) { Fail "CREATE DATABASE lỗi; xem $logBase-create.log." }
    $code = Invoke-Native $pgRestore @('-w', '-h', '127.0.0.1', '-p', "$Port", '-U', 'postgres', '-d', $database, '--exit-on-error', $dumpFile) "$logBase-restore.log"
    if ($code -ne 0) { Fail "pg_restore lỗi; xem $logBase-restore.log." }
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-f', (Join-Path $root 'database\grants_lms_group_app.sql'))) "$logBase-grants.log"
    if ($code -ne 0) { Fail "Cấp quyền lms_group_app lỗi; xem $logBase-grants.log." }
    Step 'Khóa khoa khác: thông tin khóa + ghi danh (70_other_faculty.sql)'
    $report = Join-Path 'D:\DLU-LMS\RealData' "import-v2-report-$stamp.txt"
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-v', "datadir=$($full -replace '\\', '/')", '-f', (Join-Path $root 'database\real\70_other_faculty.sql'))) $report
    if ($code -ne 0) { Select-String -LiteralPath $report -Pattern 'ERROR|GUARD' | Select-Object -First 3 | ForEach-Object { Write-Host "  $($_.Line)" -ForegroundColor Yellow }; Fail '70_other_faculty lỗi.' }
    $code = Invoke-Native $psql ($conn + @('-d', $database, '-c', 'VACUUM ANALYZE')) "$logBase-vacuum.log"
    Get-Content -LiteralPath $report
    Write-Host "XONG: $database. Báo cáo: $report. Ứng dụng vẫn dùng $source (không đổi backend.json)." -ForegroundColor Green
} finally {
    Exit-PgAdminCredential $cred
    if (Test-Path -LiteralPath $dumpFile) { Remove-Item -LiteralPath $dumpFile -Force }
}
