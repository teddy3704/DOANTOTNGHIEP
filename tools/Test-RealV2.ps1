[CmdletBinding()]
param([int]$Port = 55432)
$ErrorActionPreference = 'Stop'
# 15/11 — kiểm lms_mobile_group_real_v2 bằng hai bảng điểm thật (thành viên nhóm có tệp <MSSV>_bangdiem.csv trong RealData\portal) sau khi owner chạy
# tools\Import-RealDataV2.ps1: chạy StudentTermV2RealIT CHỈ ĐỌC dưới role ứng dụng lms_group_app.
# Thông tin đăng nhập lấy từ .local\backend.json, chỉ nằm trong tiến trình này; không in. Chỉ in số tổng.
$root = Split-Path $PSScriptRoot
$config = [IO.File]::ReadAllText((Join-Path $root '.local\backend.json')) | ConvertFrom-Json
if ([string]$config.DB_USERNAME -ne 'lms_group_app') { throw 'backend.json DB_USERNAME is not the runtime role; stopping.' }
. (Join-Path $PSScriptRoot 'Use-LocalToolchain.ps1') *> $null
$env:REAL_V2_TEST_DB_URL = "jdbc:postgresql://127.0.0.1:$Port/lms_mobile_group_real_v2"
$env:REAL_V2_TEST_DB_USER = [string]$config.DB_USERNAME
$env:REAL_V2_TEST_DB_PASSWORD = [string]$config.DB_PASSWORD
$env:REAL_TRANSCRIPT_DIR = 'D:\DLU-LMS\RealData\portal'
$config = $null
Push-Location (Join-Path $root 'backend')
try {
    & $groupMaven $groupMavenCache -B -ntp -o test '-Dtest=StudentTermV2RealIT' '-Djacoco.skip=true' 2>&1 |
        Select-String -Pattern 'V2_TERM_CHECK|Tests run: \d+, Failures|BUILD|AssertionFailed|expected' | ForEach-Object { $_.Line }
    exit $LASTEXITCODE
} finally {
    Pop-Location
    Remove-Item Env:REAL_V2_TEST_DB_URL, Env:REAL_V2_TEST_DB_USER, Env:REAL_V2_TEST_DB_PASSWORD, Env:REAL_TRANSCRIPT_DIR -ErrorAction SilentlyContinue
}
