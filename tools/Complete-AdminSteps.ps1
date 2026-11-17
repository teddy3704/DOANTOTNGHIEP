[CmdletBinding()]
param(
    [int]$Port = 55432,
    [switch]$NonInteractive,
    # After a passing v2 check, also switch the demo default to real_v2 (Start-Demo -Database real_v2 remains the way to run it).
    [switch]$UseV2ForDemo
)
$ErrorActionPreference = 'Stop'
# Các bước cần quyền quản trị PostgreSQL, gom lại để chạy một lần khi đã có credential (tools\Set-PgAdminCredential.ps1
# hoặc PGPASSFILE / PGPASSWORD). Thứ tự, mỗi bước có kiểm chứng; không DROP / -Recreate gì:
#   1. lms_mobile_group_real_v2: tạo bằng Import-RealDataV2 NẾU CHƯA CÓ (đã có thì giữ nguyên, chỉ kiểm).
#   2. Test-RealV2: 19/19 học kỳ của các bảng điểm thật phải khớp.
#   3. app.user_accounts trên CSDL đang chọn trong backend.json (migration chạy lại được), rồi Demo-Accounts -Store Table
#      -Check (chỉ số tổng). Không -Init ở đây: Init chạy riêng với DEMO_MODE=on.
. (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$cred = Enter-PgAdminCredential "Mật khẩu role postgres (cụm 127.0.0.1:$Port)" -NonInteractive:$NonInteractive
$report = [ordered]@{}
try {
    $exists = (& $psql -X -w -h 127.0.0.1 -p $Port -U postgres -d postgres -tAc "SELECT count(*) FROM pg_database WHERE datname = 'lms_mobile_group_real_v2'")
    if ($LASTEXITCODE -ne 0 -or "$exists".Trim() -notmatch '^[01]$') { throw 'PG_ADMIN_LOGIN_FAILED: credential present but psql -w could not sign in as postgres' }
    if ("$exists".Trim() -eq '0') {
        & (Join-Path $PSScriptRoot 'Import-RealDataV2.ps1') -Port $Port -NonInteractive
        if ($LASTEXITCODE -ne 0) { throw "Import-RealDataV2 exit $LASTEXITCODE" }
        $report.v2 = 'created'
    } else { $report.v2 = 'existed (kept, not recreated)' }
    & (Join-Path $PSScriptRoot 'Test-RealV2.ps1') -Port $Port
    $report.testRealV2 = if ($LASTEXITCODE -eq 0) { 'PASS' } else { "FAIL (exit $LASTEXITCODE)" }
    $c = [IO.File]::ReadAllText((Join-Path (Split-Path $PSScriptRoot) '.local\backend.json')) | ConvertFrom-Json
    $db = (([string]$c.DB_URL) -split '/')[-1] -replace '\?.*', ''
    $c = $null
    & (Join-Path $PSScriptRoot 'Apply-UserAccounts.ps1') -Database $db -Port $Port -NonInteractive
    $report.userAccountsTable = "ready on $db"
} finally {
    Exit-PgAdminCredential $cred
}
& (Join-Path $PSScriptRoot 'Demo-Accounts.ps1') -Check -Store Table
if ($UseV2ForDemo -and $report.testRealV2 -eq 'PASS') {
    & (Join-Path $PSScriptRoot 'Set-LocalBackendDatabase.ps1') -Target real_v2 | Out-Null
    $report.demoDatabase = 'real_v2 (backend.json); fallback: Start-Demo -Database real'
}
$report.GetEnumerator() | ForEach-Object { Write-Output ("{0,-20} {1}" -f $_.Key, $_.Value) }
