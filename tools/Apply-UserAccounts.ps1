[CmdletBinding()]
param(
    [ValidateSet('lms_mobile_group_real', 'lms_mobile_group_real_v2')][string]$Database = 'lms_mobile_group_real',
    [int]$Port = 55432,
    # Automation: never prompt; fail clearly when no stored credential exists (tools\PgAdminCredential.ps1).
    [switch]$NonInteractive
)
$ErrorActionPreference = 'Stop'
# Owner chạy MỘT lần (chạy lại được): tạo bảng app.user_accounts (tài khoản thử cho hội đồng) bằng
# database\migrations\2026-11-14_user_accounts.sql và cấp quyền cho lms_group_app. Không thêm dòng nào, không sửa vùng lms.
# Mật khẩu postgres gõ ở ô ẩn, chỉ nằm trong tiến trình này. Sau đó mới dùng tools\Demo-Accounts.ps1.
$psql = 'D:\DLU-LMS\Toolchains\pgsql-18-verified\bin\psql.exe'
$sql = Join-Path (Split-Path $PSScriptRoot) 'database\migrations\2026-11-14_user_accounts.sql'
. (Join-Path $PSScriptRoot 'PgAdminCredential.ps1')
$cred = Enter-PgAdminCredential "Mật khẩu role postgres (cụm 127.0.0.1:$Port)" -NonInteractive:$NonInteractive
try {
    & $psql -X -w -h 127.0.0.1 -p $Port -U postgres -d $Database -v ON_ERROR_STOP=1 -q -f $sql
    if ($LASTEXITCODE -ne 0) { throw "psql exit $LASTEXITCODE" }
    $n = & $psql -X -w -h 127.0.0.1 -p $Port -U postgres -d $Database -tA -c "SELECT count(*) FROM app.user_accounts"
    Write-Host "XONG: app.user_accounts có trên $Database ($n dòng). Tiếp theo (khi cô hướng dẫn đồng ý): .\tools\Demo-Accounts.ps1 -Init" -ForegroundColor Green
} finally {
    Exit-PgAdminCredential $cred
}
